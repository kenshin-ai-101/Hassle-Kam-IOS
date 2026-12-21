import CoreMotion
import Foundation
import LunaCore

/// 水平仪、稳定度和横扫转角。
final class MotionMonitor: @unchecked Sendable {
    private let manager = CMMotionManager()
    private let queue: OperationQueue = { let q = OperationQueue(); q.maxConcurrentOperationCount = 1; return q }()
    private let lock = NSLock()
    private var _roll: Float = 0, _pitch: Float = 0, _shake = 1.0, _sweep: ((Double, Double, Double) -> Void)?
    private var last: TimeInterval?
    private var _flipped = false

    var flipped: Bool { get { lock.withLock { _flipped } } set { lock.withLock { _flipped = newValue } } }
    var roll: Float { lock.withLock { _roll } }
    var pitch: Float { lock.withLock { _pitch } }
    /// 转动几乎为零，视为架稳（参考项目的 gyroEma < 0.03）。
    var isSteady: Bool { lock.withLock { _shake < 0.03 } }
    /// 全景扫动时逐次报告转角增量（水平、俯仰、侧倾，单位度）。
    func onSweep(_ f: ((Double, Double, Double) -> Void)?) { lock.withLock { _sweep = f } }

    func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1 / 60
        manager.startDeviceMotionUpdates(to: queue) { [weak self] m, _ in
            guard let self, let m else { return }
            let g = m.gravity, r = m.rotationRate
            let call = lock.withLock { () -> (() -> Void)? in
                let dt = self.last.map { clamp(m.timestamp - $0, 0, 0.1) } ?? 0
                self.last = m.timestamp
                self._roll = HorizonMath.roll(gx: g.x, gy: g.y, flipped: self._flipped)
                self._pitch = HorizonMath.pitch(gz: g.z)
                let mag = (r.x * r.x + r.y * r.y + r.z * r.z).squareRoot()
                self._shake += (mag - self._shake) * 0.05
                guard let f = self._sweep else { return nil }
                let k = 180 / Double.pi * dt, s: Double = self._flipped ? -1 : 1
                return { f(-r.x * k * s, r.y * k * s, r.z * k) }
            }
            call?()
        }
    }
    func stop() { manager.stopDeviceMotionUpdates(); lock.withLock { last = nil; _shake = 1 } }
}
