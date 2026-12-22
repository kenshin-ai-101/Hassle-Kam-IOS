import LunaCore
import SwiftUI
import UIKit

/// [INPUT]: 依赖 CameraModel 的设置、镜头列表与更新检查，依赖 IconPicker 的图标名单
/// [OUTPUT]: 对外提供设置页、算法说明页、应用图标选择
/// [POS]: App/UI 的设置入口，条目次序与中文版 SettingsPanel 对齐
/// [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
struct SettingsView: View {
    @Environment(CameraModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var algo = false
    @State private var lens = false
    @State private var checking = false
    @State private var frameKey = false
    @State private var draftKey = ""
    @State private var icon = UIApplication.shared.alternateIconName
    var body: some View {
        @Bindable var model = model
        NavigationStack {
            List {
                Section {
                    Text(T("打开设置时相机会暂停，以节省电量")).font(.footnote).foregroundStyle(.secondary)
                    row("cpu", T("LUNA.4I - LUNA AI 图像处理算法"), T("自定义普通照片算法、LUNA AI HDR，并查看图像处理方式")) { algo = true }
                }
                Section(T("语言")) {
                    Picker(T("语言"), selection: $model.settings.language) {
                        Text("简体中文").tag("zh")
                        Text("English").tag("en")
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    row("sparkles", T("更新内容"), T("查看 {0} 版的更新内容", AppInfo.reference)) { model.sheet = .news }
                    row("globe", T("检查更新"), T("从 GitHub 检查最新版本")) {
                        guard !checking else { return }; checking = true
                        Task { let r = await UpdateChecker.shared.check(manual: true); checking = false
                            switch r { case .available(let x): model.update = x; dismiss(); case .current: model.say(T("已是最新版本")); case .unconfigured: model.say(T("未设置更新源（AppLinks.json）")); default: model.say(T("检查失败，请稍后再试")) } }
                    }
                    iconBlock
                    row("person.3", T("加入群组"), T("官方社区")) { model.sheet = .community }
                }
                Section(T("拍摄与保存")) {
                    toggle("r.square", T("额外保存 RAW（DNG）文件"), T("仅当镜头支持 RAW 时可用，会额外占用空间。"), $model.settings.saveRAW)
                    toggle("square.grid.4x3.fill", T("UP：由手机处理图像"), T("仅在 UP 模式下生效。开启：合成手机已降噪 / 锐化过的帧（合成后再锐化更轻）。关闭：合成原始帧，由 App 自行处理。"), $model.settings.upDeviceISP)
                    toggle("moon", T("弱光：由手机处理（系统夜景模式）"), T("开启：用手机自带的夜景 / AI 模式拍摄弱光照片（色彩和纯净度接近系统相机），前提是手机厂商允许第三方 App 调用；只输出 1 张，跳过 LUNA 合成。手机不支持时自动改用 LUNA Night。"), $model.settings.nightDevice)
                    toggle("l.square", T("HQ 照片上的 LUNA 标志"), T("在高质量照片左上角印上 LUNA 字样，无论用哪种边框都留在画面内。"), $model.settings.hqLogo)
                    toggle("photo", T("保留全画幅原图"), T("额外保存一份未裁切 65:24、未套滤镜的版本。"), $model.settings.keepOriginal)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(T("拍摄后自动保存")).font(.subheadline.weight(.semibold))
                        Text(T("选择一种样式，点图片即可切换")).font(.caption).foregroundStyle(.secondary)
                        HStack(spacing: 10) {
                            saved(false, T("无边框照片"), T("仅保存裁切为 65:24 的干净照片，无文字。"))
                            saved(true, T("带相框照片"), T("白边 + 机型参数水印。"))
                        }
                    }.padding(.vertical, 4)
                }
                Section(T("操控与音效")) {
                    toggle("speaker.plus", T("音量键快门"), T("音量加/减键可当实体快门用。"), $model.settings.volumeShutter)
                    toggle("camera.shutter.button", T("经典快门帘音"), T("拍摄时发出“咔嚓”声。"), $model.settings.sound)
                    toggle("dot.radiowaves.right", T("对焦完成时的“嘀嗒”声"), T("像胶片机一样的对焦锁定声。"), $model.settings.focusSound)
                    toggle("bell.slash", T("跟随手机静音模式"), T("手机处于静音或振动模式时关闭所有音效。"), $model.settings.respectSilent)
                    toggle("grid", T("构图网格"), T("九宫格辅助线，打开后显示在取景框上。"), $model.settings.grid)
                }
                Section(T("相框")) {
                    VStack(alignment: .leading, spacing: 4) {
                        label("iphone", T("相框上的机型名"), T("显示在带边框照片的参数行。留空则使用默认名称。"))
                        TextField(DeviceInfo.name, text: $model.settings.deviceName).textFieldStyle(.roundedBorder)
                    }
                }
                Section("X2D II (4:3)") {
                    toggle("dial.medium", T("手柄拨轮：手动对焦"), T("仅 4:3 界面可用（XPAN 按钮菜单 ▸ 4:3）。开启：左右滑动拨轮手动对焦（滑到最左回到自动对焦）。关闭：滑动拨轮调节 EV（右滑更亮）。"), $model.settings.dialFocus)
                    toggle("paintpalette", T("机身颜色：苔绿"), T("X2D II 界面的苔绿配色（机身、屏幕模块、按键、焦距按钮、手柄）。关闭：默认的黑灰色。关闭设置后生效。"), $model.settings.x2dGreen)
                    row("arrow.counterclockwise", T("重启 X2D"), T("重置 X2D II 电源键与启动动画，方便重新预览测试。")) { model.resetBoot() }
                }
                Section(T("转场效果")) {
                    VStack(alignment: .leading, spacing: 8) {
                        label("rectangle.2.swap", T("转场效果"), T("切换镜头（广角 / 1× / 长焦）时的转场样式。"))
                        Picker("", selection: $model.settings.transition) { Text(T("变焦模糊")).tag(0); Text(T("关闭快门帘")).tag(1) }.pickerStyle(.segmented)
                    }
                }
                Section("LUNA. FRAME") {
                    Button {
                        draftKey = model.settings.geminiKey
                        frameKey = true
                    } label: {
                        HStack {
                            label("sparkle.magnifyingglass", T("LUNA. FRAME AI 密钥（可选）"), model.settings.geminiKey.isEmpty ? T("留空则完全使用本地离线 AI；填写 Gemini API Key 可额外启用云端语义分析。") : T("已填写密钥 · 本地离线分析仍会同时使用"))
                            Spacer()
                            Text(model.settings.geminiKey.isEmpty ? "›" : "✓").font(.title3.weight(.bold)).foregroundStyle(model.settings.geminiKey.isEmpty ? Color.secondary : Theme.orange)
                        }
                    }.foregroundStyle(.primary)
                }
                Section(T("设备")) {
                    Button { withAnimation { lens.toggle() } } label: { HStack { label("camera.metering.center.weighted", T("镜头信息"), T("点按可查看手机各后置摄像头的参数。")); Text(lens ? "▴" : "▾") } }.foregroundStyle(.primary)
                    if lens { Text(model.stops.map { "\($0.label)×  ·  \($0.focal35) mm" + ($0.factor > 1 ? "  (×\(LensMath.label(Double($0.factor))) \(T("裁切")))" : "") }.joined(separator: "\n") + "\nRAW: " + (model.engine.supportsRAW ? "✓" : "—")).font(.ui(size: 11, design: .monospaced)).foregroundStyle(.secondary) }
                    row("play.circle", T("重看启动动画"), T("重播 Yume. 欢迎动画并选择模式")) { model.replayIntro() }
                }
                Section { Text(T("Hassle Kam iOS {0} · 对应原版 {1}\n算法、神经网络与参数来自 Yume. System / Đỗ Đạt 的 XPAN-MODE 项目，仅供个人学习使用。", AppInfo.version, AppInfo.reference)).font(.caption).foregroundStyle(.secondary) }
            }
            .navigationTitle(T("设置")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(T("完成")) { dismiss() } } }
            .sheet(isPresented: $algo) { AlgorithmSheet() }
            .alert(T("LUNA. FRAME · Gemini API 密钥"), isPresented: $frameKey) {
                TextField("AIza...", text: $draftKey)
                Button(T("保存")) { model.settings.geminiKey = draftKey.trimmingCharacters(in: .whitespacesAndNewlines) }
                Button(T("清除"), role: .destructive) { model.settings.geminiKey = ""; draftKey = "" }
                Button(T("取消"), role: .cancel) {}
            } message: {
                Text(T("留空则完全使用本地离线 AI；填写 Gemini API Key 可额外启用云端语义分析。"))
            }
        }
        .tint(Theme.orange).preferredColorScheme(.dark)
        .onAppear { icon = UIApplication.shared.alternateIconName }
    }

