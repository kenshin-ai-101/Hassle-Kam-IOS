import Foundation

/// 一帧传感器原始数据（拜耳阵列）。
public struct BayerFrame: Sendable {
    /// 左上角 2×2 的颜色排列。
    public enum Pattern: String, Sendable, CaseIterable {
        case rggb, grbg, gbrg, bggr
        /// 位置 (y&1)*2+(x&1) 处的颜色：0 红、1 绿、2 蓝
        var colors: [Int] { switch self { case .rggb: return [0, 1, 1, 2]; case .grbg: return [1, 0, 2, 1]; case .gbrg: return [1, 2, 0, 1]; case .bggr: return [2, 1, 1, 0] } }
        /// 起点平移一列或一行后的排列，裁切从奇数坐标开始时用。
        func shifted(x: Int, y: Int) -> Pattern {
            let c = colors
            var s = [Int]()
            for i in 0..<4 { let row = (i / 2 + y) & 1, col = (i + x) & 1; s.append(c[row * 2 + col]) }
            return Self.allCases.first { $0.colors == s }!
        }
    }
    public let width: Int, height: Int
    public let data: [UInt16]
    public let pattern: Pattern
    public let black: Float, white: Float

    public init(width: Int, height: Int, data: [UInt16], pattern: Pattern, black: Float, white: Float) {
        precondition(data.count == width * height && width % 2 == 0 && height % 2 == 0 && white > black, "RAW 数据与尺寸不符")
        self.width = width; self.height = height; self.data = data; self.pattern = pattern; self.black = black; self.white = white
    }

    public func cropped(x: Int, y: Int, width w: Int, height h: Int) -> BayerFrame {
        let w = w / 2 * 2, h = h / 2 * 2
        precondition(x >= 0 && y >= 0 && x + w <= width && y + h <= height, "裁切越界")
        var d = [UInt16](); d.reserveCapacity(w * h)
        for r in y..<(y + h) { d.append(contentsOf: data[(r * width + x)..<(r * width + x + w)]) }
        return BayerFrame(width: w, height: h, data: d, pattern: pattern.shifted(x: x, y: y), black: black, white: white)
    }
}

/// 精合 RAW：在传感器线性数据上做多帧合成，再把颜色和影调校准到系统给出的那张照片。
///
/// 8 位照片在合成前已经被降噪、压缩和套过曲线，细节和暗部层次先丢了一轮；从 RAW 开始能绕开这些损失。
/// 颜色不依赖相机厂商的色彩矩阵，而是直接与同一时刻的成片做回归，因此换机型也不用重新标定。
public final class RawStacker {
    private let stacker: FrameStacker
    private let gains: (Float, Float, Float)
    private let first: BayerFrame
    public var count: Int { stacker.count }
    public var rejected: Int { stacker.rejected }

    public init(first f: BayerFrame) {
        first = f
        gains = Self.greyWorldGains(f)
        let rgb = Self.demosaic(f, gains: gains)
        stacker = FrameStacker(first: rgb, proxy: Self.proxy(f, gains: gains))
    }

    @discardableResult
    public func add(_ f: BayerFrame) -> Bool {
        guard f.width == first.width, f.height == first.height, f.pattern == first.pattern else { return false }
        return stacker.add(Self.demosaic(f, gains: gains), proxy: Self.proxy(f, gains: gains))
    }

    /// `reference` 是与第一帧同一次曝光的成片，画幅一致，尺寸可以不同。
    public func finish(reference: PixelImage) -> PixelImage {
        Self.develop(stacker.finish(), clipLevel: clipMap(), reference: reference)
    }

    // MARK: 预处理

