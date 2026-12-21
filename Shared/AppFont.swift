import SwiftUI
import UIKit

/// 字体与参考项目对齐：原版界面文字用 Android 系统字体 Roboto（sans-serif、sans-serif-medium），
/// 相框里的“HASSELBLAD”用 serif 粗斜体（Android 的 serif 即 Noto Serif）。这里内置同样的字体（App/Fonts、Widget/Fonts）。
/// Roboto 没有的字（中文等）由系统自动换成苹方。等宽数字仍用系统等宽字体，与原版 monospace 同类。
enum AppFont {
    /// 粗细到 Roboto 字重的对应。Android 没有 semibold，原版的“medium”即 Roboto Medium。
    static func roboto(_ w: UIFont.Weight) -> String {
        switch w {
        case .ultraLight, .thin: return "Roboto-Thin"
        case .light: return "Roboto-Light"
        case .medium, .semibold: return "Roboto-Medium"
        case .bold, .heavy: return "Roboto-Bold"
        case .black: return "Roboto-Black"
        default: return "Roboto-Regular"
        }
    }
    static func ui(_ size: CGFloat, _ w: UIFont.Weight = .regular) -> UIFont { UIFont(name: roboto(w), size: size) ?? .systemFont(ofSize: size, weight: w) }
    static func serifBoldItalic(_ size: CGFloat) -> UIFont { UIFont(name: "NotoSerif-BoldItalic", size: size) ?? .italicSystemFont(ofSize: size) }
}

extension Font {
    /// 替代 `.system(size:weight:design:)`：同样的参数，换成 Roboto。
    static func ui(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
        if design == .monospaced { return .system(size: size, weight: weight, design: design) }
        let w: UIFont.Weight
        switch weight {
        case .ultraLight: w = .ultraLight
        case .thin: w = .thin
        case .light: w = .light
        case .medium: w = .medium
        case .semibold: w = .semibold
        case .bold: w = .bold
        case .heavy: w = .heavy
        case .black: w = .black
        default: w = .regular
        }
        return .custom(AppFont.roboto(w), fixedSize: size)
    }
}
