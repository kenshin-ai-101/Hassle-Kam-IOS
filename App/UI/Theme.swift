import LunaCore
import SwiftUI

/// 颜色取自参考项目 Theme 与 X2dPalette。
enum Theme {
    static let orange = Color(hex: 0xF47B20)
    static let red = Color(hex: 0xFF3B30), green = Color(hex: 0x34C759)
    static func background(classic: Bool, light: Bool) -> Color { classic ? (light ? Color(hex: 0xE4E4E8) : Color(hex: 0x1F1F21)) : (light ? Color(hex: 0xF6F6F8) : .black) }
    static func ink(_ light: Bool) -> Color { light ? Color(hex: 0x111114) : .white }
    static func sub(_ light: Bool) -> Color { light ? Color(hex: 0x6C6C74) : Color(hex: 0x9C9CA4) }
    static func card(_ light: Bool) -> Color { light ? Color(hex: 0xF1F1F4) : Color(hex: 0x17171A) }
    static func line(_ light: Bool) -> Color { light ? .black.opacity(0.12) : .white.opacity(0.14) }

    /// X2D II 机身配色：灰色和“松石绿”两款。
    struct X2D { let green: Bool
        func pick(_ grey: UInt32, _ g: UInt32) -> Color { Color(hex: green ? g : grey) }
        var body: [Color] { green ? [0x43534E, 0x37443D, 0x28332F].map { Color(hex: $0) } : [0x858588, 0x767678, 0x68686B].map { Color(hex: $0) } }
        var slab: Color { pick(0x4C4C4C, 0x0D1615) }
        var grip: [Color] { green ? [0x1B251F, 0x1F2A24, 0x1E2923].map { Color(hex: $0) } : [0x434146, 0x4C494D, 0x4A484C].map { Color(hex: $0) } }
        var key: [Color] { green ? [0x2E3A34, 0x263029, 0x19231E].map { Color(hex: $0) } : [0x484749, 0x3F3E3E, 0x363536].map { Color(hex: $0) } }
        var side: [Color] { green ? [0x4B5751, 0x3E4944, 0x2F3A36].map { Color(hex: $0) } : [0x5A5A5C, 0x4D4D4D, 0x434345].map { Color(hex: $0) } }
        var sideFace: Color { pick(0x131313, 0x0F1A17) }
        var popup: Color { pick(0xF2232226, 0xF21B2621) }
        var popupEdge: Color { pick(0x45444A, 0x354941) }
        var modeBox: [Color] { green ? [0x2A3A35, 0x1B2724].map { Color(hex: $0) } : [0x3E3D41, 0x2C2B2E].map { Color(hex: $0) } }
    }
}

extension Color {
    /// 0xRRGGBB，或带透明度的 0xAARRGGBB。
    init(hex v: UInt32) {
        let a = v > 0xFFFFFF ? Double(v >> 24) / 255 : 1
        self.init(.sRGB, red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255, opacity: a)
    }
}

extension View {
    /// 以左上角坐标和尺寸摆放，单位为点。
    func frame(_ r: CGRect) -> some View { frame(width: max(0, r.width), height: max(0, r.height)).position(x: r.midX, y: r.midY) }
    func pressable(_ scale: CGFloat = 0.92) -> some View { buttonStyle(Press(scale: scale)) }
}
struct Press: ButtonStyle { var scale: CGFloat
    func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? scale : 1).animation(.easeOut(duration: 0.12), value: c.isPressed) } }

extension CGRect { init(cx: CGFloat, cy: CGFloat, w: CGFloat, h: CGFloat) { self.init(x: cx - w / 2, y: cy - h / 2, width: w, height: h) } }

/// 参考项目所有文字都经过 tr()。
func T(_ s: String, _ a: Any...) -> String { a.isEmpty ? tr(s) : a.count == 1 ? tr(s, a[0]) : tr(s, a[0], a[1]) }