    /// 原版设置页把 11 款图标直接铺在「应用图标」下面，左右滑动选择。
    private var iconBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            label("app.badge", T("应用图标"), T("选择主屏幕图标（离开应用后自动更新）"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(Array(IconPicker.choices.enumerated()), id: \.offset) { _, item in
                        Button {
                            UIApplication.shared.setAlternateIconName(item.name) { e in
                                if e == nil { Task { @MainActor in icon = item.name } }
                            }
                        } label: {
                            VStack(spacing: 6) {
                                Image((item.name ?? "AppIcon") + "Preview").resizable().frame(width: 64, height: 64)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(icon == item.name ? Theme.orange : .clear, lineWidth: 2.5).padding(-3))
                                Text(item.title).font(.caption2).foregroundStyle(icon == item.name ? Theme.orange : .secondary).lineLimit(1)
                            }.frame(width: 72)
                        }.buttonStyle(.plain)
                    }
                }.padding(.vertical, 4)
            }
        }.padding(.vertical, 4)
    }

    private func label(_ i: String, _ t: String, _ d: String) -> some View {
        HStack(alignment: .top, spacing: 12) { Image(systemName: i).foregroundStyle(Theme.orange).frame(width: 22); VStack(alignment: .leading, spacing: 2) { Text(t).font(.subheadline.weight(.semibold)); Text(d).font(.caption).foregroundStyle(.secondary) } }
    }
    private func row(_ i: String, _ t: String, _ d: String, _ a: @escaping () -> Void) -> some View { Button(action: a) { label(i, t, d) }.foregroundStyle(.primary) }
    private func toggle(_ i: String, _ t: String, _ d: String, _ b: Binding<Bool>) -> some View { Toggle(isOn: b) { label(i, t, d) } }
    private func saved(_ framed: Bool, _ t: String, _ d: String) -> some View {
        let on = model.settings.autoFrame == framed
        return Button { model.settings.autoFrame = framed; Haptics.tick() } label: {
            VStack(alignment: .leading, spacing: 3) { Text(t).font(.footnote.weight(.bold)); Text(d).font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
                .padding(10).frame(maxWidth: .infinity, alignment: .topLeading).background(RoundedRectangle(cornerRadius: 12).strokeBorder(on ? Theme.orange : .white.opacity(0.15), lineWidth: on ? 2 : 1))
        }.buttonStyle(.plain)
    }
}

