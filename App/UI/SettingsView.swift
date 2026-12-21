import LunaCore
import SwiftUI

/// 设置页。分区和条目次序与参考项目 SettingsPanel 相同；没有对应能力的条目在说明文档里列出。
struct SettingsView: View {
    @Environment(CameraModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var algo = false
    @State private var lens = false
    @State private var checking = false
    var body: some View {
        @Bindable var model = model
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 4) { Text(T("Camera tạm dừng khi mở cài đặt để tiết kiệm pin")).font(.footnote).foregroundStyle(.secondary) }
                    row("cpu", T("Thuật toán xử lý hình ảnh LUNA. 4I - LUNA AI"), T("Tùy chỉnh thuật toán ảnh thường, LUNA AI HDR và xem cách xử lý ảnh")) { algo = true }
                }
                Section {
                    row("sparkles", T("Có gì mới"), T("Xem lại các thay đổi của phiên bản {0}", AppInfo.reference)) { model.sheet = .news }
                    row("globe", T("Kiểm tra cập nhật"), T("Kiểm tra bản phát hành mới nhất từ GitHub")) {
                        guard !checking else { return }; checking = true
                        Task { let r = await UpdateChecker.shared.check(manual: true); checking = false
                            switch r { case .available(let x): model.update = x; dismiss(); case .current: model.say("已是最新版本"); case .unconfigured: model.say("未设置更新源（AppLinks.json）"); default: model.say("检查失败，请稍后再试") } }
                    }
                    NavigationLink { IconPicker() } label: { label("app.badge", T("Biểu tượng ứng dụng"), "选择主屏幕图标（离开应用时自动更新）") }
                    row("person.3", T("Tham gia nhóm"), T("Cộng đồng chính thức")) { model.sheet = .community }
                }
                Section(T("CHỤP & LƯU ẢNH")) {
                    toggle("r.square", T("Lưu thêm file RAW (DNG)"), T("Chỉ hoạt động nếu ống kính hỗ trợ RAW. Tốn thêm dung lượng."), $model.settings.saveRAW)
                    toggle("square.grid.4x3.fill", T("UP: máy xử lí ảnh"), T("Chỉ áp dụng ở chế độ UP. Bật: ghép các khung đã qua khử nhiễu/làm nét của máy (làm nét sau ghép nhẹ hơn). Tắt: ghép khung thô, app tự xử lí."), $model.settings.upDeviceISP)
                    toggle("moon", T("Thiếu sáng: máy xử lí (chế độ đêm của máy)"), T("Bật: chụp thiếu sáng bằng chế độ đêm / AI của chính máy (màu và độ sạch giống app camera gốc) nếu hãng máy cho app ngoài dùng; chỉ ra 1 ảnh, bỏ qua ghép LUNA. Máy không hỗ trợ thì tự dùng LUNA Night."), $model.settings.nightDevice)
                    toggle("l.square", T("Logo LUNA trên ảnh HQ"), T("In chữ LUNA ở góc trên-trái ảnh chất lượng cao, nằm trong ảnh với mọi kiểu khung."), $model.settings.hqLogo)
                    toggle("photo", T("Giữ ảnh gốc full-frame"), T("Lưu thêm bản không cắt 65:24, không áp bộ lọc."), $model.settings.keepOriginal)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(T("Ảnh tự lưu sau khi chụp")).font(.subheadline.weight(.semibold))
                        HStack(spacing: 10) { saved(false, T("Ảnh không khung"), T("Chỉ ảnh đã cắt 65:24, sạch, không chữ.")); saved(true, T("Ảnh có khung"), T("Viền trắng kèm watermark thông số máy.")) }
                    }.padding(.vertical, 4)
                }
                Section(T("ĐIỀU KHIỂN & ÂM THANH")) {
                    toggle("speaker.plus", T("Phím âm lượng để chụp"), T("Nhấn tăng hoặc giảm âm lượng như nút chụp thật."), $model.settings.volumeShutter)
                    toggle("camera.shutter.button", T("Âm thanh màn trập cổ điển"), T("Phát tiếng “tách” khi chụp."), $model.settings.sound)
                    toggle("dot.radiowaves.right", T("Tiếng “tách” khi lấy nét xong"), T("Âm thanh khoá nét như máy ảnh cơ."), $model.settings.focusSound)
                    toggle("bell.slash", T("Im lặng theo chế độ máy"), T("Tắt mọi âm thanh khi điện thoại ở chế độ im lặng hoặc rung."), $model.settings.respectSilent)
                }
                Section(T("KHUNG ẢNH")) {
                    VStack(alignment: .leading, spacing: 4) {
                        label("iphone", T("Tên máy trên khung ảnh"), T("Hiện ở dòng thông số của ảnh có khung. Để trống sẽ dùng tên mặc định."))
                        TextField(DeviceInfo.name, text: $model.settings.deviceName).textFieldStyle(.roundedBorder)
                    }
                }
                Section("X2D II (4:3)") {
                    toggle("dial.medium", T("Bánh xe trên tay cầm: lấy nét tay"), T("Chỉ có ở giao diện 4:3 (menu nút XPAN ▸ 4:3). Bật: vuốt bánh xe sang phải / trái để lấy nét tay (vuốt sang trái hết cỡ để về tự động lấy nét). Tắt: vuốt bánh xe để chỉnh EV (phải = sáng hơn)."), $model.settings.dialFocus)
                    toggle("paintpalette", T("Màu thân máy: xanh rêu"), T("Phiên bản màu xanh rêu của giao diện X2D II (thân, khối màn hình, phím, nút tiêu cự, tay cầm). Tắt: đen xám như mặc định. Áp dụng khi đóng Cài đặt."), $model.settings.x2dGreen)
                    row("arrow.counterclockwise", T("Khởi động lại X2D"), T("Đặt lại nút nguồn & màn hình khởi động X2D II để kiểm tra lại.")) { model.resetBoot() }
                }
                Section(T("HIỆU ỨNG CHUYỂN CẢNH")) {
                    VStack(alignment: .leading, spacing: 8) {
                        label("rectangle.2.swap", T("Hiệu ứng chuyển cảnh"), T("Kiểu hiệu ứng khi đổi ống kính (góc rộng / 1× / tele)."))
                        Picker("", selection: $model.settings.transition) { Text("Zoom blur").tag(0); Text(T("Đóng màn chập")).tag(1) }.pickerStyle(.segmented)
                    }
                }
                Section(T("THIẾT BỊ")) {
                    Button { withAnimation { lens.toggle() } } label: { HStack { label("camera.metering.center.weighted", T("Thông tin ống kính"), T("Chạm để xem thông số các camera sau của máy.")); Text(lens ? "▴" : "▾") } }.foregroundStyle(.primary)
                    if lens { Text(model.stops.map { "\($0.label)×  ·  \($0.focal35) mm" + ($0.factor > 1 ? "  (×\(LensMath.label(Double($0.factor))) 裁切)" : "") }.joined(separator: "\n") + "\nRAW: " + (model.engine.supportsRAW ? "✓" : "—")).font(.ui(size: 11, design: .monospaced)).foregroundStyle(.secondary) }
                    row("play.circle", T("Xem lại hiệu ứng khởi động"), T("Phát lại hoạt ảnh chào mừng Yume. và chọn chế độ")) { model.replayIntro() }
                }
                Section { Text("Hassle Kam iOS \(AppInfo.version) · 对应原版 \(AppInfo.reference)\n算法、神经网络与参数来自 Yume. System / Đỗ Đạt 的 XPAN-MODE 项目，仅供个人学习使用。").font(.caption).foregroundStyle(.secondary) }
            }
            .navigationTitle(T("Cài đặt")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(T("Xong")) { dismiss() } } }
            .sheet(isPresented: $algo) { AlgorithmSheet() }
        }
        .tint(Theme.orange).preferredColorScheme(.dark)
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
                    Text("iOS 没有 Camera2 Extensions；“自动”与“Extensions”使用系统自带的多帧处理。").font(.caption2).foregroundStyle(.secondary)
                }
                Section(T("Thuật toán LUNA AI HDR")) {
                    Text("大幅压低高光，保留电脑屏幕上的文字、灯泡细节，以及自然的冷白 / 暖黄光色。").font(.caption)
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
    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 14)], spacing: 14) {
                ForEach(Self.names, id: \.self) { n in
                    Button { UIApplication.shared.setAlternateIconName(n) { e in if e == nil { Task { @MainActor in current = n } } } } label: {
                        Image((n ?? "AppIcon") + "Preview").resizable().frame(width: 76, height: 76).clipShape(RoundedRectangle(cornerRadius: 17))
                            .overlay(RoundedRectangle(cornerRadius: 19).strokeBorder(current == n ? Theme.orange : .clear, lineWidth: 3).padding(-4))
                    }
                }
            }.padding()
            Text(T("Có thể thay đổi lại bất cứ lúc nào trong phần Cài đặt.")).font(.caption).foregroundStyle(.secondary)
        }.navigationTitle(T("Biểu tượng ứng dụng"))
    }
}
