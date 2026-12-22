import LunaCore
import SwiftUI

/// 经典布局的机身外壳，照原版 Il0l：取景框金属边、上下折线、底部场景字、HASSELBLAD 铭牌和右侧螺丝。
struct XpanClassicChrome: View {
    var vf: CGRect, size: CGSize, safeL: CGFloat, light: Bool
    var scene: Int?
    var body: some View {
        Canvas { ctx, canvas in
            let w = canvas.width, h = canvas.height
            let yTop = h * 0.085, yBot = h - yTop
            let start = h * 0.095 * 0.75 + h * 0.095 * 1.3 + 8 + h * 0.095 * 0.72 + safeL
            func rail(_ y: CGFloat, _ dip: CGFloat) {
                var p = Path()
                p.move(to: CGPoint(x: start, y: y))
                p.addLine(to: CGPoint(x: vf.midX - w * 0.16 - w * 0.03, y: y))
                p.addLine(to: CGPoint(x: vf.midX - w * 0.16, y: y + dip))
                p.addLine(to: CGPoint(x: vf.midX + w * 0.16, y: y + dip))
                p.addLine(to: CGPoint(x: vf.midX + w * 0.16 + w * 0.03, y: y))
                p.addLine(to: CGPoint(x: w, y: y))
                ctx.stroke(p, with: .color(light ? .white : Color(hex: 0x08080A)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
                ctx.stroke(p, with: .color(light ? Color(hex: 0xB4B4BB) : Color(hex: 0x5A5A60)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
            }
            rail(yTop, h * 0.06)
            rail(yBot, -h * 0.06)
            let bezel = vf.insetBy(dx: -7.2, dy: -7.2)
            ctx.fill(Path(roundedRect: bezel, cornerRadius: 14), with: .linearGradient(Gradient(colors: light ? [.white, Color(hex: 0xD6D6DC), Color(hex: 0xA8A8AE), Color(hex: 0xEFEFF1)] : [Color(hex: 0xB4B4BA), Color(hex: 0x55555A), Color(hex: 0x2E2E32), Color(hex: 0x84848A)]), startPoint: CGPoint(x: bezel.midX, y: bezel.minY), endPoint: CGPoint(x: bezel.midX, y: bezel.maxY)))
            ctx.fill(Path(roundedRect: vf.insetBy(dx: -5, dy: -5), cornerRadius: 12), with: .color(.black))
            let labelY = yBot
            let plateH = min(h * 0.052, 18)
            let plate = CGRect(x: vf.midX - 84, y: yTop - plateH / 2, width: 168, height: plateH)
            ctx.fill(Path(roundedRect: plate, cornerRadius: 4), with: .linearGradient(Gradient(colors: light ? [.white, Color(hex: 0xD6D6DB)] : [Color(hex: 0x4A4A4E), Color(hex: 0x2A2A2D)]), startPoint: CGPoint(x: plate.midX, y: plate.minY), endPoint: CGPoint(x: plate.midX, y: plate.maxY)))
            ctx.stroke(Path(roundedRect: plate, cornerRadius: 4), with: .linearGradient(Gradient(colors: light ? [.white, Color(hex: 0x9A9AA2)] : [Color(hex: 0xA8A8AE), Color(hex: 0x45454A)]), startPoint: CGPoint(x: plate.midX, y: plate.minY), endPoint: CGPoint(x: plate.midX, y: plate.maxY)), lineWidth: 1.1)
            ctx.draw(Text("HASSELBLAD").font(.system(size: plateH * 0.62, weight: .bold)).italic().tracking(2.2).foregroundStyle(light ? Color(hex: 0x26262A) : Color(hex: 0xF2F2F2)), at: CGPoint(x: plate.midX, y: plate.midY))
            if let scene, (0..<4).contains(scene) {
                let names = ["Đủ Sáng", "Sáng vừa", "Thiếu sáng nhẹ", "Tối"]
                let text = T(names[scene])
                let pill = CGRect(x: vf.midX - 78, y: labelY - 12, width: 156, height: 24)
                ctx.fill(Path(roundedRect: pill, cornerRadius: 12), with: .color(light ? Color(hex: 0xF4F4F6) : Color(hex: 0x141417)))
                ctx.draw(Text(text).font(.ui(size: 11, weight: .semibold)).foregroundStyle(light ? Color(hex: 0x222226) : Color(hex: 0xECECF0)), at: CGPoint(x: pill.midX, y: pill.midY))
                let mark = "65:24"
                ctx.draw(Text(mark).font(.ui(size: 10, weight: .medium)).tracking(1.6).foregroundStyle(Color(hex: 0x8C8C94)), at: CGPoint(x: pill.maxX + 28, y: pill.midY))
            } else {
                ctx.draw(Text("XPAN  ·  65:24").font(.ui(size: min(h * 0.034, 13), weight: .bold)).tracking(2).foregroundStyle(Color(hex: 0xA9A9AF)), at: CGPoint(x: vf.midX, y: labelY))
            }
            let screw = CGPoint(x: w - w * 0.03, y: yTop)
            ctx.fill(Path(ellipseIn: CGRect(x: screw.x - 4.5, y: screw.y - 4.5, width: 9, height: 9)), with: .radialGradient(Gradient(colors: light ? [.white, Color(hex: 0x9A9AA2)] : [Color(hex: 0xD6D6DA), Color(hex: 0x4A4A4F)]), center: CGPoint(x: screw.x - 1.3, y: screw.y - 1.3), startRadius: 0, endRadius: 6))
            var slot = Path(); slot.move(to: CGPoint(x: screw.x - 3.1, y: screw.y)); slot.addLine(to: CGPoint(x: screw.x + 3.1, y: screw.y))
            ctx.stroke(slot, with: .color(Color(hex: 0x16161A)), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
        }
    }
}

/// XPAN 机身。classic：深灰底、取景框靠左、右侧一列按键；minimal：取景框居中铺满。
/// 位置比例照搬参考项目 MainUi.onLayout。
struct XpanScreen: View {
    @Environment(CameraModel.self) private var model
    var size: CGSize, safeL: CGFloat, safeR: CGFloat

    var body: some View {
        let s = model.settings, classic = s.classic, light = s.light, w = size.width, h = size.height
        let side = max(safeL, safeR), ax = classic ? safeL : side, aw = classic ? w - safeL - safeR : w - 2 * side
        let vfW = min(classic ? aw * 0.835 : aw, h * FrameFormat.pano65x24.ratio), vfH = vfW / FrameFormat.pano65x24.ratio
        let vf = CGRect(x: classic ? ax + aw * 0.008 : ax + (aw - vfW) / 2, y: (h - vfH) / 2, width: vfW, height: vfH)
        let btn = h * 0.095, by = classic ? h * 0.085 : h * 0.072, top = classic ? by : h * 0.067
        let bx = classic ? ax + btn * 0.72 + 8 : ax + aw * 0.055
        let wmW: CGFloat = 76, lutW: CGFloat = 56, lutCx = vf.maxX - wmW - 8 - lutW / 2, ledCx = lutCx - lutW / 2 - 4 - 8
        let starD: CGFloat = classic ? 30 : 28, starCx = classic ? ax + aw * 0.943 : ledCx - 8 - 14 - starD / 2
        let hdrW: CGFloat = 48, hdrCx = classic ? vf.maxX - hdrW / 2 - 4 : starCx - starD / 2 - 10 - hdrW / 2, hdrCy = classic ? h - by : top
        let nightR = classic ? ledCx - 8 - 6 : hdrCx - hdrW / 2 - 8
        let timer = s.timer
        ZStack(alignment: .topLeading) {
            Theme.background(classic: classic, light: light)
            if classic { XpanClassicChrome(vf: vf, size: size, safeL: safeL, light: light, scene: model.hdrReading?.scene).allowsHitTesting(false) }
            FinderLayer(radius: classic ? 4 : 0).frame(vf)
            // 左侧：设置、闪光灯、主题；左下：切换布局
            IconKey(glyph: .gear, light: light, classic: classic) { model.sheet = .settings }.frame(CGRect(cx: bx, cy: top, w: btn, h: btn))
            IconKey(glyph: .flash(s.flash), light: light, classic: classic) { model.cycleFlash() }.frame(CGRect(cx: bx + btn * 1.3, cy: top, w: btn, h: btn))
            IconKey(glyph: .theme(light), light: light, classic: classic) { withAnimation(.easeInOut(duration: 0.28)) { model.settings.light.toggle() } }.frame(CGRect(cx: bx + btn * (classic ? 2.6 : 1.3), cy: classic ? top : h * 0.933, w: btn, h: btn)).opacity(classic ? 1 : 0)
            IconKey(glyph: .layout, light: light, classic: classic) { withAnimation(.easeInOut(duration: 0.28)) { model.settings.classic.toggle() } }.frame(CGRect(cx: bx, cy: classic ? h - by : h * 0.933, w: btn, h: btn))
            // 顶部右侧：XPAN › 菜单、LUT、状态灯、星芒、HDR、弱光
            Group {
                if let t = model.started, model.developing > 0 { ProcTimer(start: t) } else { MenuPill(label: "XPAN", light: light, classic: classic) { model.sheet = .capture } }
            }.frame(CGRect(cx: vf.maxX - wmW / 2 - 2, cy: top, w: wmW, h: 40))
            LUTKey(round: false).frame(CGRect(cx: lutCx, cy: top, w: lutW, h: 40))
            StatusLed(mode: model.developing > 0 ? 1 : model.doneFlash ? 2 : 0).frame(CGRect(cx: ledCx, cy: top, w: 16, h: 16))
            StarButton(light: light).frame(CGRect(cx: starCx, cy: top, w: starD, h: starD))
            HDRButton(light: light).frame(CGRect(cx: hdrCx, cy: hdrCy, w: hdrW, h: 34))
            NightBadge().frame(CGRect(cx: nightR - 39, cy: top, w: 78, h: 40))
            if classic {
                let cx = ax + aw * 0.943, evH = vfH * 0.55
                shutterGroup(cx: cx, cy: h * 0.5, size: h * 0.19, lever: h * 0.19 * 0.30)
                FilterKey(light: light, classic: true).frame(CGRect(cx: cx, cy: timer ? h * 0.165 : h * 0.215, w: aw * 0.075, h: h * 0.095))
                IconKey(glyph: .edit, light: light, classic: true) { model.panel = model.panel == .edit ? nil : .edit }.frame(CGRect(cx: cx, cy: timer ? h * 0.268 : h * 0.334, w: btn, h: btn))
                Thumb().frame(CGRect(cx: cx, cy: h * 0.8, w: h * 0.115, h: h * 0.115))
                let ladderH: CGFloat = min(vfH * 0.9, max(52, CGFloat(model.stops.count * 52)))
                LensPicker(ladder: true).frame(CGRect(cx: vf.maxX - 34, cy: vf.midY, w: 72, h: ladderH))
                EVSlider().frame(CGRect(x: vf.minX + vfW * 0.02, y: vf.midY - evH * 0.35, width: 90, height: evH))
            } else {
                let cx = vf.maxX - vfW * 0.087, sh = h * 0.235, th = h * 0.105, gap = h * 0.02, eh = h * 0.08, fh = h * 0.085, evH = vfH * 0.55
                shutterGroup(cx: cx, cy: vf.midY, size: sh, lever: sh * 0.30)
                let tcy = min(vf.midY + sh / 2 + gap + th / 2, vf.maxY - th / 2 - vfH * 0.03), ey = vf.midY - sh / 2 - gap - eh / 2
                Thumb().frame(CGRect(cx: cx, cy: timer ? vf.maxY - th / 2 - vfH * 0.03 : tcy, w: th, h: th))
                IconKey(glyph: .edit, light: false, classic: false) { model.panel = model.panel == .edit ? nil : .edit }.frame(timer ? CGRect(cx: cx + max(fh, eh) / 2 + gap, cy: vf.minY + vfH * 0.04 + fh / 2, w: eh, h: eh) : CGRect(cx: cx, cy: ey, w: eh, h: eh))
                FilterKey(light: false, classic: false).frame(timer ? CGRect(cx: cx - max(fh, eh) / 2 - gap, cy: vf.minY + vfH * 0.04 + fh / 2, w: fh, h: fh) : CGRect(cx: cx, cy: ey - eh / 2 - gap - fh / 2, w: fh, h: fh))
                let n = CGFloat(max(1, model.stops.count)), sc = clamp((vf.height - 24 - 12) / (n * 33 + (n - 1) * 9), 0.62, 1), side = max(44, 33 * sc), pw = side + 12 * sc
                LensPicker(scale: sc).frame(CGRect(cx: timer ? cx - sh * 0.30 * 2.75 - 6 - 14 - pw / 2 : cx - sh / 2 - 16 - pw / 2, cy: vf.midY, w: pw, h: n * side + (n - 1) * 9 * sc + 12 * sc))
                EVSlider().frame(CGRect(x: vf.minX + vfW * 0.04, y: vf.midY - evH * 0.5, width: 90, height: evH))
            }
            // LUNA.FR 待机按钮：XPAN 极简布局放在取景框下方黑边里、靠右 8 点（参考项目 XPAN_FULL）
            if !classic, model.showsLunaIdle { LunaIdlePill().fixedSize().frame(width: vf.maxX - 8, height: h - vf.maxY, alignment: .trailing).offset(y: vf.maxY) }
            if model.showStops { Color.black.opacity(0.001).onTapGesture { withAnimation { model.showStops = false } }; StarPopup().position(x: clamp(starCx, vf.minX + 108, w - safeR - 110), y: top + starD / 2 + 6 + 100) }
        }
    }

    @ViewBuilder private func shutterGroup(cx: CGFloat, cy: CGFloat, size: CGFloat, lever: CGFloat) -> some View {
        if model.settings.timer { TimerLever(hub: lever).position(x: cx, y: cy) }
        ShutterButton(light: model.settings.light, classic: model.settings.classic).frame(CGRect(cx: cx, cy: cy, w: size, h: size))
    }
}

/// “XPAN ›”拍摄菜单按钮。
struct MenuPill: View {
    var label: String, light: Bool, classic: Bool, action: () -> Void
    @Environment(CameraModel.self) private var model
    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(label).font(.ui(size: 12, weight: .bold)).italic().tracking(1.4).foregroundStyle(Theme.orange)
                Path { p in p.move(to: CGPoint(x: 0, y: 0)); p.addLine(to: CGPoint(x: 4, y: 3.8)); p.addLine(to: CGPoint(x: 0, y: 7.6)) }
                    .stroke(light ? Color(hex: 0x111114) : .white, style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round)).frame(width: 4, height: 8)
            }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Capsule().fill(light ? .white : classic ? Color(hex: 0x111113) : .black.opacity(0.4))).overlay(Capsule().strokeBorder(light ? .black.opacity(0.2) : .white.opacity(0.25)))
                .overlay(alignment: .topTrailing) { if !model.settings.seenFrames { NewBadge().offset(x: 6, y: -6) } }
        }.pressable()
    }
}
struct NewBadge: View { var body: some View { Text(T("新")).font(.ui(size: 7, weight: .bold)).foregroundStyle(.white).frame(width: 24, height: 11).background(Capsule().fill(Color(hex: 0xE82828))) } }

