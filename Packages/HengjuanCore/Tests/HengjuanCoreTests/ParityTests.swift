import XCTest
@testable import HengjuanCore

final class RawTests: XCTestCase {
    static let w = 640, h = 448
    static let scene = Scene(seed: 31, span: 700, count: 2600)
    /// 场景 → 传感器 RGB 的串扰矩阵与白平衡，模拟真实相机的原始颜色
    static let camera: [[Float]] = [[0.52, 0.22, 0.03], [0.12, 0.80, 0.08], [0.02, 0.30, 0.46]]

    func truth(_ m: Motion = Motion()) -> LinearImage {
        LinearImage(Self.scene.render(Self.w, Self.h, exposure: 0.8) { x, y in (x - 319.5 - m.dx, y - 223.5 - m.dy) })
    }
    func bayer(_ m: Motion, _ p: BayerFrame.Pattern, noise: Float, seed: UInt64) -> BayerFrame {
        let t = truth(m), c = p.colors
        var d = [UInt16](repeating: 0, count: Self.w * Self.h), r = RNG(seed)
        for y in 0..<Self.h { for x in 0..<Self.w {
            let i = (y * Self.w + x) * 4, k = Self.camera[c[(y & 1) * 2 + (x & 1)]]
            let dx = Float(x) / 320 - 1, dy = Float(y) / 224 - 1, shade = 1 - 0.22 * (dx * dx + dy * dy)     // 暗角
            var v = (k[0] * t.data[i] + k[1] * t.data[i + 1] + k[2] * t.data[i + 2]) * shade
            v += noise * r.gauss() * max(v, 0.004).squareRoot()
            d[y * Self.w + x] = UInt16(clamp(528 + v * (16383 - 528), 0, 16383))
        } }
        return BayerFrame(width: Self.w, height: Self.h, data: d, pattern: p, black: 528, white: 16383)
    }
    /// 系统成片：套了影调曲线、带轻微模糊（模拟降噪抹掉细节）
    func reference() -> (clean: PixelImage, soft: PixelImage) {
        let t = truth()
        var o = t
        for i in o.data.indices where i % 4 != 3 { let v = t.data[i]; o.data[i] = min(1, 1.25 * v / (0.25 + v)) }
        let c = o.encoded()
        return (c, Denoise.apply(c, chroma: 0.5, luma: 0.35))
    }

    func testColorAndToneMatchReference() {
        for p in BayerFrame.Pattern.allCases {
            let ref = reference()
            let s = RawStacker(first: bayer(Motion(), p, noise: 0, seed: 1))
            let out = s.finish(reference: ref.soft)
            let e = rms(out, ref.clean, inset: 8)
            print("RAW \(p.rawValue) 无噪声显影与目标 RMS \(e)")
            XCTAssertLessThan(e, 6, p.rawValue)
        }
    }

    func testMergeBeatsSingleFrame() {
        let ref = reference()
        let first = bayer(Motion(), .rggb, noise: 0.05, seed: 1)
        let single = RawStacker(first: first).finish(reference: ref.soft)
        let s = RawStacker(first: first)
        let moves = [Motion(dx: 1.4, dy: 0.7), Motion(dx: -2.3, dy: 1.6), Motion(dx: 3.5, dy: -2.2), Motion(dx: -0.6, dy: -3.4), Motion(dx: 2.1, dy: 2.8)]
        for (i, m) in moves.enumerated() { XCTAssertTrue(s.add(bayer(m, .rggb, noise: 0.05, seed: UInt64(i + 2)))) }
        XCTAssertEqual(s.count, 6)
        let merged = s.finish(reference: ref.soft)
        let a = rms(single, ref.clean, inset: 12), b = rms(merged, ref.clean, inset: 12)
        print("RAW 单帧 RMS \(a) → 6 帧 \(b)")
        XCTAssertLessThan(b, a * 0.6)
    }

