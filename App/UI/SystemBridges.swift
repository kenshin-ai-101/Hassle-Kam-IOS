import AVKit
import SwiftUI
import UIKit

/// 实体按键，照参考项目 MainActivity.onKeyDown / onKeyUp：
/// 音量减短按拍照、长按（0.42 秒）开关 LUNA.FR；音量加短按换光圈、长按换机身。
/// iOS 17.2 起，AVCaptureEventInteraction 的 primary 对应音量减（以及操作按钮、相机控制），secondary 对应音量加。
struct HardwareKeys: UIViewRepresentable {
    var down: (_ long: Bool) -> Void
    var up: (_ long: Bool) -> Void
    var enabled: () -> Bool
    final class Coordinator {
        var parent: HardwareKeys
        var timers: [Bool: Task<Void, Never>] = [:], fired: [Bool: Bool] = [:]
        init(_ p: HardwareKeys) { parent = p }
        @MainActor func handle(_ e: AVCaptureEvent, isDown: Bool) {
            switch e.phase {
            case .began:
                guard parent.enabled() else { return }
                timers[!isDown]?.cancel(); timers[!isDown] = nil; fired[!isDown] = nil     // 另一个键按下时取消它的长按
                fired[isDown] = false
                timers[isDown] = Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(420))
                    guard let self, !Task.isCancelled, self.fired[isDown] == false else { return }
                    self.fired[isDown] = true
                    isDown ? self.parent.down(true) : self.parent.up(true)
                }
            case .ended:
                timers[isDown]?.cancel(); timers[isDown] = nil
                defer { fired[isDown] = nil }
                guard fired[isDown] == false, parent.enabled() else { return }
                isDown ? parent.down(false) : parent.up(false)
            default:
                timers[isDown]?.cancel(); timers[isDown] = nil; fired[isDown] = nil
            }
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> UIView {
        let v = UIView(), c = context.coordinator
        v.addInteraction(AVCaptureEventInteraction(primary: { e in c.handle(e, isDown: true) }, secondary: { e in c.handle(e, isDown: false) }))
        return v
    }
    func updateUIView(_ v: UIView, context: Context) { context.coordinator.parent = self }
}

/// 报告当前是哪一侧横屏。true 表示界面处于 landscapeLeft（后摄画面需要转 180°）。
struct OrientationReader: UIViewRepresentable {
    var onChange: (Bool) -> Void
    final class Probe: UIView {
        var onChange: ((Bool) -> Void)?
        private var last: Bool?
        override func didMoveToWindow() { super.didMoveToWindow(); check() }
        override func layoutSubviews() { super.layoutSubviews(); check() }
        override func safeAreaInsetsDidChange() { super.safeAreaInsetsDidChange(); check() }
        func check() {
            guard let o = window?.windowScene?.interfaceOrientation, o.isLandscape else { return }
            let f = o == .landscapeLeft
            if f != last { last = f; onChange?(f) }
        }
    }
    func makeUIView(context: Context) -> Probe {
        let p = Probe(); p.onChange = onChange; p.isUserInteractionEnabled = false
        // 180° 翻转时尺寸不变，不会触发布局，所以另外监听设备方向
        UIDevice.current.beginGeneratingDeviceOrientationNotifications()
        _ = NotificationCenter.default.addObserver(forName: UIDevice.orientationDidChangeNotification, object: nil, queue: .main) { [weak p] _ in
            Task { @MainActor in
                p?.check()
                try? await Task.sleep(for: .milliseconds(450))     // 旋转动画结束后界面方向才更新
                p?.check()
            }
        }
        return p
    }
    func updateUIView(_ v: Probe, context: Context) { v.onChange = onChange }
}
