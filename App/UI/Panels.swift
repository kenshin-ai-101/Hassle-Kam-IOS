import LunaCore
import SwiftUI
import UniformTypeIdentifiers

/// 滤镜抽屉（XPAN 从右侧滑出，X2D 浮在机身上）。列表、调色板和强度条与参考项目 PalettePanel 对应。
struct FilterPanel: View {
    @Environment(CameraModel.self) private var model
    @State private var importing = false
    @State private var naming: Naming?
    enum Naming: Identifiable { case save, renamePreset(Preset), renameLUT(LUTEntry); var id: String { switch self { case .save: return "s"; case .renamePreset(let p): return p.id; case .renameLUT(let l): return l.id } } }
    @State private var name = ""

    /// X2D 列表只放滤镜名；调色板单独浮在取景框角落。XPAN 仍把调色板放在抽屉底部。
    var showsPad = true
    var body: some View {
        @Bindable var model = model
        VStack(spacing: 8) {
            ScrollViewReader { sv in
                ScrollView(showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        if model.lutMode {
                            header(T("MẶC ĐỊNH")); row(T("Gốc"), "", model.settings.look.lutID == nil && model.settings.look.filter == 0 && model.settings.presetID == nil) { model.selectLUT(nil); model.selectFilter(0) }
                            header(T("LUT CỦA TÔI"))
                            ForEach(model.library.luts) { e in row(e.name, "LUT", model.settings.look.lutID == e.id) { model.selectLUT(e.id) }.contextMenu { Button(T("Đổi tên")) { name = e.name; naming = .renameLUT(e) }; Button(T("Xoá LUT"), role: .destructive) { model.deleteLUT(e) } } }
                            Button { importing = true } label: { Label(model.importing ? T("Đang xử lý LUT, vui lòng chờ…") : "+ .cube", systemImage: "square.and.arrow.down").font(.ui(size: 12, weight: .semibold)).foregroundStyle(Theme.orange).frame(maxWidth: .infinity).frame(height: 36).background(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.orange.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4]))) }.disabled(model.importing).padding(.top, 4)
                        } else {
                            ForEach(Filters.names.indices, id: \.self) { i in
                                if i == 1 { header("LUNA.4I - AI COLOR") } else if i == 4 { header(T("CÓ SẴN")) }
                                row(Filters.names[i], Filters.caption(i), model.settings.presetID == nil && model.settings.look.lutID == nil && model.settings.look.filter == i, new: Filters.names[i] == "Vivo FILM" && !model.settings.seenVivoFilm, look: { var l = LookState(); l.filter = i; return l }()) { model.selectFilter(i) }.id(i)
                            }
                            if !model.library.presets.isEmpty { header(T("CỦA TÔI")) }
                            ForEach(model.library.presets) { p in
                                row(p.name, T("Của tôi"), model.settings.presetID == p.id, look: p.look) { model.selectPreset(p) }.contextMenu {
                                    Button(T("Đổi tên")) { name = p.name; naming = .renamePreset(p) }
                                    Button(T("Ghi đè bằng chỉnh sửa hiện tại")) { model.overwrite(p) }
                                    Button(T("Xoá bộ lọc"), role: .destructive) { model.deletePreset(p) }
                                }
                            }
                        }
                    }
                }.onAppear { sv.scrollTo(model.settings.look.filter, anchor: .center) }
            }
            if showsPad {
                PalettePad(tone: $model.settings.look.tone, color: $model.settings.look.color).frame(height: 104)
                HStack(spacing: 6) {
                    Slider(value: Binding(get: { Double(model.settings.look.strength) }, set: { model.settings.look.strength = Int($0.rounded()) }), in: 0...100).tint(Theme.orange)
                    Text("\(model.settings.look.strength)").font(.ui(size: 11, weight: .semibold).monospacedDigit()).foregroundStyle(.white).frame(width: 26)
                }
            }
        }
        .padding(10)
        .onAppear { if model.requestSave { model.requestSave = false; save() } }
        .fileImporter(isPresented: $importing, allowedContentTypes: [UTType(filenameExtension: "cube") ?? .data, .data], allowsMultipleSelection: true) { r in if case .success(let u) = r { model.importLUTs(u) } }
        .alert(naming.map { if case .save = $0 { return T("Tên bộ lọc mới") } else { return T("Đổi tên") } } ?? "", isPresented: Binding(get: { naming != nil }, set: { if !$0 { naming = nil } })) {
            TextField("", text: $name)
            Button(T("Lưu")) {
                let n = name.trimmingCharacters(in: .whitespaces); guard !n.isEmpty, let k = naming else { return }
                switch k { case .save: model.savePreset(n)
                case .renamePreset(let p): if let i = model.library.presets.firstIndex(where: { $0.id == p.id }) { model.library.presets[i].name = n }
                case .renameLUT(let l): model.library.renameLUT(l.id, n) }
            }
            Button(T("Huỷ"), role: .cancel) {}
        }
    }
    private func header(_ t: String) -> some View { Text(t).font(.ui(size: 9.5, weight: .heavy)).tracking(1).foregroundStyle(.white.opacity(0.45)).padding(.top, 8).padding(.leading, 4) }
    private func row(_ n: String, _ c: String, _ sel: Bool, new: Bool = false, look: LookState? = nil, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            HStack(spacing: 8) {
                if let l = look { let sw = Filters.swatch(l); ZStack { ForEach(sw.indices, id: \.self) { i in Circle().fill(Color(.sRGB, red: sw[i].0, green: sw[i].1, blue: sw[i].2)).frame(width: 13, height: 13).offset(x: CGFloat(i) * 7 - 3.5) } }.frame(width: 22) }
                VStack(alignment: .leading, spacing: 0) { Text(n).font(.ui(size: 12.5, weight: sel ? .bold : .medium)).lineLimit(1); if !c.isEmpty { Text(c).font(.ui(size: 9.5)).opacity(0.55).lineLimit(1) } }
                Spacer(minLength: 0); if new { NewBadge() }
            }
            .foregroundStyle(sel ? Theme.orange : .white).padding(.horizontal, 8).frame(height: 40)
            .background(RoundedRectangle(cornerRadius: 10).fill(sel ? Theme.orange.opacity(0.14) : .white.opacity(0.04)))
        }.pressable(0.98)
    }
    func save() { name = T("Bộ lọc {0}", model.library.presets.count + 1); naming = .save }
}

