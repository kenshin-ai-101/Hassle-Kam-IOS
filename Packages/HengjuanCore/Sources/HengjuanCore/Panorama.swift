import Foundation

/// 横扫拼接：柱面投影 → 相邻帧配准 → 曝光衔接 → 最小差异接缝 → 裁成 65:24。
public enum Panorama {
    public enum Failure: Error, Equatable, LocalizedError {
        case tooFewFrames, lostTrack(index: Int), tooShort
        public var errorDescription: String? {
            switch self {
            case .tooFewFrames: return "扫过的范围太小，至少需要两张"
            case .lostTrack(let i): return "第 \(i + 1) 张接不上，请放慢速度再扫一次"
            case .tooShort: return "扫过的范围不够拼成 65:24"
            }
        }
    }

    /// `focal` 以像素计（相对传入图像的宽度）。各帧尺寸须一致，按扫动顺序排列，方向可左可右。
    /// `yaw` 是陀螺仪给出的各帧水平转角（弧度，向右为正），用作配准初值。
    public static func stitch(_ frames: [PixelImage], focal: Float, yaw: [Float], ratio: Double = 65.0 / 24.0) throws -> PixelImage {
        guard frames.count >= 2, frames.count == yaw.count else { throw Failure.tooFewFrames }
        let warped = frames.map { cylinder($0, focal: focal) }
        let w = warped[0].image.width, h = warped[0].image.height

        var pos: [(x: Float, y: Float)] = [(0, 0)]
        for i in 1..<warped.count {
            let guess = (yaw[i] - yaw[i - 1]) * focal
            guard let s = register(warped[i - 1].image, warped[i].image, guess: guess) else { throw Failure.lostTrack(index: i) }
            pos.append((pos[i - 1].x + s.0, pos[i - 1].y + s.1))
        }
        // 去掉整体倾斜：手持横扫的高度漂移大致是线性的，按首尾连线扶平
        let span = pos.last!.x - pos[0].x
        let slope = abs(span) > 1 ? (pos.last!.y - pos[0].y) / span : 0
        for i in pos.indices { pos[i].y -= slope * (pos[i].x - pos[0].x) }

        let order = pos.indices.sorted { pos[$0].x < pos[$1].x }
        let minX = pos[order[0]].x, minY = pos.map(\.y).min()!, maxY = pos.map(\.y).max()!
        let W = Int(pos[order.last!].x - minX) + w, H = h + Int((maxY - minY).rounded(.up))
        var canvas = [Float](repeating: 0, count: W * H * 4)     // 线性 rgb + 覆盖

        var gain: Float = 1
        for (n, idx) in order.enumerated() {
            let f = warped[idx]
            let ox = Int((pos[idx].x - minX).rounded()), oy = Int((pos[idx].y - minY).rounded())
            if n == 0 { paste(f, into: &canvas, W, ox, oy, gain: 1, seam: nil, feather: 0); continue }
            let prevEnd = Int((pos[order[n - 1]].x - minX).rounded()) + w
            let overlap = clamp(prevEnd - ox, 0, w)
            gain = matchGain(f, canvas, W, ox, oy, overlap)
            let seam = findSeam(f, canvas, W, ox, oy, overlap, gain: gain)
            paste(f, into: &canvas, W, ox, oy, gain: gain, seam: seam, feather: max(4, overlap / 10))
        }

        // 所有列都被完整覆盖的纵向范围
        let top = Int(pos.map { ($0.y - minY).rounded(.up) }.max()!), bottom = Int(pos.map { ($0.y - minY).rounded(.down) }.min()!) + h
        let inset = warped[0].inset
        var availH = bottom - top - inset * 2
        guard availH > 16 else { throw Failure.tooShort }
        var outW = Int(Double(availH) * ratio)
        if outW > W {
            // 扫得不够宽时上下多裁一点，但低于六成高度就没有“长卷”的意义了
            let need = Int(Double(W) / ratio)
            guard Double(need) > Double(availH) * 0.6 else { throw Failure.tooShort }
            availH = need; outW = W
        }
        outW = outW / 2 * 2; availH = availH / 2 * 2
        let x0 = (W - outW) / 2, y0 = (top + bottom - availH) / 2
        var out = PixelImage(width: outW, height: availH)
        let enc = Transfer.byteFromLinear, steps = Float(Transfer.encodeSteps)
        for y in 0..<availH { for x in 0..<outW {
            let i = ((y + y0) * W + x + x0) * 4, o = (y * outW + x) * 4
            for c in 0..<3 { out.data[o + c] = enc[Int(clamp(canvas[i + c], 0, 1) * steps + 0.5)] }
        } }
        return out
    }

