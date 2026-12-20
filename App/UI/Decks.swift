import HengjuanCore
import SwiftUI

// MARK: 共用部件

struct ShutterButton: View {
    @Environment(CameraModel.self) private var model
    var size: CGFloat = 76
    var body: some View {
        let running = model.timed != nil || model.pano != nil
        Button { model.shutter() } label: {
            ZStack {
                Circle().stroke(Theme.paper.opacity(0.85), lineWidth: 2.5)
                if let t = model.timed { Circle().trim(from: 0, to: t).stroke(Theme.cinnabar, style: StrokeStyle(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90)) }
                if running {
                    RoundedRectangle(cornerRadius: 6).fill(Theme.cinnabar).frame(width: size * 0.36, height: size * 0.36)
                } else {
                    Circle().fill(Theme.paper).padding(6).opacity(model.isCapturing && model.mode != .fast ? 0.45 : 1)
                    if model.mode == .double { Text(model.hasFirstExposure ? "2" : "1").font(.system(size: size * 0.32, weight: .semibold, design: .serif)).foregroundStyle(Theme.ink) }
                }
            }
            .frame(width: size, height: size).contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        // 册页机身：长按开机或重播开机画面
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.8).onEnded { _ in model.powerOn() })
        .accessibilityLabel(running ? "结束拍摄" : model.boot == .standby ? "开机" : "拍摄")
        .accessibilityIdentifier("shutter")
    }
}

struct LastPhotoButton: View {
    @Environment(CameraModel.self) private var model
    var size: CGFloat = 46
    var body: some View {
        Button { if model.last != nil { model.showReview = true } else { model.say("还没有拍照片") } } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.raised)
                if let t = model.last?.thumbnail { Image(uiImage: t).resizable().scaledToFill().frame(width: size, height: size).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous)) }
                else { Image(systemName: "photo").foregroundStyle(Theme.faint) }
                if model.developing > 0 {
                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.black.opacity(0.45))
                    ProgressView().tint(Theme.paper)
                }
            }
            .frame(width: size, height: size)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(model.developing > 0 ? "正在处理 \(model.developing) 张照片" : "查看上一张")
    }
}

struct LensRow: View {
    @Environment(CameraModel.self) private var model
    var vertical = false
    var body: some View {
        let layout = vertical ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
        layout {
            ForEach(vertical ? model.stops.reversed() : model.stops) { s in
                let on = s == model.stop
                Button { if on { model.setDigital(1) } else { model.choose(s) } } label: {
                    Text(on ? model.zoomLabel + "×" : s.label).font(Theme.mono(13, on ? .semibold : .medium)).foregroundStyle(on ? Theme.jade : Theme.paper)
                        .frame(width: on ? 46 : 36, height: 36).background(Theme.raised, in: Capsule()).frame(width: on ? 46 : 40, height: 40).contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("\(s.label) 倍，等效 \(s.focal35) 毫米")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

struct FlashKey: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        let f = model.settings.flash
        IconKey(icon: f == .off ? "bolt.slash" : f == .on ? "bolt.fill" : "flashlight.on.fill", label: f == .off ? "闪光灯关" : f == .on ? "闪光灯开" : "常亮补光", active: f != .off, size: 36) {
            model.settings.flash = f == .off ? .on : f == .on ? .torch : .off
        }
    }
}

struct ModeChip: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        Chip(text: model.mode.usesTimedExposure ? "\(model.mode.title) \(Int(model.settings.timedSeconds))s" : model.mode.title, active: model.mode != .standard) { model.panel = .modes }
            .accessibilityLabel("拍摄模式：\(model.mode.title)")
    }
}
struct StyleChip: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        Chip(text: model.look.lutID.flatMap { id in model.library.luts.first { $0.id == id }?.name } ?? model.look.style.name, active: model.look != Look()) { model.panel = .styles }
            .accessibilityLabel("风格：\(model.look.style.name)")
    }
}
struct ExposureText: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        let r = model.readout
        HStack(spacing: 12) {
            Text(ShotInfo.shutterText(r.seconds)).foregroundStyle(model.manualSeconds != nil ? Theme.jade : Theme.paper)
            Text(verbatim: "ISO \(Int(r.iso))").foregroundStyle(model.manualISO != nil ? Theme.jade : Theme.paper)
            Text(ShotInfo.apertureText(Double(r.aperture))).foregroundStyle(Theme.faint)
            if model.ev != 0 { Text(String(format: "%+.1f", model.ev)).foregroundStyle(Theme.jade) }
            if model.focus != nil { Text("MF").foregroundStyle(Theme.jade) }
            if model.kelvin != nil { Text(verbatim: "\(Int(model.kelvin ?? 0))K").foregroundStyle(Theme.jade) }
        }
        .font(Theme.mono(12.5)).lineLimit(1).accessibilityElement(children: .combine)
    }
}

