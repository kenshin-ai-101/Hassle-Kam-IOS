import LunaCore
import SwiftUI

/// X2D II 机身。设计稿 958×438，坐标照搬参考项目 MainUi.layoutX2d（px/py 换算）。
struct X2dScreen: View {
    @Environment(CameraModel.self) private var model
    var size: CGSize, safeR: CGFloat

    var body: some View {
        let w = size.width, h = size.height, m: CGFloat = 6, availW = w - safeR - 2 * m
        let s = min(availW / 958, (h - 2 * m) / 438), extra = max(0, availW / s - 958), bt = (h - 438 * s) / 2
        let px: (CGFloat) -> CGFloat = { m + ($0 - 22) * s }, py: (CGFloat) -> CGFloat = { bt + ($0 - 20) * s }
        let c = Theme.X2D(green: model.settings.x2dGreen)
        let vfW = (564 - 76) * s, vf = CGRect(x: px(76), y: py(40), width: vfW, height: vfW * 3 / 4)
        let inner = model.settings.wide169 ? CGRect(cx: vf.midX, cy: vf.midY, w: vfW, h: vfW * 9 / 16) : vf
        let keyW = max(28 * s, 30), kh = 80 * s, kx = px(599.5), hit = max(26 * s, 30), lutD = max(38 * s, 30)
        let gripMid = 812.5 + extra / 2, grip = CGRect(x: px(647), y: py(31), width: px(978 + extra) - px(647), height: py(448) - py(31))
        let slab = CGRect(x: px(63), y: py(31), width: px(626) - px(63), height: py(448) - py(31)), bezel = CGRect(x: px(72), y: py(36), width: px(572) - px(72), height: py(443) - py(36))
        let shSz = 96 * s / 0.92, shC = CGPoint(x: px(883.5 + extra), y: py(326.5))
        let cardW = 141 * s, cardH = max(52 * s, 46), card = CGRect(cx: px(869.5 + extra), cy: py(208), w: cardW, h: cardH)
        ZStack(alignment: .topLeading) {
            Theme.background(classic: true, light: false)
            LinearGradient(colors: c.body, startPoint: .top, endPoint: .bottom)
            RoundedRectangle(cornerRadius: 16 * s).fill(c.slab).overlay(RoundedRectangle(cornerRadius: 16 * s).strokeBorder(.white.opacity(0.25))).frame(slab)
            RoundedRectangle(cornerRadius: 12 * s).fill(Color(hex: 0x1C1819)).overlay(alignment: .bottom) { Color(hex: 0x0D0B0B).frame(height: bezel.maxY - vf.maxY) }.clipShape(RoundedRectangle(cornerRadius: 12 * s)).frame(bezel)
            // 屏幕下方黑边上的 HASSELBLAD 字标（原版 x2d_wordmark，宽度铺满 197–443，竖直居中在黑边里）
            let wordW = px(443) - px(197), wordH = wordW * 48 / 462
            Image("X2dWordmark").resizable().frame(CGRect(cx: (px(197) + px(443)) / 2, cy: (vf.maxY + bezel.maxY) / 2, w: wordW, h: wordH)).allowsHitTesting(false)
            Circle().fill(Color(hex: 0xC8D1D9)).frame(CGRect(cx: px(600), cy: py(425), w: 9 * s, h: 9 * s))
            X2dGrip(green: model.settings.x2dGreen, colors: c.grip, radius: 26 * s).frame(grip)
            // 手柄上压印的“X2D II · HANDMADE IN SWEDEN”（原版 x2d_engrave）：暗色字形，外加向右下偏 0.9 点的细亮边，做出下凹的感觉
            let engW = 92 * s, engH = engW * 110 / 132, eng = CGRect(cx: px(783.5), cy: py(382.5), w: engW, h: engH)
            Image("X2dEngrave").resizable().foregroundStyle(Color(hex: 0x3CFFFFFF)).frame(eng.offsetBy(dx: 0.9, dy: 0.9)).allowsHitTesting(false)
            Image("X2dEngrave").resizable().foregroundStyle(Color(hex: 0xC4000000)).frame(eng).allowsHitTesting(false)

            FinderLayer(radius: 4).frame(inner)
            if model.settings.wide169 { VStack { Color.black.frame(height: (vf.height - inner.height) / 2); Spacer(); Color.black.frame(height: (vf.height - inner.height) / 2) }.frame(vf).allowsHitTesting(false) }
            X2dHud().frame(inner).allowsHitTesting(false)
            if model.boot != .off { BootScreen().frame(vf) }
            let padW = max(inner.width * 0.34, 128), padH = padW * 0.8
            // 原版 Il1：取景框右下角
            let pad = CGRect(x: inner.maxX - 7 - padW, y: inner.maxY - 7 - padH, width: padW, height: padH)
            let list = CGRect(x: card.minX, y: card.maxY + 6 * s, width: card.width, height: max(80, py(438) - card.maxY - 6 * s))
            X2dFilterChrome(card: card, pad: pad, colors: c).frame(width: w, height: h)

            // 机身左侧：设置、闪光灯、HDR
            SideKey(kind: .gear, colors: c) { model.sheet = .settings }.frame(CGRect(cx: px(42), cy: py(91), w: hit, h: 78 * s))
            SideKey(kind: .flash(model.settings.flash), colors: c) { model.cycleFlash() }.frame(CGRect(cx: px(42), cy: py(157), w: hit, h: max(30 * s, 30)))
            HDRButton(x2d: true).frame(CGRect(cx: px(42), cy: py(363), w: hit, h: 78 * s))
            // 屏幕右侧四个键
            X2dKey(colors: c, active: model.panel == .filters && !model.lutMode, icon: .filters) { model.toggleFilters() }.frame(CGRect(cx: kx, cy: py(89.5), w: keyW, h: kh))
            X2dKey(colors: c, active: model.panel == .edit, icon: .edit) { model.panel = model.panel == .edit ? nil : .edit }.frame(CGRect(cx: kx, cy: py(181.5), w: keyW, h: kh))
            Thumb(round: false).frame(CGRect(cx: kx, cy: py(273) - 8, w: keyW - 7, h: keyW - 7))
            X2dKey(colors: c, active: false, icon: .body) { model.sheet = .capture }.frame(CGRect(cx: kx, cy: py(364.5), w: keyW, h: kh))
                .overlay { if let t = model.started, model.developing > 0 { ProcTimer(start: t).rotationEffect(.degrees(-90)).frame(width: kh, height: keyW).position(x: kx, y: py(364.5)) } }
            // 手柄：LUT、拨盘、光圈、模式、镜头、拨盘开关、快门、滤镜卡
            LUTKey(round: true).frame(CGRect(cx: px(674 + extra / 2), cy: py(90), w: lutD, h: lutD))
            Dial().frame(CGRect(cx: px(gripMid), cy: py(90), w: 220 * s, h: 38 * s))
            StarButton().frame(CGRect(cx: px(951 + extra / 2), cy: py(90), w: lutD, h: lutD))
            ModeButton(colors: c).frame(CGRect(cx: px(gripMid + 110) - 62 * s, cy: py(117) + max(28 * s, 26) / 2, w: 124 * s, h: max(28 * s, 26)))
            let n = CGFloat(max(1, model.stops.count)), top = py(90) + lutD / 2 + 14 * s, bot = max(grip.maxY - 18 * s, top + 72 * s)
            let sc = min(40 * s / 33, max(0.55, (bot - top - 12) / (n * 33 + (n - 1) * 9)))
            let side = max(44, 33 * sc), pickW = side, pickH = n * side + (n - 1) * 9 * sc
            LensPicker(scale: sc, millimeters: true).frame(CGRect(cx: px(707.5), cy: n >= 4 ? (top + bot) / 2 : clamp(py(244), top + pickH / 2, max(bot - pickH / 2, top + pickH / 2)), w: pickW, h: pickH))
            DialSwitch().frame(CGRect(cx: px(823.5 + extra), cy: py(275), w: max(38 * s, 30), h: max(38 * s, 30)))
            if model.boot == .standby { PowerBeacon().frame(CGRect(cx: shC.x, cy: shC.y, w: shSz * 2.08, h: shSz * 2.08)) }
            if model.settings.timer { TimerLever(hub: shSz * 0.92 * 0.30).position(shC) }
            ShutterButton(x2d: true).frame(CGRect(cx: shC.x, cy: shC.y, w: shSz * 0.92, h: shSz * 0.92))
                .simultaneousGesture(LongPressGesture(minimumDuration: 0.6).onEnded { _ in model.powerOn() })
            // 下拉列表画在快门之后，避免被快门圆盘挡住
            if model.panel == .filters, model.filterListOpen {
                FilterPanel(showsPad: false)
                    .frame(width: list.width, height: list.height)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0xF2161618)).overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.white.opacity(0.18))))
                    .position(x: list.midX, y: list.midY)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            NightBadge().frame(CGRect(cx: vf.midX, cy: vf.minY + 28, w: 78, h: 32))
            if model.showModes { Color.black.opacity(0.001).onTapGesture { model.showModes = false }; ModePopup(colors: c).position(x: px(gripMid + 110) - 62 * s, y: py(117) + max(28 * s, 26) + 8 + CGFloat(model.modeList.count) * 17 + 10) }
            if model.showStops { Color.black.opacity(0.001).onTapGesture { withAnimation { model.showStops = false } }; StarPopup(green: model.settings.x2dGreen).position(x: grip.midX, y: grip.midY) }
        }
    }
}

