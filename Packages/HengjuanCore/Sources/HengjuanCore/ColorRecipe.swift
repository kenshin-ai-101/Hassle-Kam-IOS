import Foundation

/// 一个风格的全部参数。在 Display P3 的 Oklab 空间里求值：亮度、饱和、色相互不牵扯，拉高饱和不会带偏明度。
public struct ColorRecipe: Codable, Equatable, Sendable {
    /// 单个色相带的微调。center 为 Oklab 色相角（度），各量 0 为不动。
    public struct Band: Codable, Equatable, Sendable {
        public var center: Float, width: Float
        public var hue: Float, chroma: Float, light: Float
        public init(center: Float, width: Float = 45, hue: Float = 0, chroma: Float = 0, light: Float = 0) {
            self.center = center; self.width = width; self.hue = hue; self.chroma = chroma; self.light = light
        }
    }

    // 基础
    public var exposure: Float = 0        // 档
    public var temperature: Float = 0     // -1 冷 … 1 暖
    public var tint: Float = 0            // -1 绿 … 1 品
    public var contrast: Float = 0        // -1 … 1
    public var fade: Float = 0            // 黑位抬升 0 … 1
    public var rolloff: Float = 0         // 高光收束 0 … 1
    public var saturation: Float = 0      // -1 … 1
    public var vibrance: Float = 0        // -1 … 1，低饱和处作用更强
    // 分离色调：Oklab 的 a/b 偏移
    public var shadowA: Float = 0, shadowB: Float = 0
    public var highlightA: Float = 0, highlightB: Float = 0
    public var bands: [Band] = []
    /// 非空即黑白，三个数是 R/G/B 的混合权重。
    public var monoMix: [Float]? = nil
    // 空间效果，不进色表，只作用于成片
    public var grain: Float = 0
    public var halation: Float = 0
    public var sharpness: Float = 0

    public init() {}
    public init(_ configure: (inout ColorRecipe) -> Void) { configure(&self) }

    public var isNeutralColor: Bool {
        var c = self; c.grain = 0; c.halation = 0; c.sharpness = 0
        return c == ColorRecipe()
    }

    /// 风格强度：0 为原图，1 为完整效果。
    public func scaled(_ k: Float) -> ColorRecipe {
        let t = clamp(k, 0, 1)
        if t == 1 { return self }
        var o = self
        for p in ColorRecipe.scalars { o[keyPath: p] = self[keyPath: p] * t }
        o.bands = bands.map { Band(center: $0.center, width: $0.width, hue: $0.hue * t, chroma: $0.chroma * t, light: $0.light * t) }
        if let m = monoMix {
            // 黑白没有“半个黑白”的混合权重，用降饱和过渡。
            if t < 0.999 { o.monoMix = nil; o.saturation = -t } else { o.monoMix = m }
        }
        return o
    }

    /// 在风格之上叠加手动微调。
    public func adding(_ a: ColorRecipe) -> ColorRecipe {
        var o = self
        for p in ColorRecipe.scalars { o[keyPath: p] = self[keyPath: p] + a[keyPath: p] }
        o.contrast = clamp(o.contrast, -1, 1); o.saturation = clamp(o.saturation, -1, 1.5); o.fade = clamp(o.fade, 0, 1)
        o.rolloff = clamp(o.rolloff, 0, 1); o.sharpness = clamp(o.sharpness, 0, 1); o.grain = clamp(o.grain, 0, 1)
        o.halation = clamp(o.halation, 0, 1)
        o.bands += a.bands
        if a.monoMix != nil { o.monoMix = a.monoMix }
        return o
    }

    // KeyPath 不是 Sendable，但这些只读常量在初始化后不再变化。
    nonisolated(unsafe) static let scalars: [WritableKeyPath<ColorRecipe, Float>] = [
        \.exposure, \.temperature, \.tint, \.contrast, \.fade, \.rolloff, \.saturation, \.vibrance,
        \.shadowA, \.shadowB, \.highlightA, \.highlightB, \.grain, \.halation, \.sharpness,
    ]
}