    /// 只用于让去马赛克的方向判断更准，最终颜色由回归决定。
    static func greyWorldGains(_ f: BayerFrame) -> (Float, Float, Float) {
        var s: (Double, Double, Double) = (0, 0, 0), n = s
        let c = f.pattern.colors
        for y in stride(from: 0, to: f.height, by: 3) { for x in stride(from: 0, to: f.width, by: 3) {
            let v = (Float(f.data[y * f.width + x]) - f.black) / (f.white - f.black)
            guard v < 0.9 else { continue }
            switch c[(y & 1) * 2 + (x & 1)] { case 0: s.0 += Double(v); n.0 += 1; case 1: s.1 += Double(v); n.1 += 1; default: s.2 += Double(v); n.2 += 1 }
        } }
        let m = (max(s.0 / max(n.0, 1), 1e-5), max(s.1 / max(n.1, 1), 1e-5), max(s.2 / max(n.2, 1), 1e-5))
        return (clamp(Float(m.1 / m.0), 0.5, 3.5), 1, clamp(Float(m.1 / m.2), 0.5, 3.5))
    }

    /// 1/2 尺寸的 8 位灰阶预览，供对齐使用。
    static func proxy(_ f: BayerFrame, gains g: (Float, Float, Float)) -> PixelImage {
        let w = f.width / 2, h = f.height / 2, c = f.pattern.colors, k = 1 / (f.white - f.black)
        let gg = [g.0, g.1, g.2]
        var out = PixelImage(width: w, height: h)
        out.data.withUnsafeMutableBufferPointer { op in f.data.withUnsafeBufferPointer { sp in
            let d = SharedPointer(op.baseAddress!), s = SharedConstPointer(sp.baseAddress!)
            let enc = Transfer.byteFromLinear, steps = Float(Transfer.encodeSteps)
            parallelRows(h) { rows in for y in rows { for x in 0..<w {
                var v: (Float, Float, Float) = (0, 0, 0)
                for j in 0..<4 {
                    let q = max(0, (Float(s[(y * 2 + j / 2) * f.width + x * 2 + (j & 1)]) - f.black) * k) * gg[c[j]]
                    switch c[j] { case 0: v.0 = q; case 1: v.1 += q * 0.5; default: v.2 = q }
                }
                let o = (y * w + x) * 4
                d[o] = enc[Int(min(v.0, 1) * steps)]; d[o + 1] = enc[Int(min(v.1, 1) * steps)]; d[o + 2] = enc[Int(min(v.2, 1) * steps)]
            } } }
        } }
        return out
    }

