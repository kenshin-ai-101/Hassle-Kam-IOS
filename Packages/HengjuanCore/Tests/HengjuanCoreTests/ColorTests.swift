import XCTest
@testable import HengjuanCore

final class ColorTests: XCTestCase {
    func testOklabRoundTrip() {
        var r = RNG(3)
        for _ in 0..<2000 {
            let c = (Float.random(in: 0...1, using: &r), Float.random(in: 0...1, using: &r), Float.random(in: 0...1, using: &r))
            let l = Oklab.fromLinearP3(c.0, c.1, c.2), b = Oklab.toLinearP3(l.0, l.1, l.2)
            XCTAssertEqual(b.0, c.0, accuracy: 2e-3); XCTAssertEqual(b.1, c.1, accuracy: 2e-3); XCTAssertEqual(b.2, c.2, accuracy: 2e-3)
        }
        let w = Oklab.fromLinearP3(1, 1, 1)
        XCTAssertEqual(w.0, 1, accuracy: 1e-3); XCTAssertEqual(w.1, 0, accuracy: 1e-3); XCTAssertEqual(w.2, 0, accuracy: 1e-3)
    }

    func testNeutralIsIdentity() {
        let e = ColorEngine(ColorRecipe())
        for v: Float in [0, 0.1, 0.5, 0.93, 1] { let o = e.apply(v, v * 0.5, 1 - v); XCTAssertEqual(o.0, v); XCTAssertEqual(o.1, v * 0.5); XCTAssertEqual(o.2, 1 - v) }
        XCTAssertEqual(Look().recipe(), ColorRecipe())
    }

    /// 每个风格的灰阶都必须单调、不越界：否则天空和皮肤会出断层。
    func testEveryStyleKeepsGreyRampMonotonic() {
        for s in FilmStyle.builtIn {
            let e = ColorEngine(s.recipe)
            var last: Float = -1
            for i in 0...512 {
                let v = Float(i) / 512, o = e.apply(v, v, v)
                let y = 0.23 * o.0 + 0.69 * o.1 + 0.08 * o.2
                XCTAssertGreaterThanOrEqual(y, last - 1e-3, "\(s.name) 在 \(v) 处反转")
                XCTAssertTrue((0...1).contains(o.0) && (0...1).contains(o.1) && (0...1).contains(o.2))
                last = y
            }
            XCTAssertGreaterThan(last, 0.90, "\(s.name) 的白不够白")
        }
    }

    func testStrengthInterpolates() {
        for s in FilmStyle.builtIn {
            XCTAssertTrue(ColorEngine(s.recipe.scaled(0)).apply(0.4, 0.5, 0.6).0 - 0.4 < 0.004)
            XCTAssertEqual(s.recipe.scaled(1), s.recipe)
        }
    }

    func testPaletteDirections() {
        let mid: (Float, Float, Float) = (0.6, 0.45, 0.35)
        func L(_ p: PalettePoint) -> (Float, Float) {
            let o = ColorEngine(p.recipe).apply(mid.0, mid.1, mid.2)
            let l = Oklab.fromLinearP3(Transfer.toLinear(o.0), Transfer.toLinear(o.1), Transfer.toLinear(o.2))
            return (l.0, (l.1 * l.1 + l.2 * l.2).squareRoot())
        }
        let z = L(PalettePoint())
        XCTAssertGreaterThan(L(PalettePoint(tone: 1)).0, z.0 + 0.04)
        XCTAssertLessThan(L(PalettePoint(tone: -1)).0, z.0 - 0.04)
        XCTAssertGreaterThan(L(PalettePoint(color: 1)).1, z.1 * 1.2)
        XCTAssertLessThan(L(PalettePoint(color: -1)).1, z.1 * 0.5)
        XCTAssertTrue(PalettePoint(color: 0.05, tone: -0.05).snapped().isNeutral)
    }

    func testMonoIsGrey() {
        let e = ColorEngine(FilmStyle.builtIn(id: "mo")!.recipe)
        let o = e.apply(0.9, 0.2, 0.4)
        XCTAssertEqual(o.0, o.1, accuracy: 0.004); XCTAssertEqual(o.1, o.2, accuracy: 0.004)
    }

    /// 预览用 40 级、成片用 64 级色表，两者都要贴近精确公式，否则所见不是所得。
    /// 自然色按真实照片的彩度分布抽样；全色域均匀抽样含大量照片里见不到的极端纯色，只设宽限。
    func testBakedCubeMatchesFormula() {
        var r = RNG(8)
        for s in FilmStyle.builtIn {
            let e = ColorEngine(s.recipe)
            let p = CubeLUT(size: 40, rgba: e.bakeCube(size: 40)), f = CubeLUT(size: 64, rgba: e.bakeCube(size: 64))
            func d(_ a: (Float, Float, Float), _ b: (Float, Float, Float)) -> Float { max(abs(a.0 - b.0), max(abs(a.1 - b.1), abs(a.2 - b.2))) * 255 }
            func p99(_ v: [Float]) -> Float { v.sorted()[v.count * 99 / 100] }
            var nat: [Float] = [], gap: [Float] = [], wild: [Float] = []
            for _ in 0..<4000 {
                let l = Float.random(in: 0.02...0.98, using: &r)
                let c = (clamp(l + r.gauss() * 0.11, 0, 1), clamp(l + r.gauss() * 0.06, 0, 1), clamp(l + r.gauss() * 0.11, 0, 1))
                nat.append(d(e.apply(c.0, c.1, c.2), f.sample(c.0, c.1, c.2))); gap.append(d(p.sample(c.0, c.1, c.2), f.sample(c.0, c.1, c.2)))
                let u = (Float.random(in: 0...1, using: &r), Float.random(in: 0...1, using: &r), Float.random(in: 0...1, using: &r))
                wild.append(d(e.apply(u.0, u.1, u.2), f.sample(u.0, u.1, u.2)))
            }
            print("\(s.name)：成片误差 P99 \(p99(nat))，预览与成片差 P99 \(p99(gap))，极端色 P99 \(p99(wild))")
            XCTAssertLessThan(p99(nat), 2.5, s.name); XCTAssertLessThan(p99(gap), 4, s.name); XCTAssertLessThan(p99(wild), 8, s.name)
        }
    }