/// 取景框内的参数显示。
struct X2dHud: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        let r = model.readout, s = model.settings, mf = s.cam.focus != nil
        ZStack {
            // 原版 IlO1l：右侧俯仰尺、底部横滚尺，圆点随手机姿态走，到位后填白
            PoseScales(roll: model.roll, pitch: model.pitch)
            VStack {
                HStack(alignment: .top) {
                    // 原版 IlO1l 左上角是光线亮度：图标、四格信号和场景名，不是第二枚 HDR
                    SceneMeter(tier: Self.lightTier(seconds: r.seconds, iso: r.iso, aperture: r.aperture))
                    Spacer()
                    VStack(alignment: .trailing, spacing: 3) {
                        Text("ISO \(r.iso > 0 ? String(Int(r.iso)) : "--")")
                        HStack(spacing: 4) { Text(mf ? "MF" : "AF").padding(.horizontal, 4).background(RoundedRectangle(cornerRadius: 3).fill(mf ? .white : .clear)).foregroundStyle(mf ? .black : .white).overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(.white)); if !mf { Text("C") } }
                    }
                }
                Spacer()
                HStack {
                    Text(model.manual ? "M" : "P").fontWeight(.heavy)
                    Text(s.cam.ev == 0 ? "0.0" : String(format: "%+.1f", s.cam.ev))
                    Spacer(); Text(ShotText.aperture(Double(r.aperture))); Spacer(); Text(r.seconds > 0 ? ShotText.shutter(r.seconds) : "--"); Spacer()
                    Text("[\(model.remaining)]")
                }
            }
            .font(.ui(size: 12, weight: .semibold).monospacedDigit()).foregroundStyle(.white).shadow(color: .black.opacity(0.6), radius: 2).padding(.horizontal, 10).padding(.vertical, 8)
        }
    }

    /// 与原版 l1I0 相同：按 EV 和 ISO 分成充足、适中、偏暗、暗光四档。
    static func lightTier(seconds: Double, iso: Float, aperture: Float) -> Int {
        guard seconds > 0, iso > 0 else { return -1 }
        let n = Double(aperture > 0.5 ? aperture : 2), ev = log2((n * n) / seconds) - log2(Double(max(iso, 25)) / 100)
        if ev >= 8.5 && iso <= 160 { return 0 }
        if ev >= 5.5 && iso <= 380 { return 1 }
        if ev >= 2.5 && iso <= 1500 { return 2 }
        return 3
    }
}

