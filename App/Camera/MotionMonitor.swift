import CoreMotion
import Foundation
import HengjuanCore

/// 水平仪、稳定度和横扫转角。
final class MotionMonitor: @unchecked Sendable {
    private let manager = CMMotionManager()
    private let queue: OperationQueue = { let q = OperationQueue(); q.maxConcurrentOperationCount = 1; return q }()
    private let lock = NSLock()
    private var _roll: Float = 0, _pitch: Float = 0, _shake = 1.0, _yaw = 0.0, _speed = 0.0
    private var last: TimeInterval?
    private var _flipped = false

    var flipped: Bool { get { lock.withLock { _flipped } } set { lock.withLock { _flipped = newValue } } }
    var roll: Float { lock.withLock { _roll } }
    var pitch: Float { lock.withLock { _pitch } }
    /// 最近约半秒都几乎没有转动，视为架在三脚架或桌面上。
    var isSteady: Bool { lock.withLock { _shake < 0.012 } }
    var yaw: Double { lock.withLock { _yaw } }
    var yawSpeed: Double { lock.withLock { _speed } }
    func resetYaw() { lock.withLock { _yaw = 0 } }

    func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1 / 60
        manager.startDeviceMotionUpdates(to: queue) { [weak self] m, _ in
            guard let self, let m else { return }
            let g = m.gravity, r = m.rotationRate
            lock.withLock {
                let dt = self.last.map { clamp(m.timestamp - $0, 0, 0.1) } ?? 0
                self.last = m.timestamp
                self._roll = HorizonMath.roll(gx: g.x, gy: g.y, flipped: self._flipped)
                self._pitch = HorizonMath.pitch(gz: g.z)
                let mag = (r.x * r.x + r.y * r.y + r.z * r.z).squareRoot()
                self._shake += (mag - self._shake) * 0.05
                // 绕重力轴的角速度。向右转（俯视顺时针）为正。
                let w = r.x * g.x + r.y * g.y + r.z * g.z
                self._yaw += w * dt
                self._speed += (w - self._speed) * 0.2
            }
        }
    }
    func stop() { manager.stopDeviceMotionUpdates(); lock.withLock { last = nil; _shake = 1 } }
}
