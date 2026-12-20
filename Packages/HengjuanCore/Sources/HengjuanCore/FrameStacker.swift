import Foundation

/// 线性光 RGBX 图像，合成阶段的高精度中间结果。1.0 = 参考帧的白点，可以超过 1。
public struct LinearImage: Sendable {
    public let width: Int, height: Int
    public var data: [Float]     // 每像素 4 个，第 4 个不使用

    public init(width: Int, height: Int, data: [Float]) {
        precondition(data.count == width * height * 4)
        self.width = width; self.height = height; self.data = data
    }
    public init(_ img: PixelImage) {
        let t = Transfer.linearFromByte
        self.init(width: img.width, height: img.height, data: img.data.map { t[Int($0)] })
    }
    public func encoded() -> PixelImage {
        var out = [UInt8](repeating: 255, count: data.count)
        let w = width, steps = Float(Transfer.encodeSteps), lut = Transfer.byteFromLinear
        data.withUnsafeBufferPointer { s in out.withUnsafeMutableBufferPointer { d in
            let s = SharedConstPointer(s.baseAddress!), d = SharedPointer(d.baseAddress!)
            parallelRows(height) { rows in
                for i in (rows.lowerBound * w)..<(rows.upperBound * w) { for c in 0..<3 {
                    d[i * 4 + c] = lut[Int(clamp(s[i * 4 + c], 0, 1) * steps + 0.5)]
                } }
            }
        } }
        return PixelImage(width: width, height: height, data: out)
    }
}

/// 16 位线性 RGBX 图像，1.0 对应 `unit`，留出余量给白平衡后超过白点的通道。
public struct LinearFrame: Sendable {
    public static let unit: Float = 16384
    static let lut: [Float] = (0..<65536).map { Float($0) / unit }
    public let width: Int, height: Int
    public var data: [UInt16]
    public init(width: Int, height: Int, data: [UInt16]) {
        precondition(data.count == width * height * 4)
        self.width = width; self.height = height; self.data = data
    }
}

/// 流式多帧合成：来一帧加一帧，不在内存里囤积原图。
public final class FrameStacker {
    public enum Mode: Sendable {
        case average   // 对齐 + 去鬼影平均：精合、夜景
        case trail     // 不对齐：平均做底，亮点取最大：光轨
    }
    public let mode: Mode
    public let width: Int, height: Int
    public private(set) var count = 0
    public private(set) var rejected = 0

    private var sum: [Float]          // rgb + 权重
    private var peak: [Float] = []    // 仅光轨：rgbx 最大值
    private let aligner: Aligner?
    private let refGuide: Plane
    private let guideWidth: Int

    public init(first: PixelImage, mode: Mode) {
        self.mode = mode
        width = first.width; height = first.height
        sum = LinearImage(first).data
        for i in 0..<(width * height) { sum[i * 4 + 3] = 1 }
        if mode == .trail { peak = sum }
        aligner = mode == .average ? Aligner(reference: first) : nil
        guideWidth = max(64, width / 4)
        refGuide = mode == .average ? first.lumaPlane(maxWidth: guideWidth).boxBlurred(radius: 1) : Plane(width: 1, height: 1)
        count = 1
    }

    /// RAW 合成用：像素是 16 位线性值，对齐和鬼影判断用另给的 8 位小图 `proxy`（与原图同画幅，整数倍缩小）。
    public init(first: LinearFrame, proxy: PixelImage) {
        mode = .average
        width = first.width; height = first.height
        let lut = LinearFrame.lut
        sum = first.data.map { lut[Int($0)] }
        for i in 0..<(width * height) { sum[i * 4 + 3] = 1 }
        aligner = Aligner(reference: proxy)
        guideWidth = proxy.width
        var g = proxy.lumaPlane(maxWidth: proxy.width).boxBlurred(radius: 1)
        g.scale = Float(width) / Float(proxy.width)
        refGuide = g
        count = 1
    }

