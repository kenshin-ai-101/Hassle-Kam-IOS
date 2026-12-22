import LunaCore
import SwiftUI

/// 圆形快门键。处理中显示进度环，长曝光、弱光、全景时变成停止键。
struct ShutterButton: View {
    @Environment(CameraModel.self) private var model
    var light = false, x2d = false
    var body: some View {
        let busy = model.stack != nil || model.pano.phase == .sweeping
        Button { model.shutter() } label: {
            ZStack {
                if x2d {
                    // 原版 drawX2d：底下一层偏下 6% 的暗影，上面是实拍的快门键图（铜橙色圆盘刻 H 标，外圈黑环，x2d_shutter）
                    GeometryReader { g in let r = min(g.size.width, g.size.height) / 2
                        Circle().fill(Color(hex: 0x66000000)).offset(y: r * 0.06)
                        Image("X2dShutter").resizable().scaledToFit().opacity(model.boot == .standby ? 0 : 1)
                        // 待机时换成灰黑色电源键（原版 drawPowerDisc），开机后 0.42 秒渐变回快门键
                        X2dPowerDisc(armed: true).opacity(model.boot == .standby ? 1 : 0)
                    }.animation(.easeOut(duration: 0.42), value: model.boot == .standby)
                    if busy { Circle().fill(Theme.red).padding(10) }
                } else {
                    Circle().fill(light ? .white : Color(hex: 0x2A2A2D))
                    Circle().strokeBorder(light ? .black.opacity(0.15) : .white.opacity(0.85), lineWidth: 2.5)
                    Circle().fill(busy ? Theme.red : Theme.orange).padding(8)
                }
                if busy { RoundedRectangle(cornerRadius: 4).fill(.white).frame(width: 18, height: 18) }
                if model.developing > 0 { Circle().trim(from: 0, to: CGFloat(model.percent) / 100).stroke(.white, style: StrokeStyle(lineWidth: 2.5, lineCap: .round)).rotationEffect(.degrees(-90)).padding(3) }
                if let c = model.countdown { Text(String(format: "%.1f", c)).font(.ui(size: 17, weight: .bold, design: .monospaced)).foregroundStyle(.white) }
            }
        }.pressable(0.94).accessibilityLabel("快门")
    }
}

/// 定时拨杆：拨动设定 0.25–10 秒，松手后按快门开始倒计时。
struct TimerLever: View {
    @Environment(CameraModel.self) private var model
    var hub: CGFloat
    var body: some View {
        @Bindable var model = model
        let reach = hub * 2.75, a = model.timerSeconds / 10 * 300
        ZStack {
            Circle().trim(from: 0, to: 300.0 / 360).stroke(.white.opacity(0.16), style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90)).frame(width: reach * 2, height: reach * 2)
            Circle().trim(from: 0, to: a / 360).stroke(Theme.orange, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90)).frame(width: reach * 2, height: reach * 2)
            Capsule().fill(Theme.orange).frame(width: 8, height: reach - hub).offset(y: -(reach + hub) / 2).rotationEffect(.degrees(a))
            Text(String(format: "%.2gs", model.timerSeconds)).font(.ui(size: 11, weight: .semibold, design: .monospaced)).foregroundStyle(.white).offset(y: reach + 10)
        }
        .contentShape(Circle().inset(by: -10))
        .gesture(DragGesture(minimumDistance: 2).onChanged { g in
            let v = CGVector(dx: g.location.x - reach, dy: g.location.y - reach), d = atan2(v.dx, -v.dy) * 180 / .pi
            let s = (d < 0 ? d + 360 : d) / 300 * 10, q = (min(10, s) * 4).rounded() / 4
            if q != model.timerSeconds { model.timerSeconds = q; Haptics.tick() }
        })
        .frame(width: reach * 2, height: reach * 2)
    }
}

/// 处理状态灯：红色闪烁为处理中，绿色为完成。
struct StatusLed: View {
    var mode: Int
    @State private var phase = 1.0
    var body: some View {
        let c = mode == 1 ? Theme.red : Theme.green, a = mode == 1 ? 0.25 + 0.75 * phase : 1
        ZStack { Circle().fill(c.opacity(0.33 * a)); Circle().fill(c.opacity(a)).scaleEffect(0.55) }
            .opacity(mode == 0 ? 0 : 1)
            .onAppear { withAnimation(.easeInOut(duration: 0.7).repeatForever()) { phase = 0 } }
    }
}

