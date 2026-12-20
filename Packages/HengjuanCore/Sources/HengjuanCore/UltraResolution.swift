import Foundation

/// 超高像素输出：多帧超分 + 插值放大，最高约 1 亿像素。
///
/// 超分部分（到 2×）来自多帧之间的亚像素位移，是真实细节；再往上是插值，只增加像素数，不增加细节。
public enum UltraResolution {
    /// 4:3 与 16:9 封顶 1 亿像素；65:24 封顶 5800 万（更宽会超出常见图像格式的边长限制）。
    public static func pixelCap(_ f: FrameFormat) -> Int { f == .pano65x24 ? 58_000_000 : 100_600_000 }

    /// 输出倍率。`memoryBudget` 是处理时还能用的字节数：不够就降低倍率，而不是让 App 被系统强退。
    public static func scale(width w: Int, height h: Int, format: FrameFormat, memoryBudget: Int) -> Double {
        let n = Double(w * h)
        let byCap = (Double(pixelCap(format)) / n).squareRoot()
        // 处理后段同时存在四份输出图（重建结果、调色、相框、编码），每份 4 字节/像素，另留输入图
        let byMemory = (max(0, Double(memoryBudget) * 0.8 - n * 8) / 16 / n).squareRoot()
        return max(1, min(byCap, byMemory, 3))
    }

    /// 把若干 8 位帧直接重建到 `scale` 倍网格。分条处理，浮点缓冲只有一条的大小。
    public static func reconstruct(_ frames: [PixelImage], scale s: Double) -> PixelImage {
        precondition(!frames.isEmpty && s >= 1)
        let ref = frames[0], w = ref.width, h = ref.height
        let fused = min(s, 2)
        let mid = frames.count > 1 && fused > 1.05 ? fuse(frames, scale: fused) : ref
        let W = Int(Double(w) * s) / 2 * 2, H = Int(Double(h) * s) / 2 * 2
        return mid.width == W && mid.height == H ? mid : lanczos(mid, width: W, height: H)
    }

    /// 以基准帧的放大图起步，用各帧的真实采样点反复修正。对不齐的帧不参与。
    static func fuse(_ frames: [PixelImage], scale s: Double, iterations: Int = 3) -> PixelImage {
        let ref = frames[0], w = ref.width, h = ref.height, W = Int(Double(w) * s) / 2 * 2, H = Int(Double(h) * s) / 2 * 2
        let aligner = Aligner(reference: ref, workWidth: 1400)
        let gw = max(64, w / 3)
        let rg = ref.lumaPlane(maxWidth: gw).boxBlurred(radius: 1)
        var items = [Item(img: ref, m: Motion(), g: nil)]
        for f in frames.dropFirst() where f.width == w && f.height == h {
            let r = aligner.align(f)
            if r.score > 0.35 { items.append(Item(img: f, m: r.motion, g: f.lumaPlane(maxWidth: gw).boxBlurred(radius: 1))) }
        }
        let start = lanczos(ref, width: W, height: H)
        return items.count > 1 ? backProject(start, items, rg, scale: Float(s), iterations: iterations) : sharpened(start, amount: 0.5)
    }

    private struct Item: Sendable { let img: PixelImage; let m: Motion; let g: Plane? }

