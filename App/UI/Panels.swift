import HengjuanCore
import SwiftUI
import UniformTypeIdentifiers

struct PanelHost: View {
    @Environment(CameraModel.self) private var model
    var panel: CameraModel.Panel
    var trailing: CGFloat
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(panel == .styles ? "风格" : panel == .adjust ? "参数" : "模式").font(.system(size: 17, weight: .semibold, design: .serif)).foregroundStyle(Theme.paper)
                Spacer()
                IconKey(icon: "xmark", label: "关闭", size: 34) { model.panel = nil }
            }
            .padding(.top, 12).padding(.bottom, 6)
            switch panel {
            case .styles: StylePanel()
            case .adjust: AdjustPanel()
            case .modes: ModePanel()
            }
        }
        .padding(.leading, 18).padding(.trailing, trailing + 6)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Theme.chassis(model.settings.deckTone).opacity(0.97))
        .overlay(alignment: .leading) { Rectangle().fill(Theme.line).frame(width: 1) }
    }
}

// MARK: 风格

struct StylePanel: View {
    @Environment(CameraModel.self) private var model
    @State private var importing = false
    @State private var naming: Naming?
    @State private var name = ""

    enum Naming: Identifiable { case newStyle, style(FilmStyle), lut(StyleLibrary.LUTEntry)
        var id: String { switch self { case .newStyle: return "new"; case .style(let s): return s.id; case .lut(let l): return l.id } }
    }

