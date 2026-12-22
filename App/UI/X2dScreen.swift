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
            SideKey(symbol: "gearshape.fill", colors: c) { model.sheet = .settings }.frame(CGRect(cx: px(42), cy: py(91), w: hit, h: 78 * s))
            SideKey(symbol: ["bolt.slash.fill", "bolt.fill", "bolt.circle.fill"][model.settings.flash], colors: c, tint: model.settings.flash > 0 ? Theme.orange : nil) { model.cycleFlash() }.frame(CGRect(cx: px(42), cy: py(157), w: hit, h: max(30 * s, 30)))
            HDRButton(x2d: true).frame(CGRect(cx: px(42), cy: py(363), w: hit, h: 78 * s))
            // 屏幕右侧四个键
            X2dKey(colors: c, active: model.panel == .filters && !model.lutMode) { Image(systemName: "camera.filters") } action: { model.toggleFilters() }.frame(CGRect(cx: kx, cy: py(89.5), w: keyW, h: kh))
            X2dKey(colors: c, active: model.panel == .edit) { Image(systemName: "slider.horizontal.3") } action: { model.panel = model.panel == .edit ? nil : .edit }.frame(CGRect(cx: kx, cy: py(181.5), w: keyW, h: kh))
            Thumb(round: false).frame(CGRect(cx: kx, cy: py(273) - 8, w: keyW - 7, h: keyW - 7))
            X2dKey(colors: c, active: false) { Text("X2D II").font(.ui(size: 9, weight: .heavy)).fixedSize().rotationEffect(.degrees(-90)) } action: { model.sheet = .capture }.frame(CGRect(cx: kx, cy: py(364.5), w: keyW, h: kh))
                .overlay { if let t = model.started, model.developing > 0 { ProcTimer(start: t).rotationEffect(.degrees(-90)).frame(width: kh, height: keyW).position(x: kx, y: py(364.5)) } }
            // 手柄：LUT、拨盘、光圈、模式、镜头、拨盘开关、快门、滤镜卡
            LUTKey(round: true).frame(CGRect(cx: px(674 + extra / 2), cy: py(90), w: lutD, h: lutD))
            Dial().frame(CGRect(cx: px(gripMid), cy: py(90), w: 220 * s, h: 38 * s))
            StarButton().frame(CGRect(cx: px(951 + extra / 2), cy: py(90), w: lutD, h: lutD))
            ModeButton(colors: c).frame(CGRect(cx: px(gripMid + 110) - 62 * s, cy: py(117) + max(28 * s, 26) / 2, w: 124 * s, h: max(28 * s, 26)))
            let n = CGFloat(max(1, model.stops.count)), top = py(90) + lutD / 2 + 14 * s, bot = max(grip.maxY - 18 * s, top + 72 * s)
            let sc = min(40 * s / 33, max(0.55, (bot - top - 12) / (n * 33 + (n - 1) * 9))), ph = n * 33 * sc + (n - 1) * 9 * sc + 12 * sc
            LensPicker(scale: sc, millimeters: true).frame(CGRect(cx: px(707.5), cy: n >= 4 ? (top + bot) / 2 : clamp(py(244), top + ph / 2, max(bot - ph / 2, top + ph / 2)), w: 45 * sc, h: ph))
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
        let r = model.readout, s = model.settings, lit = s.hdr == 1 || (s.hdr == 0 && model.hdrActive), mf = s.cam.focus != nil
        VStack {
            HStack(alignment: .top) {
                Text("HDR").font(.ui(size: 10, weight: .heavy)).foregroundStyle(lit ? Color(hex: 0xFFC15E) : .white.opacity(s.hdr == 2 ? 0.7 : 0.66)).padding(.horizontal, 6).padding(.vertical, 3)
                    .background(RoundedRectangle(cornerRadius: 5).fill(lit ? Color(hex: 0x52FF9424) : .black.opacity(0.48))).overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(lit ? Color(hex: 0xEEFFA438) : (s.hdr == 2 ? Color(hex: 0xFFFF5A4A) : .white.opacity(0.4))))
                    .overlay { if s.hdr == 2 { HDROffSlash(x2d: true) } }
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

struct SideKey: View {
    var symbol: String
    var colors: Theme.X2D
    var tint: Color? = nil
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            ZStack { Capsule().fill(LinearGradient(colors: colors.side, startPoint: .top, endPoint: .bottom)).padding(.horizontal, 2); Capsule().fill(colors.sideFace).padding(5); Image(systemName: symbol).font(.system(size: 11)).foregroundStyle(tint ?? Color(hex: 0xEDEDEF)) }
        }.pressable()
    }
}

