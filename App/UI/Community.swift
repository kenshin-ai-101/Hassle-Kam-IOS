import CoreImage
import CoreImage.CIFilterBuiltins
import LunaCore
import SwiftUI

/// 社群页。参考项目印的是作者的群二维码和收款码；这里的链接写在 AppLinks.json，二维码由链接现场生成。
struct CommunityView: View {
    var done: String = T("Đóng"), action: () -> Void
    init(done: String = T("Đóng"), action: @escaping () -> Void) { self.done = done; self.action = action }
    private let links = AppLinks.shared
    @Environment(\.openURL) private var openURL
    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Text(T("Cộng đồng chính thức")).font(.ui(size: 22, weight: .bold))
                if links.groups.isEmpty && links.follow.isEmpty && links.support.isEmpty { Text(T("尚未设置社群链接（App/AppLinks.json）")).font(.footnote).foregroundStyle(.secondary) }
                ForEach(links.groups) { card($0, button: T("Tham gia nhóm")) }
                ForEach(links.support) { card($0, button: nil) }
                ForEach(links.follow) { card($0, button: T("关注开发者")) }
                Button(action: action) { Text(done).font(.ui(size: 15, weight: .semibold)).foregroundStyle(.white).frame(maxWidth: 260).frame(height: 44).background(Capsule().fill(Theme.orange)) }.pressable(0.97).padding(.top, 6)
            }.padding(24).frame(maxWidth: 520)
        }.frame(maxWidth: .infinity).foregroundStyle(.white).background(Color.black.opacity(0.92).ignoresSafeArea())
    }
    private func card(_ i: AppLinks.Item, button: String?) -> some View {
        HStack(spacing: 16) {
            if i.qr == true, let u = i.link, let q = Self.qr(u.absoluteString) {
                VStack(spacing: 4) { Image(uiImage: q).interpolation(.none).resizable().frame(width: 96, height: 96).padding(6).background(.white).clipShape(RoundedRectangle(cornerRadius: 8)); Text(T("Quét mã QR")).font(.caption2).foregroundStyle(.secondary) }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(T(i.title)).font(.ui(size: 15, weight: .bold)); if let d = i.detail, !d.isEmpty { Text(T(d)).font(.ui(size: 12)).foregroundStyle(.secondary) }
                if let b = button, let u = i.link { Button { openURL(u) } label: { Text(b).font(.ui(size: 12, weight: .semibold)).foregroundStyle(Theme.orange).padding(.horizontal, 14).frame(height: 30).background(Capsule().strokeBorder(Theme.orange)) } }
            }
            Spacer(minLength: 0)
        }.padding(14).background(RoundedRectangle(cornerRadius: 18).fill(Color(hex: 0x17171A))).overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(.white.opacity(0.12)))
    }
    static func qr(_ s: String) -> UIImage? {
        let f = CIFilter.qrCodeGenerator(); f.message = Data(s.utf8); f.correctionLevel = "M"
        guard let o = f.outputImage, let c = CIContext().createCGImage(o, from: o.extent) else { return nil }
        return UIImage(cgImage: c)
    }
}

