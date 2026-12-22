import LunaCore
import SwiftUI

/// 参考项目的底部菜单：每项一个图标、标题、状态说明，开启时高亮。
struct MenuItem: Identifiable {
    var id: String { title }
    var icon: String
    var title: String
    var sub: String
    var on = false
    var new = false
    var action: () -> Void
}

struct MenuSheet: View {
    var items: [MenuItem]
    var body: some View { MenuCards(items: items, axis: .horizontal) }
}

/// 横屏时从右侧滑出的拍摄菜单，对照原版 landscape Dialog：宽度约 62%，贴右边，点空白关闭。
struct SideMenu: View {
    @Environment(CameraModel.self) private var model
    var items: [MenuItem]
    var body: some View {
        GeometryReader { g in
            let w = min(g.size.width * 0.62, 606)
            ZStack(alignment: .trailing) {
                Color.black.opacity(0.22).ignoresSafeArea().onTapGesture { model.sheet = nil }
                MenuCards(items: items, axis: .vertical)
                    .frame(width: w)
                    .frame(maxHeight: .infinity)
                    .background(
                        UnevenRoundedRectangle(cornerRadii: .init(topLeading: 30, bottomLeading: 30, bottomTrailing: 0, topTrailing: 0))
                            .fill(LinearGradient(colors: [Color(hex: 0x2B2B2E), Color(hex: 0x17171A)], startPoint: .leading, endPoint: .trailing))
                    )
                    .overlay(alignment: .leading) { Capsule().fill(.white.opacity(0.35)).frame(width: 4, height: 36).padding(.leading, 11) }
                    .transition(.move(edge: .trailing))
            }
        }
        .ignoresSafeArea()
    }
}

struct MenuCards: View {
    var items: [MenuItem]
    var axis: Axis
    var body: some View {
        let grid = axis == .vertical
        ScrollView(grid ? .vertical : .horizontal, showsIndicators: false) {
            let cells = ForEach(items) { i in
                Button { i.action(); Haptics.tick() } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack { Image(systemName: i.icon).font(.system(size: 18)).foregroundStyle(i.on ? Theme.orange : .white.opacity(0.85)); Spacer(); if i.new { NewBadge() } }
                        Spacer(minLength: 0)
                        Text(i.title).font(.ui(size: 13.5, weight: .bold)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
                        Text(i.sub).font(.ui(size: 10.5)).foregroundStyle(i.on ? Theme.orange : .white.opacity(0.55)).lineLimit(2)
                    }
                    .padding(12).frame(width: grid ? nil : 132, height: 112)
                    .frame(maxWidth: grid ? .infinity : nil)
                    .background(RoundedRectangle(cornerRadius: 16).fill(i.on ? Theme.orange.opacity(0.14) : Color(hex: 0x202024)))
                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(i.on ? Theme.orange.opacity(0.8) : .white.opacity(0.14), lineWidth: i.on ? 1.5 : 1))
                }.pressable(0.96)
            }
            if grid { LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) { cells }.padding(18) }
            else { HStack(spacing: 10) { cells }.padding(16) }
        }
    }
}

