import Foundation

public enum HDRMerge {
    /// 按画面过曝程度决定三档曝光。第 0 档永远是 0 EV 参考帧。
    public static func plan(clipped: Float, maxFrames: Int) -> [Float] {
        guard maxFrames >= 2 else { return [0] }
        let short: Float = clipped > 0.06 ? -4 : clipped > 0.015 ? -3.2 : -2.4
        return maxFrames >= 3 ? [0, short / 2, short] : [0, short]
    }

    /// 合成包围曝光。`frames[0]` 是参考，其余为欠曝帧，ev 依次更低。返回线性辐射图，高光可超过 1。
    public static func merge(_ frames: [PixelImage], ev: [Float]) -> LinearImage {
        precondition(!frames.isEmpty && frames.count == ev.count)
        let ref = frames[0], w = ref.width, h = ref.height
        var out = LinearImage(ref)
        guard frames.count > 1 else { return out }
        let aligner = Aligner(reference: ref)
        var previous = ref, previousGain: Float = 1, previousMotion = Motion()

        for k in 1..<frames.count where frames[k].width == w && frames[k].height == h {
            let f = frames[k]
            let r = aligner.align(f)
            // 极暗帧纹理太少时对齐不可信；三脚架或短间隔下沿用上一帧的位移更安全。
            let m = r.score > 0.25 ? r.motion : previousMotion
            let nominal = exp2f(ev[k - 1] - ev[k])
            let gain = previousGain * relativeGain(previous, previousMotion, f, m, nominal: nominal)
            blend(into: &out, source: f, motion: m, gain: gain, guide: previous, guideMotion: previousMotion)
            previous = f; previousGain = gain; previousMotion = m
        }
        return out
    }

    /// 手机给出的 JPEG 已做过曲线处理，名义曝光差不等于实际像素比，用两帧都没过曝的像素求中位比值。
    static func relativeGain(_ a: PixelImage, _ ma: Motion, _ b: PixelImage, _ mb: Motion, nominal: Float) -> Float {
        let w = a.width, h = a.height
        var ratios: [Float] = []
        let step = max(2, Int((Double(w * h) / 30_000).squareRoot()))
        for y in stride(from: step, to: h - step, by: step) { for x in stride(from: step, to: w - step, by: step) {
            guard let p = fetch(a, ma, x, y), let q = fetch(b, mb, x, y) else { continue }
            let hi = max(p.0, max(p.1, p.2)), ql = 0.23 * q.0 + 0.69 * q.1 + 0.08 * q.2
            if hi < 0.62 && ql > 0.004 { ratios.append((0.23 * p.0 + 0.69 * p.1 + 0.08 * p.2) / ql) }
        } }
        guard ratios.count > 60 else { return nominal }
        ratios.sort()
        return clamp(ratios[ratios.count / 2], nominal * 0.35, nominal * 2)
    }

    @inline(__always) static func fetch(_ im: PixelImage, _ m: Motion, _ x: Int, _ y: Int) -> (Float, Float, Float)? {
        let cx = Float(im.width - 1) / 2, cy = Float(im.height - 1) / 2
        let c = cosf(m.angle) * m.scale, s = sinf(m.angle) * m.scale, u = Float(x) - cx, v = Float(y) - cy
        let X = Int((cx + c * u - s * v + m.dx).rounded()), Y = Int((cy + s * u + c * v + m.dy).rounded())
        guard X >= 0, Y >= 0, X < im.width, Y < im.height else { return nil }
        let i = (Y * im.width + X) * 4, t = Transfer.linearFromByte
        return (t[Int(im.data[i])], t[Int(im.data[i + 1])], t[Int(im.data[i + 2])])
    }

