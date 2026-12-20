import Foundation

/// 相似变换：参考图坐标 → 待对齐图坐标，绕图像中心。平移以原图像素计。
public struct Motion: Equatable, Sendable {
    public var dx: Float = 0, dy: Float = 0
    public var angle: Float = 0      // 弧度
    public var scale: Float = 1
    public init(dx: Float = 0, dy: Float = 0, angle: Float = 0, scale: Float = 1) {
        self.dx = dx; self.dy = dy; self.angle = angle; self.scale = scale
    }
}

/// 把后续各帧对齐到第一帧。先在最粗层穷举平移，再逐层用鲁棒高斯-牛顿求平移、旋转和缩放。
public struct Aligner: Sendable {
    public struct Result: Sendable {
        public var motion: Motion
        /// 0…1，对齐后两帧纹理的归一化相关系数。
        public var score: Float
    }

    let width: Int, height: Int
    let levels: [Plane]          // 由细到粗
    let sourceScale: Float

    public init(reference: PixelImage, workWidth: Int = 900) {
        width = reference.width; height = reference.height
        let base = reference.lumaPlane(maxWidth: max(workWidth, reference.width >= reference.height ? workWidth : workWidth * reference.width / reference.height))
        sourceScale = base.scale
        levels = Self.pyramid(base)
    }

    static func pyramid(_ base: Plane) -> [Plane] {
        var raw = [base]
        while min(raw.last!.width, raw.last!.height) > 48 && max(raw.last!.width, raw.last!.height) > 96 { raw.append(raw.last!.halved()) }
        return raw.map(normalizeTexture)
    }

    static func textureRadius(_ p: Plane) -> Int { max(2, min(p.width, p.height) / 24) }

    /// 去掉局部均值、除以局部标准差。曝光不同的两帧（包围曝光、夜景）在这个表示下可以直接比较。
    static func normalizeTexture(_ p: Plane) -> Plane {
        let r = textureRadius(p)
        let soft = p.boxBlurred(radius: p.width > 300 ? 1 : 0)
        let mean = soft.boxBlurred(radius: r)
        var d2 = soft
        for i in 0..<d2.data.count { let d = soft.data[i] - mean.data[i]; d2.data[i] = d * d }
        let v = d2.boxBlurred(radius: r)
        var o = soft
        for i in 0..<o.data.count { o.data[i] = (soft.data[i] - mean.data[i]) / (sqrtf(max(0, v.data[i])) + 0.012) }
        o.scale = p.scale
        return o
    }

    public func align(_ frame: PixelImage) -> Result {
        precondition(frame.width == width && frame.height == height, "各帧尺寸必须一致")
        let cur = Self.pyramid(frame.lumaPlane(maxWidth: (width + Int(sourceScale) - 1) / Int(sourceScale)))
        return align(cur)
    }

    func align(_ cur: [Plane]) -> Result {
        let top = levels.count - 1
        // 最粗层穷举，范围 ±20%
        let a = levels[top], b = cur[top]
        let rx = max(2, a.width / 5), ry = max(2, a.height / 5)
        var best: (Float, Int, Int) = (-.infinity, 0, 0)
        for dy in -ry...ry { for dx in -rx...rx {
            var s: Float = 0, n: Float = 0
            var y = max(0, -dy)
            while y < min(a.height, a.height - dy) {
                var x = max(0, -dx)
                while x < min(a.width, a.width - dx) { s += max(-3, min(3, a[x, y])) * max(-3, min(3, b[x + dx, y + dy])); n += 1; x += 1 }
                y += 1
            }
            // 轻微偏好小位移，防止无纹理场景随机跳走
            let v = s / max(1, n) - 0.0004 * Float(dx * dx + dy * dy).squareRoot()
            if v > best.0 { best = (v, dx, dy) }
        } }
        // p = (dx, dy, θ, log s)，平移以当前层像素计
        var p: (Float, Float, Float, Float) = (Float(best.1), Float(best.2), 0, 0)
        for l in stride(from: top, through: 0, by: -1) {
            if l < top { p.0 *= 2; p.1 *= 2 }
            p = refine(levels[l], cur[l], p, iterations: l == 0 ? 12 : 8, solveShape: levels[l].width >= 100)
        }
        // 明显不合理的旋转/缩放说明被运动物体带跑了，退回纯平移
        if abs(p.2) > 0.14 || abs(p.3) > 0.08 { p.2 = 0; p.3 = 0; p = refine(levels[0], cur[0], p, iterations: 5, solveShape: false) }
        let s = score(levels[0], cur[0], p)
        let k = sourceScale
        return Result(motion: Motion(dx: p.0 * k, dy: p.1 * k, angle: p.2, scale: expf(p.3)), score: s)
    }

