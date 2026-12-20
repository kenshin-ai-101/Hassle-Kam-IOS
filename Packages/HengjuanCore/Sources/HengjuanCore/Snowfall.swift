import Foundation

/// 飘雪的物理部分：近大远小、随手机倾斜飘移、手指划过会被吹开。坐标以点计，左上原点。
public struct Snowfall: Sendable {
    public struct Flake: Sendable {
        public var x, y, vx, vy: Float
        public var depth: Float      // 0 远 … 1 近
        public var spin, angle: Float
        public var radius: Float { 1.2 + 3.6 * depth * depth }
        public var opacity: Float { 0.30 + 0.60 * depth }
    }
    public private(set) var flakes: [Flake] = []
    public private(set) var width: Float, height: Float
    private var seed: UInt64

    public init(width: Float, height: Float, count: Int, seed: UInt64 = 1225) {
        self.width = max(1, width); self.height = max(1, height); self.seed = seed | 1
        flakes = (0..<max(0, count)).map { _ in spawn(anywhere: true) }
    }
    private mutating func rnd() -> Float { seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17; return Float(seed >> 40) / Float(1 << 24) }
    private mutating func spawn(anywhere: Bool) -> Flake {
        let d = rnd()
        return Flake(x: rnd() * width, y: anywhere ? rnd() * height : -8, vx: 0, vy: 18 + 46 * d, depth: d, spin: rnd() * 2 - 1, angle: rnd() * 6.28)
    }
    public mutating func resize(width w: Float, height h: Float) {
        guard w > 1, h > 1, w != width || h != height else { return }
        for i in flakes.indices { flakes[i].x *= w / width; flakes[i].y *= h / height }
        width = w; height = h
    }

    /// `tilt` 为画面倾斜角（度），`touch` 为手指位置。
    public mutating func step(_ dt: Float, time: Float, tilt: Float = 0, touch: SIMD2<Float>? = nil) {
        let dt = clamp(dt, 0, 0.05), wind = clamp(tilt, -40, 40) * 1.4
        for i in flakes.indices {
            var f = flakes[i]
            let fall = 18 + 46 * f.depth, sway = sinf(time * 0.8 + f.angle) * 9
            f.vx += ((wind + sway) * (0.4 + f.depth) - f.vx) * min(1, dt * 1.6)
            f.vy += (fall - f.vy) * min(1, dt * 1.6)
            if let t = touch {
                let dx = f.x - t.x, dy = f.y - t.y, d2 = dx * dx + dy * dy
                if d2 < 8100 { let d = max(6, d2.squareRoot()), k = (1 - d / 90) * 900 * dt; f.vx += dx / d * k; f.vy += dy / d * k }
            }
            f.x += f.vx * dt; f.y += f.vy * dt; f.angle += f.spin * dt
            if f.x < -10 { f.x += width + 20 } else if f.x > width + 10 { f.x -= width + 20 }
            if f.y > height + 10 { f = spawn(anywhere: false) } else if f.y < -60 { f.y = -10; f.vy = 0 }
            flakes[i] = f
        }
    }
}

/// 节日主题的启用规则。
public enum HolidayTheme: String, Codable, CaseIterable, Sendable {
    case auto, on, off
    public var label: String { switch self { case .auto: return "应季开启"; case .on: return "始终开启"; case .off: return "关闭" } }
    /// 应季指 12 月 10 日到次年 1 月 2 日。
    public func isActive(on date: Date, calendar: Calendar = Calendar(identifier: .gregorian)) -> Bool {
        switch self {
        case .on: return true
        case .off: return false
        case .auto:
            let c = calendar.dateComponents([.month, .day], from: date), m = c.month ?? 0, d = c.day ?? 0
            return (m == 12 && d >= 10) || (m == 1 && d <= 2)
        }
    }
}
