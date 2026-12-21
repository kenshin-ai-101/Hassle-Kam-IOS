import XCTest
@testable import LunaCore

final class KitTests: XCTestCase {
    func cubeText(_ n: Int, _ f: (Float, Float, Float) -> (Float, Float, Float) = { ($0, $1, $2) }) -> String {
        var s = "TITLE \"t\"\n# c\nLUT_3D_SIZE \(n)\n"; let k = Float(n - 1)
        for b in 0..<n { for g in 0..<n { for r in 0..<n { let o = f(Float(r) / k, Float(g) / k, Float(b) / k); s += "\(o.0) \(o.1) \(o.2)\n" } } }
        return s
    }
    func testCubeParser() throws {
        try LutLibrary.load(id: "id", data: Data(cubeText(9).utf8))
        var l = LookState(); l.lutID = "id"
        let c = Filters.previewCube(l, scene: nil, size: 5)
        for i in 0..<125 { XCTAssertEqual(c[i * 4], Float(i % 5) / 4, accuracy: 0.01); XCTAssertEqual(c[i * 4 + 1], Float(i / 5 % 5) / 4, accuracy: 0.01); XCTAssertEqual(c[i * 4 + 2], Float(i / 25) / 4, accuracy: 0.01) }
        try LutLibrary.load(id: "inv", data: Data(cubeText(9) { (1 - $0, 1 - $1, 1 - $2) }.utf8)); l.lutID = "inv"
        XCTAssertEqual(Filters.previewCube(l, scene: nil, size: 2)[0], 1, accuracy: 0.01)
        for bad in ["", "LUT_1D_SIZE 4\n", "LUT_3D_SIZE 99\n", "0 0 0\n", "LUT_3D_SIZE 2\n0 0 0\n", "LUT_3D_SIZE 2\n0 x 0\n", cubeText(2) + "0 0 0\n"] { XCTAssertThrowsError(try LutLibrary.load(id: "x", data: Data(bad.utf8)), bad) }
        XCTAssertNoThrow(try LutLibrary.load(id: "y", data: Data(("\u{FEFF}" + cubeText(3).replacingOccurrences(of: "\n", with: "\r\n")).utf8)))
    }
    func testFilterListMatchesOriginal() {
        XCTAssertEqual(Filters.names, ["Original", "Hassle Cinema", "Vibrant", "Real Color", "Natural", "Portrait", "Landscape", "XPan Chrome", "Golden Hour", "Mono", "Fuji Film", "Leica M9", "Vivo Zeiss", "Portra 400", "Ektar 100", "Velvia 50", "Tri-X 400", "CineStill 800T", "Vivo FILM"])
        XCTAssertTrue(LookState().isIdentity); for i in Filters.names.indices { XCTAssertEqual(Filters.swatch({ var l = LookState(); l.filter = i; return l }()).count, 2) }
    }
    /// 预览色表与成片用的 AI 色彩算法一致（电影模式的暗角除外）。
    func testAIPreviewMatchesFinal() {
        let b = Scen.scene(320, 240, 0, 0, 0, 1, 3, 7), r = SceneReading(b, iso: 200)
        for i in Filters.names.indices { var l = LookState(); l.filter = i; let m = l.filterValue.aiMode; guard l.isAI, m != LunaAi.MODE_CINEMA else { continue }
            let done = LunaAi.applyColorMode(src: b.copy(.ARGB_8888, true), iso: 200, mode: m, amount: l.filterValue.aiAmt)!
            let a = Filters.apply(l, to: b.px, stats: r.stats); var worst = 0
            for k in a.indices { for s: Int32 in [0, 8, 16] { worst = max(worst, abs(Int((a[k] >> s) & 255) - Int((done.px[k] >> s) & 255))) } }
            XCTAssertLessThanOrEqual(worst, 1, Filters.names[i]) }
    }
    func testFrameStoreRoundTripAndAveraging() throws {
        FrameStore.install(); let b = Scen.scene(64, 48, 0, 0, 0, 1, 2, 3), p = NSTemporaryDirectory() + UUID().uuidString; defer { try? FileManager.default.removeItem(atPath: p) }
        try FrameStore.write(b, to: p)
        XCTAssertEqual(ImageDecoding.size(p)!.0, 64)
        let r = ImageDecoding.region(p, Rect(5, 7, 25, 27), 1)!; for y: Int32 in 0..<20 { for x: Int32 in 0..<20 { XCTAssertEqual(r.getPixel(x, y), b.getPixel(x + 5, y + 7)) } }
        let h = ImageDecoding.region(p, Rect(0, 0, 64, 48), 2)!; XCTAssertEqual(h.width, 32)
        let m = (0..<4).map { Int32($0) }.map { (b.getPixel($0 % 2, $0 / 2) >> 8) & 255 }.reduce(0, +); XCTAssertEqual((h.getPixel(0, 0) >> 8) & 255, (m + 2) / 4)
        XCTAssertNil(ImageDecoding.region(p, Rect(0, 0, 65, 48), 1)); XCTAssertNil(ImageDecoding.size("/nope"))
    }
    /// 由 DNG 矩阵推出的换算必须让中性灰保持中性，并且两种矩阵来源结果接近。
    func testRawFactsKeepNeutral() throws {
        let neutral: [Float] = [0.48, 1, 0.62], color: [Float] = [1.1, -0.45, -0.12, -0.42, 1.3, 0.14, -0.07, 0.2, 0.68]
        let m = try XCTUnwrap(RawFacts(cfa: 0, black: [528, 528, 528, 528], white: 16383, width: 8, height: 8, neutral: neutral, forward: nil, colorMatrix: color).meta)
        XCTAssertEqual(Array(m.gains).min()!, 1); XCTAssertEqual(m.gains[0], 1 / 0.48, accuracy: 1e-4); XCTAssertEqual(m.gains[3], 1 / 0.62, accuracy: 1e-4)
        for r: Int32 in 0..<3 { XCTAssertEqual(m.ccm[r * 3] + m.ccm[r * 3 + 1] + m.ccm[r * 3 + 2], 1, accuracy: 1e-3); XCTAssertGreaterThan(m.ccm[r * 4], 0.5) }
        XCTAssertNil(RawFacts(cfa: 0, black: [0, 0, 0, 0], white: 50, width: 8, height: 8, neutral: neutral, forward: nil, colorMatrix: color).meta)
        XCTAssertNil(RawFacts(cfa: 0, black: [528, 528, 528, 528], white: 16383, width: 8, height: 8, neutral: neutral, forward: nil, colorMatrix: nil).meta)
    }
    func testCapturePlan() {
        XCTAssertEqual(CapturePlan.multiFrames(x2d: false, up: false, raw: false), 5); XCTAssertEqual(CapturePlan.multiFrames(x2d: false, up: true, raw: false), 9); XCTAssertEqual(CapturePlan.multiFrames(x2d: true, up: false, raw: true), 4); XCTAssertEqual(CapturePlan.multiFrames(x2d: true, up: true, raw: false), 5)
        XCTAssertEqual(CapturePlan.normalFrames(x2d: false, iso: 1200), 4); XCTAssertEqual(CapturePlan.normalFrames(x2d: true, iso: 1200), 3)
        let l = ExposureLimits(minISO: 34, maxISO: 3200, minSeconds: 1.0 / 8000, maxSeconds: 1)
        let h = CapturePlan.night(meteredSeconds: 1.0 / 15, iso: 800, boost: 4, steady: false, limits: l); XCTAssertEqual(h.seconds, 0.033, accuracy: 1e-6); XCTAssertEqual(h.iso, 3200)
        let s = CapturePlan.night(meteredSeconds: 1.0 / 15, iso: 800, boost: 2, steady: true, limits: l); XCTAssertEqual(s.seconds, 0.3, accuracy: 1e-6); XCTAssertEqual(Double(s.iso) * s.seconds, 800.0 / 15 * 2, accuracy: 0.5)
        let e = CapturePlan.longExposure(meteredSeconds: 0.01, iso: 400, limits: l); XCTAssertEqual(e.seconds, 0.08, accuracy: 1e-6); XCTAssertEqual(e.iso, 50, accuracy: 0.1)
        XCTAssertEqual(CapturePlan.panoSweep(horizontalFOV: 73.7), 54); XCTAssertEqual(CapturePlan.panoSweep(horizontalFOV: 20), 32)
        XCTAssertEqual(CapturePlan.nightBoost(Bitmap(width: 48, height: 18) { memset($0, 255, 48 * 18 * 4) }), 1); XCTAssertEqual(CapturePlan.nightBoost(Bitmap(width: 48, height: 18) { memset($0, 0, 48 * 18 * 4) }), 16)
    }
    func testGeometryAndText() {
        XCTAssertEqual(CropRect.centered(imageWidth: 4032, imageHeight: 3024, format: .pano65x24), CropRect(x: 0, y: 768, width: 4032, height: 1488)); XCTAssertEqual(CropRect.centered(imageWidth: 3024, imageHeight: 4032, format: .classic4x3).width, 3024)
        XCTAssertEqual(ShotText.shutter(0.008), "1/125"); XCTAssertEqual(ShotText.shutter(2.5), "2.5s"); XCTAssertEqual(ShotText.aperture(1.78), "f/1.8"); XCTAssertEqual(ShotText.aperture(0), "—")
        XCTAssertEqual(HorizonMath.roll(gx: -1, gy: 0, flipped: false), 0, accuracy: 1e-4); XCTAssertEqual(HorizonMath.roll(gx: 1, gy: 0, flipped: true), 0, accuracy: 1e-4)
        XCTAssertEqual(LensMath.displayRatio(fov: 120, wideFOV: 78), 0.5); XCTAssertEqual(LensMath.label(2.5), "2.5"); XCTAssertEqual(tr("Phơi sáng kép"), "双重曝光")
    }
    func testDevelopFacade() throws {
        FrameStore.install(); let d = NSTemporaryDirectory() + UUID().uuidString; try FileManager.default.createDirectory(atPath: d, withIntermediateDirectories: true); defer { try? FileManager.default.removeItem(atPath: d) }
        let f = try (0..<4).map { i -> String in let p = "\(d)/\(i)"; try FrameStore.write(Scen.scene(640, 480, 0, Float(i) * 0.4, 0, 1, 4, 50 + Int32(i)), to: p); return p }
        let facts = ShotFacts(seconds: 0.01, iso: 200, aperture: 1.8, focal35: 24, zoom: 1, rotation: 0)
        for (k, n) in [(DevelopRequest.Kind.single, 1), (.fast, 1), (.burst, 3), (.hq, 4), (.up, 4)] { var q = DevelopRequest(kind: k, frames: Array(f.prefix(n)), facts: facts); q.look.filter = 1
            let r = try Developer.develop(q, format: .classic4x3) { _ in }; XCTAssertEqual(Double(r.bitmap.width) / Double(r.bitmap.height), 4 / 3.0, accuracy: 0.01); if k == .up { XCTAssertGreaterThan(r.bitmap.width, 640) } }
        let s = FrameStack(longExposure: false, zoom: 1, rotation: 0); for p in f { s.add(p) }
        var q = DevelopRequest(kind: .stack, frames: [], facts: facts); q.stack = s; // 错位或模糊的帧会被舍弃，所以只要求至少叠加了两帧
        XCTAssertGreaterThanOrEqual(try Developer.develop(q, format: .pano65x24) { _ in }.facts.seconds, 0.02)
    }
    func testReleaseAndSnow() {
        XCTAssertLessThan(AppVersion("v7.9")!, AppVersion("8.0 Noel")!); XCTAssertEqual(AppVersion("8")!, AppVersion("8.0")!)
        let j = #"{"tag_name":"v9.0","name":"九","body":"a","html_url":"https://github.com/a/b/releases/tag/v9.0","draft":false,"prerelease":false}"#; XCTAssertEqual(ReleaseInfo.fromGitHub(Data(j.utf8))?.title, "九"); XCTAssertNil(ReleaseInfo.fromGitHub(Data("{}".utf8)))
        var s = Snowfall(width: 800, height: 390); for _ in 0..<600 { s.step(1.0 / 60) }
        XCTAssertFalse(s.flakes.isEmpty); XCTAssertGreaterThan(s.bank.max()!, 1); XCTAssertLessThanOrEqual(s.bank.max()!, 108)
        s.impact(x: 400, y: 380); let b = s.bank[48]; s.sweep(x: 404, y: 388, dx: 5, dy: 0); XCTAssertLessThan(s.bank[48], b); XCTAssertTrue(s.bank.allSatisfy { $0 >= 0 && $0.isFinite })
    }
}