/// HDR 按钮：自动 / 开 / 关，自动且判定需要时点亮。
struct HDRButton: View {
    @Environment(CameraModel.self) private var model
    var light = false, x2d = false
    var body: some View {
        let s = model.settings.hdr, lit = s == 1 || (s == 0 && model.hdrActive)
        Button { model.cycleHDR() } label: {
            VStack(spacing: 0) {
                Text("HDR").font(.ui(size: x2d ? 10 : 12, weight: .heavy))
                if s == 0 { Text("AUTO").font(.ui(size: 7, weight: .bold)) }
            }
            .foregroundStyle(lit ? Color(hex: 0xFFC15E) : Theme.ink(light).opacity(s == 2 ? 0.55 : 0.75))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: x2d ? 13 : 10).fill(lit ? Color(hex: 0x52FF9424) : light ? .black.opacity(0.06) : .black.opacity(0.48)))
            .overlay(RoundedRectangle(cornerRadius: x2d ? 13 : 10).strokeBorder(lit ? Color(hex: 0xEEFFA438) : (s == 2 ? Color(hex: 0xFFFF5A4A) : Theme.line(light)), lineWidth: s == 2 ? 1.6 : 1))
            .overlay { if s == 2 { HDROffSlash(x2d: x2d) } }
        }.pressable()
    }
}

/// 原版 HDR 关闭：左上到右下的粗斜杠，底下深色、上面亮色，比一条删除线醒目。
struct HDROffSlash: View {
    var x2d = false
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, dx = w * 0.28, dy = h * 0.28
            Path { p in p.move(to: CGPoint(x: w / 2 - dx, y: h / 2 - dy)); p.addLine(to: CGPoint(x: w / 2 + dx, y: h / 2 + dy)) }
                .stroke(Color.black.opacity(0.85), style: StrokeStyle(lineWidth: x2d ? 3.4 : 3.8, lineCap: .round))
            Path { p in p.move(to: CGPoint(x: w / 2 - dx, y: h / 2 - dy)); p.addLine(to: CGPoint(x: w / 2 + dx, y: h / 2 + dy)) }
                .stroke(Color(hex: 0xFFFF6A4A), style: StrokeStyle(lineWidth: x2d ? 1.6 : 1.8, lineCap: .round))
        }.allowsHitTesting(false)
    }
}

/// 光圈（星芒）按钮和四档选择。
struct StarButton: View {
    @Environment(CameraModel.self) private var model
    var light = false
    var body: some View {
        let on = model.settings.star > 0
        Button { withAnimation(.spring(duration: 0.3)) { model.showStops.toggle() } } label: {
            ZStack {
                Circle().fill(light ? .white : Color(hex: 0x141416))
                Image(systemName: "camera.aperture").font(.system(size: 15, weight: .medium)).foregroundStyle(on ? Theme.orange : Color.white.opacity(0.85))
            }
        }.pressable().accessibilityLabel("光圈模拟")
    }
}
struct StarPopup: View {
    @Environment(CameraModel.self) private var model
    var green = false
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(T("Giả lập lá khẩu")).font(.ui(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.6))
            ForEach(Starburst.labels.indices, id: \.self) { i in
                Button { model.setStar(i); withAnimation { model.showStops = false } } label: {
                    HStack { Text(Starburst.labels[i]).font(.ui(size: 15, weight: .semibold, design: .monospaced)); Spacer(); if i == 0 { Text(T("Tắt")).font(.ui(size: 11)).opacity(0.6) } }
                        .foregroundStyle(model.settings.star == i ? Theme.orange : .white.opacity(0.92)).padding(.horizontal, 12).frame(height: 36)
                        .background(RoundedRectangle(cornerRadius: 10).fill(model.settings.star == i ? Theme.orange.opacity(0.16) : .white.opacity(0.06)))
                }.pressable(0.97)
            }
        }.padding(12).frame(width: 208).background(RoundedRectangle(cornerRadius: 18).fill(Theme.X2D(green: green).popup)).overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.X2D(green: green).popupEdge))
    }
}