    var body: some View {
        @Bindable var model = model
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PalettePad(point: $model.look.palette).frame(height: 132)
                ValueSlider(title: "风格强度", value: $model.look.strength, range: 0...1, neutral: 1) { "\(Int(($0 * 100).rounded()))" }
                section("随景", FilmStyle.builtIn.filter { $0.kind == .original || $0.kind == .adaptive })
                section("山水", FilmStyle.builtIn.filter { $0.kind == .look })
                section("胶卷", FilmStyle.builtIn.filter { $0.kind == .film })
                HStack {
                    header("自存"); Spacer()
                    Button("保存当前调色") { name = ""; naming = .newStyle }.font(.system(size: 13, weight: .medium)).tint(Theme.jade)
                }
                if model.library.custom.isEmpty { hint("调好颜色后可以存成自己的风格") } else { grid(model.library.custom) }
                HStack {
                    header("LUT"); Spacer()
                    Button("导入 .cube") { importing = true }.font(.system(size: 13, weight: .medium)).tint(Theme.jade)
                }
                if model.library.luts.isEmpty { hint("支持 2–65 级三维 LUT，一次最多选 10 个") } else { luts }
            }
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .fileImporter(isPresented: $importing, allowedContentTypes: [UTType(filenameExtension: "cube") ?? .data, .data], allowsMultipleSelection: true) { r in
            switch r {
            case .success(let u): Task { let rep = await model.library.importLUTs(u); model.say(rep.message, error: rep.added.isEmpty); if let f = rep.added.first { model.selectLUT(f.id) } }
            case .failure(let e): model.say(e.localizedDescription, error: true)
            }
        }
        .alert("名称", isPresented: Binding(get: { naming != nil }, set: { if !$0 { naming = nil } }), presenting: naming) { n in
            TextField("名称", text: $name)
            Button("保存") {
                switch n {
                case .newStyle: let s = model.library.saveStyle(name: name.isEmpty ? "我的风格" : name, from: model.look); var l = Look(); l.style = s; l.lutID = model.look.lutID; l.lutAmount = model.look.lutAmount; model.look = l
                case .style(let s): model.library.renameStyle(s.id, name)
                case .lut(let l): model.library.renameLUT(l.id, name)
                }
            }
            Button("取消", role: .cancel) {}
        }
    }

    private func header(_ t: String) -> some View { Text(t).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.faint) }
    private func hint(_ t: String) -> some View { Text(t).font(.system(size: 12.5)).foregroundStyle(Theme.faint) }
    private func section(_ t: String, _ s: [FilmStyle]) -> some View { VStack(alignment: .leading, spacing: 8) { header(t); grid(s) } }

    private func grid(_ s: [FilmStyle]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
            ForEach(s) { st in
                StyleTile(style: st, source: model.swatch, scene: model.scene, selected: model.look.style.id == st.id) { model.select(st) }
                    .contextMenu {
                        if st.kind == .custom {
                            Button("改名") { name = st.name; naming = .style(st) }
                            Button("删除", role: .destructive) { if model.look.style.id == st.id { model.select(FilmStyle.builtIn[0]) }; model.library.deleteStyle(st.id) }
                        }
                    }
            }
        }
    }

    private var luts: some View {
        @Bindable var model = model
        return VStack(spacing: 6) {
            row("不使用", model.look.lutID == nil) { model.selectLUT(nil) }
            ForEach(model.library.luts) { l in
                row(l.name, model.look.lutID == l.id) { model.selectLUT(l.id) }
                    .contextMenu {
                        Button("改名") { name = l.name; naming = .lut(l) }
                        Button("删除", role: .destructive) { if model.look.lutID == l.id { model.selectLUT(nil) }; model.library.deleteLUT(l.id) }
                    }
            }
            if model.look.lutID != nil { ValueSlider(title: "LUT 强度", value: $model.look.lutAmount, range: 0...1, neutral: 1) { "\(Int(($0 * 100).rounded()))" } }
        }
    }
    private func row(_ t: String, _ on: Bool, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            HStack { Text(t).lineLimit(1); Spacer(); if on { Image(systemName: "checkmark").foregroundStyle(Theme.jade) } }
                .font(.system(size: 14)).foregroundStyle(Theme.paper).padding(.horizontal, 12).frame(height: 42)
                .background(Theme.raised, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(PressStyle()).accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// 缩略图直接取当前画面，所见即所得。
struct StyleTile: View {
    var style: FilmStyle
    var source: PixelImage?
    var scene: SceneStats?
    var selected: Bool
    var action: () -> Void
    @State private var image: UIImage?

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                ZStack {
                    Theme.raised
                    if let i = image { Image(uiImage: i).resizable().scaledToFill() }
                }
                .frame(height: 54).frame(maxWidth: .infinity).clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(selected ? Theme.jade : .clear, lineWidth: 2) }
                Text(style.name).font(.system(size: 13, weight: selected ? .semibold : .regular)).foregroundStyle(selected ? Theme.jade : Theme.paper).lineLimit(1)
            }
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("\(style.name)，\(style.note)").accessibilityAddTraits(selected ? .isSelected : [])
        .task(id: source == nil) {
            guard let src = source else { return }
            var l = Look(); l.style = style
            let r = l.recipe(scene: scene)
            image = await Task.detached(priority: .utility) {
                let k = max(1, src.width / 160), w = src.width / k, h = src.height / k
                var s = PixelImage(width: w, height: h)
                for y in 0..<h { for x in 0..<w { s[x, y] = src[x * k, y * k] } }
                let o = ColorEngine(r).apply(to: s)
                guard let p = CGDataProvider(data: Data(o.data) as CFData),
                      let c = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: LookRenderer.p3, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: p, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return nil }
                return UIImage(cgImage: c)
            }.value
        }
    }
}

/// 左右是浓淡，上下是明暗，双击归中。
struct PalettePad: View {
    @Binding var point: PalettePoint
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let x = CGFloat(point.color + 1) / 2 * w, y = CGFloat(1 - point.tone) / 2 * h
            ZStack {
                Canvas { c, s in
                    let nx = 21, ny = 9
                    for i in 0..<nx { for j in 0..<ny {
                        let px = (CGFloat(i) + 0.5) / CGFloat(nx) * s.width, py = (CGFloat(j) + 0.5) / CGFloat(ny) * s.height
                        let near = max(0, 1 - hypot(px - x, py - y) / 46), r = 1.3 + 2.2 * near
                        c.fill(Path(ellipseIn: CGRect(x: px - r, y: py - r, width: r * 2, height: r * 2)), with: .color(Theme.paper.opacity(0.16 + 0.5 * near)))
                    } }
                }
                Circle().fill(point.isNeutral ? Theme.paper : Theme.jade).frame(width: 22, height: 22).shadow(radius: 4).position(x: x, y: y)
                label("淡").frame(maxWidth: .infinity, alignment: .leading)
                label("浓").frame(maxWidth: .infinity, alignment: .trailing)
                label("明").frame(maxHeight: .infinity, alignment: .top)
                label("暗").frame(maxHeight: .infinity, alignment: .bottom)
            }
            .background(Theme.raised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { d in
                let p = PalettePoint(color: Float(d.location.x / w) * 2 - 1, tone: 1 - Float(d.location.y / h) * 2).snapped()
                if p != point { point = p }
            })
            .simultaneousGesture(TapGesture(count: 2).onEnded { point = PalettePoint() })
        }
        .accessibilityElement().accessibilityLabel("调色盘").accessibilityValue("浓淡 \(Int(point.color * 100))，明暗 \(Int(point.tone * 100))")
    }
    private func label(_ t: String) -> some View { Text(t).font(.system(size: 11)).foregroundStyle(Theme.faint).padding(6) }
}

