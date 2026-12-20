import SwiftUI

@main
struct HengjuanApp: App {
    @State private var model = CameraModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .preferredColorScheme(.dark)
                .onOpenURL { model.open($0) }
        }
        .onChange(of: phase, initial: true) { _, p in
            if p == .active { Task { await model.launch() } }
            if p == .background { model.suspend() }
        }
    }
}