/// LUT 按钮：切换到 LUT 列表；没有 LUT 时直接打开导入。
struct LUTKey: View {
    @Environment(CameraModel.self) private var model
    var round: Bool
    var body: some View {
        let on = model.settings.look.lutID != nil
        Button { model.toggleLUTs() } label: {
            Text("LUT").font(.ui(size: round ? 11 : 12, weight: .bold)).tracking(1.2).foregroundStyle(on || (model.panel == .filters && model.lutMode) ? Theme.orange : Color(hex: 0xE8E9EA)).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Capsule().fill(Color(hex: 0x111113))).overlay(Capsule().strokeBorder(on || (model.panel == .filters && model.lutMode) ? Theme.orange : .white.opacity(0.28), lineWidth: on ? 1.6 : 1))
        }.pressable()
    }
}

/// 极简布局的滤镜键：原版画的是一段胶片，上下两排齿孔。
struct FilmMark: View {
    var body: some View {
        Canvas { ctx, size in
            let ink = Color.white
            let body = CGRect(x: size.width * 0.1, y: size.height * 0.27, width: size.width * 0.8, height: size.height * 0.46)
            ctx.stroke(Path(roundedRect: body, cornerRadius: 3), with: .color(ink), lineWidth: 1.8)
            let hole = size.width * 0.06
            for i in 0..<5 {
                let x = size.width * (0.15 + 0.2 * CGFloat(i))
                ctx.fill(Path(CGRect(x: x, y: size.height * 0.31, width: hole, height: hole)), with: .color(ink))
                ctx.fill(Path(CGRect(x: x, y: size.height * 0.69 - hole, width: hole, height: hole)), with: .color(ink))
            }
        }
    }
}