// MARK: 参数

struct AdjustPanel: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        @Bindable var model = model
        let l = model.limits
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                head("相机", changed: model.ev != 0 || model.manualSeconds != nil || model.manualISO != nil || model.kelvin != nil || model.focus != nil) {
                    model.ev = 0; model.manualSeconds = nil; model.manualISO = nil; model.kelvin = nil; model.focus = nil
                }
                ValueSlider(title: "曝光补偿", value: $model.ev, range: -3...3) { $0 == 0 ? "0" : String(format: "%+.1f", $0) }
                    .disabled(model.manualSeconds != nil || model.manualISO != nil).opacity(model.manualSeconds != nil || model.manualISO != nil ? 0.4 : 1)
                // 快门和 ISO 跨度很大，滑杆按对数刻度走
                AutoSlider(title: "快门", value: Binding(get: { model.manualSeconds.map { Float(log2($0)) } }, set: { model.manualSeconds = $0.map { pow(2, Double($0)) } }),
                           range: Float(log2(max(l.minSeconds, 1.0 / 16000)))...Float(log2(max(l.maxSeconds, 0.1))), current: Float(log2(max(model.readout.seconds, 1e-5)))) { ShotInfo.shutterText(pow(2, Double($0))) }
                AutoSlider(title: "ISO", value: Binding(get: { model.manualISO.map { log2f($0) } }, set: { model.manualISO = $0.map { exp2f($0) } }),
                           range: log2f(l.minISO)...log2f(max(l.maxISO, l.minISO * 2)), current: log2f(max(model.readout.iso, 1))) { "\(Int(exp2f($0).rounded()))" }
                AutoSlider(title: "白平衡", value: $model.kelvin, range: 2500...9000, current: 5200) { "\(Int(($0 / 50).rounded() * 50))K" }
                AutoSlider(title: "对焦", value: $model.focus, range: 0...1, current: model.readout.lensPosition) { $0 >= 0.99 ? "∞" : String(format: "%.2f", $0) }

                head("微调", changed: model.look.adjust != ColorRecipe()) { model.look.adjust = ColorRecipe() }.padding(.top, 8)
                signed("反差", $model.look.adjust.contrast, 0.5)
                signed("冷暖", $model.look.adjust.temperature, 0.6)
                signed("绿品", $model.look.adjust.tint, 0.6)
                signed("饱和", $model.look.adjust.saturation, 0.6)
                amount("褪色", $model.look.adjust.fade)
                amount("高光收束", $model.look.adjust.rolloff)
                amount("锐度", $model.look.adjust.sharpness)
                amount("颗粒", $model.look.adjust.grain)
                amount("光晕", $model.look.adjust.halation)
            }
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }
    private func head(_ t: String, changed: Bool, _ reset: @escaping () -> Void) -> some View {
        HStack {
            Text(t).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.faint)
            Spacer()
            if changed { Button("全部还原", action: reset).font(.system(size: 13, weight: .medium)).tint(Theme.jade) }
        }
        .frame(height: 24)
    }
    private func signed(_ t: String, _ v: Binding<Float>, _ m: Float) -> some View { ValueSlider(title: t, value: v, range: -m...m) { $0 == 0 ? "0" : String(format: "%+.0f", $0 / m * 100) } }
    private func amount(_ t: String, _ v: Binding<Float>) -> some View { ValueSlider(title: t, value: v, range: 0...1) { "\(Int(($0 * 100).rounded()))" } }
}