/// 镜头切换。classic：取景框内的竖排刻度；其他：快门旁的圆形按钮列。
struct LensPicker: View {
    @Environment(CameraModel.self) private var model
    var ladder = false, scale: CGFloat = 1, millimeters = false
    var body: some View {
        VStack(spacing: ladder ? 4 : 9 * scale) {
            ForEach(model.stops.reversed(), id: \.self) { s in
                let sel = s == model.stop
                let mm = Int((Double(s.focal35) * (sel ? model.zoom : 1)).rounded())
                let label = millimeters ? "\(mm)" : (sel && model.zoom > 1.01 ? LensMath.label(model.ratio) : LensMath.label(Double(s.ratio)))
                Button { model.choose(s) } label: {
                    VStack(spacing: 0) {
                        Text(millimeters ? label : label + (sel ? "×" : "")).font(.ui(size: (ladder ? 12 : 12.5) * scale, weight: sel ? .bold : .medium)).monospacedDigit()
                        if millimeters, sel { Text("mm").font(.ui(size: 8 * scale, weight: .semibold)) }
                    }
                        .foregroundStyle(sel ? Theme.orange : .white.opacity(0.92))
                        .frame(width: 33 * scale, height: 33 * scale)
                        .background(Circle().fill(.black.opacity(ladder ? 0.35 : 0.55)))
                        .overlay(Circle().strokeBorder(sel ? Theme.orange.opacity(0.8) : .white.opacity(0.16), lineWidth: 1))
                }.pressable()
            }
        }
        .padding(6 * scale)
        .background(Capsule().fill(.black.opacity(ladder ? 0 : 0.28)))
        .simultaneousGesture(MagnifyGesture().onChanged { v in model.setZoom(model.zoom * Double(v.magnification > 1 ? 1.01 : 0.99)) })
    }
}

/// 竖向曝光补偿条，上下拖动，双击归零。
struct EVSlider: View {
    @Environment(CameraModel.self) private var model
    @State private var start: Float?
    var body: some View {
        let ev = model.settings.cam.ev, manual = model.manual
        GeometryReader { g in
            let h = g.size.height, y = h / 2 - CGFloat(ev / 3) * h / 2 * 0.9
            ZStack(alignment: .topLeading) {
                Capsule().fill(.white.opacity(0.22)).frame(width: 2, height: h).position(x: 14, y: h / 2)
                ForEach(-3...3, id: \.self) { i in Rectangle().fill(.white.opacity(i == 0 ? 0.8 : 0.4)).frame(width: i == 0 ? 12 : 7, height: 1.2).position(x: 14, y: h / 2 - CGFloat(i) / 3 * h / 2 * 0.9) }
                Image(systemName: "sun.max.fill").font(.system(size: 13)).foregroundStyle(ev == 0 ? .white : Theme.orange).position(x: 14, y: y)
                if ev != 0 { Text(String(format: "%+.1f", ev)).font(.ui(size: 11, weight: .semibold).monospacedDigit()).foregroundStyle(Theme.orange).position(x: 46, y: y) }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture().onChanged { v in
                if start == nil { start = ev }
                let n = clamp(((start! - Float(v.translation.height / (h * 0.45)) * 3) * 3).rounded() / 3, -3, 3)
                if n != model.settings.cam.ev { model.settings.cam.ev = n; Haptics.tick() }
            }.onEnded { _ in start = nil })
            .onTapGesture(count: 2) { model.settings.cam.ev = 0 }
        }.opacity(manual ? 0.35 : 1)
    }
}

/// 最近一张照片。点开看图页。
struct Thumb: View {
    @Environment(CameraModel.self) private var model
    var round = true
    @State private var pulse = false
    var body: some View {
        Button { if model.last != nil { model.sheet = .review } } label: {
            ZStack {
                (round ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: 6))).fill(.black.opacity(0.5))
                if let i = model.last?.image { Image(uiImage: i).resizable().scaledToFill().clipShape(round ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: 6))) }
            }.overlay((round ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: 6))).stroke(.white.opacity(0.35), lineWidth: 1))
        }.pressable(0.9).accessibilityLabel("最近的照片")
        .scaleEffect(pulse ? 1.18 : 1)
        .onChange(of: model.thumbTick) { _, _ in
            pulse = true
            withAnimation(.easeOut(duration: 0.15)) { pulse = false }
        }
    }
}

