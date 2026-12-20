import Foundation

/// 局部色调映射：把亮度拆成“底”和“细节”，只压缩或提升底，细节原样保留，避免灰和光晕。
public struct ToneMapper: Sendable {
    public var lift: Float = 0              // 暗部最多提升多少档
    public var liftLow: Float = -5.5        // 低于此（log2）全量提升
    public var liftHigh: Float = -0.8       // 高于此不提升
    public var knee: Float = -1.2           // 高光从这里开始压缩
    public var ceiling: Float = -0.12       // 场景最亮处映射到这里
    public var detail: Float = 1
    public var black: Float = 0             // 线性黑位

    public init() {}

    /// 夜景：中位亮度向目标靠，提升量随画面自动收放；本来就够亮的场景不动。
    public static func night(for img: LinearImage) -> ToneMapper {
        var t = ToneMapper()
        let h = Histogram(img)
        let med = log2f(max(h.percentile(0.5), 1e-5))
        t.lift = clamp((-3.3 - med) * 0.75, 0, 2.2)
        t.black = min(h.percentile(0.005) * 0.8, 0.004)
        t.knee = -1.6
        t.detail = 1.04
        return t
    }

    /// 包围曝光：压住超过白点的部分，暗部略提。
    public static func hdr(for img: LinearImage) -> ToneMapper {
        var t = ToneMapper()
        let h = Histogram(img)
        let med = log2f(max(h.percentile(0.5), 1e-5))
        t.lift = clamp((-2.9 - med) * 0.4, 0, 1.1)
        t.detail = 1.06
        return t
    }

    struct Histogram {
        var bins = [Int](repeating: 0, count: 512); var total = 0
        static let lo: Float = -14, hi: Float = 6
        init(_ img: LinearImage) {
            let n = img.width * img.height, step = max(1, n / 60_000)
            var i = 0
            while i < n {
                let y = 0.23 * img.data[i * 4] + 0.69 * img.data[i * 4 + 1] + 0.08 * img.data[i * 4 + 2]
                let b = Int(clamp((log2f(max(y, 1e-6)) - Self.lo) / (Self.hi - Self.lo) * 511, 0, 511))
                bins[b] += 1; total += 1; i += step
            }
        }
        func percentile(_ q: Float) -> Float {
            var acc = 0; let target = Int(Float(total) * q)
            for (k, v) in bins.enumerated() { acc += v; if acc > target { return exp2f(Self.lo + Float(k) / 511 * (Self.hi - Self.lo)) } }
            return exp2f(Self.hi)
        }
    }

    func curve(_ b: Float, peak: Float) -> Float {
        var y = b + lift * (1 - smoothstep(liftLow, max(liftHigh, liftLow + 1.7 * lift), b))
        if peak > ceiling && y > knee {
            // 有理函数压缩：起点斜率为 1，peak 恰好落到 ceiling。
            let r = peak - knee, c = ceiling - knee, d = min(y, peak) - knee
            let k = (r / c - 1) / r
            y = knee + d / (1 + k * d)
        }
        return y
    }

    public func render(_ img: LinearImage) -> PixelImage {
        let w = img.width, h = img.height
        let step = max(1, max(w, h) / 560)
        var lo = Plane(width: max(1, w / step), height: max(1, h / step))
        let lw = lo.width
        img.data.withUnsafeBufferPointer { sp in lo.data.withUnsafeMutableBufferPointer { dp in
            let s = SharedConstPointer(sp.baseAddress!), d = SharedPointer(dp.baseAddress!)
            parallelRows(lo.height) { rows in for y in rows { for x in 0..<lw {
                var v: Float = 0
                for j in 0..<step { for i in 0..<step {
                    let o = ((y * step + j) * w + x * step + i) * 4
                    v += 0.23 * s[o] + 0.69 * s[o + 1] + 0.08 * s[o + 2]
                } }
                d[y * lw + x] = log2f(max(v / Float(step * step) - black, 0) + 1e-5)
            } } }
        } }
        let gf = GuidedFilter(guide: lo, input: lo, radius: max(3, max(lo.width, lo.height) / 24), epsilon: 0.5)
        let peak = clamp(lo.data.max() ?? 0, 0, 5)

        var out = [UInt8](repeating: 255, count: w * h * 4)
        let inv = 1 / Float(step), enc = Transfer.byteFromLinear, steps = Float(Transfer.encodeSteps)
        img.data.withUnsafeBufferPointer { sp in out.withUnsafeMutableBufferPointer { dp in
            let s = SharedConstPointer(sp.baseAddress!), d = SharedPointer(dp.baseAddress!)
            parallelRows(h) { rows in for y in rows {
                let gy = (Float(y) + 0.5) * inv - 0.5
                for x in 0..<w {
                    let o = (y * w + x) * 4
                    let r = max(0, s[o] - black), g = max(0, s[o + 1] - black), b = max(0, s[o + 2] - black)
                    let ll = log2f(0.23 * r + 0.69 * g + 0.08 * b + 1e-5)
                    let gx = (Float(x) + 0.5) * inv - 0.5
                    let base = gf.a.sample(gx, gy) * ll + gf.b.sample(gx, gy)
                    let k = exp2f(curve(base, peak: peak) + (ll - base) * detail - ll)
                    var R = r * k, G = g * k, B = b * k
                    let m = max(R, max(G, B))
                    if m > 0.85 {
                        // 软肩部。三通道同比缩放再向白色过渡，灯芯不会变成纯色块。
                        let soft = 0.85 + 0.15 * (1 - expf(-(m - 0.85) / 0.15))
                        let q = soft / m, white = smoothstep(1.1, 2.6, m) * 0.7
                        R = lerp(R * q, soft, white); G = lerp(G * q, soft, white); B = lerp(B * q, soft, white)
                    }
                    d[o] = enc[Int(clamp(R, 0, 1) * steps + 0.5)]
                    d[o + 1] = enc[Int(clamp(G, 0, 1) * steps + 0.5)]
                    d[o + 2] = enc[Int(clamp(B, 0, 1) * steps + 0.5)]
                }
            } }
        } }
        return PixelImage(width: w, height: h, data: out)
    }
}