extension CameraModel {
    /// “XPAN ›”或 X2D 菜单键打开的拍摄菜单。条目与参考项目 showCaptureMenu 相同。
    var captureItems: [MenuItem] {
        let s = settings, m = mode
        var l: [MenuItem] = []
        l.append(isX2D ? MenuItem(icon: "rectangle.ratio.16.to.9", title: "65:24 (XPAN)", sub: T("Quay lại giao diện XPAN"), on: true) { [self] in sheet = nil; setBody(.xpan) }
                       : MenuItem(icon: "camera", title: "X2D II", sub: T("Giao diện Hasselblad X2D II")) { [self] in sheet = nil; setBody(.x2d) })
        if isX2D { l.append(MenuItem(icon: "rectangle.ratio.16.to.9", title: T("Tỉ lệ 16:9"), sub: s.wide169 ? T("Đang bật · Khung 16:9") : T("Tắt · Khung 4:3 mặc định"), on: s.wide169) { [self] in toggle169() }) }
        l.append(MenuItem(icon: "hare", title: T("Chụp nhanh"), sub: m == .fast ? T("Siêu nhanh · ISP máy") : T("Tắt"), on: m == .fast) { [self] in toggle(.fast) })
        if !isX2D { l.append(MenuItem(icon: "pano", title: T("Panorama XPAN"), sub: m == .pano ? T("Full cảm biến 65:24") : T("Tắt"), on: m == .pano) { [self] in toggle(.pano) }) }
        l.append(MenuItem(icon: "sparkles", title: "High quality", sub: m == .hq ? "LUNA Engine" : T("Tắt"), on: m == .hq) { [self] in toggle(.hq) })
        l.append(MenuItem(icon: "r.square", title: "HQ RAW", sub: !rawAvailable ? T("Ống kính này không có RAW") : m == .hqRaw ? "RAW · LUNA Engine" : T("Tắt"), on: m == .hqRaw) { [self] in toggle(.hqRaw) })
        if !(isX2D && s.wide169) { l.append(MenuItem(icon: "square.grid.4x3.fill", title: isX2D ? "LUNA. UP" : "UP", sub: isX2D ? (m == .up ? T("Đang bật · 100MP nội suy") : T("100MP nội suy")) : (m == .up ? "Ultra pixel · 55,8 MP" : "Ultra pixel"), on: m == .up) { [self] in toggle(.up) }) }
        l.append(MenuItem(icon: "circle.lefthalf.filled", title: T("Phơi sáng kép"), sub: m != .double ? T("Tắt") : doubleOverlay == nil ? T("Bật · chụp ảnh thứ nhất") : T("Bật · chờ ảnh thứ hai"), on: m == .double) { [self] in toggle(.double) })
        l.append(MenuItem(icon: "livephoto", title: "Live Art", sub: m == .liveArt ? T("Ảnh động · ~3s") : T("Tắt"), on: m == .liveArt) { [self] in toggle(.liveArt) })
        l.append(MenuItem(icon: "moon.stars", title: "Night ART", sub: "( LUNA. Night Art 1 )", on: m.isNight) { [self] in sheet = .nightArt })
        if m.isHQ || m.isNight { l.append(MenuItem(icon: "l.square", title: "Logo LUNA", sub: s.hqLogo ? T("Bật") : T("Tắt"), on: s.hqLogo) { [self] in settings.hqLogo.toggle() }) }
        l.append(MenuItem(icon: "ellipsis.circle", title: T("Khác"), sub: T("Khung · Âm thanh · Hẹn giờ · Lưới"), on: s.timer || s.grid, new: !s.seenFrames) { [self] in sheet = .other })
        return l
    }
    var nightItems: [MenuItem] {
        [MenuItem(icon: "timer", title: T("Phơi sáng lâu"), sub: mode == .longExp ? T("Vệt sáng · bấm để dừng") : T("Tắt"), on: mode == .longExp) { [self] in toggle(.longExp) },
         MenuItem(icon: "moon.stars", title: T("Thiếu sáng"), sub: mode == .night ? "\(settings.nightSeconds)s · LUNA Night" : T("Tắt"), on: mode == .night) { [self] in toggle(.night) }]
    }
    var otherItems: [MenuItem] {
        let s = settings, fx = (s.captureFx == 1 ? T("Màn chập") : T("Rửa film")) + (s.shutterSound == 1 ? " · Oppo" : "")
        return [MenuItem(icon: "timer", title: T("Hẹn giờ"), sub: s.timer ? T("Cần gạt · tối đa 10s") : T("Tắt"), on: s.timer) { [self] in settings.timer.toggle(); cancelTimer(); timerSeconds = 0; say(settings.timer ? T("Hẹn giờ: giữ cán gạt xoay lên để lên dây (tối đa 10s), bấm trục để bắt đầu") : T("Đã tắt hẹn giờ")) },
                MenuItem(icon: "speaker.wave.2", title: T("Hiệu ứng chụp và âm thanh"), sub: fx) { [self] in sheet = .effects },
                MenuItem(icon: "photo.artframe", title: T("Khung ảnh"), sub: s.autoFrame ? Watermark.name(s.watermark) : T("Tắt"), new: !s.seenFrames) { [self] in settings.seenFrames = true; sheet = .frames },
                MenuItem(icon: "grid", title: T("Lưới bố cục"), sub: s.grid ? "Chia 3 · 3×3" : T("Tắt"), on: s.grid) { [self] in settings.grid.toggle() }]
    }
}

