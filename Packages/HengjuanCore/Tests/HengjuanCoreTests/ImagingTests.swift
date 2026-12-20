import XCTest
@testable import HengjuanCore

final class ImagingTests: XCTestCase {
    static let scene = Scene(seed: 5)
    let w = 720, h = 480

    /// 生成“待对齐帧”：满足 frame(M(x)) = ref(x)。
    func shot(_ m: Motion, exposure: Float = 1, noise: Float = 0, seed: UInt64 = 1) -> PixelImage {
        let cx = Float(w - 1) / 2, cy = Float(h - 1) / 2
        let c = cosf(-m.angle) / m.scale, s = sinf(-m.angle) / m.scale
        return Self.scene.render(w, h, exposure: exposure, noise: noise, seed: seed) { x, y in
            let u = x - cx - m.dx, v = y - cy - m.dy
            return (c * u - s * v, s * u + c * v)
        }
    }

    func testAlignRecoversMotion() {
        let a = Aligner(reference: shot(Motion()))
        for m in [Motion(dx: 3.4, dy: -2.7), Motion(dx: -41.3, dy: 18.6, angle: 0.012), Motion(dx: 12, dy: 30, angle: -0.03, scale: 1.01)] {
            let r = a.align(shot(m, noise: 0.01, seed: 7))
            XCTAssertEqual(r.motion.dx, m.dx, accuracy: 0.15); XCTAssertEqual(r.motion.dy, m.dy, accuracy: 0.15)
            XCTAssertEqual(r.motion.angle, m.angle, accuracy: 0.0006); XCTAssertEqual(r.motion.scale, m.scale, accuracy: 0.0008)
            XCTAssertGreaterThan(r.score, 0.8)
        }
    }

    func testAlignAcrossExposure() {
        let a = Aligner(reference: shot(Motion()))
        let m = Motion(dx: 9.2, dy: -6.1, angle: 0.006)
        let r = a.align(shot(m, exposure: 0.12, noise: 0.004, seed: 3))
        XCTAssertEqual(r.motion.dx, m.dx, accuracy: 0.35); XCTAssertEqual(r.motion.dy, m.dy, accuracy: 0.35)
    }

    func testUnrelatedFrameIsRejected() {
        let s = FrameStacker(first: shot(Motion()), mode: .average)
        let other = Scene(seed: 77).render(w, h) { x, y in (x - 360, y - 240) }
        XCTAssertFalse(s.add(other)); XCTAssertEqual(s.rejected, 1); XCTAssertEqual(s.count, 1)
        XCTAssertFalse(s.add(PixelImage(width: 10, height: 10)))
    }

    /// 6 帧合成的噪声理论上降到 1/√6 ≈ 0.41，允许少量重采样损失；同时不能比原图糊。
    func testStackingReducesNoise() {
        let truth = shot(Motion())
        let first = shot(Motion(), noise: 0.05, seed: 1)
        let s = FrameStacker(first: first, mode: .average)
        let moves = [Motion(dx: 2.3, dy: 1.1), Motion(dx: -4.6, dy: 3.2, angle: 0.004), Motion(dx: 7.1, dy: -5.5), Motion(dx: -1.4, dy: -8.3, angle: -0.005), Motion(dx: 5.5, dy: 6.4)]
        for (i, m) in moves.enumerated() { XCTAssertTrue(s.add(shot(m, noise: 0.05, seed: UInt64(i + 2)))) }
        let out = s.finish().encoded()
        let before = rms(first, truth, inset: 16), after = rms(out, truth, inset: 16)
        print("噪声 RMS \(before) → \(after)，比值 \(after / before)")
        XCTAssertLessThan(after, before * 0.52)
    }

    /// 走动的人不应留下半透明鬼影。
    func testMovingObjectLeavesNoGhost() {
        func with(_ img: PixelImage, _ x0: Int) -> PixelImage {
            var o = img; for y in 180..<300 { for x in x0..<(x0 + 50) { o[x, y] = (250, 240, 235) } }; return o
        }
        let first = with(shot(Motion(), noise: 0.02), 100)
        let s = FrameStacker(first: first, mode: .average)
        for i in 1...5 { s.add(with(shot(Motion(), noise: 0.02, seed: UInt64(i + 3)), 100 + i * 85)) }
        let out = s.finish().encoded(), clean = shot(Motion())
        // 人在第一帧的位置应保持实心，其他位置应是干净背景
        XCTAssertGreaterThan(mean(out, 112..<138, 200..<280), 232)
        XCTAssertEqual(mean(out, 280..<310, 200..<280), mean(clean, 280..<310, 200..<280), accuracy: 4)
    }