/// 自拍拨杆：从下往左上推，每 0.5 秒一格，最长 10 秒。点快门开始倒计时。
struct TimerLever: View {
    @Environment(CameraModel.self) private var model
    var size: CGFloat = 54
    var body: some View {
        let shown = model.countdown ?? model.timerSeconds
        ZStack {
            Circle().fill(Theme.raised)
            Circle().trim(from: 0, to: shown / 10 * 0.5).stroke(Theme.jade, style: StrokeStyle(lineWidth: 2.5, lineCap: .round)).rotationEffect(.degrees(90)).padding(2)
            Capsule().fill(Theme.paper).frame(width: 5, height: size * 0.40).offset(y: size * 0.20).rotationEffect(.degrees(shown / 10 * 180))
            Circle().fill(Theme.ink).frame(width: 11, height: 11)
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
        .gesture(DragGesture(minimumDistance: 2).onChanged { d in
            let c = size / 2, dx = c - d.location.x, dy = d.location.y - c
            // 正下为 0，正左为 5，正上为 10；右半边就近归到两端
            var a = atan2(dx, dy) * 180 / .pi
            if a < 0 { a = dy > 0 ? 0 : 180 }
            let v = (a / 180 * 20).rounded() / 2
            if v != model.timerSeconds { model.timerSeconds = v; Haptics.tick(model.settings.haptics) }
        })
        .onTapGesture { model.timerSeconds = model.timerSeconds >= 10 ? 0 : model.timerSeconds < 3 ? 3 : model.timerSeconds < 5 ? 5 : 10; Haptics.tick(model.settings.haptics) }
        .accessibilityElement().accessibilityLabel("自拍定时").accessibilityValue(model.timerSeconds == 0 ? "关" : "\(model.timerSeconds) 秒")
        .accessibilityAdjustableAction { model.timerSeconds = clamp(model.timerSeconds + ($0 == .increment ? 1 : -1), 0, 10) }
    }
}

// MARK: 长卷

struct ScrollTopBar: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        HStack(spacing: 8) {
            Chip(text: "长卷 65:24") { model.setBody(.folio) }.accessibilityHint("切换到册页机身")
            ModeChip()
            FlashKey()
            Spacer(minLength: 4)
            ExposureText()
            IconKey(icon: "gearshape", label: "设置", size: 36) { model.showSettings = true }
        }
    }
}
struct ScrollBottomBar: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        HStack(spacing: 8) {
            LensRow()
            Text(verbatim: "\(model.focal35)mm").font(Theme.mono(12.5)).foregroundStyle(Theme.faint)
            Spacer(minLength: 4)
            StyleChip()
            IconKey(icon: "slider.horizontal.3", label: "手动参数与微调", active: model.ev != 0 || model.manualSeconds != nil || model.manualISO != nil || model.kelvin != nil || model.focus != nil, size: 36) { model.panel = .adjust }
        }
    }
}
struct ScrollDeck: View {
    var body: some View {
        VStack {
            LastPhotoButton()
            Spacer()
            ShutterButton(size: 78)
            Spacer()
            TimerLever()
        }
        .padding(.vertical, 16).frame(maxWidth: .infinity)
    }
}

// MARK: 册页