    @discardableResult
    public func add(_ frame: LinearFrame, proxy: PixelImage) -> Bool {
        guard mode == .average, frame.width == width, frame.height == height else { rejected += 1; return false }
        let r = aligner!.align(proxy)
        guard r.score > 0.25 else { rejected += 1; return false }
        let k = Float(width) / Float(proxy.width)
        var m = r.motion; m.dx *= k; m.dy *= k
        var g = proxy.lumaPlane(maxWidth: proxy.width).boxBlurred(radius: 1); g.scale = k
        accumulate(frame.data, lut: LinearFrame.lut, weights: ghostWeights(g, m), m)
        count += 1
        return true
    }

    /// 返回这一帧是否被采用。对不上的帧宁可丢掉，也不能糊进结果里。
    @discardableResult
    public func add(_ frame: PixelImage) -> Bool {
        guard frame.width == width, frame.height == height else { rejected += 1; return false }
        switch mode {
        case .trail: addTrail(frame)
        case .average:
            let r = aligner!.align(frame)
            guard r.score > 0.25 else { rejected += 1; return false }
            let g = frame.lumaPlane(maxWidth: guideWidth).boxBlurred(radius: 1)
            accumulate(frame.data, lut: Transfer.linearFromByte, weights: ghostWeights(g, r.motion), r.motion)
        }
        count += 1
        return true
    }

    private func addTrail(_ f: PixelImage) {
        let w = width
        f.data.withUnsafeBufferPointer { sp in sum.withUnsafeMutableBufferPointer { ap in peak.withUnsafeMutableBufferPointer { pp in
            let s = SharedConstPointer(sp.baseAddress!), a = SharedPointer(ap.baseAddress!), p = SharedPointer(pp.baseAddress!)
            let lin = Transfer.linearFromByte
            parallelRows(height) { rows in
                for i in (rows.lowerBound * w)..<(rows.upperBound * w) {
                    for c in 0..<3 {
                        let v = lin[Int(s[i * 4 + c])]
                        a[i * 4 + c] += v
                        if v > p[i * 4 + c] { p[i * 4 + c] = v }
                    }
                    a[i * 4 + 3] += 1
                }
            }
        } } }
    }

    private func accumulate<T: FixedWidthInteger & Sendable>(_ data: [T], lut: [Float], weights: Plane, _ m: Motion) {
        let w = width, h = height
        let cx = Float(w - 1) / 2, cy = Float(h - 1) / 2
        let c = cosf(m.angle) * m.scale, s = sinf(m.angle) * m.scale
        let ws = 1 / refGuide.scale
        data.withUnsafeBufferPointer { sp in sum.withUnsafeMutableBufferPointer { ap in
            let src = SharedConstPointer(sp.baseAddress!), acc = SharedPointer(ap.baseAddress!)
            parallelRows(h) { rows in
                lut.withUnsafeBufferPointer { lin in
                    for y in rows { for x in 0..<w {
                        let k = weights.sample((Float(x) + 0.5) * ws - 0.5, (Float(y) + 0.5) * ws - 0.5)
                        if k < 0.01 { continue }
                        let u = Float(x) - cx, v = Float(y) - cy
                        let X = cx + c * u - s * v + m.dx, Y = cy + s * u + c * v + m.dy
                        if X < 1 || Y < 1 || X >= Float(w - 2) || Y >= Float(h - 2) { continue }
                        let x0 = Int(X), y0 = Int(Y)
                        let wx = Self.cubic(X - Float(x0)), wy = Self.cubic(Y - Float(y0))
                        var r: Float = 0, g: Float = 0, b: Float = 0
                        for j in 0..<4 {
                            var i = ((y0 - 1 + j) * w + x0 - 1) * 4
                            var rr: Float = 0, gg: Float = 0, bb: Float = 0
                            for q in 0..<4 {
                                rr += wx[q] * lin[Int(src[i])]; gg += wx[q] * lin[Int(src[i + 1])]; bb += wx[q] * lin[Int(src[i + 2])]
                                i += 4
                            }
                            r += wy[j] * rr; g += wy[j] * gg; b += wy[j] * bb
                        }
                        let o = (y * w + x) * 4
                        acc[o] += k * max(0, r); acc[o + 1] += k * max(0, g); acc[o + 2] += k * max(0, b); acc[o + 3] += k
                    } }
                }
            }
        } }
    }