    private func refine(_ t: Plane, _ im: Plane, _ p0: (Float, Float, Float, Float), iterations: Int, solveShape: Bool) -> (Float, Float, Float, Float) {
        var p = p0
        let cx = Float(t.width - 1) / 2, cy = Float(t.height - 1) / 2
        let norm = 2 / Float(t.width)           // 让旋转/缩放参数与平移量纲接近，改善法方程条件数
        let step = max(1, Int((Float(t.width * t.height) / 60_000).squareRoot()))
        let n = solveShape ? 4 : 2
        // 靠边处的局部均值只有半边邻域，会随画框而不是随景物移动，把位移往零拉，所以两帧都避开这一圈。
        let m = min(Self.textureRadius(t) + 3, min(t.width, t.height) / 6)
        let lo = Float(m), hiX = Float(im.width - 1 - m), hiY = Float(im.height - 1 - m)
        for _ in 0..<iterations {
            var H = [Double](repeating: 0, count: 16), g = [Double](repeating: 0, count: 4)
            let c = cosf(p.2) * expf(p.3), s = sinf(p.2) * expf(p.3)
            var y = m
            while y < t.height - m {
                var x = m
                while x < t.width - m {
                    let u = Float(x) - cx, v = Float(y) - cy
                    let wx = c * u - s * v, wy = s * u + c * v
                    let X = cx + wx + p.0, Y = cy + wy + p.1
                    if X > lo && Y > lo && X < hiX && Y < hiY {
                        let e = im.sample(X, Y) - t[x, y]
                        let gx = (im.sample(X + 1, Y) - im.sample(X - 1, Y)) * 0.5
                        let gy = (im.sample(X, Y + 1) - im.sample(X, Y - 1)) * 0.5
                        let q = e / 1.2
                        let w = Double(1 / ((1 + q * q) * (1 + q * q)))   // Geman–McClure：大残差（移动物体）几乎不计
                        let J = (Double(gx), Double(gy), Double((-gx * wy + gy * wx) * norm), Double((gx * wx + gy * wy) * norm))
                        let E = Double(e)
                        H[0] += w * J.0 * J.0; H[1] += w * J.0 * J.1; H[2] += w * J.0 * J.2; H[3] += w * J.0 * J.3
                        H[5] += w * J.1 * J.1; H[6] += w * J.1 * J.2; H[7] += w * J.1 * J.3
                        H[10] += w * J.2 * J.2; H[11] += w * J.2 * J.3; H[15] += w * J.3 * J.3
                        g[0] += w * J.0 * E; g[1] += w * J.1 * E; g[2] += w * J.2 * E; g[3] += w * J.3 * E
                    }
                    x += step
                }
                y += step
            }
            H[4] = H[1]; H[8] = H[2]; H[12] = H[3]; H[9] = H[6]; H[13] = H[7]; H[14] = H[11]
            guard let d = Self.solve(H, g, n) else { break }
            let lim = 3.0
            let dx = clamp(d[0], -lim, lim), dy = clamp(d[1], -lim, lim)
            p.0 -= Float(dx); p.1 -= Float(dy)
            if n == 4 { p.2 -= Float(clamp(d[2], -2, 2)) * norm; p.3 -= Float(clamp(d[3], -2, 2)) * norm }
            if abs(dx) < 0.004 && abs(dy) < 0.004 && (n == 2 || (abs(d[2]) < 0.004 && abs(d[3]) < 0.004)) { break }
        }
        return p
    }

    private static func solve(_ H: [Double], _ g: [Double], _ n: Int) -> [Double]? {
        var a = (0..<n).map { i in (0..<n).map { H[i * 4 + $0] } + [g[i]] }
        for i in 0..<n { a[i][i] += 1e-6 + a[i][i] * 1e-6 }
        for i in 0..<n {
            guard let piv = (i..<n).max(by: { abs(a[$0][i]) < abs(a[$1][i]) }), abs(a[piv][i]) > 1e-9 else { return nil }
            a.swapAt(i, piv)
            for r in 0..<n where r != i {
                let f = a[r][i] / a[i][i]
                for c in i...n { a[r][c] -= f * a[i][c] }
            }
        }
        return (0..<n).map { a[$0][n] / a[$0][$0] }
    }

    private func score(_ t: Plane, _ im: Plane, _ p: (Float, Float, Float, Float)) -> Float {
        let cx = Float(t.width - 1) / 2, cy = Float(t.height - 1) / 2
        let c = cosf(p.2) * expf(p.3), s = sinf(p.2) * expf(p.3)
        var ab: Float = 0, aa: Float = 0, bb: Float = 0
        for y in stride(from: 1, to: t.height - 1, by: 3) { for x in stride(from: 1, to: t.width - 1, by: 3) {
            let u = Float(x) - cx, v = Float(y) - cy
            let X = cx + c * u - s * v + p.0, Y = cy + s * u + c * v + p.1
            guard X >= 0, Y >= 0, X <= Float(im.width - 1), Y <= Float(im.height - 1) else { continue }
            let a = t[x, y], b = im.sample(X, Y)
            ab += a * b; aa += a * a; bb += b * b
        } }
        return aa > 0 && bb > 0 ? max(0, ab / (aa * bb).squareRoot()) : 0
    }
}