/// 拍摄效果与快门声。
struct EffectsPicker: View {
    @Environment(CameraModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let names = [T("Rửa film"), T("Màn chập")], descs = [T("Đóng băng khung, âm bản → xám → ảnh bay về album. Chờ xử lý xong mới chụp tấm tiếp."), T("Chụp ngay, màn hình nháy đen một phát kèm tiếng. Bấm liên tiếp được, không chờ.")]
        VStack(alignment: .leading, spacing: 10) {
            Text(T("Hiệu ứng chụp và âm thanh")).font(.ui(size: 17, weight: .bold))
            Text(T("Chọn cách máy phản hồi và tiếng chụp khi bấm chụp.")).font(.ui(size: 12)).foregroundStyle(Theme.sub(false))
            HStack(spacing: 10) {
                ForEach(0..<2) { i in
                    Button { model.settings.captureFx = i; Haptics.tick(); if model.settings.sound { if i == 1 { Sounds.curtain(model.settings, force: true) } else { Sounds.shutter(model.settings) } }; model.say(T("Hiệu ứng chụp: {0}", names[i])); Task { try? await Task.sleep(for: .milliseconds(420)); dismiss() } } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            FxPreview(curtain: i == 1).frame(height: 96).clipShape(RoundedRectangle(cornerRadius: 10))
                            Text(names[i]).font(.ui(size: 13.5, weight: .bold)).padding(.top, 4); Text(descs[i]).font(.ui(size: 11)).foregroundStyle(Theme.sub(false)).multilineTextAlignment(.leading)
                        }.padding(10).frame(width: 170, alignment: .topLeading)
                        .background(RoundedRectangle(cornerRadius: 16).fill(Color(hex: 0x202024))).overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(model.settings.captureFx == i ? Theme.orange : .white.opacity(0.14), lineWidth: model.settings.captureFx == i ? 2 : 1))
                    }.pressable(0.97)
                }
            }
            Picker("", selection: Binding(get: { model.settings.shutterSound }, set: { model.settings.shutterSound = $0; Sounds.play($0 == 1 ? .shutter2 : .shutter, model.settings) })) { Text(T("Âm thanh màn trập cổ điển")).tag(0); Text("Oppo").tag(1) }.pickerStyle(.segmented)
        }
        .foregroundStyle(.white).padding(18).presentationDetents([.medium]).presentationBackground(Color(hex: 0x17171A))
    }
}
struct FxPreview: View {
    var curtain: Bool
    var body: some View {
        TimelineView(.animation) { t in
            let p = t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.2) / 2.2
            ZStack {
                LinearGradient(colors: [Color(hex: 0x6E9EC9), Color(hex: 0xE6DCD0)], startPoint: .top, endPoint: .bottom)
                if curtain { Color.black.opacity(p > 0.4 && p < 0.48 ? 1 : 0) }
                else { Color.white.opacity(p > 0.3 && p < 0.6 ? 0.5 : 0).blendMode(.difference); Color.gray.opacity(p > 0.45 && p < 0.7 ? 0.6 : 0) }
            }
        }
    }
}

