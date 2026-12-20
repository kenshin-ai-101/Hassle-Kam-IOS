import CoreGraphics
import Foundation

/// 横屏下取景框与控制区的位置。纯计算，便于对各种机型做自动检查。
public struct CameraLayout: Equatable, Sendable {
    public var finder: CGRect
    public var topBar: CGRect
    public var bottomBar: CGRect
    public var deck: CGRect         // 右侧操作区（快门一侧）

    public static func make(size: CGSize, safeLeft: CGFloat, safeRight: CGFloat, safeBottom: CGFloat, format: FrameFormat) -> CameraLayout {
        let left = max(safeLeft, 12), right = size.width - max(safeRight, 12)
        let bottom = size.height - max(safeBottom, 8)
        let ratio = CGFloat(format.ratio)
        if format == .pano65x24 {
            let deckW: CGFloat = 92, bar: CGFloat = 44
            let availW = right - left - deckW - 12
            let availH = bottom - bar * 2 - 8
            var w = availW, h = w / ratio
            if h > availH { h = availH; w = h * ratio }
            let x = left + (availW - w) / 2
            let y = bar + 4 + (availH - h) / 2
            return CameraLayout(
                finder: CGRect(x: x, y: y, width: w, height: h),
                topBar: CGRect(x: left, y: y - bar - 2, width: availW, height: bar),
                bottomBar: CGRect(x: left, y: y + h + 2, width: availW, height: bar),
                deck: CGRect(x: right - deckW, y: 8, width: deckW, height: bottom - 8))
        }
        // 册页：取景框尽量顶满高度，右侧留出不少于 250 的操作面
        let deckMin: CGFloat = 250, rail: CGFloat = 40
        let availH = bottom - 8 - rail
        var h = availH, w = h * ratio
        let maxW = right - left - deckMin - 14
        if w > maxW { w = maxW; h = w / ratio }
        let y = 8 + (availH - h) / 2
        return CameraLayout(
            finder: CGRect(x: left, y: y, width: w, height: h),
            topBar: CGRect(x: left + w + 14, y: 8, width: right - left - w - 14, height: 44),
            bottomBar: CGRect(x: left, y: y + h + 2, width: w, height: rail - 2),
            deck: CGRect(x: left + w + 14, y: 56, width: right - left - w - 14, height: bottom - 56))
    }
}
