import LunaCore
import SwiftUI

/// 音量键提示弹窗，照参考项目 AiButtonIntroModal（AiButtonOverlays.kt）移植，圣诞版样式。
/// 出现时机与原版相同：引导结束 0.52 秒后弹出一次；本版本第一次点 LUNA.FR 时先弹出，关掉后再开始分析。
/// 弹出期间按音量加：直接关掉并切换光圈叶片，其他音量键不起作用。
/// 尺寸、颜色、字号、动画曲线都取自原版。左侧机身图原版是一张 420×500 的位图（ic_ai_btn_phone），
/// 属于原作者的素材，这里按它的轮廓、颜色和按键位置用矢量重画（见 PhoneMock），机身上的 Yume. 用工程里已有的字标。
struct VolumeKeyHint: View {
    @Environment(CameraModel.self) private var model
    @State private var appeared = false
    /// 左侧机身图所在区域、图例的自然位置（都在卡片坐标里），用来把两行图例对准图上的两颗音量键。
    @State private var phoneArea: CGRect = .zero
    @State private var legend: CGRect = .zero

    private static let space = "volHintCard"
    private static let phoneSize = CGSize(width: 420, height: 500)
    private static let ease = (0.22, 1.0, 0.36, 1.0)

    var body: some View {
        let closing = model.volHint?.closing ?? true
        let visible = appeared && !closing
        GeometryReader { g in
            // 卡片：宽取屏宽 84%（最多 620、最少 360），高取屏高 88%（最多 348、最少 264）
            let cw = max(min(g.size.width * 0.84, 620), 360), ch = max(min(g.size.height * 0.88, 348), 264)
            ZStack {
                Color(hex: 0xB4000000).contentShape(Rectangle()).onTapGesture { model.dismissVolHint() }
                    .opacity(visible ? 1 : 0)
                    .animation(curve(closing ? 0.21 : 0.26), value: visible)
                card(cw, ch).frame(width: cw, height: ch)
                    .opacity(visible ? 1 : 0)
                    .scaleEffect(visible ? 1 : closing && appeared ? 0.92 : 0.90)
                    .offset(y: visible ? 0 : closing && appeared ? 12 : 16)
                    .animation(curve(closing ? 0.22 : 0.32), value: visible)
            }.frame(width: g.size.width, height: g.size.height)
        }
        .ignoresSafeArea()
        .onAppear { appeared = true }
    }

    private func curve(_ d: Double) -> Animation { .timingCurve(Self.ease.0, Self.ease.1, Self.ease.2, Self.ease.3, duration: d) }

    // MARK: 卡片