    struct Warped { var image: PixelImage; var inset: Int }

    /// 柱面投影。inset 是四角弧形边缘需要裁掉的行数。
    static func cylinder(_ img: PixelImage, focal f: Float) -> Warped {
        let w = img.width, h = img.height
        let cx = Float(w - 1) / 2, cy = Float(h - 1) / 2
        let half = atanf(cx / f)
        let ow = max(2, Int(2 * half * f))
        var out = PixelImage(width: ow, height: h)
        let ocx = Float(ow - 1) / 2
        img.data.withUnsafeBufferPointer { sp in out.data.withUnsafeMutableBufferPointer { dp in
            let s = SharedConstPointer(sp.baseAddress!), d = SharedPointer(dp.baseAddress!)
            parallelRows(h) { rows in for y in rows { for x in 0..<ow {
                let th = (Float(x) - ocx) / f
                let X = cx + f * tanf(th), Y = clamp(cy + (Float(y) - cy) / cosf(th), 0, Float(h - 1))
                let X0 = clamp(X, 0, Float(w - 1))
                let x0 = Int(X0), y0 = Int(Y), x1 = min(x0 + 1, w - 1), y1 = min(y0 + 1, h - 1)
                let fx = X0 - Float(x0), fy = Y - Float(y0)
                for c in 0..<3 {
                    let a = lerp(Float(s[(y0 * w + x0) * 4 + c]), Float(s[(y0 * w + x1) * 4 + c]), fx)
                    let b = lerp(Float(s[(y1 * w + x0) * 4 + c]), Float(s[(y1 * w + x1) * 4 + c]), fx)
                    d[(y * ow + x) * 4 + c] = UInt8(lerp(a, b, fy) + 0.5)
                }
            } } }
        } }
        return Warped(image: out, inset: Int((cy * (1 - cosf(half))).rounded(.up)))
    }

    /// 相邻两帧的平移（b 相对 a，单位像素）。先在小图上围绕陀螺仪初值搜索，再到大图上精修。
    static func register(_ a: PixelImage, _ b: PixelImage, guess: Float) -> (Float, Float)? {
        let A = a.lumaPlane(maxWidth: 800), B = b.lumaPlane(maxWidth: 800)
        var pa = [A], pb = [B]
        while pa.last!.width > 130 { pa.append(pa.last!.halved()); pb.append(pb.last!.halved()) }
        pa = pa.map(Aligner.normalizeTexture); pb = pb.map(Aligner.normalizeTexture)

        func corr(_ p: Plane, _ q: Plane, _ dx: Int, _ dy: Int) -> Float {
            let x0 = max(0, dx), x1 = min(p.width, q.width + dx), y0 = max(0, dy), y1 = min(p.height, q.height + dy)
            guard x1 - x0 >= p.width / 8, y1 - y0 >= p.height / 2 else { return -1 }
            let st = p.width > 300 ? 2 : 1
            var ab: Float = 0, aa: Float = 1e-6, bb: Float = 1e-6
            for y in stride(from: y0, to: y1, by: st) { for x in stride(from: x0, to: x1, by: st) {
                let u = p[x, y], v = q[x - dx, y - dy]
                ab += u * v; aa += u * u; bb += v * v
            } }
            return ab / (aa * bb).squareRoot()
        }
        let top = pa.count - 1
        let k = pa[top].scale
        let g = Int((guess / k).rounded()), rx = max(6, pa[top].width / 6), ry = max(3, pa[top].height / 8)
        var best: (Float, Int, Int) = (-2, 0, 0)
        for dy in -ry...ry { for dx in (g - rx)...(g + rx) {
            let c = corr(pa[top], pb[top], dx, dy)
            if c > best.0 { best = (c, dx, dy) }
        } }
        for l in stride(from: top - 1, through: 0, by: -1) {
            let cx = best.1 * 2, cy = best.2 * 2
            best = (-2, cx, cy)
            for dy in (cy - 2)...(cy + 2) { for dx in (cx - 2)...(cx + 2) {
                let c = corr(pa[l], pb[l], dx, dy)
                if c > best.0 { best = (c, dx, dy) }
            } }
        }
        guard best.0 > 0.25 else { return nil }
        // 抛物线插值到亚像素
        func sub(_ m: Float, _ z: Float, _ p: Float) -> Float { let d = m - 2 * z + p; return abs(d) < 1e-6 ? 0 : clamp(0.5 * (m - p) / d, -0.5, 0.5) }
        let sx = sub(corr(pa[0], pb[0], best.1 - 1, best.2), best.0, corr(pa[0], pb[0], best.1 + 1, best.2))
        let sy = sub(corr(pa[0], pb[0], best.1, best.2 - 1), best.0, corr(pa[0], pb[0], best.1, best.2 + 1))
        return ((Float(best.1) + sx) * A.scale, (Float(best.2) + sy) * A.scale)
    }