/// 处理计时：顶部“XPAN ›”位置显示处理用时。
struct ProcTimer: View {
    var start: Date
    var body: some View {
        TimelineView(.periodic(from: start, by: 0.1)) { t in
            HStack(spacing: 6) { Circle().fill(Theme.orange).frame(width: 7, height: 7); Text(String(format: "%.1fs", t.date.timeIntervalSince(start))).font(.ui(size: 12, weight: .semibold).monospacedDigit()).foregroundStyle(.white) }
                .padding(.horizontal, 10).frame(maxHeight: .infinity).background(Capsule().fill(Color(hex: 0x232326))).overlay(Capsule().strokeBorder(.white.opacity(0.22)))
        }
    }
}

/// 弱光秒数徽章：点按切换 3/5/8/10 秒。
struct NightBadge: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        if model.mode.isNight {
            Button { if model.mode == .night { model.cycleNight() } else { model.sheet = .nightArt } } label: {
                HStack(spacing: 5) { Image(systemName: model.mode == .night ? "moon.stars.fill" : "timer").font(.system(size: 12)); Text(model.mode == .night ? "\(model.settings.nightSeconds)s" : "LE").font(.system(size: 13, weight: .bold).monospacedDigit()) }
                    .foregroundStyle(Color(hex: 0xFFD36B)).padding(.horizontal, 12).frame(maxHeight: .infinity).background(Capsule().fill(.black.opacity(0.55))).overlay(Capsule().strokeBorder(Color(hex: 0xFFD36B).opacity(0.5)))
            }.pressable()
        }
    }
}

/// 通用图标按钮（齿轮、闪光灯、主题、切换布局、编辑）。
struct IconKey: View {
    var symbol: String
    var light = false
    var tint: Color? = nil
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 17, weight: .medium)).foregroundStyle(tint ?? Theme.ink(light).opacity(0.88))
                .frame(maxWidth: .infinity, maxHeight: .infinity).background(Circle().fill(light ? .black.opacity(0.06) : .white.opacity(0.08)))
        }.pressable()
    }
}

/// X2D II 待机时的电源键（原版 ShutterButton.drawPowerDisc）：金属灰外圈、炭灰内芯、细刻线与暖橙光圈、⏻ 图标。
struct X2dPowerDisc: View {
    var armed: Bool
    var body: some View {
        Canvas { c, size in
            let rr = min(size.width, size.height) / 2, cx = size.width / 2, cy = size.height / 2
            func circle(_ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r)) }
            c.fill(circle(rr), with: .linearGradient(Gradient(stops: [.init(color: Color(red: 54 / 255, green: 56 / 255, blue: 62 / 255), location: 0), .init(color: Color(red: 24 / 255, green: 25 / 255, blue: 29 / 255), location: 0.55), .init(color: Color(red: 44 / 255, green: 46 / 255, blue: 52 / 255), location: 1)]),
                                                 startPoint: CGPoint(x: cx - rr, y: cy - rr), endPoint: CGPoint(x: cx + rr, y: cy + rr)))
            let inner = rr * 0.84
            c.fill(circle(inner), with: .radialGradient(Gradient(stops: [.init(color: Color(red: 78 / 255, green: 81 / 255, blue: 88 / 255), location: 0), .init(color: Color(red: 46 / 255, green: 48 / 255, blue: 54 / 255), location: 0.55), .init(color: Color(red: 26 / 255, green: 27 / 255, blue: 31 / 255), location: 1)]),
                                                     center: CGPoint(x: cx - inner * 0.24, y: cy - inner * 0.28), startRadius: 0, endRadius: inner * 1.35))
            c.stroke(circle(inner), with: .color(Color(red: 1, green: 200 / 255, blue: 130 / 255).opacity(75 / 255)), lineWidth: max(1.2, rr * 0.03))
            if armed { c.stroke(circle(rr * 0.965), with: .color(Color(red: 1, green: 162 / 255, blue: 58 / 255).opacity(115 / 255)), lineWidth: max(1.5, rr * 0.042)) }
            let ir = rr * 0.30
            var icon = Path()
            icon.addArc(center: CGPoint(x: cx, y: cy), radius: ir, startAngle: .degrees(-54), endAngle: .degrees(234), clockwise: false)
            icon.move(to: CGPoint(x: cx, y: cy - ir * 1.18)); icon.addLine(to: CGPoint(x: cx, y: cy - ir * 0.16))
            c.stroke(icon, with: .color(Color(red: 240 / 255, green: 242 / 255, blue: 246 / 255).opacity(225 / 255)), style: StrokeStyle(lineWidth: max(2.2, rr * 0.088), lineCap: .round))
        }
    }
}