/// “有什么新”。条目与参考项目 WhatsNew 8.0 Noel 相同。
struct WhatsNewView: View {
    var button: String = T("Xong"), action: () -> Void
    init(button: String = T("Xong"), action: @escaping () -> Void) { self.button = button; self.action = action }
    static let items: [(String, String)] = [
        ("Phiên bản Giáng Sinh 8.0 Noel Edition", "Màn khởi động Noel mới kèm logo Yume. phát sáng đỏ, tuyết rơi tương tác nghiêng máy và 5 khung ảnh Giáng Sinh."),
        ("LUNA.4I AI HDR tích hợp mọi chế độ", "Ghép đa phơi sáng AI HDR luôn hoạt động trên cả XPAN & X2D II: giữ rõ bóng đèn gắt và nét chữ trên nền trắng, giảm tối bóng lan xung quanh cho ảnh sáng trong tự nhiên."),
        ("Chùm tia khẩu quang học 60 FPS", "4 nấc khẩu f/1.48–f/4 trên X2D II & XPAN, pop-up cam đàn hồi, AI PeakLightNet v3.3 chống nhấp nháy và PSF nhiễu xạ tự nhiên."),
        ("LUNA.FR Bố cục & Gợi ý màu AI", "Nhận diện cảnh ngang/dọc, hướng dẫn xoay góc chụp, gợi ý màu Vivo Zeiss trong trẻo cho chân dung và nút tích ✓ xác nhận."),
        ("LUNA Zoom SR & Khử nhiễu vùng tối AI", "Siêu phân giải khử vỡ hạt offline khi zoom số ≥ 1.45× và khử nhiễu chọn lọc chỉ trên vùng tối, giữ nguyên chi tiết vùng sáng."),
        ("X2D II khung 16:9 & Thân máy Xanh rêu", "Thêm tỷ lệ điện ảnh 16:9, bảng màu thân máy Xanh rêu, nút nguồn phát sóng tín hiệu và căn chuẩn tâm logo khởi động."),
        ("Độ phân giải cao 100MP nội suy trở lại", "Khôi phục chế độ chụp độ phân giải cao 100MP nội suy trên X2D II khung 4:3, giữ trọn chi tiết sắc nét khi phóng lớn."),
        ("Thước thủy bình phần cứng siêu ổn định", "Khôi phục thước cân bằng XPAN, chuyển sang gia tốc kế phần cứng kèm tự phục hồi cảm biến, không còn bị đứng ở XPAN & X2D II."),
        ("Tối ưu chuyên sâu Camera2 OPPO & Samsung", "Hồ sơ OemCameraProfile riêng lọc ID khóa, chống treo khi mở phiên & chụp trên ColorOS/OneUI, giữ nguyên luồng gốc Xiaomi/Vivo."),
        ("Cộng đồng & Trải nghiệm hoàn thiện", "Tích hợp mục Cộng đồng trong Cài đặt, làm mới Tour tính năng & Có gì mới phong cách Yume. cùng trọn bộ 12 ngôn ngữ."),
    ]
    var body: some View {
        VStack(spacing: 12) {
            Text("HASSLE KAM. " + AppInfo.reference).font(.ui(size: 11, weight: .heavy)).tracking(2).foregroundStyle(Theme.orange)
            Text(T("Có gì mới")).font(.ui(size: 24, weight: .bold))
            ScrollView { VStack(alignment: .leading, spacing: 12) { ForEach(Self.items, id: \.0) { i in HStack(alignment: .top, spacing: 10) { Circle().fill(Theme.orange).frame(width: 6, height: 6).padding(.top, 7); VStack(alignment: .leading, spacing: 3) { Text(T(i.0)).font(.ui(size: 14, weight: .semibold)); Text(T(i.1)).font(.ui(size: 12)).foregroundStyle(.secondary) } } } }.padding(.horizontal, 4) }
            Button(action: action) { Text(button).font(.ui(size: 15, weight: .semibold)).foregroundStyle(.white).frame(maxWidth: 260).frame(height: 44).background(Capsule().fill(Theme.orange)) }.pressable(0.97)
        }.foregroundStyle(.white).padding(24).frame(maxWidth: 560)
    }
}

/// 发现新版本。iOS 不允许 App 自己安装，只负责打开发布页。
struct UpdateView: View {
    var release: ReleaseInfo
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(T("新版本 {0}", release.version.description)).font(.title3.bold())
            if !release.title.isEmpty { Text(release.title).font(.headline) }
            ScrollView { Text(release.notes).font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading) }
            HStack { Button(T("稍后")) { dismiss() }; Spacer(); Button(T("跳过此版本")) { UpdateChecker.shared.skip(release); dismiss() }; Button(T("前往下载")) { openURL(release.page); dismiss() }.buttonStyle(.borderedProminent) }
        }.padding(22).tint(Theme.orange).presentationDetents([.medium]).preferredColorScheme(.dark)
    }
}
