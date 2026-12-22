import Foundation

public struct LunaError: Error, LocalizedError { public let message: String; init(_ m: String) { message = m }; public var errorDescription: String? { message } }
/// 当前界面语言：zh 为简体中文，en 为 English。设置页切换后由 App 写入。
nonisolated(unsafe) public var lunaLanguage = "zh"
public func setLunaLanguage(_ code: String) { lunaLanguage = code == "en" ? "en" : "zh" }

/// 文案翻译，键是参考项目里的原文，或本移植补上的中文。占位符写作 {0}、{1}。
public func tr(_ s: String, _ a: Any...) -> String {
    var o = lunaLanguage == "en" ? (TranslationsEN.en[s] ?? AppEnglish.en[s] ?? s) : (Translations.zh[s] ?? s)
    for (i, v) in a.enumerated() { o = o.replacingOccurrences(of: "{\(i)}", with: "\(v)") }
    return o
}

/// 把并行区内的可变捕获传过 Sendable 检查。各工作线程写的区段互不重叠。
struct Unchecked<T>: @unchecked Sendable { let v: T; init(_ v: T) { self.v = v } }

public enum DspPool {
    public static let maxWorkers: Int32 = Int32(ProcessInfo.processInfo.activeProcessorCount).coerceIn(2, 8)
    public static let SRGB_TO_LIN_256 = FloatArray(256) { i in
        let v = Float(i) / 255
        return v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055).toDouble().pow(2.4).toFloat()
    }
    public static let LIN_TO_SRGB_4096 = FloatArray(4096) { i in
        let v = Float(i) / 4095
        return 255 * (v <= 0.0031308 ? 12.92 * v : 1.055 * v.toDouble().pow(1.0 / 2.4).toFloat() - 0.055)
    }
    static func parallelWorkers(_ workers: Int32, _ body: (Int32) -> Void) {
        let n = workers.coerceIn(1, maxWorkers)
        if n <= 1 { body(0); return }
        withoutActuallyEscaping(body) { f in let u = Unchecked(f); DispatchQueue.concurrentPerform(iterations: Int(n)) { u.v(Int32($0)) } }
    }
    static func parallelRange(count: Int32, maxThreads: Int32 = maxWorkers, body: (Int32, Int32, Int32) -> Void) {
        if count <= 0 { return }
        let n = Swift.min(count, maxThreads.coerceIn(1, maxWorkers))
        if n <= 1 { body(0, count, 0); return }
        let chunk = (count + n - 1) / n
        parallelWorkers(n) { w in let a = w * chunk, b = Swift.min(count, a + chunk); if a < b { body(a, b, w) } }
    }
}
struct IntStream { let a: Int32, b: Int32
    static func range(_ a: Int32, _ b: Int32) -> IntStream { IntStream(a: a, b: b) }
    func parallel() -> IntStream { self }
    func forEach(_ f: (Int32) -> Void) {
        guard b > a else { return }
        withoutActuallyEscaping(f) { g in let u = Unchecked(g), s = a; DispatchQueue.concurrentPerform(iterations: Int(b - a)) { u.v(s + Int32($0)) } }
    } }
final class AtomicInteger: @unchecked Sendable { private var v: Int32; private let l = NSLock(); init(_ v: Int32 = 0) { self.v = v }
    private func up(_ d: Int32) -> Int32 { l.lock(); defer { l.unlock() }; let o = v; v &+= d; return o }
    func get() -> Int32 { up(0) }; func getAndIncrement() -> Int32 { up(1) }; @discardableResult func incrementAndGet() -> Int32 { up(1) + 1 }
    @discardableResult func decrementAndGet() -> Int32 { up(-1) - 1 }; @discardableResult func addAndGet(_ d: Int32) -> Int32 { up(d) + d }; @discardableResult func getAndAdd(_ d: Int32) -> Int32 { up(d) } }

