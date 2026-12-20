import XCTest
@testable import HengjuanCore

final class RulesTests: XCTestCase {
    func testCrop() {
        let c = CropRect.centered(imageWidth: 8064, imageHeight: 6048, format: .pano65x24)
        XCTAssertEqual(c.width, 8064); XCTAssertEqual(Double(c.width) / Double(c.height), 65.0 / 24.0, accuracy: 0.002)
        XCTAssertEqual(c.y, (6048 - c.height) / 2)
        let p = CropRect.centered(imageWidth: 3024, imageHeight: 4032, format: .pano65x24)     // 竖持
        XCTAssertEqual(p.height, 4032); XCTAssertEqual(Double(p.height) / Double(p.width), 65.0 / 24.0, accuracy: 0.004)
        XCTAssertEqual(CropRect.centered(imageWidth: 4032, imageHeight: 3024, format: .classic4x3), CropRect(x: 0, y: 0, width: 4032, height: 3024))
        for f in FrameFormat.allCases { for (w, h) in [(1920, 1440), (1441, 1081), (1000, 3000)] {
            let r = CropRect.centered(imageWidth: w, imageHeight: h, format: f)
            XCTAssertTrue(r.x >= 0 && r.y >= 0 && r.x + r.width <= w && r.y + r.height <= h && r.width % 2 == 0 && r.height % 2 == 0)
        } }
    }
    func testLensMath() {
        XCTAssertEqual(LensMath.equivalentFocal(horizontalFOVDegrees: 73.74 / 1.06), 25, accuracy: 2)
        XCTAssertEqual(LensMath.displayRatio(fov: 69, wideFOV: 69), 1)
        XCTAssertEqual(LensMath.displayRatio(fov: 108, wideFOV: 69), 0.5)
        XCTAssertEqual(LensMath.label(0.5), "0.5"); XCTAssertEqual(LensMath.label(3), "3")
    }
    func testExposurePlans() {
        let l = ExposurePlan.Limits(minISO: 50, maxISO: 6400, minSeconds: 1e-5, maxSeconds: 1)
        let hand = ExposurePlan.night(total: 5, meteredSeconds: 1.0 / 15, meteredISO: 1600, steady: false, limits: l)
        XCTAssertLessThanOrEqual(hand.seconds, 1.0 / 24 + 1e-9); XCTAssertGreaterThan(hand.expectedFrames, 8)
        let tripod = ExposurePlan.night(total: 5, meteredSeconds: 1.0 / 15, meteredISO: 1600, steady: true, limits: l)
        XCTAssertGreaterThan(tripod.seconds, hand.seconds); XCTAssertLessThan(tripod.iso, hand.iso)
        let t = ExposurePlan.trail(total: 8, meteredSeconds: 1.0 / 10, meteredISO: 400, limits: l)
        XCTAssertEqual(t.seconds * Double(t.iso), 40, accuracy: 0.5); XCTAssertEqual(t.iso, 50, accuracy: 1)
        let short = ExposurePlan.Limits(minISO: 30, maxISO: 3000, minSeconds: 1e-5, maxSeconds: 0.25)
        XCTAssertLessThanOrEqual(ExposurePlan.trail(total: 8, meteredSeconds: 0.2, meteredISO: 3000, limits: short).seconds, 0.25)
    }
    func testComposition() {
        func adv(_ s: SubjectBox?, _ hor: Float? = nil, _ f: FrameFormat = .pano65x24, zoom: Float = 3) -> CompositionAdvice {
            .make(.init(subject: s, horizonDegrees: hor, scene: SceneStats(), format: f, maxZoomFactor: zoom))
        }
        XCTAssertEqual(adv(nil, 4).move, .level(clockwise: true))
        XCTAssertEqual(adv(nil).move, .hold)
        XCTAssertEqual(adv(SubjectBox(x: 0.80, y: 0.3, width: 0.12, height: 0.45)).move, .pan(left: false))
        XCTAssertEqual(adv(SubjectBox(x: 0.19, y: 0.28, width: 0.12, height: 0.48)).move, .hold)
        XCTAssertEqual(adv(SubjectBox(x: 0.2, y: 0.75, width: 0.1, height: 0.2)).move, .tilt(up: false))
        if case .zoom(let z) = adv(SubjectBox(x: 0.47, y: 0.49, width: 0.06, height: 0.06)).move { XCTAssertEqual(z, 3) } else { XCTFail() }
        XCTAssertEqual(adv(SubjectBox(x: 0.02, y: 0.02, width: 0.95, height: 0.95)).move, .stepBack)
        for id in [true, false].map({ CompositionAdvice.suggestStyle(SceneStats(), face: $0) }) { XCTAssertNotNil(FilmStyle.builtIn(id: id)) }
    }
    func testModeRules() {
        XCTAssertFalse(CaptureMode.pano.isAvailable(on: .folio)); XCTAssertTrue(CaptureMode.standard.allowsRAW); XCTAssertFalse(CaptureMode.night.allowsRAW)
        XCTAssertEqual(HDRMerge.plan(clipped: 0.1, maxFrames: 3), [0, -2, -4]); XCTAssertEqual(HDRMerge.plan(clipped: 0, maxFrames: 1), [0])
    }
    /// 覆盖从 SE 到 Pro Max 的横屏尺寸，左右两种握持方向。
    func testLayoutFitsAllPhones() {
        let phones: [(CGFloat, CGFloat, CGFloat)] = [(667, 375, 0), (812, 375, 50), (844, 390, 47), (852, 393, 59), (874, 402, 62), (926, 428, 47), (932, 430, 59), (956, 440, 62)]
        for (w, h, inset) in phones { for f in FrameFormat.allCases {
            let l = CameraLayout.make(size: CGSize(width: w, height: h), safeLeft: inset, safeRight: inset, safeBottom: inset > 0 ? 21 : 0, format: f)
            XCTAssertEqual(l.finder.width / l.finder.height, CGFloat(f.ratio), accuracy: 0.01)
            let parts = [l.finder, l.topBar, l.bottomBar, l.deck]
            for r in parts {
                XCTAssertTrue(r.minX >= inset - 0.01 && r.maxX <= w - inset + 0.01 && r.minY >= 0 && r.maxY <= h + 0.01, "\(Int(w)) \(f) 越界 \(r)")
            }
            for i in 0..<4 { for j in (i + 1)..<4 { XCTAssertFalse(parts[i].insetBy(dx: 0.5, dy: 0.5).intersects(parts[j].insetBy(dx: 0.5, dy: 0.5)), "\(Int(w)) \(f) 第 \(i)、\(j) 块重叠") } }
            XCTAssertGreaterThan(l.deck.width, f == .pano65x24 ? 80 : 240)
            XCTAssertGreaterThan(l.finder.height, f == .pano65x24 ? 150 : 200)
        } }
    }
}

