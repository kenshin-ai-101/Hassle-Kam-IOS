import Foundation

/// 引用语义、32 位下标的数组，对应参考项目里的 IntArray / FloatArray 等。
public final class KArray<T>: Sequence, @unchecked Sendable {
    public let base: UnsafeMutablePointer<T>
    public let count: Int
    @inline(__always) public var size: Int32 { Int32(truncatingIfNeeded: count) }
    public init(_ a: [T]) {
        count = a.count; base = .allocate(capacity: Swift.max(1, a.count))
        a.withUnsafeBufferPointer { if let p = $0.baseAddress { base.initialize(from: p, count: a.count) } }
    }
    public init(_ n: Int32, _ f: (Int32) -> T) {
        count = Int(n); base = .allocate(capacity: Swift.max(1, Int(n)))
        for i in 0..<count { (base + i).initialize(to: f(Int32(truncatingIfNeeded: i))) }
    }
    public init(repeating v: T, count n: Int) { count = n; base = .allocate(capacity: Swift.max(1, n)); base.initialize(repeating: v, count: n) }
    deinit { base.deinitialize(count: count); base.deallocate() }
    @inline(__always) public subscript(_ i: Int32) -> T {
        get { assert(i >= 0 && Int(i) < count, "下标 \(i) 越界，长度 \(count)"); return base[Int(i)] }
        set { assert(i >= 0 && Int(i) < count, "下标 \(i) 越界，长度 \(count)"); base[Int(i)] = newValue }
    }
    public var indices: KRange { KRange(0, size) }
    public var lastIndex: Int32 { size - 1 }
    /// 迭代器持有数组本身，临时数组在遍历期间不会被释放。
    public struct Iterator: IteratorProtocol { let o: KArray<T>; var i = 0; public mutating func next() -> T? { if i >= o.count { return nil }; defer { i += 1 }; return o.base[i] } }
    public func makeIterator() -> Iterator { Iterator(o: self) }
    public func isEmpty() -> Bool { count == 0 }
    public func copyOf() -> KArray<T> { KArray(size) { self[$0] } }
    public func clone() -> KArray<T> { copyOf() }
    public func fill(_ v: T) { for i in 0..<count { base[i] = v } }
    public func fill(_ v: T, _ from: Int32, _ to: Int32) { for i in Int(from)..<Int(to) { base[i] = v } }
    public func getOrElse(_ i: Int32, _ f: (Int32) -> T) -> T { i >= 0 && i < size ? self[i] : f(i) }
    public func getOrNull(_ i: Int32) -> T? { i >= 0 && i < size ? self[i] : nil }
    public func all(_ f: (T) -> Bool) -> Bool { allSatisfy(f) }
    public func any(_ f: (T) -> Bool) -> Bool { contains(where: f) }
    public func indexOfFirst(_ f: (T) -> Bool) -> Int32 { for i in 0..<count where f(base[i]) { return Int32(i) }; return -1 }
    public func fold<R>(_ z: R, _ f: (R, T) -> R) -> R { var r = z; for i in 0..<count { r = f(r, base[i]) }; return r }
}
public extension KArray where T: ExpressibleByIntegerLiteral { convenience init(_ n: Int32) { self.init(repeating: 0, count: Int(n)) } }
public extension KArray where T == Bool { convenience init(_ n: Int32) { self.init(repeating: false, count: Int(n)) } }
public extension KArray where T: Comparable { func sort() { var b = UnsafeMutableBufferPointer(start: base, count: count); b.sort(); b = .init(start: nil, count: 0) }
    func sort(_ a: Int32, _ b: Int32) { var p = UnsafeMutableBufferPointer(start: base + Int(a), count: Int(b - a)); p.sort(); p = .init(start: nil, count: 0) } }
public extension KArray where T: AdditiveArithmetic { func sum() -> T { reduce(.zero, +) } }
public typealias IntArray = KArray<Int32>
public typealias FloatArray = KArray<Float>
public typealias DoubleArray = KArray<Double>
public typealias ByteArray = KArray<Int8>
public typealias ShortArray = KArray<Int16>
public typealias LongArray = KArray<Int64>
public typealias BooleanArray = KArray<Bool>

public struct KRange: Sequence { let a: Int32, b: Int32; init(_ a: Int32, _ b: Int32) { self.a = a; self.b = b }
    public func makeIterator() -> StrideTo<Int32>.Iterator { stride(from: a, to: b, by: 1).makeIterator() } }

