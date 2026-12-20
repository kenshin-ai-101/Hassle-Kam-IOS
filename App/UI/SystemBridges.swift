import AVKit
import SwiftUI
import UIKit

/// 音量键、操作按钮与相机控制按钮。系统只允许把它们用于拍摄。
struct VolumeShutter: UIViewRepresentable {
    var action: () -> Void
    func makeUIView(context: Context) -> UIView {
        let v = UIView()
        v.addInteraction(AVCaptureEventInteraction { event in if event.phase == .began { action() } })
        return v
    }
    func updateUIView(_ v: UIView, context: Context) {}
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