/// 取景框左上角的光线亮度格。格数：充足 4、适中 3、偏暗 2、暗光 1。
struct SceneMeter: View {
    var tier: Int
    var body: some View {
        if (0..<4).contains(tier) {
            let tint = [Color(hex: 0xF3C45A), Color(hex: 0xE6E8EE), Theme.orange, Color(hex: 0xF59D45)][tier]
            let lit = [4, 3, 2, 1][tier]
            let name = [T("Đủ Sáng"), T("Sáng vừa"), T("Thiếu sáng nhẹ"), T("Tối")][tier]
            HStack(spacing: 5) {
                SceneGlyph(tier: tier, tint: tint).frame(width: 12, height: 12)
                HStack(alignment: .bottom, spacing: 1.5) {
                    ForEach(0..<4, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 0.8).fill(i < lit ? tint : .white.opacity(0.22))
                            .frame(width: 2.2, height: 4.5 + CGFloat(i) * 1.6)
                    }
                }
                Text(name).font(.ui(size: 9.8, weight: .semibold)).foregroundStyle(tier == 3 ? Color(hex: 0xFFD8BA) : Color(hex: 0xF5F5F7))
            }
            .padding(.horizontal, 7).frame(height: 20)
            .background(Capsule().fill(Color(hex: 0x820B0B0F)))
            .overlay(Capsule().strokeBorder(.white.opacity(0.26), lineWidth: 0.9))
        }
    }
}