/// “LUNA. 4I”说明与算法选项。
struct AlgorithmSheet: View {
    @Environment(CameraModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let feats: [(String, String)] = [
            (T("Giảm nhiễu hạt nhưng không làm bệt ảnh"), T("Làm sạch các hạt nhiễu ở vùng tối và mảng màu trơn, đồng thời giữ lại trọn vẹn chi tiết thật như sợi tóc, vân vải hay chữ viết.")),
            (T("Độ nét tự nhiên, không bị gắt giả"), T("Tăng độ rõ ở những đường nét thật của chủ thể, hạn chế viền trắng khó chịu hay cảm giác bị chỉnh quá tay.")),
            (T("AI HDR đa phơi sáng thế hệ mới"), T("Luôn tích hợp sẵn trên mọi chế độ chụp: tự phân tích ánh sáng và ghép đa phơi sáng theo dải, giữ rõ chi tiết bóng đèn/nguồn sáng gắt và chữ viết trên nền trắng, đồng thời giữ vùng tối thoáng sáng tự nhiên.")),
            (T("Cân bằng ánh sáng theo môi trường"), T("Tự nhận biết cảnh nắng gắt, trong nhà hay thiếu sáng để giảm cháy sáng ở vùng đèn/trời và giữ vùng tối sâu, rõ khối.")),
            (T("Bộ màu AI LUNA. 4I linh hoạt"), T("Tích hợp sẵn 3 phong cách màu AI: Hassle Cinema (điện ảnh sâu lắng, bụi bặm), Vibrant (rực rỡ hài hòa theo bối cảnh) và Real Color (màu chân thực gần với mắt nhìn nhất).")),
            (T("Xử lí nhanh trên mọi chế độ chụp"), T("Hoạt động mượt mà trên cả ảnh thường, ảnh chất lượng cao (HQ / UP) lẫn chế độ chụp nhanh để bạn bấm là có ảnh đẹp.")),
        ]
        let notes = [T("Tự động: ưu tiên Camera2 Extensions (AUTO/HDR) -> RAW 1× HDR+ -> Burst 4–5 khung tắt ANR."), T("Extensions: gọi thẳng lõi MFNR + HDR chính hãng của máy (nhanh, sạch như app gốc nếu máy mở)."), T("RAW 1× HDR+: chụp 4–5 khung RAW và ghép 1× bằng Catmull-Rom 4×4, triệt tiêu hoàn toàn đốm ANR."), T("Burst 4–5 khung: tắt ANR phần cứng và luôn ghép đa khung ở mọi mức sáng, dùng được mọi ống kính.")]
        NavigationStack {
            List {
                Section { Text(T("LUNA. 4I là bộ xử lí ảnh thế hệ mới của Hassle Kam., giúp ảnh chụp sạch hơn, rõ nét tự nhiên và có màu sắc giàu cảm xúc mà vẫn giữ tốc độ chụp nhanh.")).font(.footnote) }
                Section(T("Thuật toán ảnh thường (LUNA.4I)")) {
                    Picker("", selection: Binding(get: { model.settings.normalAlgorithm }, set: { model.settings.normalAlgorithm = $0 })) { Text(T("Tự động")).tag(0); Text("Extensions").tag(1); Text("RAW 1×").tag(2); Text("Burst").tag(3) }.pickerStyle(.segmented)
                    ForEach(notes, id: \.self) { Text($0).font(.caption).foregroundStyle(.secondary) }
                    Text(T("iOS 没有 Camera2 Extensions；“自动”与“Extensions”改走 LUNA.4I：有 RAW 用 RAW 1×，否则多帧合成。处理完成后才保存。")).font(.caption2).foregroundStyle(.secondary)
                }
                Section(T("Thuật toán LUNA AI HDR")) {
                    Text(T("大幅压低高光，保留电脑屏幕上的文字、灯泡细节，以及自然的冷白 / 暖黄光色。")).font(.caption)
                    Label(T("Tiêu chuẩn"), systemImage: "checkmark").foregroundStyle(Theme.orange)
                }
                Section { ForEach(feats, id: \.0) { f in VStack(alignment: .leading, spacing: 3) { Text(f.0).font(.subheadline.weight(.semibold)); Text(f.1).font(.caption).foregroundStyle(.secondary) } } }
            }
            .navigationTitle("LUNA. 4I").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(T("Đóng")) { dismiss() } } }
        }.tint(Theme.orange).preferredColorScheme(.dark)
    }
}

