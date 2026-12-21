import Foundation

// 数值语义与 Kotlin/JVM 保持一致：32 位环绕整数、浮点转整数饱和、单精度函数先升双精度再取整。
public extension Float {
    @inline(__always) func toInt() -> Int32 { self > -2147483648 && self < 2147483648 ? Int32(self) : (self.isNaN ? 0 : (self > 0 ? Int32.max : Int32.min)) }
    @inline(__always) func toLong() -> Int64 { self > -9.2e18 && self < 9.2e18 ? Int64(self) : (self.isNaN ? 0 : (self > 0 ? Int64.max : Int64.min)) }
    @inline(__always) func toFloat() -> Float { self }
    @inline(__always) func toDouble() -> Double { Double(self) }
    @inline(__always) func roundToInt() -> Int32 { (Double(self) + 0.5).rounded(.down).toInt() }
    @inline(__always) func pow(_ e: Float) -> Float { Float(Foundation.pow(Double(self), Double(e))) }
    @inline(__always) func pow(_ e: Int32) -> Float { Float(Foundation.pow(Double(self), Double(e))) }
    func isFinite() -> Bool { isFinite as Bool }
    func isNaN() -> Bool { self != self }
}
public extension Double {
    @inline(__always) func toInt() -> Int32 { self > -2147483649 && self < 2147483648 ? Int32(self) : (self.isNaN ? 0 : (self > 0 ? Int32.max : Int32.min)) }
    @inline(__always) func toLong() -> Int64 { self > -9.2e18 && self < 9.2e18 ? Int64(self) : (self.isNaN ? 0 : (self > 0 ? Int64.max : Int64.min)) }
    @inline(__always) func toFloat() -> Float { Float(self) }
    @inline(__always) func toDouble() -> Double { self }
    @inline(__always) func roundToInt() -> Int32 { (self + 0.5).rounded(.down).toInt() }
    @inline(__always) func pow(_ e: Double) -> Double { Foundation.pow(self, e) }
    @inline(__always) func pow(_ e: Int32) -> Double { Foundation.pow(self, Double(e)) }
    func isNaN() -> Bool { self != self }
}
public extension FixedWidthInteger {
    @inline(__always) func toInt() -> Int32 { Int32(truncatingIfNeeded: self) }
    @inline(__always) func toLong() -> Int64 { Int64(truncatingIfNeeded: self) }
    @inline(__always) func toByte() -> Int8 { Int8(truncatingIfNeeded: self) }
    @inline(__always) func toShort() -> Int16 { Int16(truncatingIfNeeded: self) }
    @inline(__always) func toFloat() -> Float { Float(self) }
    @inline(__always) func toDouble() -> Double { Double(self) }
}
public extension Comparable {
    @inline(__always) func coerceIn(_ a: Self, _ b: Self) -> Self { self < a ? a : (self > b ? b : self) }
    @inline(__always) func coerceAtLeast(_ a: Self) -> Self { self < a ? a : self }
    @inline(__always) func coerceAtMost(_ b: Self) -> Self { self > b ? b : self }
}
@inline(__always) func ushr(_ a: Int32, _ n: Int32) -> Int32 { Int32(bitPattern: UInt32(bitPattern: a) &>> UInt32(bitPattern: n)) }
@inline(__always) func ushr(_ a: Int64, _ n: Int32) -> Int64 { Int64(bitPattern: UInt64(bitPattern: a) &>> UInt64(truncatingIfNeeded: n)) }
@inline(__always) func postInc(_ v: inout Int32) -> Int32 { let o = v; v &+= 1; return o }
@inline(__always) func postDec(_ v: inout Int32) -> Int32 { let o = v; v &-= 1; return o }
@inline(__always) func preInc(_ v: inout Int32) -> Int32 { v &+= 1; return v }
@inline(__always) func preDec(_ v: inout Int32) -> Int32 { v &-= 1; return v }
@inline(__always) func kmax<T: Comparable>(_ a: T, _ b: T) -> T { a >= b ? a : b }
@inline(__always) func kmin<T: Comparable>(_ a: T, _ b: T) -> T { a <= b ? a : b }
@inline(__always) func kmax<T: Comparable>(_ a: T, _ b: T, _ c: T) -> T { kmax(kmax(a, b), c) }
@inline(__always) func kmin<T: Comparable>(_ a: T, _ b: T, _ c: T) -> T { kmin(kmin(a, b), c) }
@inline(__always) func kabs(_ a: Int32) -> Int32 { a < 0 ? 0 &- a : a }
@inline(__always) func kabs(_ a: Float) -> Float { a.magnitude }
@inline(__always) func kabs(_ a: Double) -> Double { a.magnitude }
@inline(__always) func ksqrt(_ a: Float) -> Float { a.squareRoot() }
@inline(__always) func ksqrt(_ a: Double) -> Double { a.squareRoot() }
@inline(__always) func kfloor(_ a: Float) -> Float { a.rounded(.down) }
@inline(__always) func kfloor(_ a: Double) -> Double { a.rounded(.down) }
@inline(__always) func kceil(_ a: Float) -> Float { a.rounded(.up) }
@inline(__always) func kceil(_ a: Double) -> Double { a.rounded(.up) }
@inline(__always) func kexp(_ a: Double) -> Double { Foundation.exp(a) }
@inline(__always) func kexp(_ a: Float) -> Float { Float(Foundation.exp(Double(a))) }
@inline(__always) func kln(_ a: Double) -> Double { Foundation.log(a) }
@inline(__always) func kln(_ a: Float) -> Float { Float(Foundation.log(Double(a))) }
@inline(__always) func klog2(_ a: Float) -> Float { Float(Foundation.log(Double(a)) / 0.6931471805599453) }
@inline(__always) func klog2(_ a: Double) -> Double { Foundation.log(a) / 0.6931471805599453 }
@inline(__always) func klog10(_ a: Float) -> Float { Float(Foundation.log10(Double(a))) }
@inline(__always) func klog10(_ a: Double) -> Double { Foundation.log10(a) }
@inline(__always) func ksin(_ a: Double) -> Double { Foundation.sin(a) }
@inline(__always) func ksin(_ a: Float) -> Float { Float(Foundation.sin(Double(a))) }
@inline(__always) func kcos(_ a: Double) -> Double { Foundation.cos(a) }
@inline(__always) func kcos(_ a: Float) -> Float { Float(Foundation.cos(Double(a))) }
@inline(__always) func ktan(_ a: Double) -> Double { Foundation.tan(a) }
@inline(__always) func ktan(_ a: Float) -> Float { Float(Foundation.tan(Double(a))) }
@inline(__always) func ktanh(_ a: Double) -> Double { Foundation.tanh(a) }
@inline(__always) func ktanh(_ a: Float) -> Float { Float(Foundation.tanh(Double(a))) }
@inline(__always) func katan(_ a: Double) -> Double { Foundation.atan(a) }
@inline(__always) func katan(_ a: Float) -> Float { Float(Foundation.atan(Double(a))) }
@inline(__always) func katan2(_ a: Float, _ b: Float) -> Float { Float(Foundation.atan2(Double(a), Double(b))) }
@inline(__always) func katan2(_ a: Double, _ b: Double) -> Double { Foundation.atan2(a, b) }
@inline(__always) func khypot(_ a: Float, _ b: Float) -> Float { Float(Foundation.hypot(Double(a), Double(b))) }
@inline(__always) func kacos(_ a: Float) -> Float { Float(Foundation.acos(Double(a))) }
@inline(__always) func kasin(_ a: Float) -> Float { Float(Foundation.asin(Double(a))) }
@inline(__always) func mathRound(_ a: Float) -> Int32 { (Double(a) + 0.5).rounded(.down).toInt() }
@inline(__always) func mathRound(_ a: Double) -> Int64 { (a + 0.5).rounded(.down).toLong() }
enum Integer { static func highestOneBit(_ v: Int32) -> Int32 { v == 0 ? 0 : Int32(bitPattern: UInt32(0x8000_0000) >> UInt32(v.leadingZeroBitCount)) } }
enum Arrays { static func fill<T>(_ a: KArray<T>, _ v: T) { a.fill(v) }
    static func fill<T>(_ a: KArray<T>, _ f: Int32, _ t: Int32, _ v: T) { a.fill(v, f, t) } }