/// 对应 synchronized(obj)：按对象加可重入锁。
struct Monitor {
    #if canImport(ObjectiveC)
    private let o: AnyObject
    init(_ o: AnyObject) { self.o = o }
    func enter() { objc_sync_enter(o) }
    func leave() { objc_sync_exit(o) }
    #else
    private static let table = NSMutableDictionary(), guardLock = NSLock()
    private let l: NSRecursiveLock
    init(_ o: AnyObject) { let k = NSNumber(value: UInt(bitPattern: ObjectIdentifier(o).hashValue)); Self.guardLock.lock(); defer { Self.guardLock.unlock() }
        if let x = Self.table[k] as? NSRecursiveLock { l = x } else { l = NSRecursiveLock(); Self.table[k] = l } }
    func enter() { l.lock() }
    func leave() { l.unlock() }
    #endif
}
func Runnable(_ f: @escaping () -> Void) -> () -> Void { f }
final class Future<T>: @unchecked Sendable { fileprivate let g = DispatchGroup(); func get() { g.wait() } }
final class ExecutorService: @unchecked Sendable { private let q = OperationQueue(), all = DispatchGroup(); init(_ n: Int32) { q.maxConcurrentOperationCount = Int(n); q.qualityOfService = .userInitiated }
    @discardableResult func submit(_ f: @escaping () -> Void) -> Future<Void> { let r = Future<Void>(), u = Unchecked(f), a = all; r.g.enter(); a.enter(); q.addOperation { u.v(); r.g.leave(); a.leave() }; return r }
    func execute(_ f: @escaping () -> Void) { submit(f) }
    func shutdown() {}
    func shutdownNow() {}
    @discardableResult func awaitTermination(_ t: Int64, _ u: TimeUnit) -> Bool { all.wait(timeout: .now() + Double(t) * u.rawValue) == .success } }
enum TimeUnit: Double { case SECONDS = 1, MILLISECONDS = 0.001, MINUTES = 60 }
enum Executors { static func newFixedThreadPool(_ n: Int32) -> ExecutorService { ExecutorService(n) }; static func newSingleThreadExecutor() -> ExecutorService { ExecutorService(1) } }
final class CountDownLatch: @unchecked Sendable { private let g = DispatchGroup(), l = NSLock(); private var n: Int32; init(_ n: Int32) { self.n = n; if n > 0 { g.enter() } }
    func countDown() { l.lock(); defer { l.unlock() }; if n > 0 { n -= 1; if n == 0 { g.leave() } } }
    func await() { g.wait() }
    @discardableResult func await(_ t: Int64, _ u: TimeUnit) -> Bool { g.wait(timeout: .now() + Double(t) * u.rawValue) == .success } }
final class ConcurrentLinkedQueue<T>: Sequence, @unchecked Sendable { private var a: [T] = []; private let l = NSLock()
    @discardableResult func add(_ x: T) -> Bool { l.lock(); defer { l.unlock() }; a.append(x); return true }
    func poll() -> T? { l.lock(); defer { l.unlock() }; return a.isEmpty ? nil : a.removeFirst() }
    func peek() -> T? { l.lock(); defer { l.unlock() }; return a.first }
    func isEmpty() -> Bool { peek() == nil }
    @discardableResult func remove(_ x: T) -> Bool { l.lock(); defer { l.unlock() }; guard let i = a.firstIndex(where: { ($0 as AnyObject) === (x as AnyObject) }) else { return false }; a.remove(at: i); return true }
    func clear() { l.lock(); defer { l.unlock() }; a = [] }
    func makeIterator() -> IndexingIterator<[T]> { l.lock(); defer { l.unlock() }; return a.makeIterator() } }
struct Runtime { static func getRuntime() -> Runtime { Runtime() }
    func availableProcessors() -> Int32 { Int32(ProcessInfo.processInfo.activeProcessorCount) }
    /// 参考项目按堆上限选择并行度；iOS 上用物理内存的一部分代替。
    func maxMemory() -> Int64 { Int64(ProcessInfo.processInfo.physicalMemory / 5) }
    func totalMemory() -> Int64 { 0 }; func freeMemory() -> Int64 { 0 } }