    func testClippedHighlightsStayNeutral() {
        var f = bayer(Motion(), .rggb, noise: 0, seed: 1), ref = reference().soft
        var d = f.data
        for y in 150..<250 { for x in 200..<320 { d[y * Self.w + x] = 16383; ref[x, y] = (255, 255, 255) } }
        f = BayerFrame(width: f.width, height: f.height, data: d, pattern: .rggb, black: 528, white: 16383)
        let p = RawStacker(first: f).finish(reference: ref)[260, 200]
        XCTAssertGreaterThan(min(p.r, min(p.g, p.b)), 245)
    }

    func testHotPixelRemovedAndCropKeepsPattern() {
        let f = bayer(Motion(), .grbg, noise: 0, seed: 1)
        var d = f.data; d[100 * Self.w + 101] = 16383
        let a = RawStacker.demosaic(f, gains: (1, 1, 1)), b = RawStacker.demosaic(BayerFrame(width: f.width, height: f.height, data: d, pattern: .grbg, black: 528, white: 16383), gains: (1, 1, 1))
        let i = (100 * Self.w + 101) * 4
        for c in 0..<3 { XCTAssertEqual(Float(a.data[i + c]), Float(b.data[i + c]), accuracy: 2500) }
        for p in BayerFrame.Pattern.allCases {
            let c = BayerFrame(width: 8, height: 8, data: (0..<64).map { UInt16(p.colors[(($0 / 8) & 1) * 2 + ($0 & 1)]) }, pattern: p, black: 0, white: 10).cropped(x: 1, y: 1, width: 6, height: 6)
            for y in 0..<6 { for x in 0..<6 { XCTAssertEqual(Int(c.data[y * 6 + x]), c.pattern.colors[(y & 1) * 2 + (x & 1)]) } }
        }
    }
}

final class UltraTests: XCTestCase {
    /// 高分辨率真值与由它积分下采样得到的低分辨率帧。
    static let hi = Scene(seed: 44, span: 520, count: 5200)
    static let W = 640, H = 480
    func big(_ m: Motion = Motion()) -> PixelImage { Self.hi.render(Self.W, Self.H) { x, y in ((x - 319.5) * 0.9 - m.dx, (y - 239.5) * 0.9 - m.dy) } }
    /// 把大图当作连续场景，按亚像素位移取 2×2 平均
    func low(_ src: PixelImage, _ dx: Float, _ dy: Float, noise: Float, seed: UInt64) -> PixelImage {
        let L = LinearImage(src)
        var o = PixelImage(width: 320, height: 240), r = RNG(seed)
        func at(_ x: Int, _ y: Int, _ c: Int) -> Float { L.data[(clamp(y, 0, Self.H - 1) * Self.W + clamp(x, 0, Self.W - 1)) * 4 + c] }
        for y in 0..<240 { for x in 0..<320 {
            var v = [Float](repeating: 0, count: 3)
            let X = Float(x) * 2 - dx * 2, Y = Float(y) * 2 - dy * 2
            for c in 0..<3 {
                for j in 0..<2 { for i in 0..<2 {
                    let fx = X + Float(i), fy = Y + Float(j), x0 = Int(floorf(fx)), y0 = Int(floorf(fy)), tx = fx - floorf(fx), ty = fy - floorf(fy)
                    v[c] += (lerp(lerp(at(x0, y0, c), at(x0 + 1, y0, c), tx), lerp(at(x0, y0 + 1, c), at(x0 + 1, y0 + 1, c), tx), ty)) * 0.25
                } }
                v[c] += noise * r.gauss() * max(v[c], 0.01).squareRoot()
            }
            func e(_ a: Float) -> UInt8 { UInt8(clamp(Transfer.toEncoded(clamp(a, 0, 1)) * 255 + 0.5, 0, 255)) }
            o[x, y] = (e(v[0]), e(v[1]), e(v[2]))
        } }
        return o
    }
    func fine() -> PixelImage {     // 随机细线与小点，1–3 像素宽，考验分辨率；不用周期花纹，否则对齐本身就有歧义
        var t = big(), r = RNG(9)
        for k in 0..<700 {
            let x0 = Float.random(in: 0...639, using: &r), y0 = Float.random(in: 0...479, using: &r), a = Float.random(in: 0...3.14, using: &r)
            let len = k % 3 == 0 ? 2 : Int.random(in: 10...60, using: &r), wide = Int.random(in: 1...2, using: &r), dark = k % 2 == 0
            for q in 0..<len { for z in 0..<wide {
                let x = Int(x0 + cosf(a) * Float(q)) + z, y = Int(y0 + sinf(a) * Float(q))
                guard x >= 0, y >= 0, x < Self.W, y < Self.H else { continue }
                let p = t[x, y]
                t[x, y] = dark ? (p.r / 3, p.g / 3, p.b / 3) : (UInt8(min(255, Int(p.r) + 90)), UInt8(min(255, Int(p.g) + 90)), UInt8(min(255, Int(p.b) + 90)))
            } }
        }
        return t
    }