    func testTrailKeepsLightAndCleanBackground() {
        let dark = Scene(seed: 9).render(w, h, exposure: 0.12) { x, y in (x - 360, y - 240) }
        func car(_ i: Int) -> PixelImage {
            var o = Scene(seed: 9).render(w, h, exposure: 0.12, noise: 0.03, seed: UInt64(i + 1)) { x, y in (x - 360, y - 240) }
            for y in 238..<244 { for x in (i * 60)..<(i * 60 + 62) { o[x, y] = (255, 120, 60) } }
            return o
        }
        let s = FrameStacker(first: car(0), mode: .trail)
        for i in 1..<12 { s.add(car(i)) }
        let out = s.finish().encoded()
        for x in stride(from: 20, to: 700, by: 40) { XCTAssertGreaterThan(out[x, 240].r, 215, "轨迹在 \(x) 处断开") }
        XCTAssertLessThan(abs(mean(out, 100..<600, 20..<200) - mean(dark, 100..<600, 20..<200)), 5)
    }

    func testHDRRecoversWindow() {
        // 左侧室内，右侧窗外亮 12 倍
        func expose(_ ev: Float, _ m: Motion) -> PixelImage {
            var a = shot(m, exposure: exp2f(ev)), b = shot(m, exposure: 12 * exp2f(ev))
            let edge = 430 + Int(m.dx.rounded())
            for y in 0..<h { for x in edge..<w { a[x, y] = b[x, y] } }
            b = a
            return b
        }
        let ref = expose(0, Motion())
        let win = 500..<700
        XCTAssertGreaterThan(mean(ref, win, 50..<430), 248)     // 参考帧窗外全白
        let lin = HDRMerge.merge([ref, expose(-2, Motion(dx: 4, dy: 2)), expose(-4, Motion(dx: 7, dy: -3))], ev: [0, -2, -4])
        let out = ToneMapper.hdr(for: lin).render(lin)
        var lo = 255, hi = 0
        for y in stride(from: 50, to: 430, by: 3) { for x in stride(from: 500, to: 700, by: 3) { let g = Int(out[x, y].g); lo = min(lo, g); hi = max(hi, g) } }
        print("窗外层次 \(lo)…\(hi)，室内均值 \(mean(ref, 40..<380, 50..<430)) → \(mean(out, 40..<380, 50..<430))")
        XCTAssertGreaterThan(hi - lo, 60)                       // 窗外重新有了层次
        XCTAssertGreaterThan(mean(out, win, 50..<430), mean(out, 40..<380, 50..<430))   // 窗外仍应比室内亮
        XCTAssertLessThan(abs(mean(out, 40..<380, 50..<430) - mean(ref, 40..<380, 50..<430)), 26)
    }

    func testNightLiftsDarkButLeavesBright() {
        let dark = shot(Motion(), exposure: 0.06), bright = shot(Motion(), exposure: 1)
        let ld = LinearImage(dark), lb = LinearImage(bright)
        let od = ToneMapper.night(for: ld).render(ld), ob = ToneMapper.night(for: lb).render(lb)
        print("夜景 \(mean(dark, 0..<w, 0..<h)) → \(mean(od, 0..<w, 0..<h))；亮景 \(mean(bright, 0..<w, 0..<h)) → \(mean(ob, 0..<w, 0..<h))")
        XCTAssertGreaterThan(mean(od, 0..<w, 0..<h), mean(dark, 0..<w, 0..<h) * 1.35)
        XCTAssertEqual(mean(ob, 0..<w, 0..<h), mean(bright, 0..<w, 0..<h), accuracy: 14)
    }

    func testToneCurveMonotonic() {
        for lift: Float in [0, 1, 2.2] { for peak: Float in [0, 2, 5] {
            var t = ToneMapper(); t.lift = lift
            var last: Float = -100
            for i in 0...600 { let b = -12 + Float(i) * 17 / 600; if b > peak { break }; let y = t.curve(b, peak: peak); XCTAssertGreaterThanOrEqual(y, last - 1e-4); last = y }
            if peak > 0 { XCTAssertEqual(last, t.ceiling, accuracy: 0.05) }
        } }
    }

    func testChromaDenoiseKeepsLumaEdges() {
        var img = PixelImage(width: 200, height: 120), clean = img
        var r = RNG(4)
        for y in 0..<120 { for x in 0..<200 {
            let v = x < 100 ? 60 : 170
            clean[x, y] = (UInt8(v), UInt8(v), UInt8(v))
            func n() -> Int { Int(r.gauss() * 14) }
            img[x, y] = (UInt8(clamp(v + n(), 0, 255)), UInt8(clamp(v + n() / 3, 0, 255)), UInt8(clamp(v + n(), 0, 255)))
        } }
        let o = Denoise.apply(img, chroma: 1)
        func color(_ i: PixelImage) -> Float { var s: Float = 0; for y in 0..<120 { for x in 0..<200 { let p = i[x, y]; s += abs(Float(p.r) - Float(p.g)) + abs(Float(p.b) - Float(p.g)) } }; return s / 48000 }
        XCTAssertLessThan(color(o), color(img) * 0.35)
        XCTAssertGreaterThan(Int(o[104, 60].g) - Int(o[95, 60].g), 90)
    }