/// 调色板：竖轴 暗 ↔ 亮，横轴 淡 ↔ 浓，范围 -100…100。双击归零。
/// 拖动时照原版 IIOII：高亮点变大，周围两圈光晕，附近的点阵跟着变亮变大。
struct PalettePad: View {
    @Environment(CameraModel.self) private var model
    @Binding var tone: Int
    @Binding var color: Int
    @State private var motion = PadMotion()
    @State private var lastTap = Date.distantPast
    var body: some View {
        GeometryReader { g in padBody(size: g.size) }
    }

    private func padBody(size: CGSize) -> some View {
        let w = size.width, h = size.height, pad: CGFloat = 14
        let target = knobTarget(width: w, height: h, pad: pad)
        let accent = padAccent()
        return TimelineView(.animation) { timeline in
            Canvas { ctx, canvas in
                motion.step(to: target, now: timeline.date)
                drawPad(ctx: &ctx, size: canvas, accent: accent)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .contentShape(Rectangle())
        .gesture(drag(width: w, height: h, pad: pad))
    }

    private func knobTarget(width w: CGFloat, height h: CGFloat, pad: CGFloat) -> CGPoint {
        CGPoint(x: pad + (CGFloat(color) / 100 + 1) / 2 * max(1, w - pad * 2),
                y: pad + (1 - CGFloat(tone) / 100) / 2 * max(1, h - pad * 2))
    }

    private func padAccent() -> Color {
        guard let s = Filters.swatch(model.settings.look).first else { return Color(hex: 0xE6E6E6) }
        return Color(.sRGB, red: s.0, green: s.1, blue: s.2)
    }

    private func drag(width w: CGFloat, height h: CGFloat, pad: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0).onChanged { v in
            if !motion.held {
                motion.held = true
                motion.pressTarget = 1
                let now = Date()
                if now.timeIntervalSince(lastTap) < 0.32 { color = 0; tone = 0; Haptics.tick() }
                lastTap = now
            }
            applyDrag(v.location, width: w, height: h, pad: pad)
        }.onEnded { _ in
            motion.held = false
            motion.pressTarget = 0
        }
    }

    private func applyDrag(_ p: CGPoint, width w: CGFloat, height h: CGFloat, pad: CGFloat) {
        let nx = clamp((p.x - pad) / max(1, w - pad * 2), 0, 1)
        let ny = clamp((p.y - pad) / max(1, h - pad * 2), 0, 1)
        let c = Int((nx * 2 - 1) * 100), t = Int((1 - ny * 2) * 100)
        let c2 = abs(c) <= 4 ? 0 : c, t2 = abs(t) <= 4 ? 0 : t
        if (c2 == 0) != (color == 0) || (t2 == 0) != (tone == 0) { Haptics.tick() }
        color = c2; tone = t2
    }

    private func drawPad(ctx: inout GraphicsContext, size: CGSize, accent: Color) {
        let w = size.width, h = size.height, pad: CGFloat = 14, press = motion.press
        let rect = CGRect(origin: .zero, size: size)
        ctx.fill(Path(roundedRect: rect, cornerRadius: 10), with: .linearGradient(Gradient(colors: [Color(hex: 0x6A6A70), accent]), startPoint: .zero, endPoint: CGPoint(x: w, y: 0)))
        ctx.fill(Path(roundedRect: rect, cornerRadius: 10), with: .linearGradient(Gradient(stops: [.init(color: .white.opacity(0.47), location: 0), .init(color: .clear, location: 0.5), .init(color: .black.opacity(0.67), location: 1)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        let knob = motion.shown
        let reach = (press * 14 + 22)
        let step = max(1, (w - pad * 2) / 8)
        let rows = max(1, Int(((h - pad * 2) / step).rounded()))
        let rowStep = (h - pad * 2) / CGFloat(rows)
        for r in 0...rows {
            let y = pad + CGFloat(r) * rowStep
            for c in 0..<9 {
                let x = pad + CGFloat(c) * step
                let dx = x - knob.x, dy = y - knob.y
                let d2 = (dx * dx + dy * dy) / (reach * reach)
                let glow = d2 > 9 ? 0 : CGFloat(exp(-Double(d2)))
                let axis = abs(dx) < step * 0.5 || abs(dy) < rowStep * 0.5
                var alpha = ((press * 0.6 + 0.4) * glow * 0.65) + 0.3
                if axis { alpha = max(alpha, 0.62) }
                var radius = (((press * 0.65 + 0.35) * glow * 1.7) + 1) * 1.15
                if axis { radius *= 1.2 }
                ctx.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)), with: .color(.white.opacity(Double(min(1, alpha)))))
            }
        }
        ctx.stroke(Path(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), cornerRadius: 10), with: .color(.white.opacity(0.4)), lineWidth: 1)
        let label = Color.white.opacity(0.6)
        ctx.draw(Text(T("Sáng")).font(.ui(size: 8)).foregroundStyle(label), at: CGPoint(x: w / 2, y: 8))
        ctx.draw(Text(T("Tối")).font(.ui(size: 8)).foregroundStyle(label), at: CGPoint(x: w / 2, y: h - 8))
        ctx.draw(Text(T("Nhạt")).font(.ui(size: 8)).foregroundStyle(label), at: CGPoint(x: 16, y: h / 2 - 9))
        ctx.draw(Text(T("Đậm")).font(.ui(size: 8)).foregroundStyle(label), at: CGPoint(x: w - 16, y: h / 2 - 9))
        let radius = press * 7.4 + 3.6
        if press > 0.01 {
            ctx.fill(Path(ellipseIn: CGRect(x: knob.x - radius * 2.3, y: knob.y - radius * 2.3, width: radius * 4.6, height: radius * 4.6)), with: .color(.white.opacity(Double(press) * 34 / 255)))
            ctx.fill(Path(ellipseIn: CGRect(x: knob.x - radius * 1.6, y: knob.y - radius * 1.6, width: radius * 3.2, height: radius * 3.2)), with: .color(.white.opacity(Double(press) * 56 / 255)))
        }
        ctx.fill(Path(ellipseIn: CGRect(x: knob.x - radius, y: knob.y - radius, width: radius * 2, height: radius * 2)), with: .color(.white))
    }
}

/// 高亮点的跟随和按下放大。原版每帧靠近目标 38%，按下 200ms 弹到最大，松开 280ms 收回。
final class PadMotion {
    var shown = CGPoint(x: -1, y: -1)
    var press: CGFloat = 0
    var pressTarget: CGFloat = 0
    var held = false
    private var last = Date()
    func step(to target: CGPoint, now: Date) {
        let dt = CGFloat(min(0.05, now.timeIntervalSince(last)))
        last = now
        if shown.x < 0 { shown = target }
        let follow = 1 - pow(0.62, dt * 60)
        shown.x += (target.x - shown.x) * follow
        shown.y += (target.y - shown.y) * follow
        if abs(target.x - shown.x) < 0.4 && abs(target.y - shown.y) < 0.4 { shown = target }
        let span: CGFloat = pressTarget > press ? 0.2 : 0.28
        let delta = dt / span
        if pressTarget > 0 {
            press = min(1.18, press + delta * 1.25)
            if press > 1, pressTarget == 1 { press = max(1, press - delta) }
        } else {
            press = max(0, press - delta)
        }
    }
}

/// 编辑面板：“相机”参数（曝光补偿、快门、ISO、白平衡、对焦）和“色彩”微调。
struct EditPanel: View {
    @Environment(CameraModel.self) private var model
    var onSave: () -> Void
    var body: some View {
        @Bindable var model = model
        let c = model.settings.cam
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 10) {
                HStack { Text(T("Chỉnh sửa")).font(.ui(size: 15, weight: .bold)); Spacer(); Button(T("Đặt lại")) { model.resetEdit() }.font(.ui(size: 12, weight: .semibold)).foregroundStyle(Theme.orange) }
                sec(T("MÁY ẢNH"))
                if c.isManualExposure { Text(T("S/ISO thủ công: EV tạm không có tác dụng.")).font(.ui(size: 10)).foregroundStyle(Color(hex: 0xFFD36B)) }
                slider("EV", value: Double(c.ev), range: -3...3, step: 1.0 / 3, text: String(format: "%+.1f", c.ev)) { model.settings.cam.ev = Float($0) }
                chips(T("Tốc độ (S)"), ["AUTO"] + CamParams.shutters.map(ShotText.shutter), c.seconds.flatMap { s in CamParams.shutters.firstIndex(of: s).map { $0 + 1 } } ?? 0) { model.settings.cam.seconds = $0 == 0 ? nil : CamParams.shutters[$0 - 1] }
                chips("ISO", ["AUTO"] + CamParams.isos.map { String(Int($0)) }, c.iso.flatMap { i in CamParams.isos.firstIndex(of: i).map { $0 + 1 } } ?? 0) { model.settings.cam.iso = $0 == 0 ? nil : CamParams.isos[$0 - 1] }
                chips(T("Cân bằng trắng (WB)"), ["AUTO"] + CamParams.whites.map(\.name), c.wb.flatMap { w in CamParams.whites.firstIndex { $0.id == w }.map { $0 + 1 } } ?? 0) { model.settings.cam.wb = $0 == 0 ? nil : CamParams.whites[$0 - 1].id }
                HStack { Text(T("Lấy nét (AF / MF)")).font(.ui(size: 11)).opacity(0.7); Spacer(); Button(c.focus == nil ? "AF" : "MF") { model.settings.cam.focus = c.focus == nil ? model.readout.lensPosition : nil }.font(.ui(size: 11, weight: .bold)).foregroundStyle(c.focus == nil ? .white : Theme.orange) }
                if let f = c.focus { Slider(value: Binding(get: { Double(f) }, set: { model.settings.cam.focus = Float($0) }), in: 0...1).tint(Theme.orange) }
                sec(T("MÀU SẮC"))
                adj(T("Tương phản"), \.contrast); adj(T("Lạnh ↔ Ấm"), \.temp); adj(T("Lục lam ↔ Đỏ sậm"), \.tint); adj(T("Bão hoà"), \.sat); adj(T("Sắc nét (áp dụng khi chụp)"), \.sharp, 0...100)
                Button(action: onSave) { Text(T("+  Lưu thành bộ lọc")).font(.ui(size: 13, weight: .semibold)).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 38).background(Capsule().fill(Theme.orange)) }.pressable(0.97).padding(.top, 4)
            }.foregroundStyle(.white).padding(12)
        }
    }
    private func sec(_ t: String) -> some View { Text(t).font(.ui(size: 9.5, weight: .heavy)).tracking(1).opacity(0.45).padding(.top, 4) }
    private func slider(_ t: String, value: Double, range: ClosedRange<Double>, step: Double, text: String, set: @escaping (Double) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 0) { HStack { Text(t).font(.ui(size: 11)).opacity(0.7); Spacer(); Text(text).font(.ui(size: 11, weight: .semibold).monospacedDigit()) }
            Slider(value: Binding(get: { value }, set: { set(($0 / step).rounded() * step) }), in: range).tint(Theme.orange) }
    }
    private func adj(_ t: String, _ k: WritableKeyPath<AdjustState, Int>, _ r: ClosedRange<Double> = -100...100) -> some View {
        slider(t, value: Double(model.settings.look.adjust[keyPath: k]), range: r, step: 1, text: "\(model.settings.look.adjust[keyPath: k])") { model.settings.look.adjust[keyPath: k] = Int($0) }
    }
    private func chips(_ t: String, _ items: [String], _ sel: Int, _ pick: @escaping (Int) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(t).font(.ui(size: 11)).opacity(0.7)
            ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 5) { ForEach(items.indices, id: \.self) { i in Button { pick(i); Haptics.tick() } label: { Text(items[i]).font(.ui(size: 11, weight: i == sel ? .bold : .medium)).foregroundStyle(i == sel ? .white : .white.opacity(0.75)).padding(.horizontal, 9).frame(height: 26).background(Capsule().fill(i == sel ? Theme.orange : .white.opacity(0.08))) } } } }
        }
    }
}