    /// 去坏点 + 沿边缘方向插值的去马赛克（先补绿，再用色差补红蓝）。
    static func demosaic(_ f: BayerFrame, gains: (Float, Float, Float)) -> LinearFrame {
        let w = f.width, h = f.height, c = f.pattern.colors, k = 1 / (f.white - f.black), gg = [gains.0, gains.1, gains.2]
        var raw = [Float](repeating: 0, count: w * h), green = raw
        @Sendable @inline(__always) func mx(_ x: Int) -> Int { x < 0 ? -x : x >= w ? 2 * w - 2 - x : x }
        @Sendable @inline(__always) func my(_ y: Int) -> Int { y < 0 ? -y : y >= h ? 2 * h - 2 - y : y }
        raw.withUnsafeMutableBufferPointer { rp in f.data.withUnsafeBufferPointer { sp in
            let r = SharedPointer(rp.baseAddress!), s = SharedConstPointer(sp.baseAddress!)
            parallelRows(h) { rows in for y in rows { for x in 0..<w {
                var v = Int(s[y * w + x])
                // 同色邻居都远低于它，说明是坏点而不是高光
                let a = Int(s[y * w + mx(x - 2)]), b = Int(s[y * w + mx(x + 2)]), d = Int(s[my(y - 2) * w + x]), e = Int(s[my(y + 2) * w + x])
                let hi = max(a, max(b, max(d, e))), lo = min(a, min(b, min(d, e))), span = Int(f.white - f.black) / 12
                if v > hi + span + (hi - lo) * 2 { v = hi } else if v < lo - span - (hi - lo) * 2 { v = lo }
                r[y * w + x] = max(0, (Float(v) - f.black) * k) * gg[c[(y & 1) * 2 + (x & 1)]]
            } } }
        } }
        green.withUnsafeMutableBufferPointer { gp in raw.withUnsafeBufferPointer { rp in
            let g = SharedPointer(gp.baseAddress!), r = SharedConstPointer(rp.baseAddress!)
            parallelRows(h) { rows in for y in rows { for x in 0..<w {
                let i = y * w + x
                if c[(y & 1) * 2 + (x & 1)] == 1 { g[i] = r[i]; continue }
                let l = r[y * w + mx(x - 1)], rr = r[y * w + mx(x + 1)], u = r[my(y - 1) * w + x], d = r[my(y + 1) * w + x]
                let ll = r[y * w + mx(x - 2)], r2 = r[y * w + mx(x + 2)], uu = r[my(y - 2) * w + x], dd = r[my(y + 2) * w + x]
                let lh = 2 * r[i] - ll - r2, lv = 2 * r[i] - uu - dd
                let dh = abs(l - rr) + abs(lh), dv = abs(u - d) + abs(lv)
                let gh = (l + rr) * 0.5 + lh * 0.25, gv = (u + d) * 0.5 + lv * 0.25
                // 按梯度加权而不是二选一，噪声大时不会出现迷宫纹
                let a = 1 / (dh * dh + 1e-5), b = 1 / (dv * dv + 1e-5)
                let v = (gh * a + gv * b) / (a + b)
                g[i] = clamp(v, min(l, min(rr, min(u, d))) * 0.8, max(l, max(rr, max(u, d))) * 1.25 + 0.002)
            } } }
        } }
        var out = [UInt16](repeating: 0, count: w * h * 4)
        out.withUnsafeMutableBufferPointer { op in raw.withUnsafeBufferPointer { rp in green.withUnsafeBufferPointer { gp in
            let o = SharedPointer(op.baseAddress!), r = SharedConstPointer(rp.baseAddress!), g = SharedConstPointer(gp.baseAddress!)
            @Sendable @inline(__always) func q(_ v: Float) -> UInt16 { UInt16(clamp(v * LinearFrame.unit + 0.5, 0, 65535)) }
            parallelRows(h) { rows in for y in rows { for x in 0..<w {
                let i = y * w + x, col = c[(y & 1) * 2 + (x & 1)]
                @inline(__always) func diff(_ xx: Int, _ yy: Int) -> Float { let j = my(yy) * w + mx(xx); return r[j] - g[j] }
                var v: (Float, Float) = (0, 0)      // 红、蓝
                if col == 1 {
                    let horiz = (diff(x - 1, y) + diff(x + 1, y)) * 0.5, vert = (diff(x, y - 1) + diff(x, y + 1)) * 0.5
                    let redRow = c[(y & 1) * 2 + ((x + 1) & 1)] == 0
                    v = redRow ? (horiz, vert) : (vert, horiz)
                } else {
                    let diag = (diff(x - 1, y - 1) + diff(x + 1, y - 1) + diff(x - 1, y + 1) + diff(x + 1, y + 1)) * 0.25
                    v = col == 0 ? (r[i] - g[i], diag) : (diag, r[i] - g[i])
                }
                o[i * 4] = q(max(0, g[i] + v.0)); o[i * 4 + 1] = q(g[i]); o[i * 4 + 2] = q(max(0, g[i] + v.1))
            } } }
        } } }
        return LinearFrame(width: w, height: h, data: out)
    }

    /// 1/4 尺寸的过曝图：1 表示传感器在此处已经饱和，颜色不可信。
    private func clipMap() -> Plane {
        let f = first, s = 4
        var p = Plane(width: max(1, f.width / s), height: max(1, f.height / s))
        for y in 0..<p.height { for x in 0..<p.width {
            var m: UInt16 = 0
            for j in 0..<s { for i in 0..<s { m = max(m, f.data[(y * s + j) * f.width + x * s + i]) } }
            p[x, y] = smoothstep(0.90, 0.985, (Float(m) - f.black) / (f.white - f.black))
        } }
        var o = p.boxBlurred(radius: 1)
        for i in o.data.indices { o.data[i] = max(o.data[i], p.data[i]) }
        o.scale = Float(s)
        return o
    }

    // MARK: 显影

