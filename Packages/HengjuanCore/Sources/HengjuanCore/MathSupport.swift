import Foundation
import Dispatch

@inlinable public func clamp<T: Comparable>(_ v: T, _ lo: T, _ hi: T) -> T { min(max(v, lo), hi) }
@inlinable public func lerp(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }

/// 平滑阶跃：x ≤ a 为 0，x ≥ b 为 1。
@inlinable public func smoothstep(_ a: Float, _ b: Float, _ x: Float) -> Float {
    let t = clamp((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)
}

/// sRGB / Display P3 共用的传递函数。
public enum Transfer {
    @inlinable public static func toLinear(_ c: Float) -> Float {
        c <= 0.04045 ? c / 12.92 : powf((c + 0.055) / 1.055, 2.4)
    }
    @inlinable public static func toEncoded(_ l: Float) -> Float {
        l <= 0.0031308 ? l * 12.92 : 1.055 * powf(l, 1 / 2.4) - 0.055
    }

    public static let linearFromByte: [Float] = (0..<256).map { toLinear(Float($0) / 255) }

    public static let encodeSteps = 8192
    /// 线性 0...1 → 8 位编码值，用查表代替每像素 powf。
    public static let byteFromLinear: [UInt8] = (0...encodeSteps).map {
        UInt8(clamp(toEncoded(Float($0) / Float(encodeSteps)) * 255 + 0.5, 0, 255))
    }
}

/// 把 0..<count 切成若干连续段并行处理。闭包必须只写自己那一段。
public func parallelRows(_ count: Int, minRows: Int = 16, _ body: @Sendable (Range<Int>) -> Void) {
    guard count > 0 else { return }
    let cores = max(1, ProcessInfo.processInfo.activeProcessorCount)
    let chunks = clamp(count / max(1, minRows), 1, cores * 2)
    if chunks == 1 { body(0..<count); return }
    DispatchQueue.concurrentPerform(iterations: chunks) { i in
        body((count * i / chunks)..<(count * (i + 1) / chunks))
    }
}

/// 只用于 parallelRows：各线程写互不重叠的区间，因此可以安全地跨线程传指针。
public struct SharedPointer<T>: @unchecked Sendable {
    public let p: UnsafeMutablePointer<T>
    public init(_ p: UnsafeMutablePointer<T>) { self.p = p }
    @inlinable public subscript(i: Int) -> T {
        get { p[i] }
        nonmutating set { p[i] = newValue }
    }
}
public struct SharedConstPointer<T>: @unchecked Sendable {
    public let p: UnsafePointer<T>
    public init(_ p: UnsafePointer<T>) { self.p = p }
    @inlinable public subscript(i: Int) -> T { p[i] }
}
