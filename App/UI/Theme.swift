import HengjuanCore
import SwiftUI

/// 视觉取自手卷：墨色机身、旧纸色文字、石绿作唯一强调色，朱砂只用于“正在曝光”。
enum Theme {
    static let ink = Color(red: 0.062, green: 0.070, blue: 0.067)
    static let pine = Color(red: 0.075, green: 0.125, blue: 0.110)
    static let raised = Color(red: 0.125, green: 0.137, blue: 0.131)
    static let line = Color.white.opacity(0.10)
    static let paper = Color(red: 0.925, green: 0.900, blue: 0.840)
    static let faint = Color(red: 0.925, green: 0.900, blue: 0.840).opacity(0.58)
    static let jade = Color(red: 0.400, green: 0.745, blue: 0.620)
    static let cinnabar = Color(red: 0.815, green: 0.290, blue: 0.215)

    static func chassis(_ t: AppSettings.DeckTone) -> Color { t == .ink ? ink : pine }
    static func mono(_ s: CGFloat, _ w: Font.Weight = .medium) -> Font { .system(size: s, weight: w, design: .rounded).monospacedDigit() }
}

struct IconKey: View {
    var icon: String
    var label: String
    var active = false
    var size: CGFloat = 40
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.42, weight: .medium))
                .foregroundStyle(active ? Theme.ink : Theme.paper)
                .frame(width: size, height: size)
                .background(active ? Theme.jade : Theme.raised, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.94 : 1).opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct Chip: View {
    var text: String
    var active = false
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(text).font(Theme.mono(13)).foregroundStyle(active ? Theme.ink : Theme.paper).lineLimit(1).fixedSize()
                .padding(.horizontal, 12).frame(height: 30)
                .background(active ? Theme.jade : Theme.raised, in: Capsule())
                .frame(minHeight: 40).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

/// 带数值的滑杆。双击回到默认值。
struct ValueSlider: View {
    var title: String
    @Binding var value: Float
    var range: ClosedRange<Float>
    var neutral: Float = 0
    var text: (Float) -> String
    var body: some View {
        VStack(spacing: 2) {
            HStack {
                Text(title).foregroundStyle(Theme.paper)
                Spacer()
                Text(text(value)).foregroundStyle(value == neutral ? Theme.faint : Theme.jade)
            }
            .font(Theme.mono(13))
            GeometryReader { g in
                let w = max(1, g.size.width), span = range.upperBound - range.lowerBound
                let x = CGFloat((value - range.lowerBound) / span) * w, x0 = CGFloat((neutral - range.lowerBound) / span) * w
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.line).frame(height: 3)
                    Capsule().fill(Theme.jade).frame(width: abs(x - x0), height: 3).offset(x: min(x, x0))
                    Circle().fill(Theme.paper).frame(width: 18, height: 18).offset(x: x - 9)
                }
                .frame(height: g.size.height)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { d in
                    var v = range.lowerBound + Float(clamp(d.location.x / w, 0, 1)) * span
                    if abs(v - neutral) < span * 0.02 { v = neutral }      // 中点吸附
                    if v != value { value = v }
                })
                .simultaneousGesture(TapGesture(count: 2).onEnded { value = neutral })
            }
            .frame(height: 30)
        }
        .accessibilityElement()
        .accessibilityLabel(title)
        .accessibilityValue(text(value))
        .accessibilityAdjustableAction { dir in
            let s = (range.upperBound - range.lowerBound) / 20
            value = clamp(value + (dir == .increment ? s : -s), range.lowerBound, range.upperBound)
        }
    }
}
