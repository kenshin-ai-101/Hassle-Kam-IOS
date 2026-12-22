import LunaCore
import SwiftUI

struct RootView: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        @Bindable var model = model
        GeometryReader { geo in
            let i = geo.safeAreaInsets, size = CGSize(width: geo.size.width + i.leading + i.trailing, height: geo.size.height + i.top + i.bottom)
            ZStack(alignment: .topLeading) {
                if model.access == .denied { PermissionView().frame(width: size.width, height: size.height) }
                else if model.isX2D { X2dScreen(size: size, safeR: i.trailing).blur(radius: model.volHint != nil ? 18 : 0) } else { XpanScreen(size: size, safeL: i.leading, safeR: i.trailing).blur(radius: model.volHint != nil ? 18 : 0) }
                PanelHost(height: size.height).frame(width: size.width, height: size.height).animation(.spring(duration: 0.3), value: model.panel)
                if model.sheet == .capture { SideMenu(items: model.captureItems).frame(width: size.width, height: size.height).transition(.move(edge: .trailing)) }
                if model.sheet == .nightArt { SideMenu(items: model.nightItems).frame(width: size.width, height: size.height).transition(.move(edge: .trailing)) }
                if model.sheet == .other { SideMenu(items: model.otherItems).frame(width: size.width, height: size.height).transition(.move(edge: .trailing)) }
                if model.sheet == .review { ReviewView().frame(width: size.width, height: size.height).transition(.opacity) }
                if let t = model.toast { Text(t.text).font(.ui(size: 13, weight: .medium)).multilineTextAlignment(.center).foregroundStyle(.white).padding(.horizontal, 16).padding(.vertical, 10)
                    .background(Capsule().fill(.black.opacity(0.78))).frame(maxWidth: 460).position(x: size.width / 2, y: size.height - 46).transition(.opacity).allowsHitTesting(false).id(t.id) }
            }
            .frame(width: size.width, height: size.height).ignoresSafeArea()
            .overlay { if model.volHint != nil { VolumeKeyHint().frame(width: size.width, height: size.height) } }
            .id(model.settings.language)
        }
        .animation(.easeInOut(duration: 0.2), value: model.toast)
        .animation(.easeInOut(duration: 0.3), value: model.settings.body)
        .statusBarHidden().persistentSystemOverlays(.hidden).preferredColorScheme(.dark)
        .background(OrientationReader { model.setInterfaceFlipped($0) })
        .background { HardwareKeys(down: { model.volumeDown(long: $0) }, up: { model.volumeUp(long: $0) }, enabled: { model.hardwareKeysActive }) }
        .overlay { if model.intro != nil { IntroFlow().id(model.settings.language) } }
        .sheet(item: Binding(get: { switch model.sheet { case .capture, .nightArt, .other, .review, .none: return nil; default: return model.sheet } }, set: { model.sheet = $0 })) { s in
            Group {
                switch s {
                case .capture, .nightArt, .other, .review: EmptyView()
                case .effects: EffectsPicker()
                case .frames: FramePicker()
                case .settings: SettingsView()
                case .community: CommunityView { model.sheet = nil }
                case .news: WhatsNewView { model.sheet = nil }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.black)
                }
            }.environment(model).id(model.settings.language)
        }
        .animation(.spring(duration: 0.28), value: model.sheet)
        .onChange(of: model.sheet) { o, n in if (o == .settings) != (n == .settings) { model.pauseForSheet(n == .settings) } }
        .sheet(isPresented: Binding(get: { model.update != nil && model.sheet == nil && model.intro == nil }, set: { if !$0 { model.update = nil } })) { if let r = model.update { UpdateView(release: r) } }
    }
}

struct PermissionView: View {
    @Environment(\.openURL) private var openURL
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "camera.aperture").font(.system(size: 44)).foregroundStyle(Theme.orange)
            Text(T("Cần cấp quyền Camera để sử dụng Hassle Kam.")).font(.title3.weight(.semibold)).foregroundStyle(.white)
            Button(T("打开系统设置")) { if let u = URL(string: UIApplication.openSettingsURLString) { openURL(u) } }.buttonStyle(.borderedProminent).tint(Theme.orange)
        }
    }
}