struct SceneGlyph: View {
    var tier: Int, tint: Color
    var body: some View {
        Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2), r = min(size.width, size.height) / 2
            let stroke = StrokeStyle(lineWidth: 1.1, lineCap: .round)
            if tier == 0 {
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r * 0.44, y: c.y - r * 0.44, width: r * 0.88, height: r * 0.88)), with: .color(tint), style: stroke)
                for i in 0..<8 {
                    let a = Double(i) * .pi / 4
                    var ray = Path()
                    ray.move(to: CGPoint(x: c.x + CGFloat(cos(a)) * r * 0.68, y: c.y + CGFloat(sin(a)) * r * 0.68))
                    ray.addLine(to: CGPoint(x: c.x + CGFloat(cos(a)) * r * 1.02, y: c.y + CGFloat(sin(a)) * r * 1.02))
                    ctx.stroke(ray, with: .color(tint), style: stroke)
                }
            } else if tier == 1 {
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r * 0.82, y: c.y - r * 0.82, width: r * 1.64, height: r * 1.64)), with: .color(tint), style: stroke)
                var half = Path()
                half.addArc(center: c, radius: r * 0.82, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false)
                half.closeSubpath()
                ctx.fill(half, with: .color(tint))
            } else if tier == 2 {
                let base = c.y + r * 0.3
                var line = Path(); line.move(to: CGPoint(x: c.x - r * 0.96, y: base)); line.addLine(to: CGPoint(x: c.x + r * 0.96, y: base))
                ctx.stroke(line, with: .color(tint), style: stroke)
                var arc = Path()
                arc.addArc(center: CGPoint(x: c.x, y: base), radius: r * 0.56, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
                ctx.stroke(arc, with: .color(tint), style: stroke)
            } else {
                var moon = Path()
                moon.addEllipse(in: CGRect(x: c.x - r * 0.7, y: c.y - r * 0.7, width: r * 1.4, height: r * 1.4))
                moon.addEllipse(in: CGRect(x: c.x - r * 0.15, y: c.y - r * 0.95, width: r * 1.2, height: r * 1.2))
                ctx.fill(moon, with: .color(tint), style: FillStyle(eoFill: true))
            }
        }
    }
}

/// 原版 IlO1l 的两条姿态尺。右侧跟俯仰，底部跟横滚；±15° 铺满尺长，到位后圆点填白。
struct PoseScales: View {
    var roll: Float
    var pitch: Float
    @State private var rollLevel = false
    @State private var pitchLevel = false
    var body: some View {
        Canvas { ctx, size in
            let ink = Color.white.opacity(0.60)
            let rx = size.width - 30, y0 = size.height * 0.32, y1 = size.height * 0.76, midY = (y0 + y1) / 2
            let by = size.height - 46, x0 = size.width * 0.30, x1 = size.width * 0.70, midX = (x0 + x1) / 2
            stroke(ctx, CGPoint(x: rx, y: y0), CGPoint(x: rx, y: y1), ink)
            stroke(ctx, CGPoint(x: x0, y: by), CGPoint(x: x1, y: by), ink)
            stroke(ctx, CGPoint(x: rx - 5, y: midY), CGPoint(x: rx + 5, y: midY), ink)
            stroke(ctx, CGPoint(x: midX, y: by - 5), CGPoint(x: midX, y: by + 5), ink)
            for sign: CGFloat in [-1, 1] {
                let y = midY + (y1 - y0) * sign / 4
                stroke(ctx, CGPoint(x: rx - 3, y: y), CGPoint(x: rx + 3, y: y), ink)
                let x = midX + (x1 - x0) * sign / 4
                stroke(ctx, CGPoint(x: x, y: by - 3), CGPoint(x: x, y: by + 3), ink)
            }
            let pn = CGFloat(clamp(pitch / 15, -1, 1)), rn = CGFloat(clamp(roll / 15, -1, 1))
            bubble(ctx, CGPoint(x: rx, y: midY - (y1 - y0) * pn / 2), 8, pitchLevel)
            bubble(ctx, CGPoint(x: midX + (x1 - x0) * rn / 2, y: by), 9, rollLevel)
        }
        .shadow(color: .black.opacity(0.55), radius: 2.5, y: 1)
        .allowsHitTesting(false)
        .onAppear { settle() }
        .onChange(of: roll) { _, _ in settle() }
        .onChange(of: pitch) { _, _ in settle() }
    }

    /// 原版带迟滞：未到位要进到 1.2° 以内，到位后放到 2° 才松开。
    private func settle() {
        rollLevel = abs(roll) < (rollLevel ? 2 : 1.2)
        pitchLevel = abs(pitch) < (pitchLevel ? 2 : 1.2)
    }

    private func stroke(_ ctx: GraphicsContext, _ a: CGPoint, _ b: CGPoint, _ color: Color) {
        var p = Path(); p.move(to: a); p.addLine(to: b)
        ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
    }

    private func bubble(_ ctx: GraphicsContext, _ c: CGPoint, _ r: CGFloat, _ level: Bool) {
        let box = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
        ctx.fill(Path(ellipseIn: box), with: .color(level ? .white : Color(hex: 0xCC000000)))
        ctx.stroke(Path(ellipseIn: box), with: .color(.white), lineWidth: 1.7)
    }
}