    /// 迭代反投影：把当前结果按相机的成像方式缩回每一帧，与实拍比较，再把差值投回高分辨率网格。
    /// 传感器像素本身有面积，直接平均只能得到被这个面积抹平的图，这一步把它解开。
    private static func backProject(_ start: PixelImage, _ items: [Item], _ rg: Plane, scale s: Float, iterations: Int) -> PixelImage {
        let W = start.width, H = start.height, w = items[0].img.width, h = items[0].img.height
        let cx = Float(w - 1) / 2, cy = Float(h - 1) / 2, gk = 1 / rg.scale
        let lin = Transfer.linearFromByte, enc = Transfer.byteFromLinear, steps = Float(Transfer.encodeSteps)
        var out = start
        let strip = 128, margin = Int(s * 4) + 4, strips = (H + strip - 1) / strip
        out.data.withUnsafeMutableBufferPointer { op in start.data.withUnsafeBufferPointer { sp in
            let o = SharedPointer(op.baseAddress!), st = SharedConstPointer(sp.baseAddress!)
            parallelRows(strips, minRows: 1) { list in for q in list {
                let y0 = max(0, q * strip - margin), y1 = min(H, (q + 1) * strip + margin), n = (y1 - y0) * W
                var est = [Float](repeating: 0, count: n * 3), acc = est, wt = [Float](repeating: 0, count: n)
                for i in 0..<n { for c in 0..<3 { est[i * 3 + c] = lin[Int(st[(y0 * W + i) * 4 + c])] } }
                let q4 = s / 4
                for _ in 0..<iterations {
                    for i in acc.indices { acc[i] = 0 }
                    for i in wt.indices { wt[i] = 0 }
                    est.withUnsafeMutableBufferPointer { E in acc.withUnsafeMutableBufferPointer { A in wt.withUnsafeMutableBufferPointer { G in
                        for it in items { it.img.data.withUnsafeBufferPointer { px in
                            // 帧坐标 → 参考坐标（相似变换求逆）
                            let ca = cosf(it.m.angle) / it.m.scale, sa = sinf(it.m.angle) / it.m.scale
                            let lo = max(0, Int(Float(y0) / s + it.m.dy) - 8 - Int(abs(it.m.angle) * Float(w))), hi = min(h, Int(Float(y1) / s + it.m.dy) + 8 + Int(abs(it.m.angle) * Float(w)))
                            guard lo < hi else { return }
                            for y in lo..<hi { for x in 0..<w {
                                let u = Float(x) - cx - it.m.dx, v = Float(y) - cy - it.m.dy
                                let rx = cx + ca * u + sa * v, ry = cy - sa * u + ca * v
                                let X = (rx + 0.5) * s - 0.5, Y = (ry + 0.5) * s - 0.5 - Float(y0)
                                if X < s || Y < s || X > Float(W) - s - 2 || Y > Float(y1 - y0) - s - 2 { continue }
                                var k: Float = 1
                                if let g = it.g {
                                    k = 1 - smoothstep(0.02, 0.07, abs(g.sample((Float(x) + 0.5) * gk - 0.5, (Float(y) + 0.5) * gk - 0.5) - rg.sample((rx + 0.5) * gk - 0.5, (ry + 0.5) * gk - 0.5)))
                                    if k < 0.05 { continue }
                                }
                                var sim: (Float, Float, Float) = (0, 0, 0)
                                for j in 0..<4 {
                                    let sx = X + (j & 1 == 0 ? -q4 : q4), sy = Y + (j < 2 ? -q4 : q4), ix = Int(sx), iy = Int(sy), fx = sx - Float(ix), fy = sy - Float(iy)
                                    let a = iy * W + ix, w0 = (1 - fx) * (1 - fy), w1 = fx * (1 - fy), w2 = (1 - fx) * fy, w3 = fx * fy
                                    let p0 = a * 3, p1 = p0 + 3, p2 = (a + W) * 3, p3 = p2 + 3
                                    sim.0 += E[p0] * w0 + E[p1] * w1 + E[p2] * w2 + E[p3] * w3
                                    sim.1 += E[p0 + 1] * w0 + E[p1 + 1] * w1 + E[p2 + 1] * w2 + E[p3 + 1] * w3
                                    sim.2 += E[p0 + 2] * w0 + E[p1 + 2] * w1 + E[p2 + 2] * w2 + E[p3 + 2] * w3
                                }
                                let z = (y * w + x) * 4
                                let r = ((lin[Int(px[z])] - sim.0 * 0.25) * k, (lin[Int(px[z + 1])] - sim.1 * 0.25) * k, (lin[Int(px[z + 2])] - sim.2 * 0.25) * k)
                                for j in 0..<4 {
                                    let sx = X + (j & 1 == 0 ? -q4 : q4), sy = Y + (j < 2 ? -q4 : q4), ix = Int(sx), iy = Int(sy), fx = sx - Float(ix), fy = sy - Float(iy)
                                    let a = iy * W + ix
                                    @inline(__always) func put(_ p: Int, _ t: Float) { A[p * 3] += r.0 * t; A[p * 3 + 1] += r.1 * t; A[p * 3 + 2] += r.2 * t; G[p] += k * t }
                                    put(a, (1 - fx) * (1 - fy)); put(a + 1, fx * (1 - fy)); put(a + W, (1 - fx) * fy); put(a + W + 1, fx * fy)
                                }
                            } }
                        } }
                        for i in 0..<n where G[i] > 0.02 { for c in 0..<3 { E[i * 3 + c] = max(0, E[i * 3 + c] + 1.8 * A[i * 3 + c] / G[i]) } }
                    } } }
                }
                for y in (q * strip)..<min(H, (q + 1) * strip) { for x in 0..<W { let i = ((y - y0) * W + x) * 3, d = (y * W + x) * 4
                    for c in 0..<3 { o[d + c] = enc[Int(clamp(est[i + c], 0, 1) * steps + 0.5)] }
                } }
            } }
        } }
        return out
    }

