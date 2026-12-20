import Foundation

/// 两套机身。长卷 = 65:24 宽画幅，册页 = 4:3 / 16:9。
public enum CameraBody: String, Codable, CaseIterable, Sendable {
    case scroll   // 长卷
    case folio    // 册页

    public var title: String { self == .scroll ? "长卷" : "册页" }
}

public enum FrameFormat: String, Codable, CaseIterable, Sendable {
    case pano65x24, classic4x3, cine16x9

    /// 横持时的 宽 / 高。
    public var ratio: Double {
        switch self {
        case .pano65x24: return 65.0 / 24.0
        case .classic4x3: return 4.0 / 3.0
        case .cine16x9: return 16.0 / 9.0
        }
    }
    public var label: String {
        switch self {
        case .pano65x24: return "65:24"
        case .classic4x3: return "4:3"
        case .cine16x9: return "16:9"
        }
    }
    public static func formats(for body: CameraBody) -> [FrameFormat] {
        body == .scroll ? [.pano65x24] : [.classic4x3, .cine16x9]
    }
}

public struct CropRect: Equatable, Sendable {
    public var x, y, width, height: Int
    public init(x: Int, y: Int, width: Int, height: Int) { self.x = x; self.y = y; self.width = width; self.height = height }

    /// 居中裁出指定画幅。竖图自动用画幅的倒数，长边始终沿着原图长边。宽高取偶数，便于视频编码。
    public static func centered(imageWidth w: Int, imageHeight h: Int, format: FrameFormat) -> CropRect {
        let landscape = w >= h
        let ratio = landscape ? format.ratio : 1 / format.ratio
        var cw = Double(w), ch = cw / ratio
        if ch > Double(h) { ch = Double(h); cw = ch * ratio }
        let iw = max(2, Int(cw + 1e-6) / 2 * 2), ih = max(2, Int(ch + 1e-6) / 2 * 2)
        return CropRect(x: (w - iw) / 2, y: (h - ih) / 2, width: iw, height: ih)
    }
}

public enum LensMath {
    /// 由 4:3 传感器的水平视场角算等效 35mm 焦距（按对角线折算，与厂商标称口径一致）。
    public static func equivalentFocal(horizontalFOVDegrees fov: Double) -> Double {
        let t = tan(fov * .pi / 360)
        guard t > 0 else { return 0 }
        return 43.27 / 2 / (t * 1.25)   // 4:3 的对角线 = 水平边 × 1.25
    }

    /// 镜头相对主摄的倍率，取到一位小数并贴近厂商常用刻度。
    public static func displayRatio(fov: Double, wideFOV: Double) -> Double {
        let raw = tan(wideFOV * .pi / 360) / tan(fov * .pi / 360)
        for nice in [0.5, 1, 2, 2.5, 3, 4, 5, 8] where abs(raw - nice) / nice < 0.12 { return nice }
        return (raw * 10).rounded() / 10
    }

    public static func label(_ ratio: Double) -> String {
        let r = (ratio * 10).rounded() / 10
        return r == r.rounded() ? String(Int(r)) : String(format: "%.1f", r)
    }
}