    /// guide（前一档）接近过曝的地方换成 source。过渡用平滑遮罩，且单个过曝像素也保证被替换。
    static func blend(into out: inout LinearImage, source: PixelImage, motion m: Motion, gain: Float, guide: PixelImage, guideMotion gm: Motion) {
        let w = out.width, h = out.height
        let step = max(1, w / 900)
        var mask = Plane(width: w / step, height: h / step)
        for y in 0..<mask.height { for x in 0..<mask.width {
            let p = fetch(guide, gm, x * step + step / 2, y * step + step / 2) ?? (0, 0, 0)
            mask[x, y] = smoothstep(0.72, 0.93, Transfer.toEncoded(max(p.0, max(p.1, p.2))))
        } }
        let soft = mask.boxBlurred(radius: 2)
        let inv = 1 / Float(step)
        let cx = Float(w - 1) / 2, cy = Float(h - 1) / 2
        let c = cosf(m.angle) * m.scale, s = sinf(m.angle) * m.scale
        out.data.withUnsafeMutableBufferPointer { op in source.data.withUnsafeBufferPointer { sp in
            let o = SharedPointer(op.baseAddress!), src = SharedConstPointer(sp.baseAddress!)
            let lin = Transfer.linearFromByte
            parallelRows(h) { rows in for y in rows { for x in 0..<w {
                var k = soft.sample((Float(x) + 0.5) * inv - 0.5, (Float(y) + 0.5) * inv - 0.5)
                if let p = fetch(guide, gm, x, y) { k = max(k, smoothstep(0.86, 0.97, Transfer.toEncoded(max(p.0, max(p.1, p.2))))) }
                if k <= 0.002 { continue }
                let u = Float(x) - cx, v = Float(y) - cy
                let X = cx + c * u - s * v + m.dx, Y = cy + s * u + c * v + m.dy
                if X < 0 || Y < 0 || X > Float(w - 1) || Y > Float(h - 1) { continue }
                let x0 = Int(X), y0 = Int(Y), x1 = min(x0 + 1, w - 1), y1 = min(y0 + 1, h - 1)
                let fx = X - Float(x0), fy = Y - Float(y0)
                let i = (y * w + x) * 4
                for ch in 0..<3 {
                    let t = lerp(lin[Int(src[(y0 * w + x0) * 4 + ch])], lin[Int(src[(y0 * w + x1) * 4 + ch])], fx)
                    let b = lerp(lin[Int(src[(y1 * w + x0) * 4 + ch])], lin[Int(src[(y1 * w + x1) * 4 + ch])], fx)
                    o[i + ch] = lerp(o[i + ch], lerp(t, b, fy) * gain, k)
                }
            } } }
        } }
    }
}

public enum DoubleExposure {
    /// 两次曝光的光量相加，各减约 0.6 档，整体不至于发灰或死白。尺寸不同时第二张按“铺满”缩放。
    public static func blend(_ a: PixelImage, _ b: PixelImage) -> PixelImage {
        var out = a
        let w = a.width, h = a.height
        let s = min(Float(b.width) / Float(w), Float(b.height) / Float(h))
        let ox = (Float(b.width) - Float(w) * s) / 2, oy = (Float(b.height) - Float(h) * s) / 2
        let k: Float = 0.66, steps = Float(Transfer.encodeSteps)
        out.data.withUnsafeMutableBufferPointer { p in
            let d = SharedPointer(p.baseAddress!)
            let lin = Transfer.linearFromByte, enc = Transfer.byteFromLinear
            parallelRows(h) { rows in for y in rows { for x in 0..<w {
                let bx = min(b.width - 1, Int(ox + (Float(x) + 0.5) * s)), by = min(b.height - 1, Int(oy + (Float(y) + 0.5) * s))
                let i = (y * w + x) * 4, j = (by * b.width + bx) * 4
                for c in 0..<3 {
                    let v = (lin[Int(d[i + c])] + lin[Int(b.data[j + c])]) * k
                    let soft = v < 0.7 ? v : 0.7 + 0.3 * (1 - expf(-(v - 0.7) / 0.3))
                    d[i + c] = enc[Int(soft * steps + 0.5)]
                }
            } } }
        }
        return out
    }
}
