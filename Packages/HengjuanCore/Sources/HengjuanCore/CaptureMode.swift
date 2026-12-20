import Foundation

public enum CaptureMode: String, Codable, CaseIterable, Sendable {
    case standard   // 普通：系统最高质量处理
    case fast       // 快拍：速度优先
    case clean      // 精合：多帧降噪
    case rawClean   // 精合 RAW：传感器数据合成
    case ultra      // 亿像素：多帧超分与插值放大
    case hdr        // 宽容：包围曝光合成
    case night      // 夜景
    case trail      // 光轨
    case live       // 实况
    case double     // 双重曝光
    case pano       // 横扫拼接

    public var title: String {
        switch self {
        case .standard: return "普通"
        case .fast: return "快拍"
        case .clean: return "精合"
        case .rawClean: return "精合 RAW"
        case .ultra: return "亿像素"
        case .hdr: return "宽容"
        case .night: return "夜景"
        case .trail: return "光轨"
        case .live: return "实况"
        case .double: return "双曝"
        case .pano: return "横扫"
        }
    }

    public var detail: String {
        switch self {
        case .standard: return "系统最高画质，适合大多数场景"
        case .fast: return "按下即拍，可以连按"
        case .clean: return "连拍 6 张对齐合成，画面更干净"
        case .rawClean: return "用 6 张传感器原始数据合成，并附带一张 DNG"
        case .ultra: return "输出最高约 1 亿像素。2 倍以上为插值，适合大幅打印"
        case .hdr: return "三档曝光合成，保住灯和窗外"
        case .night: return "持续曝光数秒并对齐叠加，手持可用"
        case .trail: return "记录光的轨迹，需要三脚架"
        case .live: return "照片附带约 3 秒动态"
        case .double: return "两次拍摄叠在同一张底片上"
        case .pano: return "横向扫过场景，拼成 65:24 长卷"
        }
    }

    /// RAW 只随单张拍摄保存；合成类模式本身已不是原始数据。
    public var allowsRAW: Bool { self == .standard || self == .fast }
    /// 双曝的两张要分别处理再叠加，实况的静帧要和视频同画幅，横扫只在长卷机身有意义。
    public var usesTimedExposure: Bool { self == .night || self == .trail }
    public func isAvailable(on body: CameraBody) -> Bool { self != .pano || body == .scroll }
}

/// 定时曝光的逐帧参数。
public struct ExposurePlan: Equatable, Sendable {
    public var seconds: Double      // 单帧曝光时间
    public var iso: Float
    public var expectedFrames: Int

    public struct Limits: Sendable {
        public var minISO, maxISO: Float
        public var minSeconds, maxSeconds: Double
        public init(minISO: Float, maxISO: Float, minSeconds: Double, maxSeconds: Double) {
            self.minISO = minISO; self.maxISO = maxISO; self.minSeconds = minSeconds; self.maxSeconds = maxSeconds
        }
    }

    /// 夜景：单帧内的抖动无法靠合成修复，所以手持压短快门、用 ISO 和帧数补光；架稳后才拉长。
    public static func night(total: Double, meteredSeconds: Double, meteredISO: Float, steady: Bool, limits l: Limits) -> ExposurePlan {
        let boost = 1.6
        let target = meteredSeconds * Double(meteredISO) * boost
        let cap = min(steady ? 0.33 : 1.0 / 24, l.maxSeconds)
        let t = clamp(min(cap, target / Double(max(l.minISO, 1))), l.minSeconds, cap)     // 不太暗时 ISO 已到底，只能缩短快门
        let iso = clamp(Float(target / t), l.minISO, l.maxISO)
        return ExposurePlan(seconds: t, iso: iso, expectedFrames: frames(total: total, each: t))
    }

    /// 光轨：总亮度保持测光值，尽量拉长单帧、降低 ISO，帧间空隙越少轨迹越连贯。
    public static func trail(total: Double, meteredSeconds: Double, meteredISO: Float, limits l: Limits) -> ExposurePlan {
        let product = meteredSeconds * Double(meteredISO)
        let longest = min(1.0, l.maxSeconds)
        let t = clamp(product / Double(max(l.minISO, 1)), l.minSeconds, longest)
        let iso = clamp(Float(product / t), l.minISO, l.maxISO)
        return ExposurePlan(seconds: t, iso: iso, expectedFrames: frames(total: total, each: t))
    }

    /// 每张照片除曝光外还有约 0.25 秒的读出与交付开销。
    private static func frames(total: Double, each: Double) -> Int { max(2, Int(total / (each + 0.25))) }
}