    func testDoubleExposure() {
        let g = DoubleExposure.blend(PixelImage(width: 8, height: 8, fill: (128, 128, 128)), PixelImage(width: 16, height: 16, fill: (128, 128, 128)))
        XCTAssertEqual(Float(g[4, 4].r), 145, accuracy: 8)     // 略亮，像胶片，不发灰
        let b = DoubleExposure.blend(PixelImage(width: 8, height: 8), PixelImage(width: 8, height: 4, fill: (255, 255, 255)))
        XCTAssertGreaterThan(b[4, 4].r, 200)
    }

    func testStarburstFindsLampsOnly() {
        var img = PixelImage(width: 900, height: 600, fill: (12, 14, 24))
        func disc(_ cx: Int, _ cy: Int, _ r: Int, _ c: (UInt8, UInt8, UInt8)) {
            for y in (cy - r)...(cy + r) { for x in (cx - r)...(cx + r) where (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r { img[x, y] = c } }
        }
        disc(200, 150, 14, (255, 200, 120)); disc(200, 150, 9, (255, 255, 255))     // 暖色路灯
        disc(700, 420, 8, (255, 255, 255))
        for y in 60..<76 { for x in 400..<640 { img[x, y] = (255, 255, 255) } }      // 灯管
        for y in 300..<500 { for x in 80..<300 { img[x, y] = (250, 250, 250) } }     // 窗
        let l = Starburst.detect(img)
        XCTAssertEqual(l.count, 2)
        let lamp = l.min { abs($0.x - 0.222) < abs($1.x - 0.222) }!
        XCTAssertEqual(lamp.x, 200.0 / 900, accuracy: 0.004); XCTAssertEqual(lamp.y, 0.25, accuracy: 0.005)
        XCTAssertGreaterThan(lamp.color.x, lamp.color.z)
        XCTAssertTrue(Starburst.detect(PixelImage(width: 300, height: 200, fill: (255, 255, 255))).isEmpty)
    }

    func testSpriteRayCount() {
        for ap in [Starburst.Aperture.rays6, .rays8, .rays14] {
            let n = 513, s = Starburst.sprite(ap, size: n), c = Float(n - 1) / 2
            var peaks = 0, ring: [Float] = []
            for i in 0..<1440 { let a = Float(i) / 1440 * 2 * .pi; ring.append(s[Int((c + sinf(a) * c * 0.45).rounded()) * n + Int((c + cosf(a) * c * 0.45).rounded())]) }
            let hi = ring.max()! * 0.5
            for i in 0..<1440 where ring[i] > hi && ring[(i + 1439) % 1440] <= hi { peaks += 1 }
            XCTAssertEqual(peaks, ap.rays)
            XCTAssertEqual(s[0], 0); XCTAssertGreaterThan(s[(n / 2) * n + n / 2], 0.95)
        }
    }

    func testPanoramaStitch() throws {
        let sc = Scene(seed: 21, span: 1500, count: 2600), f: Float = 700
        // 相机原地转动：像素 → 方位角/高度 → 场景坐标
        func cam(_ yaw: Float, _ dy: Float, _ e: Float) -> PixelImage {
            sc.render(640, 480, exposure: e) { x, y in
                let th = atanf((x - 319.5) / f)
                return ((th + yaw) * f, (y - 239.5) * cosf(th) + dy)
            }
        }
        for sign: Float in [1, -1] {
            let yaw = (0..<6).map { Float($0) * 0.28 * sign }
            let gyro = yaw.enumerated().map { $1 + ($0 % 2 == 0 ? 0.012 : -0.015) }   // 陀螺仪有误差
            let frames = yaw.enumerated().map { cam($1, Float($0) * 3 - 6, [1, 1.1, 0.95, 1.05, 1, 0.9][$0]) }
            let out = try Panorama.stitch(frames, focal: f, yaw: gyro)
            XCTAssertEqual(Double(out.width) / Double(out.height), 65.0 / 24.0, accuracy: 0.02)
            XCTAssertGreaterThan(out.width, 1000)
            // 与“真·宽画幅”比对：在场景坐标里直接渲染同样大小，搜索整体偏移后误差应很小
            let t = sc.render(out.width + 80, out.height + 40) { x, y in (x - Float(out.width + 80) / 2 + Float(sign) * 0.7 * f, y - Float(out.height + 40) / 2 + 1.5) }
            let m = Aligner(reference: out).align(t.cropped(x: 40, y: 20, width: out.width, height: out.height))
            XCTAssertGreaterThan(m.score, 0.93, "拼接结果与真实长景不一致")
            print("横扫 \(out.width)×\(out.height)，与真值相关 \(m.score)")
        }
        XCTAssertThrowsError(try Panorama.stitch([cam(0, 0, 1)], focal: f, yaw: [0]))
        XCTAssertThrowsError(try Panorama.stitch([cam(0, 0, 1), PixelImage(width: 640, height: 480, fill: (90, 90, 90))], focal: f, yaw: [0, 0.3])) {
            XCTAssertEqual($0 as? Panorama.Failure, .lostTrack(index: 1))
        }
    }
}