/// 二维调色盘：横轴浓淡，纵轴明暗，均为 -1…1。
public struct PalettePoint: Codable, Equatable, Sendable {
    public var color: Float
    public var tone: Float
    public init(color: Float = 0, tone: Float = 0) { self.color = color; self.tone = tone }
    public var isNeutral: Bool { color == 0 && tone == 0 }

    /// 靠近中心自动吸附，避免留下肉眼看不出的残余偏移。
    public func snapped() -> PalettePoint {
        PalettePoint(color: abs(color) < 0.06 ? 0 : clamp(color, -1, 1), tone: abs(tone) < 0.06 ? 0 : clamp(tone, -1, 1))
    }

    public var recipe: ColorRecipe {
        ColorRecipe {
            $0.exposure = tone * 0.55
            $0.contrast = tone < 0 ? -tone * 0.12 : 0
            $0.rolloff = max(0, tone) * 0.45      // 提亮时收住高光
            $0.saturation = color < 0 ? color * 0.7 : color * 0.12
            $0.vibrance = max(0, color) * 0.55    // 加浓时少动已经很艳的颜色
        }
    }
}

/// 把配方编译成可快速求值的形式。
public struct ColorEngine: Sendable {
    let r: ColorRecipe
    let gain: (Float, Float, Float)
    let neutral: Bool

    public init(_ recipe: ColorRecipe) {
        r = recipe
        neutral = recipe.isNeutralColor
        let e = powf(2, recipe.exposure)
        let t = recipe.temperature, n = recipe.tint
        // 归一到绿通道附近，改色温时中灰亮度基本不变。
        var g = (powf(2, 0.30 * t + 0.08 * n), powf(2, -0.14 * n), powf(2, -0.34 * t + 0.08 * n))
        let y = 0.2290 * g.0 + 0.6917 * g.1 + 0.0793 * g.2
        g = (g.0 / y * e, g.1 / y * e, g.2 / y * e)
        gain = g
    }

    /// 输入输出均为 P3 编码值 0…1。
    public func apply(_ R: Float, _ G: Float, _ B: Float) -> (Float, Float, Float) {
        if neutral { return (R, G, B) }
        var lr = Transfer.toLinear(clamp(R, 0, 1)) * gain.0
        var lg = Transfer.toLinear(clamp(G, 0, 1)) * gain.1
        var lb = Transfer.toLinear(clamp(B, 0, 1)) * gain.2

        if let m = r.monoMix, m.count == 3 {
            let s = max(0.0001, m[0] + m[1] + m[2])
            let v = max(0, (lr * m[0] + lg * m[1] + lb * m[2]) / s)
            lr = v; lg = v; lb = v
        }

        var (L, a, b) = Oklab.fromLinearP3(lr, lg, lb)
        L = tone(L)
        var C = sqrtf(a * a + b * b)

        if r.monoMix == nil {
            if !r.bands.isEmpty && C > 0.002 {
                var h = atan2f(b, a) * 180 / .pi
                var dh: Float = 0, dc: Float = 0, dl: Float = 0
                for band in r.bands {
                    var d = abs(h - band.center).truncatingRemainder(dividingBy: 360)
                    if d > 180 { d = 360 - d }
                    let w = 1 - smoothstep(band.width * 0.35, band.width, d)
                    dh += band.hue * w; dc += band.chroma * w; dl += band.light * w
                }
                let presence = smoothstep(0.01, 0.07, C)   // 近中性色不参与，防止灰面起色斑
                h += dh * presence
                C *= max(0, 1 + dc * presence)
                L += dl * presence * L * (1 - L)
                a = C * cosf(h * .pi / 180); b = C * sinf(h * .pi / 180)
            }
            var k = max(0, 1 + r.saturation)
            if r.vibrance != 0 { k *= max(0, 1 + r.vibrance * (1 - smoothstep(0.04, 0.24, C))) }
            a *= k; b *= k
        } else { a = 0; b = 0 }

        let l = clamp(L, 0, 1)
        let ws = (1 - l) * (1 - l) * smoothstep(0, 0.12, l)   // 纯黑纯白保持中性
        let wh = l * l * (1 - smoothstep(0.93, 1, l))
        a += r.shadowA * ws + r.highlightA * wh
        b += r.shadowB * ws + r.highlightB * wh
        return Oklab.encodeP3(L, a, b)
    }