struct X2dKey<L: View>: View {
    var colors: Theme.X2D
    var active: Bool
    @ViewBuilder var label: () -> L
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: 7).fill(LinearGradient(colors: colors.key, startPoint: .top, endPoint: .bottom)).overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(.white.opacity(0.19)))
                RoundedRectangle(cornerRadius: 5).fill(active ? Theme.orange : Color(hex: 0x2B2A2B)).padding(4)
                label().font(.ui(size: 13)).foregroundStyle(active ? .white : Color(hex: 0xE8E8EA))
            }
        }.pressable(0.95)
    }
}

/// 拨盘：左右拖动，每 16° 一档；双击归零。调曝光补偿或手动对焦。
struct Dial: View {
    @Environment(CameraModel.self) private var model
    @State private var rot: CGFloat = 0
    @State private var acc: CGFloat = 0
    @State private var last: CGFloat?
    var body: some View {
        GeometryReader { g in
            ZStack {
                Capsule().fill(LinearGradient(colors: [0x333234, 0x454446, 0x2A292B].map { Color(hex: $0) }, startPoint: .top, endPoint: .bottom))
                HStack(spacing: 6) { ForEach(0..<28, id: \.self) { _ in Rectangle().fill(.black.opacity(0.55)).frame(width: 1.5) } }.offset(x: rot.truncatingRemainder(dividingBy: 7.5)).clipShape(Capsule()).padding(.vertical, 4)
                LinearGradient(stops: [.init(color: .black.opacity(0.9), location: 0), .init(color: .clear, location: 0.22), .init(color: .clear, location: 0.78), .init(color: .black.opacity(0.9), location: 1)], startPoint: .leading, endPoint: .trailing).clipShape(Capsule())
                Text(model.settings.dialFocus ? "MF" : (model.settings.cam.ev == 0 ? "EV 0.0" : String(format: "EV %+.1f", model.settings.cam.ev))).font(.ui(size: 10, weight: .bold).monospacedDigit()).foregroundStyle(.white.opacity(0.85)).offset(y: -g.size.height * 0.85)
            }
            .contentShape(Capsule())
            .gesture(DragGesture(minimumDistance: 1).onChanged { v in
                let d = v.translation.width - (last ?? 0); last = v.translation.width; rot += d
                acc += d / g.size.width * 180
                while abs(acc) >= 16 { let st = acc > 0 ? 1 : -1; model.dial(st); acc -= CGFloat(st) * 16 }
            }.onEnded { _ in last = nil; acc = 0 })
            .onTapGesture(count: 2) { model.resetDial() }
        }
    }
}

/// 拨盘功能开关：曝光补偿 ↔ 手动对焦（红灯）。
struct DialSwitch: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        let mf = model.settings.dialFocus
        Button { model.settings.dialFocus.toggle(); Haptics.tick(); model.say(mf ? "拨盘：曝光补偿" : "拨盘：手动对焦") } label: {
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
            HStack(spacing: 8) {
                ZStack { ForEach(sw.indices, id: \.self) { i in Circle().fill(Color(.sRGB, red: sw[i].0, green: sw[i].1, blue: sw[i].2)).frame(width: 14, height: 14).offset(x: CGFloat(i) * 8 - 4) } }.frame(width: 24)
                VStack(alignment: .leading, spacing: 1) { Text(model.filterName).font(.ui(size: 12, weight: .bold)).lineLimit(1); Text(model.lutName != nil ? "LUT" : model.settings.presetID != nil ? T("Của tôi") : Filters.caption(model.settings.look.filter)).font(.ui(size: 9.5)).opacity(0.6).lineLimit(1) }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white).padding(.horizontal, 10).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 10).fill(colors.popup)).overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(model.panel == .filters ? Theme.orange : colors.popupEdge))
            .overlay(alignment: .topTrailing) { if !model.settings.seenVivoFilm { NewBadge().offset(x: 4, y: -4) } }
        }.pressable(0.97)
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