/// 机身左侧键。原版 Il0IO：竖向胶囊、对角渐变、内圈细亮边；齿轮八齿，闪光灯按关 / 开 / 常亮三种画法。
struct SideKey: View {
    enum Kind { case gear, flash(Int) }
    var kind: Kind
    var colors: Theme.X2D
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Canvas { ctx, size in
                let inset: CGFloat = 1, r = CGRect(x: inset, y: inset, width: size.width - inset * 2, height: size.height - inset * 2)
                let rad = min(r.width, r.height) / 2
                let shape = Path(roundedRect: r, cornerRadius: rad)
                ctx.fill(shape, with: .linearGradient(Gradient(colors: colors.side), startPoint: CGPoint(x: r.minX, y: r.minY), endPoint: CGPoint(x: r.maxX, y: r.maxY)))
                ctx.stroke(shape, with: .color(Color(hex: 0xFF121213)), lineWidth: 1.2)
                ctx.stroke(Path(roundedRect: r.insetBy(dx: 1.6, dy: 1.6), cornerRadius: max(0, rad - 1.6)), with: .color(.white.opacity(0.27)), lineWidth: 0.8)
                let cx = size.width / 2, cy = size.height / 2, arm = min(r.width, r.height) * 0.3
                switch kind {
                case .gear:
                    ctx.stroke(Path(ellipseIn: CGRect(x: cx - arm * 0.55, y: cy - arm * 0.55, width: arm * 1.1, height: arm * 1.1)), with: .color(Color(hex: 0xEDEDEF)), lineWidth: 1.6)
                    for i in 0..<8 {
                        let a = Double(i) * .pi / 4, c = CGFloat(cos(a)), s = CGFloat(sin(a))
                        var tooth = Path()
                        tooth.move(to: CGPoint(x: cx + c * arm * 0.82, y: cy + s * arm * 0.82))
                        tooth.addLine(to: CGPoint(x: cx + c * arm * 1.1, y: cy + s * arm * 1.1))
                        ctx.stroke(tooth, with: .color(Color(hex: 0xEDEDEF)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    }
                case .flash(let mode):
                    var bolt = Path()
                    let h = arm * 1.2
                    bolt.move(to: CGPoint(x: cx + arm * 0.18, y: cy - h))
                    bolt.addLine(to: CGPoint(x: cx - arm * 0.62, y: cy + arm * 0.15))
                    bolt.addLine(to: CGPoint(x: cx - arm * 0.04, y: cy + arm * 0.15))
                    bolt.addLine(to: CGPoint(x: cx - arm * 0.2, y: cy + h))
                    bolt.addLine(to: CGPoint(x: cx + arm * 0.66, y: cy - arm * 0.3))
                    bolt.addLine(to: CGPoint(x: cx + arm * 0.04, y: cy - arm * 0.3))
                    bolt.closeSubpath()
                    if mode == 0 {
                        ctx.stroke(bolt, with: .color(Color(hex: 0xEDEDEF)), style: StrokeStyle(lineWidth: 1.4, lineJoin: .round))
                        var slash = Path(); slash.move(to: CGPoint(x: cx - arm * 0.95, y: cy - arm)); slash.addLine(to: CGPoint(x: cx + arm * 0.95, y: cy + arm))
                        ctx.stroke(slash, with: .color(Color(hex: 0xEDEDEF)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                    } else {
                        ctx.fill(bolt, with: .color(Theme.orange))
                        if mode == 2 { ctx.stroke(Path(ellipseIn: CGRect(x: cx - arm * 1.5, y: cy - arm * 1.5, width: arm * 3, height: arm * 3)), with: .color(Theme.orange), lineWidth: 1.2) }
                    }
                }
            }
        }.pressable(0.9)
    }
}

/// 屏幕右侧键。原版 IlO1O：圆角 8、竖向渐变、顶上一道细亮线，按下或选中时描边和图形变橙。
struct X2dKey: View {
    enum Icon { case filters, edit, body }
    var colors: Theme.X2D
    var active: Bool
    var icon: Icon
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Canvas { ctx, size in
                let r = CGRect(x: 1, y: 1, width: size.width - 2, height: size.height - 2)
                let shape = Path(roundedRect: r, cornerRadius: 8)
                ctx.fill(shape, with: .linearGradient(Gradient(colors: colors.key), startPoint: CGPoint(x: r.midX, y: r.minY), endPoint: CGPoint(x: r.midX, y: r.maxY)))
                var hi = Path(); hi.move(to: CGPoint(x: r.minX + 8, y: r.minY + 1.6)); hi.addLine(to: CGPoint(x: r.maxX - 8, y: r.minY + 1.6))
                ctx.stroke(hi, with: .color(.white.opacity(0.19)), lineWidth: 1)
                ctx.stroke(shape, with: .color(active ? Theme.orange : Color(hex: 0x2B2A2B)), lineWidth: 1.1)
                let ink = active ? Theme.orange : Color(hex: 0xE8E8EA)
                let cx = size.width / 2, cy = size.height / 2
                switch icon {
                case .filters:
                    let rad: CGFloat = 5.4, dx = rad * 0.72, dy = rad * 0.5 + cy
                    for p in [CGPoint(x: cx - dx, y: dy), CGPoint(x: cx + dx, y: dy), CGPoint(x: cx, y: cy - rad * 0.78)] {
                        ctx.stroke(Path(ellipseIn: CGRect(x: p.x - rad, y: p.y - rad, width: rad * 2, height: rad * 2)), with: .color(ink), lineWidth: 1.6)
                    }
                case .edit:
                    let knobs: [CGFloat] = [-3, 4, -1]
                    for i in 0..<3 {
                        let y = cy + CGFloat(i - 1) * 7
                        var line = Path(); line.move(to: CGPoint(x: cx - 8.5, y: y)); line.addLine(to: CGPoint(x: cx + 8.5, y: y))
                        ctx.stroke(line, with: .color(ink), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                        ctx.fill(Path(ellipseIn: CGRect(x: cx + knobs[i] - 2.4, y: y - 2.4, width: 4.8, height: 4.8)), with: .color(ink))
                    }
                case .body:
                    ctx.drawLayer { layer in
                        layer.translateBy(x: cx, y: cy)
                        layer.rotate(by: .degrees(-90))
                        layer.draw(Text("X2D II").font(.ui(size: 11.5, weight: .bold)).italic().foregroundStyle(Theme.orange).tracking(1.1), at: .zero)
                    }
                }
            }
        }.pressable(0.92)
    }
}

/// 拨盘：原版 IlO00。默认 EV；左右拖动每 16° 一档，盘心实时显示当前值；双击归零。
struct Dial: View {
    @Environment(CameraModel.self) private var model
    @State private var rot: CGFloat = 0
    @State private var acc: CGFloat = 0
    @State private var last: CGFloat?
    @State private var pressed = false
    var body: some View {
        GeometryReader { g in
            Canvas { ctx, size in paint(&ctx, size) }
                .scaleEffect(pressed ? 0.98 : 1)
                .shadow(color: .black.opacity(0.53), radius: 3, y: 1.5)
                .contentShape(Capsule())
                .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                    pressed = true
                    let d = v.translation.width - (last ?? v.translation.width)
                    last = v.translation.width
                    rot += d / max(g.size.width, 1) * 180
                    acc += d / max(g.size.width, 1) * 180
                    while abs(acc) >= 16 { let st = acc > 0 ? 1 : -1; model.dial(st); acc -= CGFloat(st) * 16 }
                }.onEnded { _ in pressed = false; last = nil; acc = 0 })
                .onTapGesture(count: 2) { model.resetDial() }
        }
    }

    /// 盘心读数。EV 与原版相同：0 显示 0.0，其余带正负号；MF 显示 AF 或当前对焦位置。
    private var readout: (label: String, value: String) {
        if model.settings.dialFocus {
            guard let f = model.settings.cam.focus else { return ("MF", "AF") }
            return ("MF", f >= 0.99 ? "∞" : String(format: "%.2f", f))
        }
        let ev = model.settings.cam.ev
        return ("EV", ev == 0 ? "0.0" : String(format: "%+.1f", ev))
    }

    /// 按原版 IlO00 重画：竖向金属渐变、圆柱白槽、两侧暗角、盘心读数胶囊和顶部橙三角。
    private func paint(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let u = size.height / 38
        let rect = CGRect(x: 1.5 * u, y: 1.5 * u, width: size.width - 3 * u, height: size.height - 3 * u)
        let radius = rect.height / 2, cx = rect.midX, half = rect.width / 2 - 9 * u
        let capsule = Path(roundedRect: rect, cornerRadius: radius)
        ctx.fill(capsule, with: .linearGradient(Gradient(stops: [
            .init(color: Color(hex: 0x333234), location: 0),
            .init(color: Color(hex: 0x454446), location: 0.45),
            .init(color: Color(hex: 0x2A292B), location: 1)
        ]), startPoint: CGPoint(x: cx, y: rect.minY), endPoint: CGPoint(x: cx, y: rect.maxY)))
        ctx.drawLayer { layer in
            layer.clip(to: capsule)
            var angle = ((rot.truncatingRemainder(dividingBy: 8) + 8).truncatingRemainder(dividingBy: 8)) - 90
            while angle < 90 {
                let rad = Double(angle) * .pi / 180, face = CGFloat(cos(rad))
                if face > 0.08 {
                    let x = CGFloat(sin(rad)) * half + cx
                    let alpha = min(255, max(0, pow(face, 1.25) * 195 + 60)) / 255
                    let inset = (1 - face) * 3.5 * u + 5 * u
                    var flute = Path()
                    flute.move(to: CGPoint(x: x, y: rect.minY + inset))
                    flute.addLine(to: CGPoint(x: x, y: rect.maxY - inset))
                    layer.stroke(flute, with: .color(.white.opacity(alpha)), style: StrokeStyle(lineWidth: max(face, 0.2) * 3.3 * u, lineCap: .round))
                }
                angle += 8
            }
            layer.fill(Path(rect), with: .linearGradient(Gradient(stops: [
                .init(color: .black.opacity(0.90), location: 0), .init(color: .clear, location: 0.22),
                .init(color: .clear, location: 0.78), .init(color: .black.opacity(0.90), location: 1)
            ]), startPoint: CGPoint(x: rect.minX, y: rect.midY), endPoint: CGPoint(x: rect.maxX, y: rect.midY)))
            layer.fill(Path(rect), with: .linearGradient(Gradient(stops: [
                .init(color: .white.opacity(0), location: 0), .init(color: .white.opacity(0.15), location: 0.5), .init(color: .white.opacity(0), location: 1)
            ]), startPoint: CGPoint(x: rect.minX + rect.width * 0.30, y: rect.midY), endPoint: CGPoint(x: rect.minX + rect.width * 0.48, y: rect.midY)))
        }
        ctx.stroke(capsule, with: .color(Color(hex: 0x171618)), lineWidth: 1.2 * u)
        let inner = rect.insetBy(dx: 1.4 * u, dy: 1.4 * u)
        ctx.stroke(Path(roundedRect: inner, cornerRadius: inner.height / 2), with: .color(pressed ? Theme.orange : .white.opacity(0.25)), lineWidth: 0.8 * u)

        let mark = readout
        let label = ctx.resolve(Text(mark.label).font(.ui(size: 10.5 * u, weight: .bold)).tracking(0.84 * u).foregroundStyle(.white))
        let value = ctx.resolve(Text(mark.value).font(.ui(size: 10 * u).monospacedDigit()).foregroundStyle(Theme.orange))
        let lw = label.measure(in: CGSize(width: 80, height: 24)).width, vw = value.measure(in: CGSize(width: 80, height: 24)).width
        let pillW = 18 * u + lw + vw + 6 * u
        let pill = CGRect(x: cx - pillW / 2, y: rect.midY - 10 * u, width: pillW, height: 20 * u)
        ctx.fill(Path(roundedRect: pill, cornerRadius: 10 * u), with: .color(Color(hex: 0xEE0B0B0C)))
        ctx.stroke(Path(roundedRect: pill, cornerRadius: 10 * u), with: .color(pressed ? Theme.orange : .white.opacity(0.20)), lineWidth: 0.8 * u)
        ctx.draw(label, at: CGPoint(x: pill.minX + 9 * u, y: pill.midY), anchor: .leading)
        ctx.draw(value, at: CGPoint(x: pill.minX + 9 * u + lw + 6 * u, y: pill.midY), anchor: .leading)

        var tip = Path()
        tip.move(to: CGPoint(x: cx - 4 * u, y: rect.minY + 0.5 * u))
        tip.addLine(to: CGPoint(x: cx + 4 * u, y: rect.minY + 0.5 * u))
        tip.addLine(to: CGPoint(x: cx, y: rect.minY + 5.5 * u))
        tip.closeSubpath()
        ctx.fill(tip, with: .color(Theme.orange))
    }
}