enum System {
    static func nanoTime() -> Int64 { Int64(DispatchTime.now().uptimeNanoseconds) }
    static func arraycopy<T>(_ s: KArray<T>, _ so: Int32, _ d: KArray<T>, _ o: Int32, _ n: Int32) {
        guard n > 0 else { return }
        precondition(so >= 0 && o >= 0 && Int(so) + Int(n) <= s.count && Int(o) + Int(n) <= d.count)
        memmove(d.base + Int(o), s.base + Int(so), Int(n) * MemoryLayout<T>.stride)      // 只用于数值数组
    } }
enum SystemClock { static func elapsedRealtime() -> Int64 { System.nanoTime() / 1_000_000 } }

// 显式的数值转换，逐个写明类型，避免拖慢类型推断。
@inline(__always) func i2f(_ v: Int32) -> Float { Float(v) }
@inline(__always) func i2d(_ v: Int32) -> Double { Double(v) }
@inline(__always) func i2l(_ v: Int32) -> Int64 { Int64(v) }
@inline(__always) func l2f(_ v: Int64) -> Float { Float(v) }
@inline(__always) func l2d(_ v: Int64) -> Double { Double(v) }
@inline(__always) func f2d(_ v: Float) -> Double { Double(v) }
@inline(__always) func s2i(_ v: Int16) -> Int32 { Int32(v) }
@inline(__always) func s2f(_ v: Int16) -> Float { Float(v) }
@inline(__always) func s2d(_ v: Int16) -> Double { Double(v) }
@inline(__always) func s2l(_ v: Int16) -> Int64 { Int64(v) }
@inline(__always) func b2i(_ v: Int8) -> Int32 { Int32(v) }
@inline(__always) func b2f(_ v: Int8) -> Float { Float(v) }
@inline(__always) func b2l(_ v: Int8) -> Int64 { Int64(v) }
@inline(__always) func b2d(_ v: Int8) -> Double { Double(v) }
@inline(__always) func f2i(_ v: Float) -> Int32 { v.toInt() }
@inline(__always) func d2i(_ v: Double) -> Int32 { v.toInt() }
@inline(__always) func f2l(_ v: Float) -> Int64 { v.toLong() }
@inline(__always) func d2l(_ v: Double) -> Int64 { v.toLong() }
@inline(__always) func d2f(_ v: Double) -> Float { Float(v) }
@inline(__always) func l2i(_ v: Int64) -> Int32 { Int32(truncatingIfNeeded: v) }
