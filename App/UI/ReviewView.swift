import LunaCore
import SwiftUI

/// 看图页：最近一张成片、拍摄参数，“保存相框照片”和“相册”。
struct ReviewView: View {
    @Environment(CameraModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let d = model.last {
                VStack(spacing: 12) {
                    Image(uiImage: d.image).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: .infinity)
                    Text("\(d.caption.device)   \(d.caption.spec)").font(.ui(size: 13).monospacedDigit()).foregroundStyle(.white.opacity(0.85))
                    HStack(spacing: 12) {
                        if d.basePath != nil { btn(T("Lưu ảnh khung")) { model.saveFramed() } }
                        btn(T("Thư viện")) { if let u = URL(string: "photos-redirect://") { openURL(u) } }
                        btn(T("Đóng")) { dismiss() }
                    }
                }.padding(16)
            }
        }.onTapGesture { dismiss() }
    }
    private func btn(_ t: String, _ a: @escaping () -> Void) -> some View { Button(action: a) { Text(t).font(.ui(size: 13, weight: .semibold)).foregroundStyle(.white).padding(.horizontal, 18).frame(height: 36).background(Capsule().fill(.white.opacity(0.12))) } }
}