/// 拨盘功能开关：曝光补偿 ↔ 手动对焦（红灯）。
struct DialSwitch: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        let mf = model.settings.dialFocus
        Button { model.settings.dialFocus.toggle(); Haptics.tick(); model.say(mf ? T("拨盘：曝光补偿") : T("拨盘：手动对焦")) } label: {
            ZStack { Circle().fill(LinearGradient(colors: [Color(hex: 0x5D5C60), Color(hex: 0x39383B)], startPoint: .top, endPoint: .bottom)); Circle().fill(Color(hex: 0x141315)).padding(4); Circle().fill(mf ? Color(hex: 0xFF3B30) : Color(hex: 0x9A1B1B)).frame(width: 6, height: 6) }
        }.pressable()
    }
}

struct ModeButton: View {
    @Environment(CameraModel.self) private var model
    var colors: Theme.X2D
    var body: some View {
        let open = model.showModes, name = model.mode == .pano || model.mode == .longExp ? CaptureMode.night.title : model.mode.title
        Button { model.showModes.toggle(); Haptics.tick() } label: {
            HStack(spacing: 4) { Text(name).font(.system(size: 10.5, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(model.mode == .normal ? Color(hex: 0xD6D6DA) : .white); Image(systemName: "chevron.down").font(.system(size: 7, weight: .bold)).foregroundStyle(open ? Theme.orange : Color(hex: 0xB4B4B9)) }
                .padding(.horizontal, 8).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 7).fill(LinearGradient(colors: colors.modeBox, startPoint: .top, endPoint: .bottom))).overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(open ? Theme.orange : colors.sideFace))
        }.pressable(0.96)
    }
}
struct ModePopup: View {
    @Environment(CameraModel.self) private var model
    var colors: Theme.X2D
    var body: some View {
        VStack(spacing: 0) {
            ForEach(model.modeList, id: \.self) { m in
                let sel = m == model.mode || (m == .night && model.mode.isNight)
                Button { model.pickMode(m) } label: { Text(m.title).font(.ui(size: 12, weight: sel ? .bold : .medium)).foregroundStyle(sel ? Color(hex: 0xF58025) : .white.opacity(0.66)).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).frame(height: 34) }
                if m != model.modeList.last { Rectangle().fill(.white.opacity(0.12)).frame(height: 0.7) }
            }
        }.frame(width: 160).background(RoundedRectangle(cornerRadius: 12).fill(colors.pick(0xFF29282B, 0xFF1F2B26))).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(colors.pick(0xFF3F3E42, 0xFF34463F)))
    }
}