    func testMultiFrameAddsRealDetail() {
        let t = fine()
        let off: [(Float, Float)] = [(0, 0), (0.5, 0.25), (-0.3, 0.6), (1.25, -0.5), (0.75, 1.5), (-1.5, -0.75)]
        let f = off.enumerated().map { low(t, $1.0, $1.1, noise: 0.015, seed: UInt64($0 + 1)) }
        let out = UltraResolution.reconstruct(f, scale: 2)
        XCTAssertEqual(out.width, 640); XCTAssertEqual(out.height, 480)
        let plain = UltraResolution.lanczos(f[0], width: 640, height: 480)
        let a = rms(plain, t, inset: 12), b = rms(out, t, inset: 12)
        print("超分：单帧放大 RMS \(a) → 多帧重建 \(b)")
        XCTAssertLessThan(b, a * 0.85)
    }

    func testLanczosPreservesFlatAndSize() {
        let o = UltraResolution.lanczos(PixelImage(width: 50, height: 30, fill: (90, 140, 200)), width: 131, height: 79)
        XCTAssertEqual(o.width, 131)
        for p in [o[0, 0], o[65, 40], o[130, 78]] { XCTAssertEqual(Int(p.r), 90); XCTAssertEqual(Int(p.g), 140); XCTAssertEqual(Int(p.b), 200) }
    }

    func testScaleHitsHundredMegapixels() {
        let G = 1 << 30
        func px(_ w: Int, _ h: Int, _ f: FrameFormat, _ m: Int) -> Double { let s = UltraResolution.scale(width: w, height: h, format: f, memoryBudget: m); return Double(w * h) * s * s / 1e6 }
        XCTAssertEqual(px(8064, 6048, .classic4x3, 3 * G), 100.6, accuracy: 0.5)
        XCTAssertEqual(px(4032, 3024, .classic4x3, 3 * G), 100.6, accuracy: 0.5)
        XCTAssertEqual(px(8064, 2976, .pano65x24, 3 * G), 58, accuracy: 0.5)
        XCTAssertLessThan(px(8064, 6048, .classic4x3, G), 75)          // 内存不足时自动降档
        XCTAssertGreaterThanOrEqual(UltraResolution.scale(width: 8064, height: 6048, format: .classic4x3, memoryBudget: 0), 1)
    }
}

final class SceneNetTests: XCTestCase {
    func testWeightsShape() {
        XCTAssertEqual(SceneNetWeights.mean.count, SceneFeatures.count)
        var n = SceneFeatures.count
        for l in SceneNetWeights.layers { XCTAssertEqual(l.weight.count, n * l.bias.count); n = l.bias.count }
        XCTAssertEqual(n, 3)
        XCTAssertEqual(SceneFeatures.extract(PixelImage(width: 8, height: 8)).filter { !$0.isFinite }.count, 0)
    }
    /// 同一场景依次蒙上暖光、冷光，校正方向必须相反。
    func testCorrectionDirection() {
        func lit(_ r: Float, _ b: Float) -> PixelImage {
            var o = Scene(seed: 3).render(160, 120) { x, y in (x * 4 - 320, y * 4 - 240) }
            for i in stride(from: 0, to: o.data.count, by: 4) {
                o.data[i] = UInt8(clamp(Transfer.toEncoded(min(1, Transfer.toLinear(Float(o.data[i]) / 255) * r)) * 255, 0, 255))
                o.data[i + 2] = UInt8(clamp(Transfer.toEncoded(min(1, Transfer.toLinear(Float(o.data[i + 2]) / 255) * b)) * 255, 0, 255))
            }
            return o
        }
        let warm = SceneNet.judge(lit(1.35, 0.65)), cool = SceneNet.judge(lit(0.72, 1.35))
        print("暖光判断 \(warm.temperature)，冷光判断 \(cool.temperature)")
        XCTAssertLessThan(warm.temperature, -0.25); XCTAssertGreaterThan(cool.temperature, 0.25)
    }
}

