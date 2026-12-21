import XCTest
@testable import LunaCore

/// 把同一批输入交给转换后的代码，与参考项目原始 Kotlin 代码的输出比较。
/// 原始输出由参考项目源码在 JVM 上运行得到，记录在 Golden/original.json（每个输出的哈希，以及 48 段均值）。
/// Linux 上要求逐字节一致。Apple 平台的 sin、pow 等函数末位可能不同，只比较分段均值。
final class ParityTests: XCTestCase {
    struct Golden: Decodable { var bytes: Int; var hash: String?; var means: [Double] }
    static let golden: [String: Golden] = {
        let u = Bundle.module.url(forResource: "original", withExtension: "json", subdirectory: "Golden")!
        return try! JSONDecoder().decode([String: Golden].self, from: Data(contentsOf: u))
    }()
    static func hash(_ d: Data) -> String {
        var h: UInt64 = 0xcbf29ce484222325
        d.withUnsafeBytes { p in let n = p.count / 8 * 8
            for i in stride(from: 0, to: n, by: 8) { h = (h ^ p.loadUnaligned(fromByteOffset: i, as: UInt64.self)) &* 0x100000001b3 }
            for i in n..<p.count { h = (h ^ UInt64(p[i])) &* 0x100000001b3 } }
        return String(repeating: "0", count: 16 - String(h, radix: 16).count) + String(h, radix: 16)
    }
    func check(_ which: String) throws {
        let out = try Harness.run(which), want = Self.golden.filter { $0.key.hasPrefix(which + "/") }
        XCTAssertFalse(want.isEmpty)
        for (k, g) in want {
            let f = String(k.dropFirst(which.count + 1)); guard let d = out[f] else { XCTFail("缺少输出 \(k)"); continue }
            XCTAssertEqual(d.count, g.bytes, k); guard d.count == g.bytes else { continue }
            let isFloat = f.hasSuffix(".f")
            let v: [Double] = d.withUnsafeBytes { p in isFloat ? (0..<p.count / 4).map { Double(p.loadUnaligned(fromByteOffset: $0 * 4, as: Float.self)) } : p.map(Double.init) }
            let n = g.means.count, q = v.count / n, r = v.count % n; var at = 0
            for (i, m) in g.means.enumerated() { let c = q + (i < r ? 1 : 0), a = v[at..<at + c].reduce(0, +) / Double(c); at += c
                XCTAssertEqual(a, m, accuracy: isFloat ? max(1e-3, abs(m) * 2e-3) : 0.35, "\(k) 第 \(i) 段") }
            #if os(Linux)
            if let h = g.hash { XCTAssertEqual(Self.hash(d), h, "\(k) 与原版不是逐字节一致") }
            #endif
        }
    }
    func testFiltersPaletteAndLut() throws { try check("color") }
    func testNeuralNetworks() throws { try check("ai") }
    func testDenoiseAndSuperResolution() throws { try check("clean") }
    func testMultiFrameNightLongExposure() throws { try check("merge") }
    func testRawHQ() throws { try check("raw") }
    func testPanorama() throws { try check("pano") }
    func testFullPipeline() throws { try check("pipe") }
}