/// 滤镜卡：当前滤镜名和说明，点按打开滤镜面板。
struct FilterCard: View {
    @Environment(CameraModel.self) private var model
    var colors: Theme.X2D
    var body: some View {
        let sw = Filters.swatch(model.settings.look)
        Button { model.toggleFilterList() } label: {
            // 原版 IlO01：左侧一条竖向渐变色带，中间滤镜名和说明，右侧箭头随列表展开转到朝上
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(LinearGradient(colors: sw.map { Color(.sRGB, red: $0.0, green: $0.1, blue: $0.2) }, startPoint: .top, endPoint: .bottom))
                    .frame(width: 4)
                    .padding(.vertical, 8)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.filterName).font(.ui(size: 14, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
                    Text(model.lutName != nil ? "LUT" : model.settings.presetID != nil ? T("Của tôi") : Filters.caption(model.settings.look.filter)).font(.ui(size: 11.5)).foregroundStyle(Theme.orange).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
                Path { p in p.move(to: CGPoint(x: 0, y: 0)); p.addLine(to: CGPoint(x: 6, y: 6.5)); p.addLine(to: CGPoint(x: 12, y: 0)) }
                    .stroke(.white, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                    .frame(width: 12, height: 7)
                    .rotationEffect(.degrees(model.filterListOpen ? 180 : 0))
            }
            .foregroundStyle(.white).padding(.horizontal, 11).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 13).fill(colors.popup).shadow(color: .black.opacity(0.55), radius: 4, y: 2))
            .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(Theme.orange, lineWidth: 1.6))
            .overlay(alignment: .topTrailing) { if !model.settings.seenVivoFilm { NewBadge().offset(x: 4, y: -4) } }
        }.pressable(0.96)
    }
}