final class ThemeAndReleaseTests: XCTestCase {
    func testHolidayWindow() {
        func d(_ m: Int, _ day: Int) -> Date { DateComponents(calendar: Calendar(identifier: .gregorian), year: 2026, month: m, day: day, hour: 12).date! }
        XCTAssertTrue(HolidayTheme.auto.isActive(on: d(12, 20))); XCTAssertTrue(HolidayTheme.auto.isActive(on: d(1, 2)))
        XCTAssertFalse(HolidayTheme.auto.isActive(on: d(12, 9))); XCTAssertFalse(HolidayTheme.auto.isActive(on: d(1, 3))); XCTAssertFalse(HolidayTheme.auto.isActive(on: d(7, 1)))
        XCTAssertTrue(HolidayTheme.on.isActive(on: d(7, 1))); XCTAssertFalse(HolidayTheme.off.isActive(on: d(12, 25)))
    }
    func testSnowStaysInBoundsAndReacts() {
        var s = Snowfall(width: 800, height: 390, count: 90)
        for i in 0..<1200 { s.step(1 / 60, time: Float(i) / 60, tilt: i > 600 ? 20 : 0, touch: i % 200 < 60 ? SIMD2(400, 200) : nil) }
        XCTAssertEqual(s.flakes.count, 90)
        for f in s.flakes { XCTAssertTrue(f.x >= -12 && f.x <= 812 && f.y >= -70 && f.y <= 402 && f.vx.isFinite) }
        XCTAssertGreaterThan(s.flakes.map(\.vx).reduce(0, +) / 90, 5)       // 向右倾斜，雪整体往右飘
        var t = Snowfall(width: 800, height: 390, count: 400)
        for i in 0..<30 { t.step(1 / 60, time: Float(i) / 60, touch: SIMD2(400, 200)) }
        XCTAssertLessThan(t.flakes.filter { hypotf($0.x - 400, $0.y - 200) < 25 }.count, 4)
    }
    func testVersions() {
        XCTAssertLessThan(AppVersion("1.2")!, AppVersion("1.10")!); XCTAssertEqual(AppVersion("v8.0 Noel")!, AppVersion("8")!)
        XCTAssertNil(AppVersion("beta")); XCTAssertGreaterThan(AppVersion("2.0.1")!, AppVersion("2.0")!)
    }
    func testReleaseParsing() {
        let j = ###"{"tag_name":"v1.3.0","name":"横卷 1.3","body":"## 更新\r\n- **新增**：`亿像素`\r\n* 修复","html_url":"https://github.com/a/b/releases/tag/v1.3.0","draft":false,"prerelease":false}"###
        let r = ReleaseInfo.fromGitHub(Data(j.utf8))
        XCTAssertEqual(r?.version, AppVersion("1.3.0")); XCTAssertEqual(r?.notes, "更新\n· 新增：亿像素\n· 修复")
        XCTAssertNil(ReleaseInfo.fromGitHub(Data(j.replacingOccurrences(of: #""prerelease":false"#, with: #""prerelease":true"#).utf8)))
        XCTAssertNil(ReleaseInfo.fromGitHub(Data(j.replacingOccurrences(of: "https://", with: "javascript://").utf8)))
        XCTAssertNil(ReleaseInfo.fromGitHub(Data("{}".utf8)))
        let a = #"{"resultCount":1,"results":[{"version":"1.4","releaseNotes":"更快","trackViewUrl":"https://apps.apple.com/app/id1"}]}"#
        XCTAssertEqual(ReleaseInfo.fromAppStore(Data(a.utf8))?.version, AppVersion("1.4")); XCTAssertNil(ReleaseInfo.fromAppStore(Data(#"{"results":[]}"#.utf8)))
    }
}