/// 导向滤波（He 等人公开的算法）：输出 = a·guide + b，a、b 可以上采样到全尺寸使用。
public struct GuidedFilter: Sendable {
    public let a: Plane, b: Plane
    public init(guide I: Plane, input p: Plane, radius r: Int, epsilon: Float) {
        let mI = I.boxBlurred(radius: r), mp = p.boxBlurred(radius: r)
        var ii = I, ip = I
        for k in 0..<I.data.count { ii.data[k] = I.data[k] * I.data[k]; ip.data[k] = I.data[k] * p.data[k] }
        let mii = ii.boxBlurred(radius: r), mip = ip.boxBlurred(radius: r)
        var a = I, b = I
        for k in 0..<I.data.count {
            let v = max(0, mii.data[k] - mI.data[k] * mI.data[k])
            a.data[k] = (mip.data[k] - mI.data[k] * mp.data[k]) / (v + epsilon)
            b.data[k] = mp.data[k] - a.data[k] * mI.data[k]
        }
        self.a = a.boxBlurred(radius: r); self.b = b.boxBlurred(radius: r)
    }
}

public enum Denoise {
    /// 以亮度为导向清理色斑；luma > 0 时同时轻度平滑亮度噪声，边缘由导向滤波保留。
    public static func apply(_ img: PixelImage, chroma: Float, luma: Float = 0) -> PixelImage {
        guard chroma > 0 || luma > 0 else { return img }
        let w = img.width, h = img.height, hw = max(1, w / 2), hh = max(1, h / 2)
        var Y = Plane(width: hw, height: hh), U = Y, V = Y
        for y in 0..<hh { for x in 0..<hw {
            var r: Float = 0, g: Float = 0, b: Float = 0
            for j in 0..<2 { for i in 0..<2 {
                let o = (min(y * 2 + j, h - 1) * w + min(x * 2 + i, w - 1)) * 4
                r += Float(img.data[o]); g += Float(img.data[o + 1]); b += Float(img.data[o + 2])
            } }
            r /= 1020; g /= 1020; b /= 1020
            let l = 0.2126 * r + 0.7152 * g + 0.0722 * b
            Y[x, y] = l; U[x, y] = b - l; V[x, y] = r - l
        } }
        let e = 0.0006 + 0.004 * chroma
        let rad = chroma > 0.6 ? 6 : 4
        let fu = GuidedFilter(guide: Y, input: U, radius: rad, epsilon: e), fv = GuidedFilter(guide: Y, input: V, radius: rad, epsilon: e)
        let fy = luma > 0 ? GuidedFilter(guide: Y, input: Y, radius: 2, epsilon: 0.0012 * luma * luma) : nil
        var out = img
        out.data.withUnsafeMutableBufferPointer { p in
            let d = SharedPointer(p.baseAddress!)
            let k = clamp(chroma, 0, 1), kl = clamp(luma, 0, 1) * 0.7
            parallelRows(h) { rows in for y in rows { for x in 0..<w {
                let o = (y * w + x) * 4
                let r = Float(d[o]) / 255, g = Float(d[o + 1]) / 255, b = Float(d[o + 2]) / 255
                let l = 0.2126 * r + 0.7152 * g + 0.0722 * b
                let gx = Float(x) * 0.5 - 0.25, gy = Float(y) * 0.5 - 0.25
                let u = lerp(b - l, fu.a.sample(gx, gy) * l + fu.b.sample(gx, gy), k)
                let v = lerp(r - l, fv.a.sample(gx, gy) * l + fv.b.sample(gx, gy), k)
                var n = l
                if let fy { n = lerp(l, fy.a.sample(gx, gy) * l + fy.b.sample(gx, gy), kl) }
                let R = n + v, B = n + u, G = (n - 0.2126 * R - 0.0722 * B) / 0.7152
                d[o] = UInt8(clamp(R, 0, 1) * 255 + 0.5); d[o + 1] = UInt8(clamp(G, 0, 1) * 255 + 0.5); d[o + 2] = UInt8(clamp(B, 0, 1) * 255 + 0.5)
            } } }
        }
        return out
    }
}
