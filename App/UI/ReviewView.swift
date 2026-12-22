import LunaCore
import SwiftUI

/// 看图：只显示最近一张成片。上下或左右滑动后回到拍摄界面。
struct ReviewView: View {
    @Environment(CameraModel.self) private var model
    @State private var drag = CGSize.zero
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let d = model.last {
                Image(uiImage: d.image).resizable().scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .offset(drag)
                    .gesture(DragGesture().onChanged { drag = $0.translation }.onEnded { v in
                        if hypot(v.translation.width, v.translation.height) > 80 { model.sheet = nil }
                        else { withAnimation(.spring(duration: 0.25)) { drag = .zero } }
                    })
            }
        }
    }
}
