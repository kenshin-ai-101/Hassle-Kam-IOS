import Foundation

/// 相框和预览里显示的拍摄参数。
public struct ShotInfo: Codable, Equatable, Sendable {
    public var device: String
    public var focal35: Int
    public var aperture: Double
    public var seconds: Double
    public var iso: Int
    public var date: Date

    public init(device: String, focal35: Int, aperture: Double, seconds: Double, iso: Int, date: Date) {
        self.device = device; self.focal35 = focal35; self.aperture = aperture; self.seconds = seconds; self.iso = iso; self.date = date
    }

    public static func shutterText(_ s: Double) -> String {
        guard s > 0 else { return "–" }
        if s >= 0.3 { let r = (s * 10).rounded() / 10; return r == r.rounded() ? "\(Int(r))s" : String(format: "%.1fs", r) }
        return "1/\(niceDenominator(1 / s))"
    }
    /// 1/59.7 这类实测值贴到常见快门刻度，读起来更像相机。
    private static func niceDenominator(_ d: Double) -> Int {
        let stops = [4, 5, 6, 8, 10, 13, 15, 20, 25, 30, 40, 50, 60, 80, 100, 125, 160, 200, 250, 320, 400, 500, 640, 800, 1000, 1250, 1600, 2000, 2500, 3200, 4000, 5000, 6400, 8000, 10000, 12500, 16000, 20000]
        let best = stops.min { abs(log(Double($0) / d)) < abs(log(Double($1) / d)) }!
        return abs(log(Double(best) / d)) < 0.12 ? best : Int(d.rounded())
    }
    public static func apertureText(_ f: Double) -> String { String(format: "f/%.1f", f).replacingOccurrences(of: ".0", with: "") }

    public var parameters: String {
        "\(focal35)mm  \(Self.apertureText(aperture))  \(Self.shutterText(seconds))  ISO \(iso)"
    }
    public var dateText: String {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d.%02d.%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

/// 由重力方向推算画面倾斜。分量来自 CoreMotion 的 gravity（设备坐标系）。
public enum HorizonMath {
    /// 返回画面中地平线的角度（度），右端偏低为正。`flipped` 表示界面处于另一侧横屏。
    public static func roll(gx: Double, gy: Double, flipped: Bool) -> Float {
        let right = flipped ? gy : -gy, down = flipped ? gx : -gx
        return Float(-atan2(right, down) * 180 / .pi)
    }
    /// 镜头俯仰（度），仰为正。后摄朝向设备 -z。
    public static func pitch(gz: Double) -> Float { Float(asin(clamp(gz, -1, 1)) * 180 / .pi) }
}

public enum FilmGrain {
    /// 可平铺的单通道颗粒，均值 0.5。大小两种尺度叠加，避免像电子噪声那样均匀。
    public static func tile(size n: Int, seed: UInt64 = 20260101) -> [UInt8] {
        var s = seed | 1
        func next() -> Float { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return Float(s >> 40) / Float(1 << 24) }
        func gauss() -> Float { (-2 * logf(max(next(), 1e-7))).squareRoot() * cosf(2 * .pi * next()) }
        var fine = [Float](repeating: 0, count: n * n), out = fine
        for i in fine.indices { fine[i] = gauss() }
        for y in 0..<n { for x in 0..<n {
            func at(_ dx: Int, _ dy: Int) -> Float { fine[((y + dy + n) % n) * n + (x + dx + n) % n] }
            let cross = at(-1, 0) + at(1, 0) + at(0, -1) + at(0, 1), diag = at(-1, -1) + at(1, 1) + at(-1, 1) + at(1, -1)
            out[y * n + x] = at(0, 0) * 0.55 + cross * 0.30 + diag * 0.14
        } }
        let m = out.reduce(0, +) / Float(n * n)
        let sd = (out.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Float(n * n)).squareRoot()
        return out.map { UInt8(clamp(127.5 + ($0 - m) / sd * 40, 0, 255)) }
    }
}
