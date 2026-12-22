import LunaCore
import SwiftUI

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
            FinderLayer(radius: classic ? 4 : 0).frame(vf)
            // 左侧：设置、闪光灯、主题；左下：切换布局
            IconKey(symbol: "gearshape", light: light) { model.sheet = .settings }.frame(CGRect(cx: bx, cy: top, w: btn, h: btn))
            IconKey(symbol: ["bolt.slash", "bolt", "bolt.fill"][s.flash], light: light, tint: s.flash > 0 ? Theme.orange : nil) { model.cycleFlash() }.frame(CGRect(cx: bx + btn * 1.3, cy: top, w: btn, h: btn))
            IconKey(symbol: light ? "moon" : "sun.max", light: light) { withAnimation(.easeInOut(duration: 0.28)) { model.settings.light.toggle() } }.frame(CGRect(cx: bx + btn * (classic ? 2.6 : 1.3), cy: classic ? top : h * 0.933, w: btn, h: btn)).opacity(classic ? 1 : 0)
            IconKey(symbol: "rectangle.on.rectangle", light: light) { withAnimation(.easeInOut(duration: 0.28)) { model.settings.classic.toggle() } }.frame(CGRect(cx: bx, cy: classic ? h - by : h * 0.933, w: btn, h: btn))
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
                IconKey(symbol: "slider.horizontal.3", light: light, tint: model.panel == .edit ? Theme.orange : nil) { model.panel = model.panel == .edit ? nil : .edit }.frame(CGRect(cx: cx, cy: timer ? h * 0.268 : h * 0.334, w: btn, h: btn))
                Thumb().frame(CGRect(cx: cx, cy: h * 0.8, w: h * 0.115, h: h * 0.115))
                let ladderH: CGFloat = min(vfH * 0.9, max(52, CGFloat(model.stops.count * 52)))
                LensPicker(ladder: true).frame(CGRect(cx: vf.maxX - 34, cy: vf.midY, w: 56, h: ladderH))
                EVSlider().frame(CGRect(x: vf.minX + vfW * 0.02, y: vf.midY - evH * 0.35, width: 90, height: evH))
            } else {
                let cx = vf.maxX - vfW * 0.087, sh = h * 0.235, th = h * 0.105, gap = h * 0.02, eh = h * 0.08, fh = h * 0.085, evH = vfH * 0.55
                shutterGroup(cx: cx, cy: vf.midY, size: sh, lever: sh * 0.30)
                let tcy = min(vf.midY + sh / 2 + gap + th / 2, vf.maxY - th / 2 - vfH * 0.03), ey = vf.midY - sh / 2 - gap - eh / 2
                Thumb().frame(CGRect(cx: cx, cy: timer ? vf.maxY - th / 2 - vfH * 0.03 : tcy, w: th, h: th))
                IconKey(symbol: "slider.horizontal.3", light: false, tint: model.panel == .edit ? Theme.orange : nil) { model.panel = model.panel == .edit ? nil : .edit }.frame(timer ? CGRect(cx: cx + max(fh, eh) / 2 + gap, cy: vf.minY + vfH * 0.04 + fh / 2, w: eh, h: eh) : CGRect(cx: cx, cy: ey, w: eh, h: eh))
                FilterKey(light: false, classic: false).frame(timer ? CGRect(cx: cx - max(fh, eh) / 2 - gap, cy: vf.minY + vfH * 0.04 + fh / 2, w: fh, h: fh) : CGRect(cx: cx, cy: ey - eh / 2 - gap - fh / 2, w: fh, h: fh))
                let n = CGFloat(max(1, model.stops.count)), sc = clamp((vf.height - 24 - 12) / (n * 33 + (n - 1) * 9), 0.62, 1), pw = 33 * sc + 12 * sc
                LensPicker(scale: sc).frame(CGRect(cx: timer ? cx - sh * 0.30 * 2.75 - 6 - 14 - pw / 2 : cx - sh / 2 - 16 - pw / 2, cy: vf.midY, w: pw, h: n * 33 * sc + (n - 1) * 9 * sc + 12 * sc))
                EVSlider().frame(CGRect(x: vf.minX + vfW * 0.04, y: vf.midY - evH * 0.5, width: 90, height: evH))
            }
            // LUNA.FR 待机按钮：XPAN 极简布局放在取景框下方黑边里、靠右 8 点（参考项目 XPAN_FULL）
            if !classic, model.showsLunaIdle { LunaIdlePill().fixedSize().frame(width: vf.maxX - 8, height: h - vf.maxY, alignment: .trailing).offset(y: vf.maxY) }
            if model.showStops { Color.black.opacity(0.001).onTapGesture { withAnimation { model.showStops = false } }; StarPopup().position(x: clamp(starCx, vf.minX + 108, w - safeR - 110), y: top + starD / 2 + 6 + 100) }
        }
    }

    @ViewBuilder private func shutterGroup(cx: CGFloat, cy: CGFloat, size: CGFloat, lever: CGFloat) -> some View {
        if model.settings.timer { TimerLever(hub: lever).position(x: cx, y: cy) }
        ShutterButton(light: model.settings.light).frame(CGRect(cx: cx, cy: cy, w: size, h: size))
    }
}