/// 有“自动”状态的滑杆：拖动即转为手动，点“自动”交还给系统。
struct AutoSlider: View {
    var title: String
    @Binding var value: Float?
    var range: ClosedRange<Float>
    var current: Float
    var text: (Float) -> String
    var body: some View {
        HStack(spacing: 10) {
            ValueSlider(title: title, value: Binding(get: { clamp(value ?? current, range.lowerBound, range.upperBound) }, set: { value = $0 }), range: range, neutral: range.lowerBound) { value == nil ? "自动" : text($0) }
            Button { value = nil } label: {
                Text("自动").font(.system(size: 12, weight: .semibold)).foregroundStyle(value == nil ? Theme.ink : Theme.paper)
                    .frame(width: 44, height: 28).background(value == nil ? Theme.jade : Theme.raised, in: Capsule()).frame(height: 44).contentShape(Rectangle())
            }
            .buttonStyle(PressStyle()).accessibilityLabel("\(title)自动").accessibilityAddTraits(value == nil ? .isSelected : [])
        }
    }
}

// MARK: 模式

struct ModePanel: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        @Bindable var model = model
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
                    ForEach(CaptureMode.allCases, id: \.self) { m in
                        let on = model.mode == m, ok = m.isAvailable(on: model.settings.body)
                        Button { model.setMode(m) } label: {
                            VStack(spacing: 5) { Image(systemName: icon(m)).font(.system(size: 19)); Text(m.title).font(.system(size: 13, weight: .medium)) }
                                .foregroundStyle(on ? Theme.ink : Theme.paper).frame(maxWidth: .infinity).frame(height: 62)
                                .background(on ? Theme.jade : Theme.raised, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        }
                        .buttonStyle(PressStyle()).opacity(ok ? 1 : 0.35).accessibilityHint(m.detail).accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                Text(model.mode.detail).font(.system(size: 13)).foregroundStyle(Theme.faint)
                if model.mode.usesTimedExposure { picker("曝光时长", [3.0, 5, 8, 10, 20], $model.settings.timedSeconds) { "\(Int($0)) 秒" } }
                if model.settings.body == .folio { picker("画幅", FrameFormat.formats(for: .folio), $model.settings.folioFormat) { $0.label } }
                picker("光圈星芒", Starburst.Aperture.allCases, $model.settings.aperture) { $0.label }
                toggle("构图助手", "识别主体，提示移动方向并推荐风格", $model.settings.assistant)
                toggle("构图线", nil, $model.settings.grid)
                toggle("水平仪", nil, $model.settings.level)
                FramePicker()
            }
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }
    private func icon(_ m: CaptureMode) -> String {
        switch m {
        case .standard: return "camera"; case .fast: return "hare"; case .clean: return "square.stack.3d.up"; case .rawClean: return "cpu"; case .ultra: return "arrow.up.left.and.arrow.down.right"; case .hdr: return "sun.max"
        case .night: return "moon.stars"; case .trail: return "scribble.variable"; case .live: return "livephoto"; case .double: return "circle.lefthalf.filled"; case .pano: return "pano"
        }
    }
    private func picker<T: Hashable>(_ t: String, _ v: [T], _ b: Binding<T>, _ f: @escaping (T) -> String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(t).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.faint)
            Picker(t, selection: b) { ForEach(v, id: \.self) { Text(f($0)).tag($0) } }.pickerStyle(.segmented)
        }
    }
    private func toggle(_ t: String, _ d: String?, _ b: Binding<Bool>) -> some View {
        Toggle(isOn: b) { VStack(alignment: .leading, spacing: 1) { Text(t).font(.system(size: 14)).foregroundStyle(Theme.paper); if let d { Text(d).font(.system(size: 12)).foregroundStyle(Theme.faint) } } }.tint(Theme.jade)
    }
}

struct FramePicker: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("相框").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.faint)
            ForEach(FrameStyle.allCases.filter { !$0.isHoliday || model.holidayActive || model.settings.frame == $0 }) { f in
                let on = model.settings.frame == f
                Button { model.settings.frame = f } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 1) { Text(f.title).font(.system(size: 14)).foregroundStyle(Theme.paper); Text(f.detail).font(.system(size: 12)).foregroundStyle(Theme.faint) }
                        Spacer()
                        if on { Image(systemName: "checkmark").foregroundStyle(Theme.jade) }
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8).background(Theme.raised, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(PressStyle()).accessibilityAddTraits(on ? .isSelected : [])
            }
            if model.mode == .live { Text("实况照片的静帧要和视频同画幅，拍摄时不加相框").font(.system(size: 12)).foregroundStyle(Theme.faint) }
        }
    }
}
