import SwiftUI

@main
struct HassleKamApp: App {
    @State private var model = CameraModel()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            RootView().environment(model).onOpenURL { model.open($0) }
        }
        .onChange(of: phase, initial: true) { _, p in
            if p == .active { Task { await model.launch() } }
            if p == .background { model.suspend() }
        }
    }
}
