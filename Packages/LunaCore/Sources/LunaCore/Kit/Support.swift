import Foundation

@inlinable public func clamp<T: Comparable>(_ v: T, _ lo: T, _ hi: T) -> T { min(max(v, lo), hi) }

/// 机身。与参考项目的 Body 对应：XPAN 为 65:24，X2D II 为 4:3 或 16:9。
public enum CameraBody: String, Codable, CaseIterable, Sendable { case xpan, x2d
    public var name: String { self == .xpan ? "XPAN" : "X2D II" } }

public enum FrameFormat: String, Codable, CaseIterable, Sendable { case pano65x24, classic4x3, cine16x9
    public var ratio: Double { switch self { case .pano65x24: return 65.0 / 24.0; case .classic4x3: return 4.0 / 3.0; case .cine16x9: return 16.0 / 9.0 } }
    public var label: String { switch self { case .pano65x24: return "65:24"; case .classic4x3: return "4:3"; case .cine16x9: return "16:9" } } }

public struct CropRect: Equatable, Sendable { public var x, y, width, height: Int
    /// 居中裁切。竖图用画幅的倒数，长边沿原图长边。宽高取偶数。
    public static func centered(imageWidth w: Int, imageHeight h: Int, format: FrameFormat) -> CropRect {
        let ratio = w >= h ? format.ratio : 1 / format.ratio
        var cw = Double(w), ch = cw / ratio
        if ch > Double(h) { ch = Double(h); cw = ch * ratio }
        let iw = max(2, Int(cw + 1e-6) / 2 * 2), ih = max(2, Int(ch + 1e-6) / 2 * 2)
        return CropRect(x: (w - iw) / 2, y: (h - ih) / 2, width: iw, height: ih)
    } }

public enum LensMath {
    /// 原版用 35mm 画幅宽度换算：半宽 18mm / tan(水平视角一半)。主摄大约落在 24mm。
    public static func equivalentFocal(horizontalFOVDegrees fov: Double) -> Double { let t = tan(fov * .pi / 360); return t > 0 ? 18.0 / t : 0 }
    public static func displayRatio(fov: Double, wideFOV: Double) -> Double {
        let raw = tan(wideFOV * .pi / 360) / tan(fov * .pi / 360)
        for nice in [0.5, 1, 2, 2.5, 3, 4, 5, 8] where abs(raw - nice) / nice < 0.12 { return nice }
        return (raw * 10).rounded() / 10 }
    public static func label(_ ratio: Double) -> String { let r = (ratio * 10).rounded() / 10; return r == r.rounded() ? String(Int(r)) : String(format: "%.1f", r) } }

public enum HorizonMath {
    /// 横持时的左右倾角，水平为 0，顺时针为正。
    public static func roll(gx: Double, gy: Double, flipped: Bool) -> Float { var a = atan2(gy, flipped ? gx : -gx) * 180 / .pi; if flipped { a = -a }; a = -a; if a > 180 { a -= 360 }; if a < -180 { a += 360 }; return Float(a) }
    public static func pitch(gz: Double) -> Float { Float(asin(clamp(gz, -1, 1)) * 180 / .pi) } }

public struct ExposureLimits: Sendable { public var minISO, maxISO: Float; public var minSeconds, maxSeconds: Double
    public init(minISO: Float, maxISO: Float, minSeconds: Double, maxSeconds: Double) { self.minISO = minISO; self.maxISO = maxISO; self.minSeconds = minSeconds; self.maxSeconds = maxSeconds } }

/// 拍摄参数规则，数值取自参考项目 CameraController。
public enum CapturePlan {
    public static let longExposureMaxSeconds = 60, nightSteps = [3, 5, 8, 10], panoFrames = 5
    public static func multiFrames(x2d: Bool, up: Bool, raw: Bool) -> Int { x2d ? (up ? 5 : 4) : up ? (raw ? 6 : 9) : 5 }
    public static func normalFrames(x2d: Bool, iso: Int) -> Int { x2d ? 3 : iso >= 1000 ? 4 : 3 }
    public static func hdrBaseFrames(iso: Int) -> Int { iso >= 600 ? 4 : iso >= 180 ? 3 : 2 }
    /// 弱光合成的单帧曝光：手持不超过 1/30 秒，架稳不超过 0.3 秒。
    public static func night(meteredSeconds t: Double, iso: Double, boost: Double, steady: Bool, limits l: ExposureLimits) -> (seconds: Double, iso: Float) {
        let cap = min(steady ? 0.3 : 0.033, l.maxSeconds), lo = max(l.minSeconds, 0.005)
        let s = min(max(lo, min(cap, t * boost * 3)), l.maxSeconds)
        return (s, Float(clamp(t * iso * boost / s, Double(l.minISO), Double(l.maxISO)))) }
    /// 长曝光（光轨）的单帧曝光：尽量用低 ISO，最长 0.5 秒。
    public static func longExposure(meteredSeconds t: Double, iso: Double, limits l: ExposureLimits) -> (seconds: Double, iso: Float) {
        let s = clamp(max(t, min(t * iso / max(Double(l.minISO), 50), min(0.5, l.maxSeconds))), l.minSeconds, l.maxSeconds)
        return (s, Float(clamp(t * iso / s, Double(l.minISO), Double(l.maxISO)))) }
    /// 由取景画面的平均亮度决定弱光模式提亮多少。
    public static func nightBoost(_ b: Bitmap) -> Double {
        let w = b.width, h = b.height, sx = max(1, w / 48), sy = max(1, h / 18); var sum = 0.0, n = 0, y = sy / 2
        while y < h { var x = sx / 2; while x < w { let c = b.getPixel(x, y); let l = (0.299 * Double((c >> 16) & 255) + 0.587 * Double((c >> 8) & 255) + 0.114 * Double(c & 255)) / 255; sum += Foundation.pow(l, 2.2); n += 1; x += sx }; y += sy }
        return clamp(0.20 / max(n > 0 ? sum / Double(n) : 0.05, 0.0001), 1, 16) }
    /// 全景扫过的角度。
    public static func panoSweep(horizontalFOV f: Double) -> Double { clamp(f * 0.88, 32, 54) }
}

public enum ShotText {
    public static func shutter(_ s: Double) -> String { s > 0 && s < 1 ? "1/\(Int((1 / s).rounded()))" : String(format: "%.1fs", s) }
    public static func aperture(_ a: Double) -> String { a > 0 ? String(format: "f/%.1f", a) : "—" } }
