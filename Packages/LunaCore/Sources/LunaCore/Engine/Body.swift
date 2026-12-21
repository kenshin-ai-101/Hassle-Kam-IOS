// 由参考项目 Body.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

enum Body {
    static var x2d: Bool = false
    static var x2d169: Bool = false
    static var ratio: Float {
        return (Body.x2d ? (Body.x2d169 ? 16.0 / 9.0 : 4.0 / 3.0) : 65.0 / 24.0)
    }
    static var name: String {
        return (Body.x2d ? "X2D II" : "XPAN")
    }
    static var ratioText: String {
        return (Body.x2d ? (Body.x2d169 ? "16:9" : "4:3") : "65:24")
    }
}