    func testSceneCorrectionReducesCast() {
        var warm = PixelImage(width: 64, height: 64)
        for y in 0..<64 { for x in 0..<64 { let v = 60 + x * 2; warm[x, y] = (UInt8(min(255, v + 26)), UInt8(v), UInt8(max(0, v - 22))) } }
        let s = SceneStats(image: warm)
        XCTAssertGreaterThan(s.castB, 0.02)
        var look = Look(); look.style = FilmStyle.builtIn(id: "auto-true")!
        let after = SceneStats(image: ColorEngine(look.recipe(scene: s)).apply(to: warm))
        XCTAssertLessThan(abs(after.castB), abs(s.castB) * 0.75)
    }

    func testLookCodable() throws {
        var l = Look(); l.style = FilmStyle.builtIn[5]; l.palette = PalettePoint(color: 0.4, tone: -0.2); l.lutID = "x"; l.adjust.contrast = 0.1
        XCTAssertEqual(try JSONDecoder().decode(Look.self, from: JSONEncoder().encode(l)), l)
        XCTAssertEqual(Set(FilmStyle.builtIn.map(\.id)).count, FilmStyle.builtIn.count)
    }
}

final class CubeLUTTests: XCTestCase {
    func identity(_ n: Int, crlf: Bool = false, extra: String = "") -> Data {
        let nl = crlf ? "\r\n" : "\n"
        var s = "# 注释" + nl + "TITLE \"测试 LUT\"" + nl + extra + "LUT_3D_SIZE \(n)" + nl + nl
        let k = Double(n - 1)
        for b in 0..<n { for g in 0..<n { for r in 0..<n { s += "\(Double(r) / k) \(Double(g) / k)\t\(Double(b) / k)" + nl } } }
        return Data(s.utf8)
    }
    func testParsesIdentity() throws {
        for crlf in [false, true] {
            let l = try CubeLUT(data: identity(17, crlf: crlf))
            XCTAssertEqual(l.size, 17); XCTAssertEqual(l.title, "测试 LUT")
            let c = l.sample(0.31, 0.72, 0.05)
            XCTAssertEqual(c.0, 0.31, accuracy: 1e-4); XCTAssertEqual(c.1, 0.72, accuracy: 1e-4); XCTAssertEqual(c.2, 0.05, accuracy: 1e-4)
        }
    }
    func testChannelOrder() throws {
        // 只有 R 输出受 R 输入控制：排列顺序错了这里会立刻暴露
        var s = "LUT_3D_SIZE 2\n"
        for _ in 0..<2 { for _ in 0..<2 { for r in 0..<2 { s += "\(r) 0 0\n" } } }
        let l = try CubeLUT(data: Data(s.utf8))
        XCTAssertEqual(l.sample(1, 0, 0).0, 1); XCTAssertEqual(l.sample(0, 1, 1).0, 0)
    }
    func testDomainAndAmount() throws {
        let l = try CubeLUT(data: identity(5, extra: "DOMAIN_MIN 0 0 0\nDOMAIN_MAX 2 2 2\n"))
        XCTAssertEqual(l.sample(1, 1, 1).0, 0.5, accuracy: 1e-5)
        let half = l.normalized(amount: 0.5, size: 9)
        XCTAssertEqual(CubeLUT(size: 9, rgba: half.rgba).sample(1, 1, 1).0, 0.75, accuracy: 1e-5)
    }
    func testScientificNotation() throws {
        var s = "LUT_3D_SIZE 2\n"; for _ in 0..<8 { s += "1.5e-1 2E-1 -0.0\n" }
        XCTAssertEqual(try CubeLUT(data: Data(s.utf8)).sample(0.5, 0.5, 0.5).0, 0.15, accuracy: 1e-6)
    }
    func testErrors() {
        func err(_ s: String) -> CubeLUT.ParseError? { do { _ = try CubeLUT(data: Data(s.utf8)); return nil } catch { return error as? CubeLUT.ParseError } }
        XCTAssertEqual(err("LUT_1D_SIZE 4\n0 0 0"), .oneDimensional)
        XCTAssertEqual(err("0 0 0\n"), .missingSize)
        XCTAssertEqual(err(""), .missingSize)
        XCTAssertEqual(err("LUT_3D_SIZE 99\n"), .badSize(99))
        XCTAssertEqual(err("LUT_3D_SIZE 2\n0 0 0\n"), .wrongCount(expected: 8, got: 1))
        XCTAssertEqual(err("LUT_3D_SIZE 2\n0 0\n"), .badLine(2))
        XCTAssertEqual(err("LUT_3D_SIZE 2\n0 0 1x\n"), .badLine(2))
    }
    func testLargeFileIsFast() throws {
        let d = identity(65), t = Date()
        XCTAssertEqual(try CubeLUT(data: d).size, 65)
        XCTAssertLessThan(Date().timeIntervalSince(t), 1.5)
    }
}
