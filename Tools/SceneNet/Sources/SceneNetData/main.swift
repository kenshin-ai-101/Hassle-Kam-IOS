// 合成场景 → 特征与真值。用法：SceneNetData 数量 种子 输出文件
// 每个样本：30 个特征 + 3 个真值（色温、色调、曝光校正），Float32 小端。
import Foundation
import HengjuanCore

let args = CommandLine.arguments
let count = Int(args[1])!, seed = UInt64(args[2])!, path = args[3]

struct RNG {
    var s: UInt64
    init(_ x: UInt64) { s = (x &+ 1) &* 0x9E3779B97F4A7C15 | 1; for _ in 0..<8 { _ = u() } }
    mutating func u() -> Float { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return Float(s >> 40) / Float(1 << 24) }
    mutating func r(_ a: Float, _ b: Float) -> Float { a + (b - a) * u() }
    mutating func g() -> Float { (-2 * logf(max(u(), 1e-7))).squareRoot() * cosf(2 * .pi * u()) }
}

/// 物体反射率的几种来源：中性墙面、植物、皮肤与木头、天空、鲜艳物体。（明度, a, b）
func reflectance(_ kind: Int, _ q: inout RNG) -> (Float, Float, Float) {
    func lch(_ l: Float, _ c: Float, _ h: Float) -> (Float, Float, Float) { (l, c * cosf(h * .pi / 180), c * sinf(h * .pi / 180)) }
    switch kind {
    case 0: return (q.r(0.15, 0.97), q.g() * 0.006, q.g() * 0.009 + 0.004)
    case 1: return lch(q.r(0.3, 0.7), q.r(0.04, 0.16), q.r(112, 148))
    case 2: return lch(q.r(0.35, 0.82), q.r(0.03, 0.12), q.r(38, 78))
    case 3: return lch(q.r(0.6, 0.9), q.r(0.02, 0.13), q.r(222, 258))
    default: return lch(q.r(0.3, 0.8), q.r(0.10, 0.24), q.r(0, 360))
    }
}

func sample(_ q: inout RNG) -> (PixelImage, SceneJudgement) {
    let w = 64, h = 48
    // 场景类型决定各类物体的面积比例；允许某一种颜色占满画面，这正是“灰度世界”假设失效的情形
    var mix = (0..<5).map { _ in powf(q.u(), 3) + 0.01 }
    mix[0] += q.r(0, 0.8); mix[4] *= 0.35
    let total = mix.reduce(0, +)
    let key = q.u() < 0.2 ? q.r(0.08, 0.35) : q.r(0.6, 1.1)        // 夜景、剪影本来就该暗

    // 光源：相机自动白平衡后的残余偏色，沿黑体轨迹为主，偶有绿/品偏移
    let temp = q.g() * 0.55, tint = q.g() * 0.22 + (q.u() < 0.12 ? q.r(-0.6, 0.2) : 0)
    let ev = q.u() < 0.5 ? q.g() * 0.18 : q.g() * 0.5
    // 偏色是校正量的反向
    let cr = powf(2, -(0.30 * temp + 0.08 * tint)), cg = powf(2, 0.14 * tint), cb = powf(2, 0.34 * temp - 0.08 * tint)
    let y = 0.2290 * cr + 0.6917 * cg + 0.0793 * cb
    let cast = (cr / y, cg / y, cb / y)

    var px = [SIMD3<Float>](repeating: .zero, count: w * h)
    func pick() -> Int { var t = q.u() * total; for (i, m) in mix.enumerated() { t -= m; if t <= 0 { return i } }; return 0 }
    let bg = pick(), c0 = reflectance(bg, &q)
    func lin(_ c: (Float, Float, Float)) -> SIMD3<Float> { let l = Oklab.toLinearP3(c.0, c.1, c.2); return SIMD3(max(0, l.0), max(0, l.1), max(0, l.2)) }
    let base = lin(c0)
    for i in px.indices { px[i] = base }
    for _ in 0..<Int(q.r(10, 46)) {
        let v = lin(reflectance(pick(), &q)), x0 = Int(q.r(-8, 60)), y0 = Int(q.r(-6, 44)), rw = Int(q.r(3, 30)), rh = Int(q.r(3, 24)), shade = q.r(0.35, 1.15)
        for yy in max(0, y0)..<max(max(0, y0), min(h, y0 + rh)) { for xx in max(0, x0)..<min(w, max(max(0, x0), x0 + rw)) { px[yy * w + xx] = v * shade } }
    }
    let gx = q.r(-0.5, 0.5), gy = q.r(-0.5, 0.5), e = powf(2, -ev) * key
    var img = PixelImage(width: w, height: h)
    for yy in 0..<h { for xx in 0..<w {
        var v = px[yy * w + xx] * (1 + gx * (Float(xx) / 32 - 1) + gy * (Float(yy) / 24 - 1)) * e
        v = SIMD3(v.x * cast.0, v.y * cast.1, v.z * cast.2)
        func enc(_ a: Float) -> UInt8 {
            let a = a + q.g() * 0.006 * (max(a, 0.01)).squareRoot()
            let s = a < 0.8 ? a : 0.8 + 0.2 * (1 - expf(-(a - 0.8) / 0.2))      // 相机的高光肩部
            return UInt8(max(0, min(255, Transfer.toEncoded(max(0, s)) * 255 + 0.5)))
        }
        img[xx, yy] = (enc(v.x), enc(v.y), enc(v.z))
    } }
    return (img, SceneJudgement(temperature: temp, tint: tint, exposure: ev))
}

let width = SceneFeatures.count + 3
var out = [Float](repeating: 0, count: count * width)
out.withUnsafeMutableBufferPointer { buf in
    let p = SharedPointer(buf.baseAddress!)
    parallelRows(count) { rows in for i in rows {
        var q = RNG(seed &* 1_000_003 &+ UInt64(i))
        let (img, t) = sample(&q)
        let f = SceneFeatures.extract(img) + [t.temperature, t.tint, t.exposure]
        for (k, v) in f.enumerated() { p[i * width + k] = v }
    } }
}
try out.withUnsafeBytes { Data($0) }.write(to: URL(fileURLWithPath: path))