    private static func matchGain(_ f: Warped, _ cv: [Float], _ W: Int, _ ox: Int, _ oy: Int, _ overlap: Int) -> Float {
        var a: Float = 0, b: Float = 0
        let w = f.image.width, lin = Transfer.linearFromByte
        for y in stride(from: f.inset, to: f.image.height - f.inset, by: 7) { for x in stride(from: 0, to: overlap, by: 5) {
            let i = ((y + oy) * W + x + ox) * 4, j = (y * w + x) * 4
            let v = lin[Int(f.image.data[j + 1])]
            if cv[i + 3] > 0 && v > 0.004 && v < 0.85 { a += cv[i + 1]; b += v }
        } }
        return b > 0 ? clamp(a / b, 0.7, 1.4) : 1
    }

    /// 动态规划找一条从上到下、两侧差异最小的接缝，尽量绕开移动的人和车。
    private static func findSeam(_ f: Warped, _ cv: [Float], _ W: Int, _ ox: Int, _ oy: Int, _ overlap: Int, gain: Float) -> [Int] {
        let h = f.image.height, w = f.image.width
        let st = max(1, overlap / 200), n = max(1, overlap / st)
        let rows = max(1, h / st)
        let lin = Transfer.linearFromByte
        var cost = [Float](repeating: 0, count: n * rows), from = [Int8](repeating: 0, count: n * rows)
        for r in 0..<rows { for q in 0..<n {
            let x = q * st, y = r * st
            let i = ((y + oy) * W + x + ox) * 4, j = (y * w + x) * 4
            var e: Float = 1
            if cv[i + 3] > 0 {
                e = 0
                for c in 0..<3 { e += abs(Transfer.toEncoded(clamp(cv[i + c], 0, 1)) - Transfer.toEncoded(clamp(lin[Int(f.image.data[j + c])] * gain, 0, 1))) }
            }
            let edge = abs(Float(q) / Float(n) - 0.5) * 2
            e += 0.02 + 0.10 * edge * edge        // 略偏好重叠区中央，给羽化留出余地
            if r > 0 {
                var m = cost[(r - 1) * n + q], d: Int8 = 0
                if q > 0 && cost[(r - 1) * n + q - 1] < m { m = cost[(r - 1) * n + q - 1]; d = -1 }
                if q < n - 1 && cost[(r - 1) * n + q + 1] < m { m = cost[(r - 1) * n + q + 1]; d = 1 }
                e += m; from[r * n + q] = d
            }
            cost[r * n + q] = e
        } }
        var q = (0..<n).min { cost[(rows - 1) * n + $0] < cost[(rows - 1) * n + $1] }!
        var path = [Int](repeating: 0, count: rows)
        for r in stride(from: rows - 1, through: 0, by: -1) { path[r] = q * st; q += Int(from[r * n + q]) }
        return (0..<h).map { path[min($0 / st, rows - 1)] }
    }

    private static func paste(_ f: Warped, into cv: inout [Float], _ W: Int, _ ox: Int, _ oy: Int, gain: Float, seam: [Int]?, feather: Int) {
        let w = f.image.width, lin = Transfer.linearFromByte, fr = Float(max(1, feather))
        for y in 0..<f.image.height { for x in 0..<w {
            let i = ((y + oy) * W + x + ox) * 4, j = (y * w + x) * 4
            guard x + ox < W else { break }
            var k: Float = 1
            if let s = seam, cv[i + 3] > 0 { k = smoothstep(-fr, fr, Float(x - s[y])) }
            for c in 0..<3 { cv[i + c] += (lin[Int(f.image.data[j + c])] * gain - cv[i + c]) * k }
            cv[i + 3] = 1
        } }
    }
}
