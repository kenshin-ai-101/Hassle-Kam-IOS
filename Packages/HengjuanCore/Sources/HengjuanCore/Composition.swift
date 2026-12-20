import Foundation

/// 构图助手的判断部分。输入来自 Vision 的检测框，坐标均为画幅内 0…1、左上原点。
public struct CompositionInput: Sendable {
    public var subject: SubjectBox?
    public var horizonDegrees: Float?
    public var scene: SceneStats
    public var format: FrameFormat
    public var maxZoomFactor: Float      // 还能再放大多少倍而不明显损失画质

    public init(subject: SubjectBox?, horizonDegrees: Float?, scene: SceneStats, format: FrameFormat, maxZoomFactor: Float) {
        self.subject = subject; self.horizonDegrees = horizonDegrees; self.scene = scene; self.format = format; self.maxZoomFactor = maxZoomFactor
    }
}

public struct SubjectBox: Equatable, Sendable {
    public var x, y, width, height: Float
    public var isFace: Bool
    public init(x: Float, y: Float, width: Float, height: Float, isFace: Bool = false) {
        self.x = x; self.y = y; self.width = width; self.height = height; self.isFace = isFace
    }
    public var midX: Float { x + width / 2 }
    public var midY: Float { y + height / 2 }
}

public struct CompositionAdvice: Equatable, Sendable {
    public enum Move: Equatable, Sendable { case hold, pan(left: Bool), tilt(up: Bool), level(clockwise: Bool), zoom(Float), stepBack }
    public var move: Move
    public var text: String
    /// 主体应当落在的位置，供取景框画目标点。
    public var target: SIMD2<Float>?
    public var styleID: String

    public static func make(_ i: CompositionInput) -> CompositionAdvice {
        let style = suggestStyle(i.scene, face: i.subject?.isFace ?? false)
        if let t = i.horizonDegrees, abs(t) > 1.5, abs(t) < 20 {
            // 画面里地平线右低（正角）说明手机向左倾，需要顺时针扶正
            return .init(move: .level(clockwise: t > 0), text: t > 0 ? "顺时针扶正一点" : "逆时针扶正一点", target: nil, styleID: style)
        }
        guard let s = i.subject else {
            return .init(move: .hold, text: "没有明显主体，可以留白", target: nil, styleID: style)
        }
        // 宽画幅的主体放在四分线更舒展，普通画幅用三分线；居中误差很小时尊重居中构图。
        let anchors: [Float] = i.format == .pano65x24 ? [0.25, 0.5, 0.75] : [0.3333, 0.5, 0.6667]
        let tx = anchors.min { abs($0 - s.midX) < abs($1 - s.midX) }!
        let ty: Float = s.isFace ? 0.40 : 0.52
        let target = SIMD2(tx, ty)

        let size = max(s.width, s.height)
        if size > 0.92 { return .init(move: .stepBack, text: "主体太满，退后一步", target: target, styleID: style) }
        let dx = s.midX - tx, dy = s.midY - ty
        if abs(dx) > 0.055 {
            // 主体偏右：镜头向右转，主体就会左移
            let right = dx > 0
            return .init(move: .pan(left: !right), text: right ? "镜头向右一点" : "镜头向左一点", target: target, styleID: style)
        }
        if abs(dy) > 0.12 {
            let down = dy > 0
            return .init(move: .tilt(up: !down), text: down ? "镜头压低一点" : "镜头抬高一点", target: target, styleID: style)
        }
        let want: Float = s.isFace ? 0.34 : 0.45
        if size < want * 0.5 && i.maxZoomFactor > 1.2 {
            let z = (min(want / max(size, 0.05), i.maxZoomFactor, 3) * 10).rounded() / 10
            return .init(move: .zoom(z), text: "再近一些，约 \(LensMath.label(Double(z)))×", target: target, styleID: style)
        }
        return .init(move: .hold, text: "就是现在", target: target, styleID: style)
    }

    static func suggestStyle(_ s: SceneStats, face: Bool) -> String {
        if face { return "qianjiang" }
        if s.median < 0.34 { return s.p95 > 0.8 ? "f-ye800" : "auto-deep" }
        if s.greenShare + s.skyShare > 0.34 { return "qinglv" }
        if s.warmShare > 0.38 { return "mushan" }
        if s.chroma < 0.028 { return "mo" }
        return "pingchuan"
    }
}