    /// Catmull-Rom 权重。双线性会在每次亚像素重采样时软化细节，多帧平均后尤其明显。
    @inline(__always) static func cubic(_ t: Float) -> SIMD4<Float> {
        let t2 = t * t, t3 = t2 * t
        return SIMD4(-0.5 * t + t2 - 0.5 * t3, 1 - 2.5 * t2 + 1.5 * t3, 0.5 * t + 2 * t2 - 1.5 * t3, -0.5 * t2 + 0.5 * t3)
    }

    /// 在 1/4 尺寸上比较对齐后的亮度差，超出噪声水平的区域（走动的人、车）降权。
    private func ghostWeights(_ g: Plane, _ m: Motion) -> Plane {
        var d = Plane(width: refGuide.width, height: refGuide.height)
        let k = refGuide.scale
        let cx = Float(width) / k / 2 - 0.5, cy = Float(height) / k / 2 - 0.5
        let c = cosf(m.angle) * m.scale, s = sinf(m.angle) * m.scale
        for y in 0..<d.height { for x in 0..<d.width {
            let u = Float(x) - cx, v = Float(y) - cy
            d[x, y] = abs(g.sample(cx + c * u - s * v + m.dx / k, cy + s * u + c * v + m.dy / k) - refGuide[x, y])
        } }
        var sample = stride(from: 0, to: d.data.count, by: max(1, d.data.count / 4000)).map { d.data[$0] }
        sample.sort()
        let sigma = clamp(sample[sample.count / 2] * 1.48, 0.002, 0.03)
        let lo = 2.5 * sigma + 0.012, hi = 6 * sigma + 0.045
        for i in 0..<d.data.count { d.data[i] = 1 - smoothstep(lo, hi, d.data[i]) }
        return d.boxBlurred(radius: 1)
    }

    /// 取出结果。`consume` 之后本对象不可再用，以避免同时持有两份大数组。
    public func finish() -> LinearImage {
        var out: [Float] = []
        swap(&out, &sum)
        let w = width, n = Float(count), trail = mode == .trail
        out.withUnsafeMutableBufferPointer { op in peak.withUnsafeBufferPointer { pp in
            let o = SharedPointer(op.baseAddress!)
            let pk = trail ? SharedConstPointer(pp.baseAddress!) : nil
            parallelRows(height) { rows in
                for i in (rows.lowerBound * w)..<(rows.upperBound * w) {
                    let k = 1 / max(o[i * 4 + 3], 1e-6)
                    for c in 0..<3 { o[i * 4 + c] *= k }
                    if let p = pk {
                        // 峰值明显高出平均的像素才是光轨；静止背景保留平均，噪声不会被最大值放大。
                        let avg = 0.23 * o[i * 4] + 0.69 * o[i * 4 + 1] + 0.08 * o[i * 4 + 2]
                        let top = 0.23 * p[i * 4] + 0.69 * p[i * 4 + 1] + 0.08 * p[i * 4 + 2]
                        let t = smoothstep(0.10, 0.34, Transfer.toEncoded(top) - Transfer.toEncoded(avg)) * min(1, n / 3)
                        for c in 0..<3 { o[i * 4 + c] += (p[i * 4 + c] - o[i * 4 + c]) * t }
                    }
                }
            }
        } }
        peak = []
        return LinearImage(width: width, height: height, data: out)
    }
}
