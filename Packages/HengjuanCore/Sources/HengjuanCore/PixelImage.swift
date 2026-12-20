import Foundation

/// 8 位 RGBA 图像（alpha 恒为 255），行紧密排列。算法层的通用交换格式。
public struct PixelImage: Sendable, Equatable {
    public let width: Int
    public let height: Int
    public var data: [UInt8]

    public init(width: Int, height: Int, data: [UInt8]) {
        precondition(width > 0 && height > 0 && data.count == width * height * 4, "像素数据与尺寸不符")
        self.width = width; self.height = height; self.data = data
    }

    public init(width: Int, height: Int, fill: (UInt8, UInt8, UInt8) = (0, 0, 0)) {
        var d = [UInt8](repeating: 255, count: width * height * 4)
        for i in 0..<(width * height) { d[i * 4] = fill.0; d[i * 4 + 1] = fill.1; d[i * 4 + 2] = fill.2 }
        self.init(width: width, height: height, data: d)
    }

    public subscript(x: Int, y: Int) -> (r: UInt8, g: UInt8, b: UInt8) {
        get { let i = (y * width + x) * 4; return (data[i], data[i + 1], data[i + 2]) }
        set { let i = (y * width + x) * 4; data[i] = newValue.r; data[i + 1] = newValue.g; data[i + 2] = newValue.b; data[i + 3] = 255 }
    }

    /// 面积平均缩小后的亮度平面（0...1，编码域），供对齐和检测使用。
    public func lumaPlane(maxWidth: Int) -> Plane {
        let step = max(1, (width + maxWidth - 1) / maxWidth)
        let w = width / step, h = height / step
        var out = Plane(width: max(1, w), height: max(1, h))
        let ow = out.width, srcW = width
        data.withUnsafeBufferPointer { src in
            out.data.withUnsafeMutableBufferPointer { dst in
                let s = SharedConstPointer(src.baseAddress!), d = SharedPointer(dst.baseAddress!)
                parallelRows(h) { rows in
                    for y in rows {
                        for x in 0..<ow {
                            var sum = 0
                            for yy in 0..<step {
                                var i = ((y * step + yy) * srcW + x * step) * 4
                                for _ in 0..<step {
                                    sum += 54 * Int(s[i]) + 183 * Int(s[i + 1]) + 19 * Int(s[i + 2])
                                    i += 4
                                }
                            }
                            d[y * ow + x] = Float(sum) / Float(step * step * 256 * 255)
                        }
                    }
                }
            }
        }
        out.scale = Float(step)
        return out
    }

    public func cropped(x: Int, y: Int, width w: Int, height h: Int) -> PixelImage {
        precondition(x >= 0 && y >= 0 && w > 0 && h > 0 && x + w <= width && y + h <= height, "裁切越界")
        var out = [UInt8](); out.reserveCapacity(w * h * 4)
        for r in y..<(y + h) { out.append(contentsOf: data[((r * width + x) * 4)..<((r * width + x + w) * 4)]) }
        return PixelImage(width: w, height: h, data: out)
    }
}

/// 单通道浮点平面。`scale` 记录它相对原图缩小了多少倍。
public struct Plane: Sendable {
    public let width: Int
    public let height: Int
    public var data: [Float]
    public var scale: Float = 1

    public init(width: Int, height: Int, fill: Float = 0) {
        self.width = width; self.height = height
        data = [Float](repeating: fill, count: width * height)
    }

    @inlinable public subscript(x: Int, y: Int) -> Float {
        get { data[y * width + x] }
        set { data[y * width + x] = newValue }
    }

    public func halved() -> Plane {
        var o = Plane(width: max(1, width / 2), height: max(1, height / 2))
        for y in 0..<o.height {
            let y0 = min(y * 2, height - 1), y1 = min(y * 2 + 1, height - 1)
            for x in 0..<o.width {
                let x0 = min(x * 2, width - 1), x1 = min(x * 2 + 1, width - 1)
                o[x, y] = (self[x0, y0] + self[x1, y0] + self[x0, y1] + self[x1, y1]) * 0.25
            }
        }
        o.scale = scale * 2
        return o
    }

    /// 半径 r 的均值滤波（边缘按有效像素归一），两次滑动求和，耗时与半径无关。
    public func boxBlurred(radius r: Int) -> Plane {
        guard r > 0 else { return self }
        var mid = Plane(width: width, height: height), out = mid
        out.scale = scale
        let w = width, h = height
        data.withUnsafeBufferPointer { sp in
            mid.data.withUnsafeMutableBufferPointer { mp in
                let s = SharedConstPointer(sp.baseAddress!), m = SharedPointer(mp.baseAddress!)
                parallelRows(h) { rows in
                    for y in rows {
                        let row = y * w
                        var sum: Float = 0, n: Float = 0
                        for x in 0...min(r, w - 1) { sum += s[row + x]; n += 1 }
                        for x in 0..<w {
                            m[row + x] = sum / n
                            if x + r + 1 < w { sum += s[row + x + r + 1]; n += 1 }
                            if x - r >= 0 { sum -= s[row + x - r]; n -= 1 }
                        }
                    }
                }
            }
        }
        mid.data.withUnsafeBufferPointer { sp in
            out.data.withUnsafeMutableBufferPointer { op in
                let s = SharedConstPointer(sp.baseAddress!), o = SharedPointer(op.baseAddress!)
                parallelRows(w) { cols in
                    let n0 = cols.count, c0 = cols.lowerBound
                    var sum = [Float](repeating: 0, count: n0)
                    var n: Float = 0
                    for y in 0...min(r, h - 1) { for k in 0..<n0 { sum[k] += s[y * w + c0 + k] }; n += 1 }
                    for y in 0..<h {
                        for k in 0..<n0 { o[y * w + c0 + k] = sum[k] / n }
                        if y + r + 1 < h { for k in 0..<n0 { sum[k] += s[(y + r + 1) * w + c0 + k] }; n += 1 }
                        if y - r >= 0 { for k in 0..<n0 { sum[k] -= s[(y - r) * w + c0 + k] }; n -= 1 }
                    }
                }
            }
        }
        return out
    }

    /// 双线性取样（坐标夹在边内）。
    @inlinable public func sample(_ x: Float, _ y: Float) -> Float {
        let fx = clamp(x, 0, Float(width - 1)), fy = clamp(y, 0, Float(height - 1))
        let x0 = Int(fx), y0 = Int(fy)
        let x1 = min(x0 + 1, width - 1), y1 = min(y0 + 1, height - 1)
        let tx = fx - Float(x0), ty = fy - Float(y0)
        let a = data[y0 * width + x0], b = data[y0 * width + x1]
        let c = data[y1 * width + x0], d = data[y1 * width + x1]
        return (a + (b - a) * tx) * (1 - ty) + (c + (d - c) * tx) * ty
    }
}
