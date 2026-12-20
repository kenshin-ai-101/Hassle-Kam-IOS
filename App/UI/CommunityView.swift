import CoreImage
import HengjuanCore
import SwiftUI
import UIKit

/// 社群、关注、支持与致谢。内容来自 AppLinks.json。
struct CommunityView: View {
    var showsCredits = true
    private let links = AppLinks.shared
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                section("加入社群", links.groups)
                section("关注", links.follow)
                section("支持", links.support)
                if showsCredits { section("致谢", links.credits) }
            }
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
    }
    @ViewBuilder private func section(_ title: String, _ items: [AppLinks.Item]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.faint)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: 10)], alignment: .leading, spacing: 10) { ForEach(items) { LinkCard(item: $0) } }
            }
        }
    }
}

private struct LinkCard: View {
    @Environment(\.openURL) private var openURL
    var item: AppLinks.Item
    @State private var code: UIImage?
    var body: some View {
        HStack(spacing: 14) {
            if let code {
                // 二维码保持白底和静区，深色界面里也能扫
                Image(uiImage: code).interpolation(.none).resizable().frame(width: 92, height: 92).padding(8)
                    .background(.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityLabel("\(item.title)二维码")
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.paper)
                if let d = item.detail { Text(d).font(.system(size: 13)).foregroundStyle(Theme.faint) }
                Button { if let u = item.link { openURL(u) } } label: {
                    Text("打开链接").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.ink).padding(.horizontal, 14).frame(height: 30).background(Theme.jade, in: Capsule()).frame(minHeight: 40)
                }
                .buttonStyle(PressStyle()).accessibilityLabel("打开\(item.title)")
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Theme.raised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .task { if item.qr == true, code == nil { code = QRCode.image(item.url) } }
    }
}

enum QRCode {
    static func image(_ text: String) -> UIImage? {
        guard let f = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        f.setValue(Data(text.utf8), forKey: "inputMessage")
        f.setValue("M", forKey: "inputCorrectionLevel")
        guard let o = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)), let c = CIContext().createCGImage(o, from: o.extent) else { return nil }
        return UIImage(cgImage: c)
    }
}

/// 发现新版本时的说明页。
struct UpdateView: View {
    @Environment(CameraModel.self) private var model
    @Environment(\.openURL) private var openURL
    var release: ReleaseInfo
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("有新版本 \(release.version.description)").font(.system(size: 22, weight: .semibold, design: .serif)).foregroundStyle(Theme.paper)
                Spacer()
                Text("当前 \(AppInfo.version)").font(Theme.mono(13)).foregroundStyle(Theme.faint)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if release.title != release.version.description { Text(release.title).font(.system(size: 15, weight: .semibold)) }
                    Text(release.notes.isEmpty ? "这个版本没有附更新说明。" : release.notes).font(.system(size: 14)).lineSpacing(3)
                }
                .foregroundStyle(Theme.paper.opacity(0.85)).frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 10) {
                Button("跳过此版本") { UpdateChecker.shared.skip(release); model.update = nil }.foregroundStyle(Theme.faint).frame(minHeight: 44)
                Spacer()
                WideButton(title: "稍后", prominent: false) { model.update = nil }
                WideButton(title: "前往下载") { openURL(release.page); model.update = nil }
            }
            .font(.system(size: 14))
        }
        .padding(20)
        .background(Theme.ink)
        .presentationDetents([.medium, .large])
    }
}

struct WideButton: View {
    var title: String
    var prominent = true
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(prominent ? Theme.ink : Theme.paper)
                .padding(.horizontal, 22).frame(height: 42).background(prominent ? Theme.jade : Theme.raised, in: Capsule())
        }
        .buttonStyle(PressStyle())
    }
}