/// 待机时快门周围的呼吸光圈，提示长按开机。
struct PowerBeacon: View {
    @State private var t = 0.0
    var body: some View {
        ZStack { ForEach(0..<2) { i in Circle().stroke(Theme.orange.opacity(0.7 * (1 - (t + Double(i) * 0.5).truncatingRemainder(dividingBy: 1))), lineWidth: 2).scaleEffect(0.5 + 0.5 * (t + Double(i) * 0.5).truncatingRemainder(dividingBy: 1)) } }
            .allowsHitTesting(false).onAppear { withAnimation(.linear(duration: 1.8).repeatForever(autoreverses: false)) { t = 1 } }
    }
}

/// X2D II 手柄（原版 X2dDecorView 的 grip 部分）：底色、人造皮纹（x2d_leather，镜像平铺、缩放 0.9 个像素）、
/// 松石绿机身时皮纹按原版色彩矩阵（R×0.66、G×0.76、B×0.56）偏绿，上沿和左沿各一道内凹阴影，最后描一圈细亮边。
struct X2dGrip: View {
    var green: Bool, colors: [Color], radius: CGFloat
    @Environment(\.displayScale) private var displayScale
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        ZStack(alignment: .topLeading) {
            shape.fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
            // 原版位图按物理像素绘制并缩放 0.9；纹理已预先做成 2×2 镜像拼图，所以普通平铺就等于 Android 的 MIRROR 平铺
            shape.fill(ImagePaint(image: Image("X2dLeather"), scale: 0.9 / max(displayScale, 1)))
                .colorMultiply(green ? Color(red: 0.66, green: 0.76, blue: 0.56) : .white)
            GeometryReader { g in
                LinearGradient(colors: [Color(hex: 0x66000000), .clear], startPoint: .top, endPoint: .bottom).frame(height: 24)
                LinearGradient(colors: [Color(hex: 0x55000000), .clear], startPoint: .leading, endPoint: .trailing).frame(width: 18, height: g.size.height)
            }.clipShape(shape)
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.53), radius: 10, y: 4)
        .overlay(shape.strokeBorder(.white.opacity(0.25), lineWidth: 1.1))
    }
}
