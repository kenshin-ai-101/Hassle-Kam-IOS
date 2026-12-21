import Foundation
@testable import LunaCore

// 对照测试用的输入输出。
enum Out { nonisolated(unsafe) static var dir = "."
    private static func w(_ n: String, _ p: UnsafeRawPointer, _ c: Int) { FileManager.default.createFile(atPath: dir + "/" + n, contents: Data(bytes: p, count: c)) }
    static func put(_ n: String, _ a: IntArray) { w(n + ".i", a.base, a.count * 4) }
    static func putF(_ n: String, _ a: FloatArray) { w(n + ".f", a.base, a.count * 4) }
    static func putB(_ n: String, _ a: ByteArray) { w(n + ".b", a.base, a.count) }
    static func text(_ n: String, _ s: String) { FileManager.default.createFile(atPath: dir + "/" + n + ".t", contents: Data(s.utf8)) } }
enum Disk { static func save(_ p: String, _ b: Bitmap) { var d = Data(); withUnsafeBytes(of: b.width) { d.append(contentsOf: $0) }; withUnsafeBytes(of: b.height) { d.append(contentsOf: $0) }; d.append(UnsafeRawPointer(b.px.base).assumingMemoryBound(to: UInt8.self), count: b.px.count * 4); FileManager.default.createFile(atPath: p, contents: d) }
    static func save16(_ p: String, _ a: ShortArray) { FileManager.default.createFile(atPath: p, contents: Data(bytes: a.base, count: a.count * 2)) }
    static func copy(_ a: String, _ b: String) { try? FileManager.default.removeItem(atPath: b); try? FileManager.default.copyItem(atPath: a, toPath: b) }
    static func pause(_ ms: Int32) { usleep(UInt32(ms) * 1000) }
}
enum Harness {
    static func run(_ which: String) throws -> [String: Data] {
        let root = NSTemporaryDirectory() + "luna-\(UUID().uuidString)"; defer { try? FileManager.default.removeItem(atPath: root) }
        for d in ["out", "tmp"] { try FileManager.default.createDirectory(atPath: root + "/" + d, withIntermediateDirectories: true) }
        Out.dir = root + "/out"; FrameStore.install()
        try Scen.run(which, root + "/tmp")
        var r: [String: Data] = [:]; for f in try FileManager.default.contentsOfDirectory(atPath: Out.dir) { r[f] = try Data(contentsOf: URL(fileURLWithPath: Out.dir + "/" + f)) }; return r } }