/// 引用语义的可变列表。
public final class KList<T>: Sequence, @unchecked Sendable {
    public var a: [T]
    public init() { a = [] }
    public init(_ x: [T]) { a = x }
    public init(_ capacity: Int32) { a = []; a.reserveCapacity(Int(capacity)) }
    public init(_ o: KList<T>) { a = o.a }
    public var size: Int32 { Int32(a.count) }
    public var lastIndex: Int32 { size - 1 }
    public var indices: KRange { KRange(0, size) }
    public subscript(_ i: Int32) -> T { get { a[Int(i)] } set { a[Int(i)] = newValue } }
    public func makeIterator() -> IndexingIterator<[T]> { a.makeIterator() }
    @discardableResult public func add(_ x: T) -> Bool { a.append(x); return true }
    @discardableResult public func removeAt(_ i: Int32) -> T { a.remove(at: Int(i)) }
    public func clear() { a.removeAll() }
    public func isEmpty() -> Bool { a.isEmpty }
    public func isNotEmpty() -> Bool { !a.isEmpty }
    public func first() -> T { a[0] }
    public func last() -> T { a[a.count - 1] }
    public func firstOrNull() -> T? { a.first }
    public func getOrNull(_ i: Int32) -> T? { i >= 0 && i < size ? a[Int(i)] : nil }
    public func firstOrNull(_ f: (T) -> Bool) -> T? { a.first(where: f) }
    public func map<R>(_ f: (T) -> R) -> KList<R> { KList<R>(a.map(f)) }
    public func filter(_ f: (T) -> Bool) -> KList<T> { KList(a.filter(f)) }
    public func take(_ n: Int32) -> KList<T> { KList(Array(a.prefix(Int(n)))) }
    public func drop(_ n: Int32) -> KList<T> { KList(Array(a.dropFirst(Int(n)))) }
    public func subList(_ i: Int32, _ j: Int32) -> KList<T> { KList(Array(a[Int(i)..<Int(j)])) }
    public func toMutableList() -> KList<T> { KList(a) }
    public func toTypedArray() -> KArray<T> { KArray(a) }
    public func indexOfFirst(_ f: (T) -> Bool) -> Int32 { Int32(a.firstIndex(where: f) ?? -1) }
    public func all(_ f: (T) -> Bool) -> Bool { a.allSatisfy(f) }
    public func any(_ f: (T) -> Bool) -> Bool { a.contains(where: f) }
    // Kotlin 的排序是稳定的
    private static func stable<K: Comparable>(_ a: [T], _ f: (T) -> K, _ desc: Bool) -> [T] {
        let keys: [K] = a.map(f)
        let order: [Int] = a.indices.sorted { (i: Int, j: Int) -> Bool in
            if keys[i] == keys[j] { return i < j }
            return desc ? keys[i] > keys[j] : keys[i] < keys[j]
        }
        return order.map { a[$0] }
    }
    public func sortedBy<K: Comparable>(_ f: (T) -> K) -> KList<T> { KList(Self.stable(a, f, false)) }
    public func sortedByDescending<K: Comparable>(_ f: (T) -> K) -> KList<T> { KList(Self.stable(a, f, true)) }
    public func sortByDescending<K: Comparable>(_ f: (T) -> K) { a = Self.stable(a, f, true) }
    public func withIndex() -> [KIndexed<T>] { a.enumerated().map { KIndexed(index: Int32($0.offset), value: $0.element) } }
    public func joinToString(_ sep: String) -> String { a.map { "\($0)" }.joined(separator: sep) }
}
public extension KList where T: Comparable { func sortedDescending() -> KList<T> { KList(a.sorted(by: >)) } }
public extension KRange {
    func map<R>(_ f: (Int32) -> R) -> KList<R> { var o: [R] = []; for i in self { o.append(f(i)) }; return KList<R>(o) }
    func sortedByDescending<K: Comparable>(_ f: (Int32) -> K) -> KList<Int32> { KList(Array(self)).sortedByDescending(f) }
    func all(_ f: (Int32) -> Bool) -> Bool { allSatisfy(f) }
}
public extension StrideTo where Element == Int32 { func map<R>(_ f: (Int32) -> R) -> KList<R> { var o: [R] = []; for i in self { o.append(f(i)) }; return KList<R>(o) } }
public struct KIndexed<T> { public var index: Int32; public var value: T; var first: Int32 { index }; var second: T { value } }
public final class KMap<K: Hashable, V>: @unchecked Sendable { public var d: [K: V] = [:]; public init() {}
    public subscript(_ k: K) -> V? { get { d[k] } set { d[k] = newValue } } }
public struct KPair<A, B> { public var first: A, second: B; public init(_ a: A, _ b: B) { first = a; second = b } }
public struct KTriple<A, B, C> { public var first: A, second: B, third: C; public init(_ a: A, _ b: B, _ c: C) { first = a; second = b; third = c } }
public final class KSet<T: Hashable>: @unchecked Sendable { let s: Set<T>; init(_ a: [T]) { s = Set(a) }; func contains(_ x: T) -> Bool { s.contains(x) } }
public func + <T>(_ a: KList<T>, _ b: KList<T>) -> KList<T> { KList(a.a + b.a) }
public extension KArray where T: ExpressibleByIntegerLiteral { func copyOf(_ n: Int32) -> KArray<T> { let o = KArray<T>(n); for i in 0..<Swift.min(count, Int(n)) { o.base[i] = base[i] }; return o } }
public extension StrideTo where Element == Int32 { func filter(_ f: (Int32) -> Bool) -> KList<Int32> { var o: [Int32] = []; for i in self where f(i) { o.append(i) }; return KList<Int32>(o) } }
