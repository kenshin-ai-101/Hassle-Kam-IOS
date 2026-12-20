import Foundation

/// 模拟小光圈的衍射星芒：先找画面里小而圆的亮点，再叠加星芒图样。
public enum Starburst {
    public enum Aperture: String, Codable, CaseIterable, Sendable {
        case off, rays6, rays8, rays14

        public var label: String {
            switch self { case .off: return "关"; case .rays6: return "6 芒"; case .rays8: return "8 芒"; case .rays14: return "14 芒" }
        }
        public var rays: Int { switch self { case .off: return 0; case .rays6: return 6; case .rays8: return 8; case .rays14: return 14 } }
        var rotation: Float { switch self { case .off: return 0; case .rays6: return 0.16; case .rays8: return 0.22; case .rays14: return 0.10 } }
        /// 星芒半径，相对画面短边。
        public var reach: Float { switch self { case .off: return 0; case .rays6: return 0.11; case .rays8: return 0.15; case .rays14: return 0.19 } }
        var sharpness: Float { switch self { case .off: return 1; case .rays6: return 38; case .rays8: return 70; case .rays14: return 150 } }
    }

    public struct Light: Equatable, Sendable {
        public var x: Float, y: Float       // 0…1，左上为原点
        public var radius: Float            // 相对短边
        public var strength: Float          // 0…1
        public var color: SIMD3<Float>      // 线性，最大分量为 1
    }

    /// 最多返回 `limit` 个光源，按强度排序。
    public static func detect(_ img: PixelImage, limit: Int = 12) -> [Light] {
        let Y = img.lumaPlane(maxWidth: 480)
        let w = Y.width, h = Y.height, short = Float(min(w, h))
        let around = Y.boxBlurred(radius: max(4, Int(short) / 14))
        var seen = [Bool](repeating: false, count: w * h)
        var found: [Light] = []
        let hot: Float = 0.90
        for start in 0..<(w * h) where !seen[start] && Y.data[start] >= hot {
            var stack = [start], area = 0
            var sx: Float = 0, sy: Float = 0, sxx: Float = 0, syy: Float = 0, sxy: Float = 0
            var minX = w, maxX = 0, minY = h, maxY = 0
            seen[start] = true
            while let i = stack.popLast() {
                let x = i % w, y = i / w
                area += 1
                sx += Float(x); sy += Float(y); sxx += Float(x * x); syy += Float(y * y); sxy += Float(x * y)
                minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
                for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] where nx >= 0 && ny >= 0 && nx < w && ny < h {
                    let j = ny * w + nx
                    if !seen[j] && Y.data[j] >= hot { seen[j] = true; stack.append(j) }
                }
            }
            let a = Float(area), r = (a / .pi).squareRoot()
            // 太大的是窗户、天空、灯箱，不是点光源
            if r > short * 0.045 || minX == 0 || minY == 0 || maxX == w - 1 || maxY == h - 1 { continue }
            let mx = sx / a, my = sy / a
            if area >= 6 {
                let cxx = sxx / a - mx * mx + 0.083, cyy = syy / a - my * my + 0.083, cxy = sxy / a - mx * my
                let t = (cxx + cyy) / 2, q = (((cxx - cyy) / 2) * ((cxx - cyy) / 2) + cxy * cxy).squareRoot()
                if (t - q) / (t + q) < 0.32 { continue }                  // 长条：灯管、反光边、文字笔画
                let box = Float((maxX - minX + 1) * (maxY - minY + 1))
                if a / box < 0.5 { continue }                             // 镂空形状
            }
            let contrast = Y.data[start] - around.sample(mx, my)
            if contrast < 0.28 { continue }                               // 周围也很亮，真实镜头里也看不出星芒
            // 光源中心往往死白，颜色从外圈取
            let k = Y.scale
            var c = SIMD3<Float>(repeating: 0), n: Float = 0
            for q in 0..<16 {
                let ang = Float(q) / 16 * 2 * .pi, rr = (r + 1.8) * k
                let px = Int((mx + 0.5) * k + cosf(ang) * rr), py = Int((my + 0.5) * k + sinf(ang) * rr)
                guard px >= 0, py >= 0, px < img.width, py < img.height else { continue }
                let p = img[px, py], lin = Transfer.linearFromByte
                c += SIMD3(lin[Int(p.r)], lin[Int(p.g)], lin[Int(p.b)]); n += 1
            }
            if n > 0 { c /= n }
            let m = max(c.max(), 1e-4)
            let tint = simdMix(c / m, SIMD3(repeating: 1), 0.45)
            found.append(Light(x: (mx + 0.5) / Float(w), y: (my + 0.5) / Float(h), radius: r / short,
                               strength: clamp((contrast - 0.2) * 1.3, 0.2, 1) * clamp(0.55 + r / short * 22, 0.55, 1), color: tint))
        }
        // 满屏亮点（水面反光、灯海）时只留最强的几个，否则画面会被线条淹没
        found.sort { $0.strength * ($0.radius + 0.004) > $1.strength * ($1.radius + 0.004) }
        return Array(found.prefix(limit))
    }

    private static func simdMix(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ t: Float) -> SIMD3<Float> { a + (b - a) * t }

    /// 单通道星芒图样（n×n，中心为 1）。
    public static func sprite(_ ap: Aperture, size n: Int) -> [Float] {
        guard ap != .off else { return [Float](repeating: 0, count: n * n) }
        var out = [Float](repeating: 0, count: n * n)
        let c = Float(n - 1) / 2
        for y in 0..<n { for x in 0..<n {
            let dx = (Float(x) - c) / c, dy = (Float(y) - c) / c
            let r = (dx * dx + dy * dy).squareRoot()
            if r >= 1 { continue }
            let th = atan2f(dy, dx) - ap.rotation
            let period = 2 * Float.pi / Float(ap.rays)
            var d = th.truncatingRemainder(dividingBy: period)
            if d > period / 2 { d -= period } else if d < -period / 2 { d += period }
            // 以到芒线的垂距控制宽度：根部略粗、越往外越细
            let dist = abs(sinf(d)) * r
            let width = 0.5 / ap.sharpness * (1 - 0.75 * r) + 0.6 / Float(n)
            let ray = expf(-(dist * dist) / (2 * width * width)) * powf(1 - r, 2.2)
            let glow = expf(-r * r / 0.0022) * 0.9 + expf(-r / 0.085) * 0.16
            out[y * n + x] = min(1, (ray * 0.85 + glow) * (1 - smoothstep(0.86, 1, r)))
        } }
        return out
    }
}
