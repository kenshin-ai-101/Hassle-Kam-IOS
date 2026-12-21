import Foundation

/// 引导页的飘雪与底部积雪。数值取自参考项目 NoelSnowOverlayView：每秒 48 片、96 段积雪高度、
/// 随倾斜流动、手指划过会扫开。坐标单位为点，原点在左上。
public struct Snowfall: Sendable {
    public struct Flake: Sendable { public var x: Float = 0, y: Float = 0, size: Float = 0, alpha: Float = 1, rotation: Float = 0; public var crystal = -1
        var vx: Float = 0, vy: Float = 0, phase: Float = 0, sway: Float = 0, freq: Float = 1, spin: Float = 0, burst = false, active = false }
    public static let bins = 96
    private var all = [Flake](repeating: Flake(), count: 280), carry: Float = 0, tilt: Float = 0, seed: UInt64
    public private(set) var width: Float, height: Float, bank = [Float](repeating: 0, count: bins), back = [Float](repeating: 0, count: bins)
    public var flakes: [Flake] { all.filter(\.active) }
    public init(width: Float, height: Float, seed: UInt64 = 1225) { self.width = max(5, width); self.height = max(5, height); self.seed = seed | 1 }
    public mutating func resize(width w: Float, height h: Float) { if w > 4, h > 4 { width = w; height = h } }
    private mutating func rnd() -> Float { seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17; return Float(seed >> 40) / Float(1 << 24) }

    private mutating func spawn(x: Float? = nil, y: Float? = nil) -> Int? {
        guard let i = all.firstIndex(where: { !$0.active }) else { return nil }
        let crystal = rnd() < 0.25, d = rnd(); var f = Flake(); f.active = true
        f.x = x ?? -width * 0.14 + rnd() * width * 1.28; f.y = y ?? -10 - rnd() * 28
        f.vx = (rnd() - 0.5) * 14; f.vy = 44 + d * 64 + rnd() * 20
        if crystal { f.crystal = Int(rnd() * 2.999); f.size = 4.5 + d * 5.6; f.alpha = 0.62 + d * 0.38 } else { f.size = 1.1 + d * 2; f.alpha = 0.55 + d * 0.45 }
        f.phase = rnd() * 6.283; f.sway = 12 + rnd() * 18; f.freq = 1 + rnd() * 1.3; f.rotation = rnd() * 360; f.spin = (rnd() - 0.5) * 62
        all[i] = f; return i }

    /// 字落地时扬起的雪。
    public mutating func impact(x: Float, y: Float) {
        for k in 0..<122 { let big = k >= 92; guard let i = spawn(x: x, y: y) else { break }
            let s = (rnd() - 0.5) * 2; var f = all[i]; f.burst = true; f.x = x + s * width * (big ? 0.22 : 0.18); f.y = y - rnd() * (big ? 16 : 12)
            f.vx = s * ((big ? 150 : 180) + rnd() * (big ? 260 : 320)); f.vy = -((big ? 260 : 320) + rnd() * (big ? 380 : 460))
            f.size = big ? 5.4 + rnd() * 5.8 : 1.2 + rnd() * 2.1; f.crystal = big ? Int(rnd() * 2.999) : -1; f.alpha = 0.75 + rnd() * 0.25; all[i] = f }
        for i in 0..<Self.bins { let w = 0.75 + 0.25 * sinf(Float(i) / Float(Self.bins - 1) * .pi * 3 + 0.5); bank[i] = max(bank[i], 6.5 * w); back[i] = max(back[i], 4.8 * w) }
        deposit(x, 11) }

    private mutating func deposit(_ x: Float, _ amount: Float) {
        let cap = min(height * 0.3, 108), c = Int(clamp(x / width * Float(Self.bins - 1), 0, Float(Self.bins - 1)).rounded())
        for o in -2...2 where bank.indices.contains(c + o) { let w: Float = o == 0 ? 0.44 : abs(o) == 1 ? 0.22 : 0.06, d = 1 - clamp(bank[c + o] / cap, 0, 0.94)
            bank[c + o] = min(cap, bank[c + o] + amount * w * d); back[c + o] = min(cap * 0.88, back[c + o] + amount * w * 0.65 * d) } }