final class ShotInfoTests: XCTestCase {
    func testText() {
        XCTAssertEqual(ShotInfo.shutterText(1 / 59.7), "1/60"); XCTAssertEqual(ShotInfo.shutterText(0.5), "0.5s"); XCTAssertEqual(ShotInfo.shutterText(2), "2s")
        XCTAssertEqual(ShotInfo.apertureText(1.78), "f/1.8"); XCTAssertEqual(ShotInfo.apertureText(2), "f/2")
        let d = DateComponents(calendar: Calendar(identifier: .gregorian), year: 2026, month: 12, day: 5).date!
        let i = ShotInfo(device: "iPhone", focal35: 24, aperture: 1.78, seconds: 0.008, iso: 64, date: d)
        XCTAssertEqual(i.parameters, "24mm  f/1.8  1/125  ISO 64"); XCTAssertEqual(i.dateText, "2026.12.05")
    }
    func testHorizon() {
        XCTAssertEqual(HorizonMath.roll(gx: -1, gy: 0, flipped: false), 0, accuracy: 1e-4)
        XCTAssertEqual(HorizonMath.roll(gx: 1, gy: 0, flipped: true), 0, accuracy: 1e-4)
        // 手机（屏幕朝向用户、顶端在左）顺时针转 10°：景物在画面里逆时针转，地平线右端抬高，应为负
        let a = 10 * Double.pi / 180
        XCTAssertEqual(HorizonMath.roll(gx: -cos(a), gy: -sin(a), flipped: false), -10, accuracy: 1e-3)
    }
    func testGrain() {
        let t = FilmGrain.tile(size: 128)
        XCTAssertEqual(t.reduce(0.0) { $0 + Double($1) } / Double(t.count), 127.5, accuracy: 1.0)
    }
}