    private func card(_ w: CGFloat, _ h: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 26)
        return ZStack(alignment: .topLeading) {
            shape.fill(LinearGradient(colors: [Color(hex: 0xFC1E141C), Color(hex: 0xFC0E1018), Color(hex: 0xFC090B12)], startPoint: .topLeading, endPoint: .bottomTrailing))
            NoelModalDecor().allowsHitTesting(false)
            HStack(spacing: 0) {
                left.frame(width: w * 0.39, height: h)
                right.frame(width: w * 0.61, height: h)
            }
            closeButton.frame(width: w, height: h, alignment: .topTrailing)
        }
        .frame(width: w, height: h)
        .coordinateSpace(name: Self.space)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color(hex: 0x52FFD9B0), lineWidth: 1.2))
        .shadow(color: .black.opacity(0.45), radius: 22, y: 10)
        .contentShape(shape)    // 点在卡片上不会落到后面的遮罩
    }

    private var left: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                (Text(T("Nút AI")) + Text(".").foregroundColor(Color(hex: 0xFF4B3A)))
                    .font(.ui(size: 24, weight: .bold)).tracking(-0.48).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
                Text("✦ NOEL").font(.ui(size: 9.5, weight: .bold)).tracking(0.76).foregroundStyle(Color(hex: 0xFFFFE5B4))
                    .padding(.horizontal, 7).padding(.vertical, 2.5)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0x36E82828)).overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color(hex: 0x66FFD2A0), lineWidth: 1)))
            }
            Text(T("Thao tác nhanh")).font(.ui(size: 12, weight: .medium)).foregroundStyle(Color(hex: 0xC8D4DCEB)).padding(.top, 3).padding(.bottom, 8)
            // 机身图：按比例缩放、水平居中、底边贴住卡片下沿（再多出 1.5 点，任何比例下都不露缝）
            GeometryReader { g in
                let s = min(g.size.width / Self.phoneSize.width, g.size.height / Self.phoneSize.height), iw = Self.phoneSize.width * s, ih = Self.phoneSize.height * s
                let area = g.frame(in: .named(Self.space))
                PhoneMock().frame(width: iw, height: ih).position(x: g.size.width / 2, y: g.size.height - ih / 2 + 1.5)
                    .onAppear { phoneArea = area }.onChange(of: area) { _, n in phoneArea = n }
            }
        }
        .padding(.leading, 22).padding(.top, 18).padding(.trailing, 6)
    }

    private var right: some View {
        VStack(alignment: .leading, spacing: 0) {
            action(.aperture, accent: 0xFFFFD060, fill: 0x2EFFC845, stroke: 0x70FFD060, title: T("Đổi lá khẩu"), key: "VOL +", sub: T("Nhấn: f/1.48–f/4 · Giữ: X2D II ↔ XPAN"))
            action(.shutter, accent: 0xFFFF5A4E, fill: 0x30FF463A, stroke: 0x72FF5A4E, title: T("Chụp ảnh"), key: "VOL − · 1×", sub: T("Nhấn 1 lần để chụp ảnh")).padding(.top, 5)
            action(.frame, accent: 0xFFFF9A5A, fill: 0x2EFF7A3D, stroke: 0x70FF9A5A, title: "Luna.Frame AI", key: "VOL − · HOLD", sub: T("Giữ phím giảm âm") + " · " + T("Phân tích bố cục & màu AI")).padding(.top, 5)
            legendRows.padding(.top, 9)
            Spacer(minLength: 0)
            HStack { Spacer(); okButton }.padding(.top, 6)
        }
        .padding(.leading, 10).padding(.top, 30).padding(.trailing, 18).padding(.bottom, 12)
    }

    // MARK: 三张功能卡

    private func action(_ icon: ActionIcon.Kind, accent: UInt32, fill: UInt32, stroke: UInt32, title: String, key: String, sub: String) -> some View {
        HStack(spacing: 10) {
            ActionIcon(kind: icon, accent: Color(hex: accent)).frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Text(title).font(.ui(size: 13.2, weight: .bold)).foregroundStyle(.white).lineLimit(1).truncationMode(.tail).frame(maxWidth: .infinity, alignment: .leading)
                    Text(key).font(.ui(size: 9.5, weight: .bold)).tracking(0.38).foregroundStyle(Color(hex: accent)).lineLimit(1).fixedSize()
                        .padding(.horizontal, 7).padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color(hex: fill)).overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(hex: stroke), lineWidth: 1)))
                }
                Text(sub).font(.ui(size: 10.8)).foregroundStyle(Color(hex: 0xD8DCE4F2)).lineLimit(2).truncationMode(.tail).padding(.top, 2)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 14).fill(LinearGradient(colors: [Color(hex: 0x1EFFFFFF), Color(hex: 0x12FFFFFF)], startPoint: .leading, endPoint: .trailing))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color(hex: 0x2EFFFFFF), lineWidth: 1)))
    }

    // MARK: 两行按键图例，自动对准机身图上的音量加、音量减

    private var legendRows: some View {
        let up = legendRow(0xFFFFD060, "VOL +", T("Tăng âm lượng")), down = legendRow(0xFFFF6B45, "VOL −", T("Giảm âm lượng"))
        let shift = legendShift()
        return VStack(alignment: .leading, spacing: 4) {
            up.offset(y: shift.up)
            down.offset(y: shift.down)
        }
        .background(GeometryReader { g in
            let f = g.frame(in: .named(Self.space))
            Color.clear.onAppear { legend = f }.onChange(of: f) { _, n in legend = n }
        })
    }

    /// 原版 syncLegendToPhone：两行的中心分别移到图上音量键的高度（加 46.1%、减 58.6%），
    /// 但不能压到上面的第三张卡，也不能超出卡片下沿 12 点，两行之间至少隔 4 点。
    private func legendShift() -> (up: CGFloat, down: CGFloat) {
        guard phoneArea.height > 0, legend.height > 0 else { return (0, 0) }
        let s = min(phoneArea.width / Self.phoneSize.width, phoneArea.height / Self.phoneSize.height), ih = Self.phoneSize.height * s
        let imgTop = phoneArea.minY + phoneArea.height - ih + 1.5
        let targetUp = imgTop + ih * 0.461, targetDown = imgTop + ih * 0.586
        let rowH = (legend.height - 4) / 2
        let curUp = legend.minY + rowH / 2, curDown = legend.minY + rowH + 4 + rowH / 2
        let cardH = phoneArea.maxY      // 机身区域一直延伸到卡片底边
        let minUp = legend.minY + rowH / 2, maxDown = cardH - 12 - rowH / 2
        let up = max(targetUp, minUp), gap = rowH + 4
        let down = min(max(targetDown, up + gap), max(maxDown, up + gap))
        return (up - curUp, down - curDown)
    }

    private func legendRow(_ c: UInt32, _ tag: String, _ label: String) -> some View {
        let rgb = c & 0xFFFFFF
        return HStack(spacing: 0) {
            Text("←").font(.ui(size: 11.5, weight: .bold)).foregroundStyle(Color(hex: c)).padding(.trailing, 4)
            Text(tag).font(.ui(size: 9.2, weight: .bold)).foregroundStyle(Color(hex: c)).padding(.horizontal, 5).padding(.vertical, 1.5)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color(hex: rgb | 0x28000000)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(hex: rgb | 0x66000000), lineWidth: 1)))
            Text(label).font(.ui(size: 11, weight: .bold)).foregroundStyle(Color(hex: 0xF0FFFFFF)).lineLimit(1).truncationMode(.tail).padding(.leading, 6)
        }
    }

    // MARK: 按钮

    /// 圣诞版立体红按钮（参考项目 NoelUiStyle.apply3dRedButton，圆角 18）。
    private var okButton: some View {
        Button { Haptics.tick(); model.dismissVolHint() } label: {
            Text(T("Đã hiểu")).font(.ui(size: 12.5, weight: .bold)).foregroundStyle(.white)
                .shadow(color: Color(hex: 0x784A0000), radius: 2.5, x: 0, y: 1.2)
                .padding(.horizontal, 20).padding(.vertical, 8)
                .background {
                    ZStack {
                        RoundedRectangle(cornerRadius: 18).fill(LinearGradient(colors: [Color(hex: 0xFFFF5E4D), Color(hex: 0xFFE82420), Color(hex: 0xFFB00E14)], startPoint: .top, endPoint: .bottom))
                            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color(hex: 0x80FFD6D0), lineWidth: 1.25))
                        GeometryReader { g in
                            RoundedRectangle(cornerRadius: 18).fill(LinearGradient(colors: [Color(hex: 0x58FFFFFF), Color(hex: 0x18FFFFFF), Color(hex: 0x00FFFFFF)], startPoint: .top, endPoint: .bottom))
                                .frame(width: max(0, g.size.width - 3), height: max(0, g.size.height - 1.5 - 13)).offset(x: 1.5, y: 1.5)
                        }
                        RoundedRectangle(cornerRadius: 16.5).strokeBorder(Color(hex: 0x48FFFFFF), lineWidth: 1).padding(1.5)
                    }
                    .shadow(color: Color(hex: 0xFFFF3B30).opacity(0.45), radius: 10, y: 4)
                }
        }.pressable(0.96)
    }

    private var closeButton: some View {
        Button { Haptics.tick(); model.dismissVolHint() } label: {
            Text("✕").font(.ui(size: 11.5)).foregroundStyle(Color(hex: 0xDCFFFFFF)).frame(width: 26, height: 26)
                .background(Circle().fill(Color(hex: 0x22FFFFFF)).overlay(Circle().strokeBorder(Color(hex: 0x36FFFFFF), lineWidth: 1)))
        }.padding(.top, 11).padding(.trailing, 11)
    }
}