/// 面板容器：XPAN 为右侧 144pt 抽屉，X2D 浮在机身右侧。
struct PanelHost: View {
    @Environment(CameraModel.self) private var model
    var height: CGFloat
    var body: some View {
        if let p = model.panel, !(model.isX2D && p == .filters) {
            HStack(spacing: 0) {
                Color.black.opacity(0.001).onTapGesture { model.panel = nil }
                Group {
                    switch p {
                    case .filters: FilterPanel()
                    case .edit: EditPanel { model.panel = .filters; model.requestSave = true }
                    }
                }
                .frame(width: p == .edit ? 260 : 196).frame(maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 18).fill(Color(hex: 0xF2161618)).overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(.white.opacity(0.12))))
                .padding(.vertical, 10).padding(.trailing, 6)
            }
            .transition(.move(edge: .trailing).combined(with: .opacity))
        }
    }
}

/// X2D 滤镜：点滤镜键或 LUT 键后，滤镜卡出现在手柄上，列表从卡片下方展开，亮暗/深浅浮在取景框角落。
struct X2dFilterChrome: View {
    @Environment(CameraModel.self) private var model
    var card: CGRect, pad: CGRect, colors: Theme.X2D
    var body: some View {
        @Bindable var model = model
        if model.panel == .filters {
            // 坐标按整屏计算；空白处不拦截点击，快门和其他按键仍可使用
            ZStack(alignment: .topLeading) {
            FilterCard(colors: colors).frame(card)
            PalettePad(tone: $model.settings.look.tone, color: $model.settings.look.color)
                .frame(width: pad.width, height: pad.height)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0xE6161618)))
                .position(x: pad.midX, y: pad.midY)
                .transition(.scale(scale: 0.86).combined(with: .opacity))
            }
        }
    }
}
