import HengjuanCore
import SwiftUI

struct ReviewView: View {
    @Environment(CameraModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var zoom: CGFloat = 1
    @State private var base: CGFloat = 1
    @State private var pan = CGSize.zero
    @State private var panBase = CGSize.zero

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let d = model.last {
                Image(uiImage: d.thumbnail).resizable().scaledToFit().scaleEffect(zoom).offset(pan)
                    .gesture(MagnifyGesture().onChanged { zoom = clamp(base * $0.magnification, 1, 5) }.onEnded { _ in base = zoom; if zoom == 1 { reset() } })
                    .simultaneousGesture(DragGesture().onChanged { v in if zoom > 1 { pan = CGSize(width: panBase.width + v.translation.width, height: panBase.height + v.translation.height) } }.onEnded { _ in panBase = pan })
                    .onTapGesture(count: 2) { withAnimation(.spring(duration: 0.3)) { if zoom > 1 { reset() } else { zoom = 2.5; base = 2.5 } } }
                    .accessibilityLabel("上一张照片")
                VStack {
                    HStack {
                        IconKey(icon: "xmark", label: "关闭") { dismiss() }
                        Spacer()
                        ShareLink(item: Image(uiImage: d.thumbnail), preview: SharePreview("横卷", image: Image(uiImage: d.thumbnail))) {
                            Image(systemName: "square.and.arrow.up").font(.system(size: 17, weight: .medium)).foregroundStyle(Theme.paper).frame(width: 40, height: 40).background(Theme.raised, in: RoundedRectangle(cornerRadius: 11))
                        }
                        Chip(text: "在“照片”中查看") { if let u = URL(string: "photos-redirect://") { openURL(u) } }
                    }
                    Spacer()
                    Text(verbatim: "\(d.info.device)   \(d.info.parameters)").font(Theme.mono(13)).foregroundStyle(Theme.faint)
                }
                .padding(12)
            }
        }
        .statusBarHidden()
    }
    private func reset() { zoom = 1; base = 1; pan = .zero; panBase = .zero }
}