/// 相框选择：开关 + 三组（经典、Luna、节日）。
struct FramePicker: View {
    @Environment(CameraModel.self) private var model
    @State private var tab = 0
    var body: some View {
        @Bindable var model = model
        let brand = model.settings.brandText.uppercased()
        let groups: [(String, [(Int, String)])] = [
            (brand, [(0, T("HASSELBLAD giữa, thông số dưới.")), (1, T("Viền rộng, logo XPAN góc trái.")), (2, T("Dải trắng mỏng, thông số bên phải.")), (3, T("Tên máy | logo HASSELBLAD in ngay trong ảnh, không nền.")), (4, T("Logo HASSELBLAD · Create to Inspire trong ảnh, không mã máy.")), (5, T("Nền mờ theo màu ảnh, logo HASSELBLAD trên, tên máy + thông số dưới."))]),
            ("Luna", [(6, T("Logo luna. ở giữa, thông số phía dưới.")), (7, T("Dải trắng mỏng, logo luna. trái, thông số phải.")), (8, T("Tên máy | logo luna. in ngay trong ảnh, không nền.")), (9, T("Logo luna. · Create your moment trong ảnh, không mã máy.")), (10, T("Nền mờ theo màu ảnh, logo luna. trên, tên máy dưới."))]),
            (T("Ngày lễ"), [(11, T("Khung trắng tuyết, bông tuyết đỏ, tên máy phía dưới.")), (12, T("Viền đỏ thẫm lễ hội, chữ vàng ánh kim và tên máy.")), (13, T("Nền xanh thông Noel, lá thông vàng, tên máy và thông số.")), (14, T("Bông tuyết mảnh & tên máy in trong ảnh, không viền.")), (15, T("Khung trắng đầy đặn hòa đỏ góc dưới trái & xanh lá góc trên phải, tên máy cơ học."))]),
        ]
        VStack(alignment: .leading, spacing: 10) {
            Text(T("Dấu chìm")).font(.ui(size: 17, weight: .bold))
            Text(T("Bật công tắc để chụp ra ảnh có khung + dấu chìm, tắt để chỉ lưu ảnh sạch. Chọn kiểu khung bên dưới.")).font(.ui(size: 12)).foregroundStyle(Theme.sub(false))
            Toggle(isOn: $model.settings.autoFrame) { VStack(alignment: .leading) { Text(T("Dấu chìm (ảnh có khung)")).font(.ui(size: 13.5, weight: .semibold)); Text(T("Tắt: chỉ lưu ảnh đã cắt 65:24, không khung, không chữ.")).font(.ui(size: 11)).foregroundStyle(Theme.sub(false)) } }.tint(Theme.orange)
            Picker("", selection: $tab) { ForEach(groups.indices, id: \.self) { Text(groups[$0].0).tag($0) } }.pickerStyle(.segmented)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(groups[tab].1, id: \.0) { id, d in
                        Button { model.settings.watermark = id; model.settings.autoFrame = true; Haptics.tick(); model.say(T("Dấu chìm: {0}", Watermark.name(id))) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                FrameSample(style: id).frame(height: 84)
                                Text(Watermark.name(id)).font(.ui(size: 13, weight: .bold)); Text(d.replacingOccurrences(of: "HASSELBLAD", with: brand)).font(.ui(size: 10.5)).foregroundStyle(Theme.sub(false)).multilineTextAlignment(.leading).lineLimit(3)
                            }.padding(10).frame(width: 190, height: 170, alignment: .topLeading)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0x202024))).overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(model.settings.autoFrame && model.settings.watermark == id ? Theme.orange : .white.opacity(0.14), lineWidth: model.settings.autoFrame && model.settings.watermark == id ? 2 : 1))
                        }.pressable(0.97)
                    }
                }
            }
        }
        .foregroundStyle(.white).padding(18).presentationDetents([.large]).presentationBackground(Color(hex: 0x17171A))
        .onAppear { tab = model.settings.watermark >= 11 ? 2 : model.settings.watermark >= 6 ? 1 : 0 }
    }
}

/// 相框示意图：用真实的相框绘制代码画一张示例。
struct FrameSample: View {
    @Environment(CameraModel.self) private var model
    var style: Int
    @State private var image: UIImage?
    var body: some View {
        ZStack { if let i = image { Image(uiImage: i).resizable().scaledToFit() } else { Color.white.opacity(0.06) } }
            .task(id: style) {
                let s = model.settings, cap = Caption(device: s.device, body: s.isX2D ? "X2D II" : "XPAN", facts: ShotFacts(seconds: 1.0 / 125, iso: 100, aperture: 1.8, focal35: 24, zoom: 1, rotation: 0))
                let w = 1300, h = Int(Double(w) / s.format.ratio), g = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: LookRenderer.srgb, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
                guard let g else { return }
                g.drawLinearGradient(CGGradient(colorsSpace: LookRenderer.srgb, colors: [UIColor(red: 0.43, green: 0.62, blue: 0.79, alpha: 1).cgColor, UIColor(red: 0.9, green: 0.86, blue: 0.82, alpha: 1).cgColor, UIColor(red: 0.3, green: 0.33, blue: 0.28, alpha: 1).cgColor] as CFArray, locations: [0, 0.6, 1])!, start: CGPoint(x: 0, y: h), end: .zero, options: [])
                guard let base = g.makeImage(), let o = Watermark.compose(base, rotation: 0, caption: cap, style: style, brand: s.brandText, lunaLogo: false) else { return }
                image = UIImage(cgImage: o)
            }
    }
}