    /// 补偿高斯核造成的轻微软化。幅度限制在邻域范围附近，不产生白边。
    static func sharpened(_ img: PixelImage, amount: Float) -> PixelImage {
        let w = img.width, h = img.height
        guard w > 4, h > 4 else { return img }
        var out = img
        img.data.withUnsafeBufferPointer { sp in out.data.withUnsafeMutableBufferPointer { dp in
            let s = SharedConstPointer(sp.baseAddress!), d = SharedPointer(dp.baseAddress!)
            parallelRows(h - 2) { rows in for yy in rows { let y = yy + 1; for x in 1..<(w - 1) {
                let i = (y * w + x) * 4
                for c in 0..<3 {
                    let v = Int(s[i + c]), l = Int(s[i - 4 + c]), r = Int(s[i + 4 + c]), u = Int(s[i - w * 4 + c]), b = Int(s[i + w * 4 + c])
                    let e = Float(4 * v - l - r - u - b) * 0.25
                    let lo = min(v, min(min(l, r), min(u, b))), hi = max(v, max(max(l, r), max(u, b))), m = max(2, (hi - lo) / 5)
                    // 小于噪声量级的起伏不放大
                    let g = smoothstep(0.6, 3, abs(e))
                    d[i + c] = UInt8(clamp(Float(v) + amount * e * g, Float(max(0, lo - m)), Float(min(255, hi + m))) + 0.5)
                }
            } } }
        } }
        return out
    }

    /// 两遍可分离的 Lanczos-3 放大。
    public static func lanczos(_ img: PixelImage, width W: Int, height H: Int) -> PixelImage {
        func table(_ n: Int, _ N: Int) -> (idx: [Int32], wt: [Float]) {
            var idx = [Int32](), wt = [Float]()
            let k = Double(n) / Double(N)
            for i in 0..<N {
                let c = (Double(i) + 0.5) * k - 0.5, f = Int(c.rounded(.down)) - 2
                var w6 = (0..<6).map { j -> Double in
                    let t = c - Double(f + j)
                    return abs(t) < 1e-8 ? 1 : abs(t) >= 3 ? 0 : 3 * sin(.pi * t) * sin(.pi * t / 3) / (.pi * .pi * t * t)
                }
                let s = w6.reduce(0, +); w6 = w6.map { $0 / s }
                for j in 0..<6 { idx.append(Int32(clamp(f + j, 0, n - 1))); wt.append(Float(w6[j])) }
            }
            return (idx, wt)
        }
        let w = img.width, h = img.height
        let tx = table(w, W), ty = table(h, H)
        var out = PixelImage(width: W, height: H)
        out.data.withUnsafeMutableBufferPointer { op in img.data.withUnsafeBufferPointer { sp in
            let o = SharedPointer(op.baseAddress!), s = SharedConstPointer(sp.baseAddress!)
            parallelRows(H, minRows: 8) { rows in
                // 横向结果按源行缓存，相邻输出行大多复用同样的 6 行
                var cache = [Int32: [Float]]()
                func row(_ y: Int32) -> [Float] {
                    if let c = cache[y] { return c }
                    var r = [Float](repeating: 0, count: W * 3)
                    let b = Int(y) * w
                    for x in 0..<W {
                        var v: (Float, Float, Float) = (0, 0, 0)
                        for j in 0..<6 { let z = (b + Int(tx.idx[x * 6 + j])) * 4, q = tx.wt[x * 6 + j]; v.0 += q * Float(s[z]); v.1 += q * Float(s[z + 1]); v.2 += q * Float(s[z + 2]) }
                        r[x * 3] = v.0; r[x * 3 + 1] = v.1; r[x * 3 + 2] = v.2
                    }
                    if cache.count > 9 { cache = cache.filter { $0.key >= y - 6 } }
                    cache[y] = r
                    return r
                }
                for y in rows {
                    let r = (0..<6).map { row(ty.idx[y * 6 + $0]) }, q = (0..<6).map { ty.wt[y * 6 + $0] }
                    for x in 0..<W { for c in 0..<3 {
                        let i = x * 3 + c
                        let v = q[0] * r[0][i] + q[1] * r[1][i] + q[2] * r[2][i] + q[3] * r[3][i] + q[4] * r[4][i] + q[5] * r[5][i]
                        o[(y * W + x) * 4 + c] = UInt8(clamp(v + 0.5, 0, 255))
                    } }
                }
            }
        } }
        return out
    }
}