    static func develop(_ img: LinearImage, clipLevel: Plane, reference ref: PixelImage) -> PixelImage {
        let w = img.width, h = img.height
        // 两张图都缩到约 320 宽，逐格比较
        let lw = min(320, w / 4), lh = max(2, lw * h / w)
        let src = boxShrink(img.data, w, h, lw, lh), lin = Transfer.linearFromByte
        let dst = boxShrink(ref.data.map { lin[Int($0)] }, ref.width, ref.height, lw, lh)
        var usable = [Bool](repeating: true, count: lw * lh)
        for y in 0..<lh { for x in 0..<lw {
            usable[y * lw + x] = clipLevel.sample((Float(x) + 0.5) / Float(lw) * Float(clipLevel.width) - 0.5, (Float(y) + 0.5) / Float(lh) * Float(clipLevel.height) - 0.5) < 0.05
        } }
        let cal = calibrate(src, dst, usable, lw, lh), m = cal.matrix, curve = cal.curve

        // 全局曲线之外，成片还有局部提亮压暗和暗角校正，用一张保边的低频增益图转移过来
        var guide = Plane(width: lw, height: lh), ratio = guide
        for i in 0..<(lw * lh) {
            let c = mul(m, src[i]), y = luma((curve(c.0), curve(c.1), curve(c.2)))
            guide.data[i] = log2f(max(y, 0) + 2e-4)
            ratio.data[i] = clamp(log2f(luma(dst[i]) + 2e-4) - guide.data[i], -3, 3)
        }
        let gf = GuidedFilter(guide: guide, input: ratio, radius: max(3, lw / 40), epsilon: 0.25)

        var out = PixelImage(width: w, height: h)
        let sx = Float(lw) / Float(w), sy = Float(lh) / Float(h), rx = Float(ref.width) / Float(w), ry = Float(ref.height) / Float(h)
        img.data.withUnsafeBufferPointer { sp in out.data.withUnsafeMutableBufferPointer { op in ref.data.withUnsafeBufferPointer { fp in
            let s = SharedConstPointer(sp.baseAddress!), o = SharedPointer(op.baseAddress!), f = SharedConstPointer(fp.baseAddress!)
            let enc = Transfer.byteFromLinear, steps = Float(Transfer.encodeSteps)
            parallelRows(h) { rows in for y in rows {
                let gy = (Float(y) + 0.5) * sy - 0.5
                for x in 0..<w {
                    let i = (y * w + x) * 4
                    var c = mul(m, (s[i], s[i + 1], s[i + 2]))
                    c = (curve(c.0), curve(c.1), curve(c.2))
                    let l = log2f(luma(c) + 2e-4), gx = (Float(x) + 0.5) * sx - 0.5
                    let k = exp2f(clamp(gf.a.sample(gx, gy) * l + gf.b.sample(gx, gy), -3, 3))
                    c = (c.0 * k, c.1 * k, c.2 * k)
                    let peak = max(c.0, max(c.1, c.2))
                    if peak > 0.9 { let t = (0.9 + 0.1 * (1 - expf(-(peak - 0.9) / 0.1))) / peak; c = (c.0 * t, c.1 * t, c.2 * t) }
                    // 传感器饱和处没有真实颜色，改用成片像素，避免高光发紫
                    let clip = clipLevel.sample((Float(x) + 0.5) / clipLevel.scale - 0.5, (Float(y) + 0.5) / clipLevel.scale - 0.5)
                    if clip > 0.01 {
                        let j = (min(ref.height - 1, Int((Float(y) + 0.5) * ry)) * ref.width + min(ref.width - 1, Int((Float(x) + 0.5) * rx))) * 4
                        c = (lerp(c.0, lin[Int(f[j])], clip), lerp(c.1, lin[Int(f[j + 1])], clip), lerp(c.2, lin[Int(f[j + 2])], clip))
                    }
                    o[i] = enc[Int(clamp(c.0, 0, 1) * steps + 0.5)]; o[i + 1] = enc[Int(clamp(c.1, 0, 1) * steps + 0.5)]; o[i + 2] = enc[Int(clamp(c.2, 0, 1) * steps + 0.5)]
                }
            } }
        } } }
        return out
    }