    /// 手指划过，把积雪扫开并扬起一些雪。
    public mutating func sweep(x: Float, y: Float, dx: Float, dy: Float) {
        let r: Float = 28, n = Float(Self.bins - 1), c = Int(clamp(x / width * n, 0, n).rounded()), span = max(2, Int((r / width * Float(Self.bins)).rounded())); var hit = false
        for i in max(0, c - span)...min(Self.bins - 1, c + span) { let d = abs(Float(i) / n * width - x); guard d <= r, bank[i] > 0.5, y >= height - bank[i] - r * 0.85 else { continue }
            let u = 1 - d / r, s = u * u * (3 - 2 * u), v = bank[i] * (1 - s) + min(max(0, height - y - r * 0.35), bank[i]) * s
            if v < bank[i] - 0.3 { hit = true; bank[i] = max(0, v); back[i] = min(back[i], bank[i] * 0.92) } }
        guard hit else { return }
        for _ in 0..<3 { guard let i = spawn(x: x + (rnd() - 0.5) * 14, y: y) else { return }
            var f = all[i]; f.burst = true; f.crystal = -1; f.size = 1.3 + rnd() * 1.6; f.alpha = 0.92; f.vx = clamp(dx * 6, -180, 180) + (rnd() - 0.5) * 110; f.vy = -(75 + rnd() * 95) + clamp(dy * 2, -80, 40); all[i] = f } }

    public mutating func step(_ step: Float, tilt target: Float = 0) {
        let dt = clamp(step, 0.004, 0.05); tilt += (clamp(target, -1, 1) - tilt) * min(1, dt * 7.2); let wind = tilt * 160
        carry += dt * 48; while carry >= 1 { carry -= 1; _ = spawn() }
        for i in all.indices where all[i].active { var f = all[i]
            if f.burst { let d = expf(-dt * 2.4); f.vx = f.vx * d + wind * dt * 0.8; f.vy = f.vy * d + 480 * dt; if f.vy > 42 { f.burst = false; f.vy = 48 + rnd() * 48 } }
            else { f.phase += f.freq * dt; f.vx += (wind + cosf(f.phase) * f.sway - f.vx) * min(1, dt * 3.8) }
            f.x += f.vx * dt; f.y += f.vy * dt; f.rotation += f.spin * dt
            if f.x < -width * 0.16 { f.x += width * 1.32 } else if f.x > width * 1.16 { f.x -= width * 1.32 }
            if !f.burst, f.y >= height - bank[Int(clamp(f.x / width * Float(Self.bins - 1), 0, Float(Self.bins - 1)).rounded())] * 0.88 { deposit(f.x, f.crystal >= 0 ? 2.55 : 1.45); f.active = false }
            if f.y > height + 16 { f.active = false }
            all[i] = f }
        relax(&bank, dt, 5.2, tilt * 2.2, 0.5, min(height * 0.3, 108)); relax(&back, dt, 5.2 * 0.78, tilt * 1.7, 0.35, min(height * 0.3, 108) * 0.9) }

    private func relax(_ h: inout [Float], _ dt: Float, _ slope: Float, _ drive: Float, _ k: Float, _ cap: Float) {
        let rate = min(0.32, (2.4 + abs(tilt) * 4.5) * dt); var t = h
        for i in 0..<h.count - 1 { let d = h[i] - h[i + 1] + drive, e = d > slope ? d - slope : d < -slope ? d + slope : 0
            if e != 0 { let f = clamp(e * rate * k, -h[i + 1] * 0.42, h[i] * 0.42); t[i] -= f; t[i + 1] += f } }
        h = t.map { clamp($0, 0, cap) } }
}