/// “XPAN ›”拍摄菜单按钮。
struct MenuPill: View {
    var label: String, light: Bool, classic: Bool, action: () -> Void
    @Environment(CameraModel.self) private var model
    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) { Text(label).font(.ui(size: 13, weight: .heavy)).tracking(1); Text("›").font(.ui(size: 15, weight: .bold)).foregroundStyle(Theme.orange) }
                .foregroundStyle(light ? Color(hex: 0x111114) : .white).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Capsule().fill(light ? .white : classic ? Color(hex: 0x111113) : .black.opacity(0.4))).overlay(Capsule().strokeBorder(light ? .black.opacity(0.2) : .white.opacity(0.25)))
                .overlay(alignment: .topTrailing) { if !model.settings.seenFrames { NewBadge().offset(x: 6, y: -6) } }
        }.pressable()
    }
}
struct NewBadge: View { var body: some View { Text("NEW").font(.ui(size: 7.5, weight: .black)).foregroundStyle(.white).padding(.horizontal, 4).padding(.vertical, 1.5).background(Capsule().fill(Color(hex: 0xE82828))) } }

/// LUT 按钮：切换到 LUT 列表；没有 LUT 时直接打开导入。
struct LUTKey: View {
    @Environment(CameraModel.self) private var model
    var round: Bool
    var body: some View {
        let on = model.settings.look.lutID != nil
        Button { model.toggleLUTs() } label: {
            Text("LUT").font(.ui(size: 12, weight: .heavy)).foregroundStyle(on || (model.panel == .filters && model.lutMode) ? Theme.orange : .white.opacity(0.85)).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: round ? 100 : 10).fill(Color(hex: 0x141416))).overlay(RoundedRectangle(cornerRadius: round ? 100 : 10).strokeBorder(on || (model.panel == .filters && model.lutMode) ? Theme.orange.opacity(0.7) : .white.opacity(0.2)))
        }.pressable()
    }
}

/// 滤镜按钮：显示当前滤镜名，点开右侧滤镜抽屉。
struct FilterKey: View {
    @Environment(CameraModel.self) private var model
    var light: Bool, classic: Bool
    var body: some View {
        Button { if model.settings.look.lutID != nil { model.toggleLUTs() } else { model.toggleFilters() } } label: {
            VStack(spacing: 1) {
                if classic { Text(model.filterName).font(.system(size: 10.5, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6) } else { Image(systemName: "camera.filters").font(.system(size: 17)) }
                if classic { Text(model.lutName != nil ? "LUT" : Filters.caption(model.settings.look.filter)).font(.ui(size: 8.5)).opacity(0.65).lineLimit(1) }
            }
            .foregroundStyle(model.settings.look.isIdentity ? Theme.ink(light) : Theme.orange).padding(.horizontal, 4).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: classic ? 10 : 100).fill(light ? .black.opacity(0.06) : .white.opacity(0.08)))
            .overlay(alignment: .topTrailing) { if !model.settings.seenVivoFilm { NewBadge().offset(x: 4, y: -4) } }
        }.pressable()
    }
}