    @inline(__always) private static func luma(_ c: (Float, Float, Float)) -> Float { 0.23 * c.0 + 0.69 * c.1 + 0.08 * c.2 }
    @inline(__always) private static func mul(_ m: [Float], _ c: (Float, Float, Float)) -> (Float, Float, Float) {
        (m[0] * c.0 + m[1] * c.1 + m[2] * c.2, m[3] * c.0 + m[4] * c.1 + m[5] * c.2, m[6] * c.0 + m[7] * c.1 + m[8] * c.2)
    }

    private static func boxShrink(_ d: [Float], _ w: Int, _ h: Int, _ lw: Int, _ lh: Int) -> [(Float, Float, Float)] {
        var out = [(Float, Float, Float)](repeating: (0, 0, 0), count: lw * lh)
        for y in 0..<lh {
            let y0 = y * h / lh, y1 = max(y0 + 1, (y + 1) * h / lh), sy = max(1, (y1 - y0) / 6)
            for x in 0..<lw {
                let x0 = x * w / lw, x1 = max(x0 + 1, (x + 1) * w / lw), sx = max(1, (x1 - x0) / 6)
                var s: (Float, Float, Float) = (0, 0, 0), n: Float = 0
                for j in stride(from: y0, to: y1, by: sy) { for i in stride(from: x0, to: x1, by: sx) {
                    let k = (j * w + i) * 4
                    s.0 += d[k]; s.1 += d[k + 1]; s.2 += d[k + 2]; n += 1
                } }
                out[y * lw + x] = (s.0 / n, s.1 / n, s.2 / n)
            }
        }
        return out
    }

    /// 单调影调曲线，在 log2 亮度上等距取点。
    struct ToneCurve: Sendable {
        static let lo: Float = -13, hi: Float = 3, n = 49
        var y: [Float]          // 输出线性值
        init() { y = (0..<Self.n).map { exp2f(Self.lo + (Self.hi - Self.lo) * Float($0) / Float(Self.n - 1)) } }
        @inline(__always) func callAsFunction(_ v: Float) -> Float {
            if v <= 0 { return 0 }
            let t = (log2f(v) - Self.lo) / (Self.hi - Self.lo) * Float(Self.n - 1)
            if t <= 0 { return y[0] * v / exp2f(Self.lo) }
            if t >= Float(Self.n - 1) { return y[Self.n - 1] }
            let i = Int(t)
            return y[i] + (y[i + 1] - y[i]) * (t - Float(i))
        }
        func inverse(_ v: Float) -> Float {
            if v <= y[0] { return exp2f(Self.lo) * v / max(y[0], 1e-9) }
            var a = 0, b = Self.n - 1
            if v >= y[b] { return exp2f(Self.hi) }
            while b - a > 1 { let m = (a + b) / 2; if y[m] <= v { a = m } else { b = m } }
            return exp2f(Self.lo + (Self.hi - Self.lo) * (Float(a) + (v - y[a]) / max(y[b] - y[a], 1e-9)) / Float(Self.n - 1))
        }
    }

