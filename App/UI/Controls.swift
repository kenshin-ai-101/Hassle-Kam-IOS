import LunaCore
import SwiftUI

/// 圆形快门键。处理中显示进度环，长曝光、弱光、全景时变成停止键。
struct ShutterButton: View {
    @Environment(CameraModel.self) private var model
    var light = false, x2d = false, classic = false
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
                    // 原版 II110：经典是金属扫光外圈加银色圆心；极简是半透明暗环加橙色径向圆心
                    XpanShutterDisc(classic: classic, light: light, busy: busy)
                }
                if busy { RoundedRectangle(cornerRadius: 4).fill(.white).frame(width: 18, height: 18) }
                if model.developing > 0 { Circle().trim(from: 0, to: CGFloat(model.percent) / 100).stroke(.white, style: StrokeStyle(lineWidth: 2.5, lineCap: .round)).rotationEffect(.degrees(-90)).padding(3) }
                if let c = model.countdown { Text(String(format: "%.1f", c)).font(.ui(size: 17, weight: .bold, design: .monospaced)).foregroundStyle(.white) }
            }
        }.pressable(0.94).accessibilityLabel(T("快门"))
    }
}

/// XPAN 快门。classic 为金属圆盘，否则为暗环里的橙色圆心。
struct XpanShutterDisc: View {
    var classic: Bool, light: Bool, busy: Bool
    var body: some View {
        Canvas { ctx, size in
            let cx = size.width / 2, cy = size.height / 2
            let r = min(size.width, size.height) / 2 * 0.9
            func disc(_ radius: CGFloat, _ x: CGFloat = cx, _ y: CGFloat = cy) -> Path {
                Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
            }
            if classic {
                ctx.fill(disc(r, cx, cy + r * 0.05), with: .color(.black.opacity(light ? 0.2 : 0.33)))
                let metal: [Color] = light
                    ? [.white, Color(hex: 0xB9B9C0), Color(hex: 0xF4F4F6), Color(hex: 0xA8A8B0), .white]
                    : [Color(hex: 0xCFCFD4), Color(hex: 0x56565B), Color(hex: 0xE6E6EA), Color(hex: 0x46464B), Color(hex: 0xCFCFD4)]
                ctx.fill(disc(r), with: .conicGradient(Gradient(colors: metal), center: CGPoint(x: cx, y: cy)))
                ctx.fill(disc(r * 0.86), with: .color(light ? Color(hex: 0xC4C4CA) : Color(hex: 0x17171A)))
                ctx.fill(disc(r * 0.8), with: .radialGradient(Gradient(colors: [.white, Color(hex: 0xCFCFD3)]), center: CGPoint(x: cx - r * 0.18, y: cy - r * 0.22), startRadius: 0, endRadius: r * 0.95))
            } else {
                ctx.stroke(disc(r - r * 0.085), with: .color(Color(hex: 0x3A3A3E).opacity(0.55)), lineWidth: r * 0.17)
                ctx.stroke(disc(r - 0.4), with: .color(.white.opacity(0.15)), lineWidth: 0.8)
                let core = r * (busy ? 0.66 : 0.74)
                ctx.fill(disc(core), with: .radialGradient(Gradient(colors: busy ? [Color(hex: 0xFF6A6A), Theme.red] : [Color(hex: 0xFFB04A), Color(hex: 0xF98A1B), Color(hex: 0xEA6A06)]), center: CGPoint(x: cx - core * 0.25, y: cy - core * 0.35), startRadius: 0, endRadius: core * 1.45))
            }
        }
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
        let ink = lit ? Theme.orange : (light && !x2d ? Color(hex: 0x111114) : Color(hex: 0xF2F2F5))
        Button { model.cycleHDR() } label: {
            // 原版 lII1：HDR 居中，AUTO 贴在右下；关闭时斜杠穿过这两个字。X2D 整组字旋转 -90°。
            ZStack {
                Text("HDR").font(.ui(size: x2d ? 10.6 : 11.2, weight: .bold)).tracking(0.5).offset(y: s == 0 ? -1.2 : 0)
                if s == 0 { Text("AUTO").font(.ui(size: x2d ? 5.4 : 6.4, weight: .bold)).offset(x: 10, y: 5) }
                if s == 2 { HDROffSlash(x2d: x2d).frame(width: 28, height: 16) }
            }
            .foregroundStyle(ink)
            // 原版只把字转 -90°，竖向胶囊本身不转。整颗按钮一起转会变成横的。
            .rotationEffect(.degrees(x2d ? -90 : 0))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                if x2d {
                    Capsule().fill(LinearGradient(colors: [Color(hex: 0x5A5A5C), Color(hex: 0x4D4D4D), Color(hex: 0x424244)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(Capsule().strokeBorder(lit || s == 2 ? Theme.orange : Color(hex: 0x131315), lineWidth: 1.2))
                } else {
                    Capsule().fill(light ? .white : Color(hex: 0x111113).opacity(0.92))
                        .overlay(Capsule().strokeBorder(lit ? Theme.orange : .white.opacity(0.28), lineWidth: lit ? 1.5 : 1))
                        .frame(width: 46, height: 28)
                }
            }
        }.pressable(0.92)
    }
}

/// 原版 HDR 关闭：左上到右下的粗斜杠，底下深色、上面亮色，比一条删除线醒目。
struct HDROffSlash: View {
    var x2d = false
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, dx = w * 0.28, dy = h * 0.28
            Path { p in p.move(to: CGPoint(x: w / 2 - dx, y: h / 2 - dy)); p.addLine(to: CGPoint(x: w / 2 + dx, y: h / 2 + dy)) }
                .stroke(Color.black.opacity(0.9), style: StrokeStyle(lineWidth: x2d ? 3.2 : 3.8, lineCap: .round))
            Path { p in p.move(to: CGPoint(x: w / 2 - dx, y: h / 2 - dy)); p.addLine(to: CGPoint(x: w / 2 + dx, y: h / 2 + dy)) }
                .stroke(Color(hex: 0xF2F2F5), style: StrokeStyle(lineWidth: x2d ? 1.35 : 1.6, lineCap: .round))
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
            // 原版 IlOOO：六片光圈叶片，档位越高开口越大，叶片随之转过一点
            Canvas { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let outer = min(size.width, size.height) / 2 - 1.5
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - outer, y: c.y - outer, width: outer * 2, height: outer * 2)), with: .color(Color(hex: 0x141416)))
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - outer, y: c.y - outer, width: outer * 2, height: outer * 2)), with: .color(on || model.showStops ? Theme.orange : .white.opacity(0.44)), lineWidth: on || model.showStops ? 1.5 : 1.15)
                let blade = outer * 0.56, open = min(1, CGFloat(model.settings.star) / 3)
                let reach = blade * (0.22 + 0.26 * open), turn = Double(open) * 28 * .pi / 180
                let ink = on ? Theme.orange : Color.white.opacity(0.93)
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - blade, y: c.y - blade, width: blade * 2, height: blade * 2)), with: .color(ink), lineWidth: 1.25)
                for i in 0..<6 {
                    let a = Double(i) * .pi / 3 + turn
                    let px = c.x + CGFloat(cos(a)) * reach, py = c.y + CGFloat(sin(a)) * reach
                    let tx = CGFloat(cos(a + .pi / 2)), ty = CGFloat(sin(a + .pi / 2))
                    let len = sqrt(max(0, blade * blade - reach * reach))
                    var line = Path(); line.move(to: CGPoint(x: px, y: py)); line.addLine(to: CGPoint(x: px + tx * len, y: py + ty * len))
                    ctx.stroke(line, with: .color(ink), style: StrokeStyle(lineWidth: 1.15, lineCap: .round))
                }
            }
        }.pressable().accessibilityLabel(T("光圈模拟"))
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
        // 原版 Il01I 按整条高度均分，点到数字附近的一条带子就能换镜头。圆钮的可点范围也放大到至少 44 点，外观仍是原来的圆。
        Group {
            if ladder {
                GeometryReader { g in
                    let n = CGFloat(max(1, model.stops.count))
                    VStack(spacing: 0) {
                        ForEach(model.stops.reversed(), id: \.self) { s in lensButton(s, ladder: true, hit: CGSize(width: g.size.width, height: g.size.height / n)) }
                    }
                }
            } else {
                VStack(spacing: 9 * scale) {
                    ForEach(model.stops.reversed(), id: \.self) { s in
                        let side = max(44, 33 * scale)
                        lensButton(s, ladder: false, hit: CGSize(width: side, height: side))
                    }
                }
                // X2D 原版 l0IO 每个焦段是独立圆钮，底下没有共用的灰胶囊
                .padding(millimeters ? 0 : 6 * scale)
                .background { if !millimeters { Capsule().fill(.black.opacity(0.28)) } }
            }
        }
        .simultaneousGesture(MagnifyGesture().onChanged { v in model.setZoom(model.zoom * Double(v.magnification > 1 ? 1.01 : 0.99)) })
    }

    private func lensButton(_ s: ZoomStop, ladder: Bool, hit: CGSize) -> some View {
        let sel = s == model.stop
        let mm = Int((Double(s.focal35) * (sel ? model.zoom : 1)).rounded())
        let label = millimeters ? "\(mm)" : (sel && model.zoom > 1.01 ? LensMath.label(model.ratio) : LensMath.label(Double(s.ratio)))
        return Button { model.choose(s) } label: {
            if ladder {
                Text(label + (sel ? "×" : "")).font(.ui(size: sel ? 16 : 15, weight: sel ? .bold : .regular)).monospacedDigit()
                    .foregroundStyle(sel ? Theme.orange : .white)
                    .frame(width: hit.width, height: hit.height)
                    .background { if sel { Circle().fill(.black.opacity(0.4)).frame(width: 40, height: 40) } }
                    .contentShape(Rectangle())
            } else {
                VStack(spacing: 0) {
                    Text(millimeters ? label : label + (sel ? "×" : "")).font(.ui(size: 12.5 * scale, weight: sel ? .bold : .medium)).monospacedDigit()
                    if millimeters, sel { Text("mm").font(.ui(size: 8 * scale, weight: .semibold)) }
                }
                .foregroundStyle(sel ? Theme.orange : (millimeters ? Color(hex: 0xEBEBEB) : .white.opacity(0.92)))
                .frame(width: 33 * scale, height: 33 * scale)
                .background {
                    if millimeters {
                        Circle().fill(.black.opacity(0.4)).offset(y: 1.8 * scale)
                        Circle().fill(Color(hex: 0x3F3E3E))
                    } else {
                        Circle().fill(.black.opacity(0.55))
                    }
                }
                .overlay(Circle().strokeBorder(sel ? Theme.orange : (millimeters ? .white.opacity(0.22) : .white.opacity(0.16)), lineWidth: sel && millimeters ? 2.2 : 1))
                .frame(width: hit.width, height: hit.height)
                .contentShape(Rectangle())
            }
        }.buttonStyle(.plain)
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
    var round = false
    @State private var pulse = false
    var body: some View {
        Button { if model.last != nil { model.sheet = .review } } label: {
            // 原版缩略图是圆角 6 的正方形。照片本身是宽幅，必须先锁成正方形再居中裁切，否则会被拉成长条。
            GeometryReader { g in
                let side = min(g.size.width, g.size.height)
                let shape = RoundedRectangle(cornerRadius: 6)
                ZStack {
                    shape.fill(.black.opacity(0.5))
                    if let i = model.last?.image {
                        Image(uiImage: i).resizable().scaledToFill().frame(width: side, height: side).clipped()
                    } else if !round {
                        Path { p in p.move(to: CGPoint(x: side * 0.38, y: side * 0.32)); p.addLine(to: CGPoint(x: side * 0.64, y: side * 0.5)); p.addLine(to: CGPoint(x: side * 0.38, y: side * 0.68)); p.closeSubpath() }
                            .stroke(Color(hex: 0xE8E8EA), lineWidth: 1.4)
                    }
                }
                .frame(width: side, height: side)
                .clipShape(shape)
                .overlay(shape.stroke(.white.opacity(0.6), lineWidth: 2))
                .position(x: g.size.width / 2, y: g.size.height / 2)
            }
        }.pressable(0.9).accessibilityLabel(T("最近的照片"))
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

/// 通用图标按钮。底和图形按原版 lIOl：经典圆钮、极简线稿，编辑键在经典布局里是滚花金属钮。
struct IconKey: View {
    enum Glyph { case gear, flash(Int), theme(Bool), layout, edit }
    var glyph: Glyph
    var light = false
    var classic = false
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Canvas { ctx, size in
                let cx = size.width / 2, cy = size.height / 2, rad = min(size.width, size.height) / 2
                if classic, case .edit = glyph {
                    drawDial(in: &ctx, cx: cx, cy: cy, rad: rad)
                    return
                }
                if classic {
                    drawClassicFace(in: &ctx, cx: cx, cy: cy, rad: rad)
                    let ink = light ? Color(hex: 0x2A2A2E) : Color(hex: 0xEDEDF0)
                    draw(glyph, in: &ctx, cx: cx, cy: cy, f: rad * 0.93, ink: ink)
                } else if case .edit = glyph {
                    drawSoftFace(in: &ctx, cx: cx, cy: cy, rad: rad)
                    draw(glyph, in: &ctx, cx: cx, cy: cy, f: rad, ink: light ? Color(hex: 0x1B1B1E) : .white)
                } else if case .theme = glyph {
                    drawSoftFace(in: &ctx, cx: cx, cy: cy, rad: rad)
                    draw(glyph, in: &ctx, cx: cx, cy: cy, f: rad, ink: light ? Color(hex: 0x1B1B1E) : .white)
                } else {
                    draw(glyph, in: &ctx, cx: cx, cy: cy, f: rad * 1.15, ink: .white)
                }
            }
        }.pressable(0.86)
    }

    private func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
    }

    /// 经典布局的圆钮：下沉阴影、竖向渐变、一圈渐变亮边和内圈细线。
    private func drawClassicFace(in ctx: inout GraphicsContext, cx: CGFloat, cy: CGFloat, rad: CGFloat) {
        let r = rad * 0.94
        ctx.fill(circle(cx, cy + rad * 0.04, r), with: .color(.black.opacity(light ? 0.15 : 0.5)))
        ctx.fill(circle(cx, cy, r), with: .linearGradient(Gradient(colors: light ? [Color(hex: 0xFAFAFB), Color(hex: 0xD9D9DF)] : [Color(hex: 0x2E2E32), Color(hex: 0x131315)]), startPoint: CGPoint(x: cx, y: cy - r), endPoint: CGPoint(x: cx, y: cy + r)))
        ctx.stroke(circle(cx, cy, r - 0.6), with: .linearGradient(Gradient(colors: light ? [.white, .black.opacity(0.4)] : [.white.opacity(0.4), .white.opacity(0.1)]), startPoint: CGPoint(x: cx, y: cy - r), endPoint: CGPoint(x: cx, y: cy + r)), lineWidth: 1.2)
        ctx.stroke(circle(cx, cy, r * 0.84), with: .color(light ? .black.opacity(0.08) : .white.opacity(0.07)), lineWidth: 0.8)
    }

    /// 极简布局里编辑键和主题键的半透明圆底。
    private func drawSoftFace(in ctx: inout GraphicsContext, cx: CGFloat, cy: CGFloat, rad: CGFloat) {
        let r = rad * 0.95
        ctx.fill(circle(cx, cy, r), with: .linearGradient(Gradient(colors: light ? [Color(hex: 0xF6F6F8).opacity(0.95), Color(hex: 0xE2E2E7).opacity(0.95)] : [Color(hex: 0x505055).opacity(0.86), Color(hex: 0x404044).opacity(0.82)]), startPoint: CGPoint(x: cx, y: cy - r), endPoint: CGPoint(x: cx, y: cy + r)))
        ctx.stroke(circle(cx, cy, r - 0.4), with: .color(light ? .black.opacity(0.13) : .white.opacity(0.14)), lineWidth: 0.8)
    }

    /// 经典布局的编辑键：扫光金属外圈、56 道滚花、内芯圆盘，滑杆图形先画一层暗影再画亮线。
    private func drawDial(in ctx: inout GraphicsContext, cx: CGFloat, cy: CGFloat, rad: CGFloat) {
        let outer = rad * 0.93
        ctx.fill(circle(cx, cy + rad * 0.04, outer), with: .color(.black.opacity(light ? 0.19 : 0.4)))
        let sweep: [Color] = light
            ? [0xFAFAFB, 0xB6B6BE, 0xF2F2F5, 0x9D9DA7, 0xEDEDF0, 0xB0B0B8, 0xF8F8FA, 0x9A9AA4, 0xFAFAFB].map { Color(hex: $0) }
            : [0xD6D6DB, 0x4A4A50, 0xB9B9BF, 0x3A3A3F, 0xCDCDD2, 0x47474D, 0xC4C4CA, 0x3C3C41, 0xD6D6DB].map { Color(hex: $0) }
        ctx.fill(circle(cx, cy, outer), with: .conicGradient(Gradient(colors: sweep), center: CGPoint(x: cx, y: cy)))
        for i in 0..<56 {
            let a = Double(i) * .pi * 2 / 56
            let c = CGFloat(cos(a)), s = CGFloat(sin(a))
            var tick = Path()
            tick.move(to: CGPoint(x: cx + c * outer * 0.885, y: cy + s * outer * 0.885))
            tick.addLine(to: CGPoint(x: cx + c * outer * 0.985, y: cy + s * outer * 0.985))
            let tickInk: Color = i % 2 == 1 ? (light ? .white.opacity(0.4) : .white.opacity(0.19)) : (light ? .black.opacity(0.33) : .black.opacity(0.5))
            ctx.stroke(tick, with: .color(tickInk), lineWidth: 0.9)
        }
        ctx.stroke(circle(cx, cy, outer - 0.5), with: .linearGradient(Gradient(colors: light ? [.white, Color(hex: 0x7E7E88)] : [Color(hex: 0xE8E8EC), Color(hex: 0x202024)]), startPoint: CGPoint(x: cx, y: cy - outer), endPoint: CGPoint(x: cx, y: cy + outer)), lineWidth: 1.1)
        let inner = outer * 0.8
        ctx.stroke(circle(cx, cy, inner + 0.6), with: .color(.black.opacity(light ? 0.4 : 0.55)), lineWidth: 1.2)
        ctx.fill(circle(cx, cy, inner), with: .linearGradient(Gradient(colors: light ? [Color(hex: 0xD3D3D9), Color(hex: 0xFBFBFC)] : [Color(hex: 0x161619), Color(hex: 0x3B3B40)]), startPoint: CGPoint(x: cx, y: cy - inner), endPoint: CGPoint(x: cx, y: cy + inner)))
        ctx.stroke(circle(cx, cy, inner - 1.2), with: .color(.white.opacity(light ? 0.55 : 0.13)), lineWidth: 0.8)
        draw(.edit, in: &ctx, cx: cx, cy: cy + 0.9, f: inner, ink: light ? .white.opacity(0.8) : .black.opacity(0.33))
        draw(.edit, in: &ctx, cx: cx, cy: cy, f: inner, ink: light ? Color(hex: 0x3A3A40) : Color(hex: 0xF1F1F4))
    }

    private func draw(_ glyph: Glyph, in ctx: inout GraphicsContext, cx: CGFloat, cy: CGFloat, f: CGFloat, ink: Color) {
        switch glyph {
        case .gear:
            let stroke = StrokeStyle(lineWidth: f * 0.07, lineCap: .round, lineJoin: .round)
            var path = Path()
            for i in 0..<8 {
                let a = Double(i) * .pi / 4
                let pts: [(CGFloat, Double)] = [(0.35, -13), (0.46, -8.5), (0.46, 8.5), (0.35, 13)]
                for (k, p) in pts.enumerated() {
                    let ang = a + p.1 * .pi / 180
                    let pt = CGPoint(x: cx + CGFloat(cos(ang)) * f * p.0, y: cy + CGFloat(sin(ang)) * f * p.0)
                    if i == 0 && k == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
                }
            }
            path.closeSubpath()
            ctx.stroke(path, with: .color(ink), style: stroke)
            ctx.stroke(circle(cx, cy, f * 0.15), with: .color(ink), style: stroke)
        case .flash(let mode):
            let stroke = StrokeStyle(lineWidth: f * 0.07, lineCap: .round, lineJoin: .round)
            var bolt = Path()
            bolt.move(to: CGPoint(x: cx + f * 0.1, y: cy - f * 0.46))
            bolt.addLine(to: CGPoint(x: cx - f * 0.2, y: cy + f * 0.04))
            bolt.addLine(to: CGPoint(x: cx - f * 0.02, y: cy + f * 0.04))
            bolt.addLine(to: CGPoint(x: cx - f * 0.1, y: cy + f * 0.46))
            bolt.addLine(to: CGPoint(x: cx + f * 0.2, y: cy - f * 0.06))
            bolt.addLine(to: CGPoint(x: cx + f * 0.02, y: cy - f * 0.06))
            bolt.closeSubpath()
            if mode == 2 { ctx.fill(bolt, with: .color(ink)) }
            ctx.stroke(bolt, with: .color(ink), style: stroke)
            if mode == 0 {
                var slash = Path()
                slash.move(to: CGPoint(x: cx - f * 0.36, y: cy - f * 0.4))
                slash.addLine(to: CGPoint(x: cx + f * 0.36, y: cy + f * 0.4))
                ctx.stroke(slash, with: .color(ink), style: stroke)
            }
        case .theme(let pale):
            if pale {
                var moon = Path()
                moon.addEllipse(in: CGRect(x: cx - f * 0.36, y: cy - f * 0.36, width: f * 0.72, height: f * 0.72))
                moon.addEllipse(in: CGRect(x: cx + f * 0.2 - f * 0.31, y: cy - f * 0.14 - f * 0.31, width: f * 0.62, height: f * 0.62))
                ctx.fill(moon, with: .color(ink), style: FillStyle(eoFill: true))
            } else {
                let stroke = StrokeStyle(lineWidth: f * 0.075, lineCap: .round)
                ctx.stroke(circle(cx, cy, f * 0.2), with: .color(ink), style: stroke)
                for i in 0..<8 {
                    let a = Double(i) * .pi / 4
                    var ray = Path()
                    ray.move(to: CGPoint(x: cx + CGFloat(cos(a)) * f * 0.34, y: cy + CGFloat(sin(a)) * f * 0.34))
                    ray.addLine(to: CGPoint(x: cx + CGFloat(cos(a)) * f * 0.5, y: cy + CGFloat(sin(a)) * f * 0.5))
                    ctx.stroke(ray, with: .color(ink), style: stroke)
                }
            }
        case .layout:
            let stroke = StrokeStyle(lineWidth: f * 0.07, lineCap: .round, lineJoin: .round)
            let halfW = f * 0.46, halfH = f * 0.32, top = cy - halfH + f * 0.04
            let body = CGRect(x: cx - halfW, y: top, width: halfW * 2, height: halfH * 2)
            ctx.stroke(Path(roundedRect: body, cornerRadius: f * 0.1), with: .color(ink), style: stroke)
            var hump = Path()
            hump.move(to: CGPoint(x: cx - halfW * 0.42, y: top))
            hump.addLine(to: CGPoint(x: cx - halfW * 0.26, y: top - f * 0.11))
            hump.addLine(to: CGPoint(x: cx + halfW * 0.26, y: top - f * 0.11))
            hump.addLine(to: CGPoint(x: cx + halfW * 0.42, y: top))
            ctx.stroke(hump, with: .color(ink), style: stroke)
            let lensY = (body.maxY + top) / 2
            ctx.stroke(circle(cx, lensY, f * 0.17), with: .color(ink), style: stroke)
            ctx.fill(circle(cx + halfW * 0.68, top + f * 0.1, f * 0.03), with: .color(ink))
        case .edit:
            let stroke = StrokeStyle(lineWidth: f * 0.07, lineCap: .round)
            for i in 0..<3 {
                let y = cy + CGFloat(i - 1) * f * 0.3
                var line = Path()
                line.move(to: CGPoint(x: cx - f * 0.42, y: y))
                line.addLine(to: CGPoint(x: cx + f * 0.42, y: y))
                ctx.stroke(line, with: .color(ink), style: stroke)
                let kx = cx + [-0.18, 0.2, -0.05][i] * f * 0.5
                ctx.fill(circle(kx, y, f * 0.085), with: .color(ink))
            }
        }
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