/// 滤镜按钮：显示当前滤镜名，点开右侧滤镜抽屉。
struct FilterKey: View {
    @Environment(CameraModel.self) private var model
    var light: Bool, classic: Bool
    var body: some View {
        Button { if model.settings.look.lutID != nil { model.toggleLUTs() } else { model.toggleFilters() } } label: {
            Group {
                if classic {
                    // 原版经典滤镜键：上下各一道渐变细线，中间只写滤镜名
                    Text(model.filterName).font(.ui(size: 11, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
                        .foregroundStyle(light ? Color(hex: 0x111114) : .white)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .overlay(alignment: .top) { Capsule().fill(LinearGradient(colors: [.clear, Theme.orange, Color(hex: 0xFFC040), Theme.orange, .clear], startPoint: .leading, endPoint: .trailing)).frame(height: 2).padding(.horizontal, 8).padding(.top, 5) }
                        .overlay(alignment: .bottom) { Capsule().fill(LinearGradient(colors: [.clear, Theme.orange, Color(hex: 0xFFC040), Theme.orange, .clear], startPoint: .leading, endPoint: .trailing)).frame(height: 2).padding(.horizontal, 8).padding(.bottom, 5) }
                } else {
                    FilmMark().padding(8)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: classic ? 14 : 100).fill(light ? Color(hex: 0xF3F3F5) : classic ? Color(hex: 0x111113) : .black.opacity(0.4)))
            .overlay(RoundedRectangle(cornerRadius: classic ? 14 : 100).strokeBorder(light ? Color(hex: 0xC0C0C7) : .white.opacity(0.22)))
            .overlay(alignment: .topTrailing) { if !model.settings.seenVivoFilm { NewBadge().offset(x: 4, y: -4) } }
        }.pressable()
    }
}
