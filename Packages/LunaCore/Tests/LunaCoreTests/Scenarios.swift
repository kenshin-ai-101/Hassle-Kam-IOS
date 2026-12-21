// 由参考项目 Scen.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation
@testable import LunaCore

enum Scen {
    static func noise(_ x: Int32, _ y: Int32, _ s: Int32) -> Int32 {
        var h: Int32 = x &* 374761393 &+ y &* 668265263 &+ s &* 1274126177
        h = (h ^ (ushr(h, 13))) &* 1103515245
        h = (h ^ (ushr(h, 16)))
        return (h & 255) &- 128
    }

    static func scene(_ w: Int32, _ h: Int32, _ kind: Int32, _ dx: Float, _ dy: Float, _ gain: Float, _ noiseAmp: Int32, _ seed: Int32) -> Bitmap {
        let px: IntArray = IntArray(w &* h)
        for y in Swift.stride(from: Int32(0), to: h, by: 1) {
            for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                let u: Float = (i2f(x) + dx) / i2f(w)
                let v: Float = (i2f(y) + dy) / i2f(h)
                var r: Float = 0.0
                var g: Float = 0.0
                var b: Float = 0.0
                if kind == 1 {
                    r = 16.0 + 14.0 * v
                    g = 18.0 + 12.0 * u
                    b = 26.0 + 10.0 * v
                } else {
                    r = 70.0 + 110.0 * v
                    g = 100.0 + 60.0 * v
                    b = 190.0 - 90.0 * v
                }
                if v > 0.55 + 0.06 * ksin(u * 17.0) {
                    let t: Float = ksin(u * 190.0) * ksin(v * 150.0)
                    r = r * 0.5 + 22.0 * t
                    g = g * 0.62 + 26.0 * t
                    b = b * 0.38 + 14.0 * t
                }
                if u > 0.2 && u < 0.36 && v > 0.35 && v < 0.8 {
                    r = r * 0.3 + 150.0
                    g = g * 0.3 + 100.0
                    b = b * 0.3 + 78.0
                }
                if (f2i(u * 40.0) &+ f2i(v * 24.0)) % 2 == 0 && u > 0.7 && v > 0.6 {
                    r += 60.0
                    g += 55.0
                    b += 50.0
                }
                for k in Swift.stride(from: Int32(0), to: 3, by: 1) {
                    let cx: Float = 0.5 + i2f(k) * 0.17
                    let t1: Float = (u - cx) * (u - cx) * 7.3 + (v - 0.2) * (v - 0.2)
                    let d: Float = (t1) * 2600.0
                    let a: Float = 330.0 * kexp((-d))
                    r += a
                    g += a * 0.92
                    b += a * 0.7
                }
                let n: Int32 = Scen.noise(x, y, seed)
                let nr: Float = i2f(n &* noiseAmp) / 128.0
                let ng: Float = i2f(Scen.noise(x &+ 7, y, seed &+ 5) &* noiseAmp) / 160.0
                let ri: Int32 = f2i(r * gain + nr + 0.5).coerceIn(0, 255)
                let gi: Int32 = f2i(g * gain + ng + 0.5).coerceIn(0, 255)
                let bi: Int32 = f2i(b * gain + nr * 0.8 + 0.5).coerceIn(0, 255)
                px[y &* w &+ x] = (-16777216 | (ri &<< 16) | (gi &<< 8) | bi)
            }
        }
        let o: Bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        o.setPixels(px, 0, w, 0, 0, w, h)
        return o
    }

    static func pxOf(_ b: Bitmap) -> IntArray {
        let a: IntArray = IntArray(b.width &* b.height)
        b.getPixels(a, 0, b.width, 0, 0, b.width, b.height)
        return a
    }

    static func put(_ n: String, _ b: Bitmap?) {
        if b == nil {
            Out.put(n, IntArray([-1]))
        } else {
            Out.put(n, Scen.pxOf(b!))
        }
    }

    static func color() {
        let s: Bitmap = Scen.scene(320, 200, 0, 0.0, 0.0, 1.0, 10, 1)
        for m in Swift.stride(from: Int32(1), through: 3, by: 1) {
            let st: LunaAi.SceneStats = LunaAi.analyzeBitmap(s, 400)
            Out.putF("ai_stats\(m)", FloatArray([st.p05, st.p50, st.p95, st.darkFrac, st.brightFrac, st.warmNorm, st.tintNorm, st.isoNorm, st.protectSkin, st.p99, st.hotFrac]))
            Out.putF("ai_lut\(m)", LunaAi.buildAdaptiveLut3D(m, st))
            Scen.put("ai_img\(m)", LunaAi.applyColorMode(src: Scen.scene(320, 200, 0, 0.0, 0.0, 1.0, 10, 1), iso: 400, mode: m, amount: 1.0, fastChromaDenoise: false))
            Scen.put("ai_night\(m)", LunaAi.applyColorMode(src: Scen.scene(320, 200, 1, 0.0, 0.0, 1.0, 22, 2), iso: 3200, mode: m, amount: 0.8, fastChromaDenoise: true))
        }
        let pal: PaletteSel = PaletteSel(tone: 40, color: -30)
        for i in XpanFilter.all.indices {
            let f: XpanFilter = XpanFilter.all[i]
            if f.aiMode != 0 {
                continue
            }
            let a: IntArray = Scen.pxOf(s)
            f.processor()(a, 0, a.size)
            Out.put("flt_\(i)", a)
            let b: IntArray = Scen.pxOf(s)
            f.scaled(1.5).withPalette(pal).processor()(b, 0, b.size)
            Out.put("flt_pal_\(i)", b)
            let c: IntArray = Scen.pxOf(s)
            let adj: XpanFilter = f.adjusted(Adjust(contrast: 30, temp: -20, tint: 15, sat: 25, sharp: 10)).withPalette(PaletteSel(tone: -50, color: 60))
            let fp: ((IntArray, Int32, Int32) -> Void)? = adj.finalOverlayProcessor(evStops: 0.7, paletteFallback: nil, isRaw: true)
            if fp != nil {
                fp!(c, 0, c.size)
            }
            Out.put("flt_fin_\(i)", c)
            Out.putF("flt_mat_\(i)", adj.previewMatrix().array)
            if FilmFx.needed(f) {
                Scen.put("flt_film_\(i)", FilmFx.apply(Scen.scene(320, 200, 1, 0.0, 0.0, 1.0, 6, 3), f))
            }
        }
    }

    static func ai() {
        for k in Swift.stride(from: Int32(0), through: 1, by: 1) {
            let s: Bitmap = Scen.scene(640, 400, k, 0.0, 0.0, 1.0, (k == 1 ? 20 : 6), 4)
            let iso: Int32 = (k == 1 ? 3200 : 100)
            let p: LunaHdrEngine.HdrPlan = LunaHdrEngine.diagnosePreview(s, iso, 10000000, 1.8)
            Out.putF("hdr_plan\(k)", FloatArray([(p.needHdr ? 1.0 : 0.0), p.prob, p.shortEv, p.midEv, p.liftEv, p.toneStrength, p.sceneType.toFloat()]))
            let l: KList<StarburstEngine.LightSource> = StarburstEngine.detectSources(src: s, maxSources: 16, iso: iso, exposureNs: 10000000)
            let a: FloatArray = FloatArray(l.size &* 5 &+ 1)
            a[0] = l.size.toFloat()
            for i in l.indices {
                let q: StarburstEngine.LightSource = l[i]
                a[1 &+ i &* 5] = q.nx
                a[2 &+ i &* 5] = q.ny
                a[3 &+ i &* 5] = q.radiusNorm
                a[4 &+ i &* 5] = q.strength
                a[5 &+ i &* 5] = q.alpha
            }
            Out.putF("star\(k)", a)
            let o: LunaOrientAdvice = LunaFrameEngine.analyzeOrientation(src: s)
            Out.putF("orient\(k)", FloatArray([(o.recommendPortrait ? 1.0 : 0.0), o.confidence]))
            let pr: KList<LunaFrameProposal> = LunaFrameEngine.analyze(bmp: s, currentZoom: 1.0, maxZoom: 6.0, currentEq35Mm: 24.0, geminiApiKey: "", langCode: "zh", candidateOffset: 0, rollDeg: 2.4, pitchDeg: 3.0, uprightCwDeg: 0, allowRecon: true, hasTele: true, teleBaseEqMm: 72.0)
            for i in pr.indices {
                let q: LunaFrameProposal = pr[i]
                Out.putF("frame\(k)_\(i)", FloatArray([q.normCx, q.normCy, q.cropScale, q.zoomMul, q.rollMode.toFloat(), q.targetRollDeg, q.elevMode.toFloat(), q.reconMode.toFloat(), q.compStyle.toFloat(), (q.alreadyOptimal ? 1.0 : 0.0), (q.needsZoomOut ? 1.0 : 0.0)]))
                Out.text("frame\(k)_\(i)_t", ((((((q.suggestedFilterName + "|") + q.envLabel) + "|") + q.caption) + "|") + q.poseHint))
            }
        }
    }

    static func clean() {
        let n: Bitmap = Scen.scene(960, 640, 1, 0.0, 0.0, 1.2, 24, 5)
        Out.put("dn_flag", IntArray([(LunaDenoiseAi.processShadowNoise(n, 3200, 40000000) ? 1 : 0)]))
        Scen.put("dn_img", n)
        let z: Bitmap = Scen.scene(960, 640, 0, 0.0, 0.0, 1.0, 5, 6)
        Out.put("sr_flag", IntArray([(LunaZoomSr.enhanceIfZoomed(z, 2.5, 200) ? 1 : 0)]))
        Scen.put("sr_img", z)
        for m in Swift.stride(from: Int32(0), through: 2, by: 1) {
            Scen.put("ll_\(m)", LowLight.clean(src: Scen.scene(480, 320, (m & 1), 0.0, 0.0, 1.0, 14, 7), iso: 800, sharp: 0.5, detail: 0.6, strength: 1.0, cstr: 1.0, ispMode: false, mode: m))
        }
        for m in Swift.stride(from: Int32(0), through: 3, by: 1) {
            Scen.put("l4_\(m)", Luna4I.processBright(src: Scen.scene(480, 320, 0, 0.0, 0.0, 1.0, 8, 8), indoor: m == 1, iso: 200, filterSharp: 0.2, aiMode: m, aiAmt: 1.0))
        }
        Scen.put("l4_m1", Luna4I.finishMerged1x(src: Scen.scene(480, 320, 0, 0.0, 0.0, 1.0, 6, 9), iso: 400, isRaw: false, filterSharp: 0.1, aiMode: 0, aiAmt: 1.0, skipChromaPass: false, isHdr: false))
        Scen.put("l4_m2", Luna4I.finishMerged1x(src: Scen.scene(480, 320, 1, 0.0, 0.0, 1.0, 12, 9), iso: 1600, isRaw: true, filterSharp: 0.1, aiMode: 1, aiAmt: 1.0, skipChromaPass: false, isHdr: true))
        Scen.put("l4_ext", Luna4I.finishExt(src: Scen.scene(480, 320, 0, 0.0, 0.0, 1.0, 6, 10), iso: 400, filterSharp: 0.1, aiMode: 2, aiAmt: 1.0))
        Scen.put("l4_fast", Luna4I.finishFast(src: Scen.scene(480, 320, 0, 0.0, 0.0, 1.0, 6, 11), iso: 400, filterSharp: 0.1))
        Scen.put("l4_dark", Luna4I.brightenDark(Scen.scene(480, 320, 1, 0.0, 0.0, 1.0, 6, 12)))
        let a: Bitmap = Scen.scene(480, 320, 1, 0.0, 0.0, 1.3, 20, 13)
        MultiFrame.denoiseChroma(bmp: a, strength: 1.0)
        Scen.put("mf_chroma", a)
        let b: Bitmap = Scen.scene(480, 320, 1, 0.0, 0.0, 1.3, 20, 14)
        MultiFrame.denoiseChromaMultiScale(b, 1600)
        Scen.put("mf_chromams", b)
        let c: Bitmap = Scen.scene(480, 320, 1, 0.0, 0.0, 1.3, 20, 15)
        MultiFrame.denoiseLuma(bmp: c, strength: 1.35)
        Scen.put("mf_luma", c)
        let d: Bitmap = Scen.scene(480, 320, 0, 0.0, 0.0, 1.0, 4, 16)
        MultiFrame.dehaze(bmp: d, omega: 0.18)
        Scen.put("mf_dehaze", d)
        Scen.put("mf_up", MultiFrame.upscale(src: Scen.scene(320, 200, 0, 0.0, 0.0, 1.0, 4, 17), outW: 480, outH: 300))
        Scen.put("mf_refine", MultiFrame.refine(src: Scen.scene(480, 320, 0, 0.0, 0.0, 1.0, 4, 18), amount: 1.0, thr: 8.0))
    }

    static func files(_ dir: String, _ n: Int32, _ w: Int32, _ h: Int32, _ kind: Int32, _ amp: Int32, _ gain: Float, _ tag: String) -> KList<String> {
        let l: KList<String> = KList<String>()
        for i in Swift.stride(from: Int32(0), to: n, by: 1) {
            let p: String = (((dir + "/") + tag) + "\(i)")
            Disk.save(p, Scen.scene(w, h, kind, i2f(i) * 1.3 - (i % 2 == 0 ? 0.0 : 2.1), i2f(i) * 0.6, gain, amp, 30 &+ i))
            _ = l.add(p)
        }
        return l
    }

    static func merge(_ dir: String) throws {
        let rg: Rect = Rect(0, 0, 960, 640)
        let f: KList<String> = Scen.files(dir, 5, 960, 640, 0, 14, 1.0, "hq")
        try Scen.put("hq5", MultiFrame.merge(paths: f, region: rg, progress: nil, iso: 400, proc: { (_: IntArray, _: Int32, _: Int32) -> Void in
        }))
        try Scen.put("burst", Burst.merge(f, rg, { (_: IntArray, _: Int32, _: Int32) -> Void in
        }))
        let ev: FloatArray = FloatArray([0.0, -2.0, -4.0])
        let x: KList<File> = KList<File>()
        for i in Swift.stride(from: Int32(1), through: 2, by: 1) {
            let p: String = ((dir + "/ev") + "\(i)")
            Disk.save(p, Scen.scene(960, 640, 0, i2f(i) * 0.8, 0.0, (i == 1 ? 0.5 : 0.25), 4, 40 &+ i))
            _ = x.add(File(p))
        }
        Scen.put("hdr", LunaHdrEngine.fuseBracket(baseBmp: Scen.scene(960, 640, 0, 0.0, 0.0, 1.0, 4, 40), extraFiles: x, region: rg, evOffsets: ev, toneStrength: 0.82))
        let nt: KList<String> = Scen.files(dir, 6, 960, 640, 1, 20, 0.8, "nt")
        let ns: LunaNight.Session = LunaNight.Session(zoom: 1.0, rotation: 0)
        for p in nt {
            ns.add(File(p))
            Disk.pause(1500)
        }
        try Scen.put("night", ns.finish(nil, { (_: IntArray, _: Int32, _: Int32) -> Void in
        }))
        let lt: KList<String> = Scen.files(dir, 5, 960, 640, 1, 6, 1.0, "lt")
        let ls: LongExp.Session = LongExp.Session(zoom: 1.0, rotation: 0)
        for p in lt {
            ls.add(File(p))
            Disk.pause(400)
        }
        try Scen.put("trail", ls.finish(nil, { (_: IntArray, _: Int32, _: Int32) -> Void in
        }))
        let fs: KList<String> = Scen.files(dir, 1, 480, 320, 1, 4, 1.0, "dbl")
        try Scen.put("double", DoubleExp.blend(Scen.scene(480, 320, 0, 0.0, 0.0, 1.0, 4, 50), File(fs[0]), 0, 0))
    }

    static func raw(_ dir: String) throws {
        let w: Int32 = 960
        let h: Int32 = 640
        let black: FloatArray = FloatArray([528.0, 528.0, 528.0, 528.0])
        let meta: RawHq.Meta = RawHq.Meta(cfa: 0, black: black, white: 16383, gains: FloatArray([1.9, 1.0, 1.0, 1.6]), ccm: FloatArray([1.6, -0.45, -0.15, -0.2, 1.4, -0.2, 0.02, -0.5, 1.48]), shadeCols: 0, shadeRows: 0, shade: nil)
        let l: KList<File> = KList<File>()
        for i in Swift.stride(from: Int32(0), to: 4, by: 1) {
            let s: Bitmap = Scen.scene(w, h, 0, i2f(i) * 1.2, i2f(i) * 0.7, 1.0, 0, 60)
            let a: ShortArray = ShortArray(w &* h)
            for y in Swift.stride(from: Int32(0), to: h, by: 1) {
                for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                    let p: Int32 = s.getPixel(x, y)
                    let c: Int32 = (y & 1) &* 2 &+ (x & 1)
                    let v: Float = i2f(c == 0 ? ((p &>> 16) & 255) : (c == 3 ? (p & 255) : ((p &>> 8) & 255))) / 255.0
                    let lin: Float = v * v * 0.5 / (c == 0 ? 1.9 : (c == 3 ? 1.6 : 1.0))
                    a[y &* w &+ x] = f2i(528.0 + lin * 15855.0 + i2f(Scen.noise(x, y, 70 &+ i)) * 0.25).coerceIn(0, 16383).toShort()
                }
            }
            let p: String = ((dir + "/raw") + "\(i)")
            Disk.save16(p, a)
            _ = l.add(File(p))
        }
        let jp: String = (dir + "/rawref")
        Disk.save(jp, Scen.scene(w, h, 0, 0.0, 0.0, 1.0, 3, 61))
        let rg: Rect = Rect(0, 0, w, h)
        let rc: RawHq.RenderedCompacts = try RawHq.renderCompacts(RawHq.Input(files: l, w: w, h: h, meta: meta), File(jp), w, h, rg, nil)
        for i in rc.frames.indices {
            Out.putB("rawc_\(i)", rc.frames[i].y)
        }
        try Scen.put("rawmerge", MultiFrame.mergeCompacts(frames: rc.frames, w: rc.w, h: rc.h, iso: 200, progress: nil, proc: { (_: IntArray, _: Int32, _: Int32) -> Void in
        }))
        let l2: KList<File> = KList<File>()
        for i in Swift.stride(from: Int32(0), to: 4, by: 1) {
            let p: String = ((dir + "/rawb") + "\(i)")
            Disk.copy(((dir + "/raw") + "\(i)"), p)
            _ = l2.add(File(p))
        }
        try Scen.put("nhdr", NormalHdrPlus.process(input: RawHq.Input(files: l2, w: w, h: h, meta: meta), refJpeg: File(jp), bw: w, bh: h, region: rg, iso: 200, zoom: 1.0).bitmap)
    }

    static func pano(_ dir: String) throws {
        let fr: KList<XpanPanorama.PanoFrame> = KList<XpanPanorama.PanoFrame>()
        for i in Swift.stride(from: Int32(0), to: 4, by: 1) {
            let p: String = ((dir + "/pn") + "\(i)")
            Disk.save(p, Scen.scene(800, 600, 0, i2f(i) * 240.0, i2f(i) * 2.0, 1.0, 3, 80))
            _ = fr.add(XpanPanorama.PanoFrame(file: File(p), yawDeg: i2f(i) * 19.0, pitchDeg: 0.0, rollDeg: 0.0))
        }
        try Scen.put("pano", XpanPanorama.stitch(frames: fr, iso: 100, rotation: 0, filter: XpanFilter.all[0], hFovDeg: 62.0))
    }

    static func one(_ name: String, _ s: Shot, _ f: XpanFilter) throws {
        let o: PipelineOptions = PipelineOptions(hdrAlgo: 0, appIsp: false, palette: PaletteSel(tone: 0, color: 0))
        let d: Developed = try LunaPipeline.process(shot: s, filter: f, prefs: o)
        Scen.put(name, d.bitmap)
        Out.text((name + "_e"), ((((((d.suffix + "|") + d.engine) + "|") + "\(d.merged)") + "|") + "\(d.rawUsed)"))
    }

    static func pipe(_ dir: String) throws {
        let w: Int32 = 960
        let h: Int32 = 720
        Body.x2d = true
        let lo: KList<String> = Scen.files(dir, 7, w, h, 0, 8, 1.0, "plo")
        let hi: KList<String> = Scen.files(dir, 5, w, h, 1, 24, 1.0, "phi")
        let ev: KList<File> = KList<File>()
        for i in Swift.stride(from: Int32(1), through: 2, by: 1) {
            let p: String = ((dir + "/pev") + "\(i)")
            Disk.save(p, Scen.scene(w, h, 0, i2f(i) * 0.5, 0.0, (i == 1 ? 0.5 : 0.25), 3, 90 &+ i))
            _ = ev.add(File(p))
        }
        func ex(_ l: KList<String>, _ n: Int32) -> KList<File> {
            let o: KList<File> = KList<File>()
            for i in Swift.stride(from: Int32(1), to: n, by: 1) {
                _ = o.add(File(l[i]))
            }
            return o
        }
        let mLo: ShotMeta = ShotMeta(exposureNs: 8000000, iso: 125, aperture: 1.8, focalMm: 6.8, eq35: 24.0, zoom: 1.0, rotation: 0)
        let mHi: ShotMeta = ShotMeta(exposureNs: 50000000, iso: 2500, aperture: 1.8, focalMm: 6.8, eq35: 24.0, zoom: 1.0, rotation: 0)
        let mZo: ShotMeta = ShotMeta(exposureNs: 12000000, iso: 400, aperture: 1.8, focalMm: 6.8, eq35: 24.0, zoom: 1.6, rotation: 0)
        let none: KList<File> = KList<File>()
        let fs: KList<XpanFilter> = XpanFilter.all
        try Scen.one("p_one", Shot(jpeg: File(lo[0]), meta: mLo, extra: none, wantFuse: false, trail: false, night: nil, rawIn: nil, longExp: nil), fs[0])
        try Scen.one("p_one_hi", Shot(jpeg: File(hi[0]), meta: mHi, extra: none, wantFuse: false, trail: false, night: nil, rawIn: nil, longExp: nil), fs[9])
        try Scen.one("p_zoom", Shot(jpeg: File(lo[0]), meta: mZo, extra: none, wantFuse: false, trail: false, night: nil, rawIn: nil, longExp: nil), fs[2])
        let b: Shot = Shot(jpeg: File(lo[0]), meta: mLo, extra: ex(lo, 3), wantFuse: true, trail: false, night: nil, rawIn: nil, longExp: nil)
        b.burst = true
        try Scen.one("p_burst", b, fs[1])
        let b2: Shot = Shot(jpeg: File(hi[0]), meta: mHi, extra: ex(hi, 4), wantFuse: true, trail: false, night: nil, rawIn: nil, longExp: nil)
        b2.burst = true
        b2.evStops = 0.7
        try Scen.one("p_burst_hi", b2, fs[14])
        try Scen.one("p_hq", Shot(jpeg: File(lo[0]), meta: mZo, extra: ex(lo, 4), wantFuse: true, trail: false, night: nil, rawIn: nil, longExp: nil), fs[7])
        let u: Shot = Shot(jpeg: File(lo[0]), meta: mLo, extra: ex(lo, 5), wantFuse: true, trail: false, night: nil, rawIn: nil, longExp: nil)
        u.up = true
        try Scen.one("p_up", u, fs[3])
        let hd: Shot = Shot(jpeg: File(lo[0]), meta: mLo, extra: ex(lo, 2), wantFuse: true, trail: false, night: nil, rawIn: nil, longExp: nil)
        hd.hdrBracket = true
        hd.hdrEvs = FloatArray([0.0, -1.6, -3.2])
        hd.hdrExtra = ev
        try Scen.one("p_hdr", hd, fs[0])
        let fa: Shot = Shot(jpeg: File(lo[1]), meta: mLo, extra: none, wantFuse: false, trail: false, night: nil, rawIn: nil, longExp: nil)
        fa.fastMode = true
        try Scen.one("p_fast", fa, fs[5])
        try Scen.one("p_trail", Shot(jpeg: File(hi[0]), meta: mHi, extra: ex(hi, 5), wantFuse: true, trail: true, night: nil, rawIn: nil, longExp: nil), fs[0])
        Body.x2d = false
        try Scen.one("p_pano65", Shot(jpeg: File(lo[2]), meta: mLo, extra: none, wantFuse: false, trail: false, night: nil, rawIn: nil, longExp: nil), fs[8])
    }

    static func run(_ which: String, _ dir: String) throws {
        if which == "color" {
            Scen.color()
        }
        if which == "ai" {
            Scen.ai()
        }
        if which == "clean" {
            Scen.clean()
        }
        if which == "merge" {
            try Scen.merge(dir)
        }
        if which == "raw" {
            try Scen.raw(dir)
        }
        if which == "pano" {
            try Scen.pano(dir)
        }
        if which == "pipe" {
            try Scen.pipe(dir)
        }
    }

}

