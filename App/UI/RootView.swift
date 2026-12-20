import HengjuanCore
import SwiftUI

struct RootView: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        @Bindable var model = model
        ZStack {
            Theme.chassis(model.settings.deckTone).ignoresSafeArea()
            switch model.access {
            case .denied: PermissionView()
            default: CameraScreen()
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .background(OrientationReader { model.setInterfaceFlipped($0) })
        .background { if model.settings.volumeShutter { VolumeShutter { model.shutter() } } }
        .overlay {
            if let i = model.intro { IntroView(kind: i).transition(.opacity) }
        }
        .animation(.easeInOut(duration: 0.5), value: model.intro)
        .sheet(isPresented: $model.showSettings) { SettingsView() }
        .sheet(isPresented: Binding(get: { model.update != nil && !model.showSettings && !model.showReview && model.intro == nil }, set: { if !$0 { model.update = nil } })) {
            if let r = model.update { UpdateView(release: r) }
        }
        .fullScreenCover(isPresented: $model.showReview) { ReviewView() }
    }
}

struct PermissionView: View {
    @Environment(\.openURL) private var openURL
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "camera.aperture").font(.system(size: 44)).foregroundStyle(Theme.jade)
            Text("需要使用相机").font(.title2.weight(.semibold)).foregroundStyle(Theme.paper)
            Text("照片只在这台手机上处理，不会上传。").foregroundStyle(Theme.faint)
            Button("打开系统设置") { if let u = URL(string: UIApplication.openSettingsURLString) { openURL(u) } }
                .buttonStyle(.borderedProminent).tint(Theme.jade).foregroundStyle(Theme.ink)
        }
    }
}

struct CameraScreen: View {
    @Environment(CameraModel.self) private var model

    var body: some View {
        GeometryReader { geo in
            // 在整块屏幕的坐标系里排版，再按安全区把控件收进来
            let i = geo.safeAreaInsets
            let full = CGSize(width: geo.size.width + i.leading + i.trailing, height: geo.size.height + i.top + i.bottom)
            let l = CameraLayout.make(size: full, safeLeft: i.leading, safeRight: i.trailing, safeBottom: i.bottom, format: model.format)
            ZStack(alignment: .topLeading) {
                Finder().place(l.finder)
                if model.settings.body == .scroll {
                    ScrollTopBar().place(l.topBar)
                    ScrollBottomBar().place(l.bottomBar)
                    ScrollDeck().place(l.deck)
                } else {
                    FolioTopBar().place(l.topBar)
                    FolioReadout().place(l.bottomBar)
                    FolioDeck().place(l.deck)
                }
                if let p = model.panel {
                    Color.black.opacity(0.001).frame(width: full.width, height: full.height).onTapGesture { model.panel = nil }
                    PanelHost(panel: p, trailing: max(i.trailing, 12))
                        .frame(width: min(400, full.width * 0.48) + max(i.trailing, 12), height: full.height)
                        .offset(x: full.width - min(400, full.width * 0.48) - max(i.trailing, 12))
                        .transition(.move(edge: .trailing))
                }
                if let t = model.toast {
                    ToastView(toast: t).frame(width: full.width).offset(y: 14).transition(.opacity)
                }
            }
            .frame(width: full.width, height: full.height, alignment: .topLeading)
            .position(x: geo.size.width / 2 + (i.trailing - i.leading) / 2, y: geo.size.height / 2 + (i.bottom - i.top) / 2)
            .animation(.spring(duration: 0.32), value: model.settings.body)
            .animation(.spring(duration: 0.28), value: model.panel)
            .animation(.easeOut(duration: 0.2), value: model.toast)
        }
    }
}

extension View {
    func place(_ r: CGRect) -> some View { frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY) }
}

struct ToastView: View {
    var toast: CameraModel.Toast
    var body: some View {
        Text(toast.text).font(.system(size: 14, weight: .medium)).foregroundStyle(toast.isError ? Color.white : Theme.ink).multilineTextAlignment(.center)
            .padding(.horizontal, 16).padding(.vertical, 9)
            .background(toast.isError ? Theme.cinnabar : Theme.paper, in: Capsule())
            .accessibilityAddTraits(.isStaticText)
    }
}