/// 左侧机身图：按原版 ic_ai_btn_phone（420×500）的坐标重画。黑色机身、金属边框、前置镜头、
/// 屏幕中央 Yume. 字标；右侧三颗键：音量加（黄 F5B841，y 204–257）、音量减（橙 FF5C2A，y 264–322）、电源键（灰）。
/// 两颗音量键的中心正好在图高的 46.1% 和 58.6%，图例按这两个比例对齐。
private struct PhoneMock: View {
    var body: some View {
        Canvas { c, size in
            let k = size.width / 420
            func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect { CGRect(x: x * k, y: y * k, width: w * k, height: h * k) }
            func rr(_ rect: CGRect, _ radius: CGFloat) -> Path { Path(roundedRect: rect, cornerRadius: radius * k, style: .continuous) }
            // 右侧按键（画在机身后面，只露出边框外的 6 点）
            for (y0, y1, col) in [(204.0, 257.0, 0xFFF5B841 as UInt32), (264.0, 322.0, 0xFFFF5C2A), (359.0, 423.0, 0xFF6F7072)] {
                c.fill(rr(r(405, y0, 15, y1 - y0), 2.5), with: .color(Color(hex: col)))
            }
            // 机身：外圈金属边、细暗线、内圈边框、黑色正面（向下延伸出图外，只看得到上半部的圆角）
            c.fill(rr(r(0, 0, 414, 560), 62), with: .linearGradient(Gradient(colors: [Color(hex: 0x8C8C8E), Color(hex: 0x6C6C6E), Color(hex: 0x5D5D5F)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            c.fill(rr(r(1.8, 1.8, 410.4, 560), 60.2), with: .color(Color(hex: 0x0E0E10)))
            c.fill(rr(r(3.2, 3.2, 407.6, 560), 58.8), with: .linearGradient(Gradient(colors: [Color(hex: 0x3A3A3C), Color(hex: 0x7E7E80), Color(hex: 0x48484A)]), startPoint: CGPoint(x: 3.2 * k, y: 0), endPoint: CGPoint(x: 9 * k, y: 0)))
            c.fill(rr(r(8.5, 8.5, 397, 560), 53.5), with: .color(.black))
            // 前置镜头
            let cam = r(203, 31.5, 12, 12)
            c.fill(Path(ellipseIn: cam), with: .color(Color(hex: 0x111313)))
            c.stroke(Path(ellipseIn: cam.insetBy(dx: 0.6 * k, dy: 0.6 * k)), with: .color(Color(hex: 0x48494A)), lineWidth: 1.2 * k)
            c.fill(Path(ellipseIn: r(204.5, 35, 4, 4)), with: .color(Color(hex: 0x9D919A).opacity(0.8)))
            // Yume. 字标和红点
            c.draw(c.resolve(Image("YumeWordmark")), in: r(120, 190, 166, 80.4))
            c.fill(Path(ellipseIn: r(293.3, 237.8, 6.4, 6.4)), with: .color(Color(hex: 0xFFF81719)))
        }
    }
}

/// 三张功能卡左边的矢量图标（原版 AiActionIconView）：光圈叶片、快门、取景框加 AI 四角星。
private struct ActionIcon: View {
    enum Kind { case aperture, shutter, frame }
    var kind: Kind, accent: Color
    var body: some View {
        Canvas { c, size in
            let w = size.width, h = size.height, cx = w / 2, cy = h / 2, m = min(w, h)
            let box = Path(roundedRect: CGRect(x: 0.8, y: 0.8, width: w - 1.6, height: h - 1.6), cornerRadius: 10)
            // 图标底：上亮下暗，细描边，中间一团柔光
            c.fill(box, with: .linearGradient(Gradient(colors: [accent.opacity(0x42 / 255.0), accent.opacity(0x1A / 255.0)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            c.stroke(box, with: .color(accent.opacity(0x88 / 255.0)), lineWidth: 1.15)
            let gr = m * 0.42
            c.fill(Path(ellipseIn: CGRect(x: cx - gr, y: cy - gr, width: 2 * gr, height: 2 * gr)), with: .radialGradient(Gradient(colors: [accent.opacity(0x40 / 255.0), .clear]), center: CGPoint(x: cx, y: cy), startRadius: 0, endRadius: gr))
            switch kind {
            case .aperture:
                let r = m * 0.27, inner = r * 0.44
                c.stroke(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r)), with: .color(accent), style: StrokeStyle(lineWidth: 1.55, lineCap: .round))
                var blades = Path()
                for k in 0..<6 {
                    let a1 = Double(k) * 60 * .pi / 180, a2 = (Double(k) * 60 + 74) * .pi / 180
                    blades.move(to: CGPoint(x: cx + cos(a1) * inner, y: cy + sin(a1) * inner))
                    blades.addLine(to: CGPoint(x: cx + cos(a2) * r * 0.96, y: cy + sin(a2) * r * 0.96))
                }
                c.stroke(blades, with: .color(accent), style: StrokeStyle(lineWidth: 1.25, lineCap: .round))
                let d = r * 0.16
                c.fill(Path(ellipseIn: CGRect(x: cx - d, y: cy - d, width: 2 * d, height: 2 * d)), with: .color(.white))
            case .shutter:
                let outer = m * 0.28, inner = outer * 0.64
                c.stroke(Path(ellipseIn: CGRect(x: cx - outer, y: cy - outer, width: 2 * outer, height: 2 * outer)), with: .color(.white), lineWidth: 1.65)
                c.fill(Path(ellipseIn: CGRect(x: cx - inner, y: cy - inner, width: 2 * inner, height: 2 * inner)), with: .color(accent))
                let hx = cx - inner * 0.28, hy = cy - inner * 0.28, hr = inner * 0.22
                c.fill(Path(ellipseIn: CGRect(x: hx - hr, y: hy - hr, width: 2 * hr, height: 2 * hr)), with: .color(Color(hex: 0xAAFFFFFF)))
            case .frame:
                let b = m * 0.29, arm = b * 0.46
                var corners = Path()
                for (sx, sy) in [(-1.0, -1.0), (1.0, -1.0), (-1.0, 1.0), (1.0, 1.0)] {
                    let x = cx + sx * b, y = cy + sy * b
                    corners.move(to: CGPoint(x: x, y: y - sy * arm)); corners.addLine(to: CGPoint(x: x, y: y)); corners.addLine(to: CGPoint(x: x - sx * arm, y: y))
                }
                c.stroke(corners, with: .color(Color(hex: 0xCCFFFFFF)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                let sr = b * 0.66, mr = sr * 0.28
                var star = Path()
                star.move(to: CGPoint(x: cx, y: cy - sr))
                star.addQuadCurve(to: CGPoint(x: cx + sr, y: cy), control: CGPoint(x: cx + mr * 0.4, y: cy - mr * 0.4))
                star.addQuadCurve(to: CGPoint(x: cx, y: cy + sr), control: CGPoint(x: cx + mr * 0.4, y: cy + mr * 0.4))
                star.addQuadCurve(to: CGPoint(x: cx - sr, y: cy), control: CGPoint(x: cx - mr * 0.4, y: cy + mr * 0.4))
                star.addQuadCurve(to: CGPoint(x: cx, y: cy - sr), control: CGPoint(x: cx - mr * 0.4, y: cy - mr * 0.4))
                star.closeSubpath()
                c.fill(star, with: .color(accent))
                let d = sr * 0.20
                c.fill(Path(ellipseIn: CGRect(x: cx - d, y: cy - d, width: 2 * d, height: 2 * d)), with: .color(.white))
            }
        }
    }
}

/// 卡片上的圣诞点缀（原版 NoelModalDecorView）：两角暖红光晕、上沿一条薄雪、空白处几片雪花和光点。
private struct NoelModalDecor: View {
    var body: some View {
        Canvas { c, size in
            let w = size.width, h = size.height
            guard w > 4, h > 4 else { return }
            let all = Path(CGRect(origin: .zero, size: size))
            c.fill(all, with: .radialGradient(Gradient(stops: [.init(color: Color(hex: 0x28E82828), location: 0), .init(color: Color(hex: 0x0CFFB85C), location: 0.55), .init(color: .clear, location: 1)]),
                                              center: CGPoint(x: w * 0.12, y: h * 0.08), startRadius: 0, endRadius: w * 0.36))
            c.fill(all, with: .radialGradient(Gradient(stops: [.init(color: Color(hex: 0x22E82828), location: 0), .init(color: Color(hex: 0x08FFD898), location: 0.55), .init(color: .clear, location: 1)]),
                                              center: CGPoint(x: w * 0.90, y: h * 0.92), startRadius: 0, endRadius: w * 0.30))
            var snow = Path()
            snow.move(to: CGPoint(x: w * 0.04, y: 0)); snow.addLine(to: CGPoint(x: w * 0.78, y: 0))
            snow.addCurve(to: CGPoint(x: w * 0.34, y: 6.2), control1: CGPoint(x: w * 0.66, y: 5.5), control2: CGPoint(x: w * 0.46, y: 2.0))
            snow.addCurve(to: CGPoint(x: w * 0.04, y: 0), control1: CGPoint(x: w * 0.22, y: 9.0), control2: CGPoint(x: w * 0.12, y: 3.0))
            snow.closeSubpath()
            c.fill(snow, with: .linearGradient(Gradient(colors: [Color(hex: 0xD8FFFFFF), Color(hex: 0x55E2F0FF)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: 9)))
            flake(c, w * 0.34, h * 0.14, 9.0, 72)
            flake(c, w * 0.05, h * 0.38, 7.5, 58)
            flake(c, w * 0.06, h * 0.74, 8.0, 54)
            for (x, y, r) in [(w * 0.31, h * 0.22, 1.8), (w * 0.92, h * 0.25, 1.6), (w * 0.44, h * 0.08, 1.5)] {
                c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)), with: .color(Color(hex: 0x55FFF2D6)))
            }
        }
    }
    private func flake(_ c: GraphicsContext, _ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ alpha: Int) {
        var p = Path()
        for k in 0..<6 {
            let a = Double(k) * .pi / 3, ca = cos(a), sa = sin(a)
            p.move(to: CGPoint(x: cx, y: cy)); p.addLine(to: CGPoint(x: cx + ca * r, y: cy + sa * r))
            let bx = cx + ca * r * 0.56, by = cy + sa * r * 0.56, bl = r * 0.28
            for s in [-1.0, 1.0] { let ba = a + s * .pi / 3.2; p.move(to: CGPoint(x: bx, y: by)); p.addLine(to: CGPoint(x: bx + cos(ba) * bl, y: by + sin(ba) * bl)) }
        }
        c.stroke(p, with: .color(Color(hex: UInt32(alpha) << 24 | 0xEAF4FF)), style: StrokeStyle(lineWidth: max(1, r * 0.11), lineCap: .round))
    }
}

/// LUNA.FR 待机按钮（原版 LunaFrameView 的 idleTriggerPill）：“✦ LUNA.FR”，点按开始分析。
/// 位置照原版三种布局：XPAN 经典在取景框上方居中（下移 18 点），XPAN 极简在取景框下方黑边右侧，X2D 在取景框右下角。
struct LunaIdlePill: View {
    @Environment(CameraModel.self) private var model
    @State private var shown = false
    var body: some View {
        Button { model.tapLunaIdle() } label: {
            HStack(spacing: 0) {
                Text("✦").font(.ui(size: 11)).foregroundStyle(Color(hex: 0xFFF47B20)).padding(.trailing, 4)
                Text("LUNA.FR").font(.ui(size: 10.5, weight: .bold)).tracking(0.84).foregroundStyle(.white)
            }
            .padding(.horizontal, 10).padding(.vertical, 4.5)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color(hex: 0xC2121318)).overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color(hex: 0x88F47B20), lineWidth: 1)))
            .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
        }
        .buttonStyle(.plain)
        .opacity(shown ? 1 : 0)
        .onAppear { withAnimation(.linear(duration: 0.22)) { shown = true } }
    }
}