    /// 交替求解“成片 = 曲线(矩阵 × 原始 × 暗角)”。三者各自只解释自己能解释的部分：
    /// 矩阵管颜色，曲线管全局影调，暗角是极平缓的空间增益（只在求解时用，不输出）。
    static func calibrate(_ s: [(Float, Float, Float)], _ d: [(Float, Float, Float)], _ ok: [Bool], _ w: Int, _ h: Int) -> (matrix: [Float], curve: ToneCurve) {
        var m: [Float] = [1, 0, 0, 0, 1, 0, 0, 0, 1], curve = ToneCurve()
        var shade = [Float](repeating: 1, count: w * h)
        // 起点：整体亮度对齐
        var a = s.map(luma).sorted(), b = d.map(luma).sorted()
        let g0 = b[b.count / 2] / max(a[a.count / 2], 1e-5); a = []; b = []
        m = m.map { $0 * g0 }
        func use(_ i: Int) -> Bool { ok[i] && max(d[i].0, max(d[i].1, d[i].2)) < 0.93 && min(d[i].0, min(d[i].1, d[i].2)) > 0.0006 }

        for round in 0..<7 {
            // 1. 曲线：把三个通道放在一起做分箱中位数，再保证单调、平滑
            var bins = [[Float]](repeating: [], count: ToneCurve.n)
            for i in s.indices where use(i) {
                let c = mul(m, s[i]), k = shade[i]
                for (u, v) in [(c.0 * k, d[i].0), (c.1 * k, d[i].1), (c.2 * k, d[i].2)] where u > 0 {
                    let t = (log2f(u) - ToneCurve.lo) / (ToneCurve.hi - ToneCurve.lo) * Float(ToneCurve.n - 1)
                    if t >= 0 && t <= Float(ToneCurve.n - 1) { bins[Int(t.rounded())].append(log2f(v) - log2f(u)) }
                }
            }
            var off = [Float?](repeating: nil, count: ToneCurve.n)
            for i in bins.indices where bins[i].count >= 12 { let q = bins[i].sorted(); off[i] = q[q.count / 2] }
            guard let f0 = off.firstIndex(where: { $0 != nil }), let f1 = off.lastIndex(where: { $0 != nil }) else { return (m, curve) }
            var z = [Float](repeating: 0, count: ToneCurve.n), last = f0
            for i in z.indices {
                if i <= f0 { z[i] = off[f0]! } else if i >= f1 { z[i] = off[f1]! - Float(i - f1) * 0.16 }      // 超出数据的亮部继续收肩
                else if let v = off[i] { z[i] = v; last = i }
                else { let nx = (i...f1).first { off[$0] != nil }!; z[i] = lerp(off[last]!, off[nx]!, Float(i - last) / Float(nx - last)) }
            }
            for _ in 0..<2 { let o = z; for i in 1..<(z.count - 1) { z[i] = (o[i - 1] + 2 * o[i] + o[i + 1]) * 0.25 } }
            var prev: Float = 0
            for i in z.indices {
                let x = exp2f(ToneCurve.lo + (ToneCurve.hi - ToneCurve.lo) * Float(i) / Float(ToneCurve.n - 1))
                curve.y[i] = max(prev * 1.0005 + 1e-9, min(x * exp2f(z[i]), 1.2)); prev = curve.y[i]
            }
            if round == 6 { break }

            // 2. 矩阵：在“去掉曲线”的线性域里做加权最小二乘
            let inv = d.map { (curve.inverse($0.0), curve.inverse($0.1), curve.inverse($0.2)) }
            var A = [[Double]](repeating: [0, 0, 0], count: 3), B = A
            for i in s.indices where use(i) {
                let y = luma(inv[i]), k = shade[i], w = Double(1 / (y * y + 1e-4))
                let p = [Double(s[i].0 * k), Double(s[i].1 * k), Double(s[i].2 * k)], q = [Double(inv[i].0), Double(inv[i].1), Double(inv[i].2)]
                for e in 0..<3 { for f in 0..<3 { A[e][f] += w * p[e] * p[f]; B[e][f] += w * q[e] * p[f] } }
            }
            let tr = (A[0][0] + A[1][1] + A[2][2]) / 3
            guard tr > 0 else { return (m, curve) }
            for e in 0..<3 { for f in 0..<3 { let r = tr * 1e-3; if e == f { A[e][f] += r }; B[e][f] += r * Double(m[e * 3 + f]) } }   // 画面颜色单一时，向上一轮结果靠拢
            let n = Oklab.mul(B, Oklab.inv(A))
            let next = (0..<9).map { Float(n[$0 / 3][$0 % 3]) }
            guard next.allSatisfy(\.isFinite) else { return (m, curve) }
            m = next

            // 3. 暗角：比值图做很宽的平滑
            var num = Plane(width: w, height: h), den = num
            for i in s.indices where use(i) { let y = luma(mul(m, s[i])); num.data[i] = min(luma(inv[i]), 4); den.data[i] = max(y, 0) }
            num = num.boxBlurred(radius: w / 7).boxBlurred(radius: w / 7); den = den.boxBlurred(radius: w / 7).boxBlurred(radius: w / 7)
            var mean: Float = 0
            for i in shade.indices { shade[i] = clamp((num.data[i] + 1e-4) / (den.data[i] + 1e-4), 0.5, 2); mean += shade[i] }
            mean /= Float(shade.count)
            for i in shade.indices { shade[i] /= mean }
        }
        return (m, curve)
    }
}