struct FolioTopBar: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        HStack(spacing: 8) {
            Chip(text: "册页 \(model.format.label)") { model.setBody(.scroll) }.accessibilityHint("切换到长卷机身")
            ModeChip()
            Spacer(minLength: 0)
            IconKey(icon: "gearshape", label: "设置", size: 36) { model.showSettings = true }
        }
    }
}
struct FolioReadout: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        HStack { ExposureText(); Spacer(); Text(verbatim: "\(model.focal35)mm").font(Theme.mono(12.5)).foregroundStyle(Theme.faint) }
    }
}
struct FolioDeck: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        VStack(spacing: 10) {
            WheelDial().frame(height: 58)
            HStack(spacing: 8) {
                StyleChip()
                IconKey(icon: "slider.horizontal.3", label: "手动参数与微调", size: 36) { model.panel = .adjust }
                FlashKey()
                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
            HStack(alignment: .bottom) {
                LensRow(vertical: true)
                Spacer()
                VStack(spacing: 12) { TimerLever(size: 46); LastPhotoButton(size: 42) }
                Spacer()
                ShutterButton(size: 86)
            }
        }
        .padding(.bottom, 6)
    }
}

/// 滚轮。左右拨动调曝光补偿或手动对焦，点左侧标签切换功能。
struct WheelDial: View {
    @Environment(CameraModel.self) private var model
    @State private var start: Float?
    @State private var travel: CGFloat = 0

    private var isFocus: Bool { model.settings.wheel == .focus }
    private var text: String {
        if isFocus { return model.focus.map { $0 >= 0.99 ? "∞" : String(format: "%.2f", $0) } ?? "AF" }
        return model.ev == 0 ? "0" : String(format: "%+.1f", model.ev)
    }
    var body: some View {
        HStack(spacing: 10) {
            Button { model.settings.wheel = isFocus ? .ev : .focus } label: {
                VStack(spacing: 1) {
                    Text(isFocus ? "对焦" : "曝光").font(.system(size: 11)).foregroundStyle(Theme.faint)
                    Text(text).font(Theme.mono(16, .semibold)).foregroundStyle(Theme.jade)
                }
                .frame(width: 52).frame(maxHeight: .infinity).contentShape(Rectangle())
            }
            .buttonStyle(PressStyle()).accessibilityHint("切换滚轮功能")
            Canvas { c, s in Self.drawRidges(c, s, travel: travel) }
            .background(LinearGradient(colors: [.black, Theme.raised, .black], startPoint: .leading, endPoint: .trailing))
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .gesture(DragGesture(minimumDistance: 1).onChanged(drag).onEnded { _ in start = nil })
            .onTapGesture(count: 2) { if isFocus { model.focus = nil } else { model.ev = 0 }; Haptics.tick(model.settings.haptics) }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(isFocus ? "手动对焦" : "曝光补偿").accessibilityValue(text)
        .accessibilityAdjustableAction { let s: Float = $0 == .increment ? 1 : -1; if isFocus { model.focus = clamp((model.focus ?? model.readout.lensPosition) + s * 0.05, 0, 1) } else { model.ev = clamp(model.ev + s / 3, -3, 3) } }
    }
    /// 圆柱透视：刻线越靠边越密、越暗。
    private static func drawRidges(_ c: GraphicsContext, _ s: CGSize, travel: CGFloat) {
        let count = 34
        let r = s.width / 2
        let turn = Double(travel) / Double(max(r, 1))
        for k in 0..<count {
            let angle: Double = Double(k) / Double(count) * 2 * Double.pi + turn
            let depth: Double = cos(angle)
            guard depth > 0.05 else { continue }
            let x: CGFloat = r + CGFloat(sin(angle)) * r
            let ridge = CGRect(x: x - 0.9, y: 6, width: CGFloat(1.8 * depth + 0.4), height: s.height - 12)
            c.fill(Path(ridge), with: .color(Theme.paper.opacity(0.10 + 0.50 * depth)))
        }
        c.fill(Path(CGRect(x: r - 1, y: 0, width: 2, height: s.height)), with: .color(Theme.jade))
    }
    private func drag(_ d: DragGesture.Value) {
        let base = start ?? (isFocus ? (model.focus ?? model.readout.lensPosition) : model.ev)
        if start == nil { start = base }
        travel = d.translation.width
        if isFocus {
            let v = clamp(base + Float(d.translation.width) / 420, 0, 1), q = (v * 100).rounded() / 100
            if q != model.focus { model.focus = q; if Int(q * 100) % 5 == 0 { Haptics.tick(model.settings.haptics) } }
        } else {
            let v = clamp(base + Float(d.translation.width) / 75, -3, 3), q = (v * 3).rounded() / 3
            if abs(q - model.ev) > 0.01 { model.ev = q; Haptics.tick(model.settings.haptics) }
        }
    }
}