/// 主屏图标：默认和 10 款圣诞图标。
struct IconPicker: View {
    @State private var current = UIApplication.shared.alternateIconName
    static let names: [String?] = [nil] + (1...10).map { "IconNoel\($0)" }
    static var choices: [(name: String?, title: String)] {
        [(nil, T("默认")), ("IconNoel1", T("圣诞帽")), ("IconNoel2", T("落雪")), ("IconNoel3", T("松枝")), ("IconNoel4", T("暖灯")),
         ("IconNoel5", T("北欧红")), ("IconNoel6", T("雪花")), ("IconNoel7", T("围巾")), ("IconNoel8", T("驯鹿")), ("IconNoel9", T("冰霜")), ("IconNoel10", T("月桂"))]
    }
    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 14)], spacing: 14) {
                ForEach(Self.choices, id: \.title) { item in
                    Button { UIApplication.shared.setAlternateIconName(item.name) { e in if e == nil { Task { @MainActor in current = item.name } } } } label: {
                        VStack(spacing: 6) {
                            Image((item.name ?? "AppIcon") + "Preview").resizable().frame(width: 76, height: 76).clipShape(RoundedRectangle(cornerRadius: 17))
                                .overlay(RoundedRectangle(cornerRadius: 19).strokeBorder(current == item.name ? Theme.orange : .clear, lineWidth: 3).padding(-4))
                            Text(item.title).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
            }.padding()
            Text(T("随时可以在设置中重新更换。")).font(.caption).foregroundStyle(.secondary)
        }.navigationTitle(T("应用图标"))
    }
}
