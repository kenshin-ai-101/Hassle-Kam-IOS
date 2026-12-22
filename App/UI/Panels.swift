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
struct PalettePad: View {
    @Binding var tone: Int
    @Binding var color: Int
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, knob: CGFloat = 7
            let x = knob + (CGFloat(color) / 100 + 1) / 2 * max(1, w - knob * 2)
            let y = knob + (1 - CGFloat(tone) / 100) / 2 * max(1, h - knob * 2)
            ZStack {
                RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.06))
                ForEach(0..<5) { r in ForEach(0..<7) { c in Circle().fill(.white.opacity(r == 2 && c == 3 ? 0.6 : 0.22)).frame(width: 3, height: 3).position(x: w * CGFloat(c + 1) / 8, y: h * CGFloat(r + 1) / 6) } }
                Text(T("Sáng")).position(x: w / 2, y: 8); Text(T("Tối")).position(x: w / 2, y: h - 8)
                Text(T("Nhạt")).position(x: 16, y: h / 2 - 9); Text(T("Đậm")).position(x: w - 16, y: h / 2 - 9)
                Circle().fill(Theme.orange).frame(width: knob * 2, height: knob * 2).overlay(Circle().strokeBorder(.white, lineWidth: 2)).position(x: x, y: y)
                Text("Palette").font(.ui(size: 8, weight: .bold)).opacity(0.4).position(x: w - 22, y: h - 8)
            }
            .font(.ui(size: 8.5, weight: .medium)).foregroundStyle(.white.opacity(0.6))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                let nx = clamp((v.location.x - knob) / max(1, w - knob * 2), 0, 1)
                let ny = clamp((v.location.y - knob) / max(1, h - knob * 2), 0, 1)
                let c = Int((nx * 2 - 1) * 100), t = Int((1 - ny * 2) * 100)
                let c2 = abs(c) < 6 ? 0 : c, t2 = abs(t) < 6 ? 0 : t
                if (c2 == 0) != (color == 0) || (t2 == 0) != (tone == 0) { Haptics.tick() }
                color = c2; tone = t2
            })
            .onTapGesture(count: 2) { color = 0; tone = 0 }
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
