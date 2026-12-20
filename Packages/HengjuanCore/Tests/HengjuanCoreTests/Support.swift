import Foundation
@testable import HengjuanCore

struct RNG: RandomNumberGenerator {
    var s: UInt64
    init(_ seed: UInt64) { s = seed &* 0x9E3779B97F4A7C15 | 1 }
    mutating func next() -> UInt64 { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return s }
    mutating func gauss() -> Float {
        let a = Float.random(in: 1e-6...1, using: &self), b = Float.random(in: 0...1, using: &self)
        return (-2 * logf(a)).squareRoot() * cosf(2 * .pi * b)
    }
}

/// 连续函数定义的场景，可以在任意亚像素位置取样，所以对齐误差有真值可比。返回线性光。
struct Scene {
    var blobs: [(Float, Float, Float, SIMD3<Float>)] = []
    init(seed: UInt64, span: Float = 1600, count: Int = 900) {
        var r = RNG(seed)
        for _ in 0..<count {
            let c = SIMD3<Float>(Float.random(in: -0.3...0.45, using: &r), Float.random(in: -0.3...0.45, using: &r), Float.random(in: -0.3...0.45, using: &r))
            blobs.append((Float.random(in: -span...span, using: &r), Float.random(in: -500...500, using: &r), Float.random(in: 3...26, using: &r), c))
        }
    }
    /// f 把像素坐标映射到场景坐标。
    func render(_ w: Int, _ h: Int, exposure: Float = 1, noise: Float = 0, seed: UInt64 = 1, _ f: (Float, Float) -> (Float, Float)) -> PixelImage {
        var acc = [SIMD3<Float>](repeating: SIMD3(repeating: 0.22), count: w * h)
        // 先求每个像素的场景坐标，再逐斑点叠加到包围盒内
        var xs = [Float](repeating: 0, count: w * h), ys = xs
        for y in 0..<h { for x in 0..<w { let p = f(Float(x), Float(y)); xs[y * w + x] = p.0; ys[y * w + x] = p.1 } }
        // 局部近似仿射：用网格定位斑点所在像素范围
        let cell = 32
        var grid: [Int: [Int]] = [:]
        for (i, b) in blobs.enumerated() {
            let r = b.2 * 3
            for gy in Int(floorf((b.1 - r) / Float(cell)))...Int(floorf((b.1 + r) / Float(cell))) {
                for gx in Int(floorf((b.0 - r) / Float(cell)))...Int(floorf((b.0 + r) / Float(cell))) { grid[gy * 100_000 + gx, default: []].append(i) }
            }
        }
        for i in 0..<(w * h) {
            let X = xs[i], Y = ys[i]
            for k in grid[Int(floorf(Y / Float(cell))) * 100_000 + Int(floorf(X / Float(cell)))] ?? [] {
                let b = blobs[k], d = ((X - b.0) * (X - b.0) + (Y - b.1) * (Y - b.1)) / (2 * b.2 * b.2)
                if d < 4.5 { acc[i] += b.3 * expf(-d) }
            }
        }
        var rng = RNG(seed + 99)
        var out = PixelImage(width: w, height: h)
        for i in 0..<(w * h) { for c in 0..<3 {
            var v = max(0.002, acc[i][c]) * exposure
            if noise > 0 { v += noise * rng.gauss() * (max(v, 0.01)).squareRoot() }
            out.data[i * 4 + c] = UInt8(clamp(Transfer.toEncoded(clamp(v, 0, 1)) * 255 + 0.5, 0, 255))
        } }
        return out
    }
}

func rms(_ a: PixelImage, _ b: PixelImage, inset: Int = 0) -> Float {
    var s: Float = 0, n: Float = 0
    for y in inset..<(a.height - inset) { for x in inset..<(a.width - inset) {
        let p = a[x, y], q = b[x, y]
        for d in [Float(p.r) - Float(q.r), Float(p.g) - Float(q.g), Float(p.b) - Float(q.b)] { s += d * d; n += 1 }
    } }
    return (s / n).squareRoot()
}

func mean(_ a: PixelImage, _ xr: Range<Int>, _ yr: Range<Int>) -> Float {
    var s: Float = 0, n: Float = 0
    for y in yr { for x in xr { let p = a[x, y]; s += Float(p.r) + Float(p.g) + Float(p.b); n += 3 } }
    return s / n
}