    /// 明度曲线：以中灰为轴的 S 形 + 高光收束 + 黑位抬升。单调，端点不越界。
    func tone(_ x0: Float) -> Float {
        var x = max(0, x0)
        if r.contrast != 0 {
            let p: Float = 0.58, u = min(x, 1)
            let g = powf(2, r.contrast * 0.9)
            let s = u < p ? p * powf(u / p, g) : 1 - (1 - p) * powf((1 - u) / (1 - p), g)
            x = s + max(0, x - 1)
        }
        let knee: Float = 1 - 0.45 * r.rolloff
        if x > knee && (r.rolloff > 0 || x > 1) {
            if r.rolloff > 0 {
                let w = 1 - knee, d = (x - knee) / w
                x = knee + w * (1 - expf(-d * 1.25)) / (1 - expf(-1.25 * 1.35))
            }
            x = min(x, 1)
        }
        if r.fade > 0 { let f = 0.16 * r.fade; x = f + x * (1 - f) }
        return min(x, 1)
    }

    /// 烘焙成 n³ 的 RGBA 浮点色表，R 变化最快，正是 CIColorCube 需要的排列。
    public func bakeCube(size n: Int) -> [Float] {
        precondition((2...128).contains(n))
        var out = [Float](repeating: 1, count: n * n * n * 4)
        let s = Float(n - 1)
        out.withUnsafeMutableBufferPointer { buf in
            let d = SharedPointer(buf.baseAddress!)
            parallelRows(n, minRows: 2) { slices in
                for bi in slices {
                    for gi in 0..<n {
                        for ri in 0..<n {
                            let c = apply(Float(ri) / s, Float(gi) / s, Float(bi) / s)
                            let i = ((bi * n + gi) * n + ri) * 4
                            d[i] = c.0; d[i + 1] = c.1; d[i + 2] = c.2
                        }
                    }
                }
            }
        }
        return out
    }

    /// 直接处理整张 8 位图，用于测试和缩略图。
    public func apply(to img: PixelImage) -> PixelImage {
        var o = img
        let w = img.width
        o.data.withUnsafeMutableBufferPointer { buf in
            let d = SharedPointer(buf.baseAddress!)
            parallelRows(img.height) { rows in
                for i in (rows.lowerBound * w)..<(rows.upperBound * w) {
                    let c = apply(Float(d[i * 4]) / 255, Float(d[i * 4 + 1]) / 255, Float(d[i * 4 + 2]) / 255)
                    d[i * 4] = UInt8(c.0 * 255 + 0.5); d[i * 4 + 1] = UInt8(c.1 * 255 + 0.5); d[i * 4 + 2] = UInt8(c.2 * 255 + 0.5)
                }
            }
        }
        return o
    }
}

/// Oklab（Björn Ottosson 公开的色彩空间），矩阵由 Display P3 原色推得。
public enum Oklab {
    typealias M = [[Double]]
    static func mul(_ a: M, _ b: M) -> M {
        (0..<3).map { i in (0..<3).map { j in (0..<3).reduce(0.0) { $0 + a[i][$1] * b[$1][j] } } }
    }
    static func inv(_ m: M) -> M {
        func c(_ r0: Int, _ c0: Int, _ r1: Int, _ c1: Int) -> Double { m[r0][c0] * m[r1][c1] - m[r0][c1] * m[r1][c0] }
        let d = m[0][0] * c(1, 1, 2, 2) - m[0][1] * c(1, 0, 2, 2) + m[0][2] * c(1, 0, 2, 1)
        return [
            [c(1, 1, 2, 2) / d, -c(0, 1, 2, 2) / d, c(0, 1, 1, 2) / d],
            [-c(1, 0, 2, 2) / d, c(0, 0, 2, 2) / d, -c(0, 0, 1, 2) / d],
            [c(1, 0, 2, 1) / d, -c(0, 0, 2, 1) / d, c(0, 0, 1, 1) / d],
        ]
    }
    static let p3ToXYZ: M = [[0.4865709486, 0.2656676932, 0.1982172852], [0.2289745641, 0.6917385218, 0.0792869141], [0, 0.0451133819, 1.0439443689]]
    static let xyzToLMS: M = [[0.8189330101, 0.3618667424, -0.1288597137], [0.0329845436, 0.9293118715, 0.0361456387], [0.0482003018, 0.2643662691, 0.6338517070]]
    static let lmsToLab: M = [[0.2104542553, 0.7936177850, -0.0040720468], [1.9779984951, -2.4285922050, 0.4505937099], [0.0259040371, 0.7827717662, -0.8086757660]]

    struct F: Sendable {
        let v: (Float, Float, Float, Float, Float, Float, Float, Float, Float)
        init(_ m: M) {
            v = (Float(m[0][0]), Float(m[0][1]), Float(m[0][2]), Float(m[1][0]), Float(m[1][1]), Float(m[1][2]), Float(m[2][0]), Float(m[2][1]), Float(m[2][2]))
        }
        @inline(__always) func callAsFunction(_ x: Float, _ y: Float, _ z: Float) -> (Float, Float, Float) {
            (v.0 * x + v.1 * y + v.2 * z, v.3 * x + v.4 * y + v.5 * z, v.6 * x + v.7 * y + v.8 * z)
        }
    }
    static let toLMS = F(mul(xyzToLMS, p3ToXYZ)), fromLMS = F(inv(mul(xyzToLMS, p3ToXYZ)))
    static let toLab = F(lmsToLab), fromLab = F(inv(lmsToLab))

    public static func fromLinearP3(_ r: Float, _ g: Float, _ b: Float) -> (Float, Float, Float) {
        let c = toLMS(r, g, b)
        return toLab(cbrtf(c.0), cbrtf(c.1), cbrtf(c.2))
    }
    public static func toLinearP3(_ L: Float, _ a: Float, _ b: Float) -> (Float, Float, Float) {
        let c = fromLab(L, a, b)
        return fromLMS(c.0 * c.0 * c.0, c.1 * c.1 * c.1, c.2 * c.2 * c.2)
    }

    /// 超出色域时保持明度和色相、只压缩彩度，避免直接截断造成的偏色。
    static func encodeP3(_ L: Float, _ a: Float, _ b: Float) -> (Float, Float, Float) {
        var c = toLinearP3(L, a, b)
        func inside(_ c: (Float, Float, Float)) -> Bool {
            min(c.0, min(c.1, c.2)) >= -0.0005 && max(c.0, max(c.1, c.2)) <= 1.0005
        }
        if !inside(c) {
            var lo: Float = 0, hi: Float = 1
            for _ in 0..<9 {
                let m = (lo + hi) / 2
                if inside(toLinearP3(L, a * m, b * m)) { lo = m } else { hi = m }
            }
            c = toLinearP3(L, a * lo, b * lo)
        }
        return (Transfer.toEncoded(clamp(c.0, 0, 1)), Transfer.toEncoded(clamp(c.1, 0, 1)), Transfer.toEncoded(clamp(c.2, 0, 1)))
    }
}
