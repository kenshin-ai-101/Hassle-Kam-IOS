// 由参考项目 LunaPipeline.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

final class ShotMeta {
    let exposureNs: Int64
    let iso: Int32
    let aperture: Float
    let focalMm: Float
    let eq35: Float
    let zoom: Float
    let rotation: Int32
    init(exposureNs: Int64, iso: Int32, aperture: Float, focalMm: Float, eq35: Float, zoom: Float, rotation: Int32) {
        self.exposureNs = exposureNs
        self.iso = iso
        self.aperture = aperture
        self.focalMm = focalMm
        self.eq35 = eq35
        self.zoom = zoom
        self.rotation = rotation
    }
}

final class Shot {
    let jpeg: File
    let meta: ShotMeta
    let extra: KList<File>
    let wantFuse: Bool
    let trail: Bool
    let night: LunaNight.Session?
    let rawIn: RawHq.Input?
    let longExp: LongExp.Session?
    var up: Bool
    var nightArt: Bool
    var upDeviceIsp: Bool
    var burst: Bool
    var sceneTier: Int32
    var extUsed: Bool
    var normalRaw1x: Bool
    var fastMode: Bool
    var evStops: Float
    var starStop: Int32
    var paletteSel: PaletteSel?
    var hdrBracket: Bool
    var hdrEvs: FloatArray?
    var hdrToneStrength: Float
    var hdrExtra: KList<File>
    init(jpeg: File, meta: ShotMeta, extra: KList<File>, wantFuse: Bool, trail: Bool, night: LunaNight.Session?, rawIn: RawHq.Input?, longExp: LongExp.Session?) {
        self.jpeg = jpeg
        self.meta = meta
        self.extra = extra
        self.wantFuse = wantFuse
        self.trail = trail
        self.night = night
        self.rawIn = rawIn
        self.longExp = longExp
        self.up = false
        self.nightArt = false
        self.upDeviceIsp = false
        self.burst = false
        self.sceneTier = -1
        self.extUsed = false
        self.normalRaw1x = false
        self.fastMode = false
        self.evStops = 0.0
        self.starStop = 0
        self.paletteSel = nil
        self.hdrBracket = false
        self.hdrEvs = nil
        self.hdrToneStrength = 0.82
        self.hdrExtra = KList<File>()
    }
}

final class PipelineOptions {
    let hdrAlgo: Int32
    let appIsp: Bool
    let palette: PaletteSel
    init(hdrAlgo: Int32, appIsp: Bool, palette: PaletteSel) {
        self.hdrAlgo = hdrAlgo
        self.appIsp = appIsp
        self.palette = palette
    }
}

final class Developed {
    let bitmap: Bitmap
    let meta: ShotMeta
    let suffix: String
    let engine: String
    let note: String?
    let merged: Bool
    let rawUsed: Bool
    init(bitmap: Bitmap, meta: ShotMeta, suffix: String, engine: String, note: String?, merged: Bool, rawUsed: Bool) {
        self.bitmap = bitmap
        self.meta = meta
        self.suffix = suffix
        self.engine = engine
        self.note = note
        self.merged = merged
        self.rawUsed = rawUsed
    }
}

enum LunaPipeline {
    static let HQ_CORES: Int32 = 6
    static let UP_OUT_SCALE: Float = 1.5
    static let UP_MAX_PIXELS: Int64 = 58000000
    static let UP_MAX_PIXELS_X2D: Int64 = 100000000
    static let NIGHT_OUT_SCALE: Float = 1.0
    static func mergeWithRetry(_ paths: KList<String>, _ region: Rect, _ iso: Int32, _ progress: ((Int32) -> Void)?, _ proc: @escaping (IntArray, Int32, Int32) -> Void) throws -> Bitmap {
        var list: KList<String> = paths
        while true {
            do {
                return try MultiFrame.merge(paths: list, region: region, progress: progress, iso: iso, proc: proc)
            } catch {
                let t = error
                let next: Int32 = kmax(3, list.size &* 2 / 3)
                if next >= list.size {
                    throw t
                }
                list = list.take(next)
            }
        }
    }

    static func process(shot: Shot, filter: XpanFilter, prefs: PipelineOptions, progress: ((Int32) -> Void)? = nil) throws -> Developed {
        if shot.night != nil {
            return try LunaPipeline.processNight(shot, filter, prefs, progress)
        }
        if shot.longExp != nil {
            return try LunaPipeline.processLongExp(shot, filter, prefs, progress)
        }
        let m: ShotMeta = shot.meta
        let tStart: Int64 = System.nanoTime()
        let stampName: String = ""
        let dec: BitmapRegionDecoder = try BitmapRegionDecoder.newInstance(shot.jpeg.absolutePath, false)
        let bw: Int32 = dec.width
        let bh: Int32 = dec.height
        let reportCompact: Bool = !shot.trail && (shot.fastMode || !shot.wantFuse || shot.burst || shot.normalRaw1x || shot.hdrBracket)
        if reportCompact {
            progress?(5)
        }
        let z: Float = m.zoom.coerceAtLeast(1.0)
        let aspect: Float = Body.ratio
        var cw: Float = i2f(bw) / z
        var ch: Float = cw / aspect
        if ch > i2f(bh) / z {
            ch = i2f(bh) / z
            cw = ch * aspect
        }
        let cwi: Int32 = (cw.toInt() / 2) &* 2
        let chi: Int32 = (ch.toInt() / 2) &* 2
        let left: Int32 = (bw &- cwi) / 2
        let top: Int32 = (bh &- chi) / 2
        let region: Rect = Rect(left, top, left &+ cwi, top &+ chi)
        MultiFrame.coreCap = (shot.rawIn != nil || shot.burst || shot.normalRaw1x || Body.x2d ? 8 : LunaPipeline.HQ_CORES)
        var sample: Int32 = 1
        var fused: Bitmap? = nil
        let deferColor: Bool = filter.aiMode == 0 && !filter.isIdentity
        let proc: (IntArray, Int32, Int32) -> Void = (deferColor ? { (_: IntArray, _: Int32, _: Int32) -> Void in
        } : filter.processor())
        var rawFailed: Bool = false
        var rawUsed: Bool = false
        var normalRaw1xOk: Bool = false
        var normalBurstOk: Bool = false
        var normalHdrTimings: NormalHdrPlus.Timings? = nil
        var hdrFusedOk: Bool = false
        if shot.hdrBracket && shot.hdrEvs != nil && (shot.hdrExtra.isNotEmpty() || shot.extra.isNotEmpty()) {
            let hdrBracketFiles: KList<File> = (shot.hdrExtra.isNotEmpty() ? shot.hdrExtra : shot.extra)
            let baseExtraFiles: KList<File> = (shot.hdrExtra.isNotEmpty() ? shot.extra : KList<File>())
            var baseDec: Bitmap? = nil
            do {
                if baseExtraFiles.isNotEmpty() {
                    do {
                        let basePaths: KList<String> = (KList<String>([shot.jpeg.absolutePath]) + baseExtraFiles.map({ (it: File) -> String in
                            return it.absolutePath
                        }))
                        baseDec = try MultiFrame.mergeBurst1x(paths: basePaths, region: region, iso: m.iso.coerceAtLeast(50), progress: { (pct: Int32) -> Void in
                            progress?(5 &+ pct &* 30 / 100)
                        }, proc: { (_: IntArray, _: Int32, _: Int32) -> Void in
                        })
                    } catch {
                        baseDec = nil
                    }
                }
                if baseDec == nil {
                    let baseOpts: BitmapFactory.Options = ({ (this_: BitmapFactory.Options) -> BitmapFactory.Options in
                        this_.inPreferredConfig = Bitmap.Config.ARGB_8888
                        this_.inMutable = true
                        return this_
                    })(BitmapFactory.Options())
                    baseDec = dec.decodeRegion(region, baseOpts)
                }
                if baseDec != nil {
                    let startPct: Int32 = (baseExtraFiles.isNotEmpty() ? 35 : 5)
                    let spanPct: Int32 = (baseExtraFiles.isNotEmpty() ? 32 : 62)
                    let hdrOut: Bitmap = LunaHdrEngine.fuseBracket(baseBmp: baseDec!, extraFiles: hdrBracketFiles, region: region, evOffsets: shot.hdrEvs!, toneStrength: shot.hdrToneStrength, algo: prefs.hdrAlgo, progress: { (pct: Int32) -> Void in
                        progress?(startPct &+ pct &* spanPct / 100)
                    })
                    if hdrOut !== baseDec {
                        baseDec!.recycle()
                    }
                    baseDec = nil
                    fused = hdrOut
                    hdrFusedOk = true
                }
            } catch {
                do {
                    baseDec?.recycle()
                } catch {
                }
                baseDec = nil
                fused = nil
                hdrFusedOk = false
            }
        } else if shot.normalRaw1x && shot.rawIn != nil {
            let rawIn: RawHq.Input? = shot.rawIn
            do {
                let res: NormalHdrPlus.Result = try NormalHdrPlus.process(input: rawIn!, refJpeg: shot.jpeg, bw: bw, bh: bh, region: region, iso: m.iso.coerceAtLeast(50), zoom: m.zoom, progress: { (pct: Int32) -> Void in
                    progress?(5 &+ pct &* 60 / 100)
                })
                fused = res.bitmap
                normalHdrTimings = res.timings
                MultiFrame.lastUsed = res.usedFrames
                MultiFrame.lastAlignMs = res.timings.alignMs
                MultiFrame.lastFuseMs = res.timings.wienerMergeMs
                normalRaw1xOk = true
            } catch {
                fused = nil
                if shot.extra.isNotEmpty() {
                    do {
                        let allPaths: KList<String> = (KList<String>([shot.jpeg.absolutePath]) + shot.extra.map({ (it: File) -> String in
                            return it.absolutePath
                        }))
                        fused = try MultiFrame.mergeBurst1x(paths: allPaths, region: region, iso: m.iso.coerceAtLeast(50), progress: { (pct: Int32) -> Void in
                            progress?(5 &+ pct &* 60 / 100)
                        }, proc: { (b: IntArray, f: Int32, t: Int32) -> Void in
                            proc(b, f, t)
                        })
                        normalBurstOk = true
                    } catch {
                        fused = nil
                    }
                }
            }
        } else if shot.burst && shot.extra.isNotEmpty() {
            do {
                let allPaths: KList<String> = (KList<String>([shot.jpeg.absolutePath]) + shot.extra.map({ (it: File) -> String in
                    return it.absolutePath
                }))
                fused = try MultiFrame.mergeBurst1x(paths: allPaths, region: region, iso: m.iso.coerceAtLeast(50), progress: { (pct: Int32) -> Void in
                    progress?(5 &+ pct &* 60 / 100)
                }, proc: { (b: IntArray, f: Int32, t: Int32) -> Void in
                    proc(b, f, t)
                })
                normalBurstOk = true
            } catch {
                fused = nil
            }
        } else if shot.extra.isNotEmpty() {
            let allPaths: KList<String> = (KList<String>([shot.jpeg.absolutePath]) + shot.extra.map({ (it: File) -> String in
                return it.absolutePath
            }))
            var renderedC: RawHq.RenderedCompacts? = nil
            let rawIn: RawHq.Input? = shot.rawIn
            if rawIn != nil {
                do {
                    renderedC = try RawHq.renderCompacts(rawIn!, shot.jpeg, bw, bh, region, { (pct: Int32) -> Void in
                        progress?(pct &* 40 / 100)
                    })
                } catch {
                    renderedC = nil
                    rawFailed = true
                }
            }
            do {
                let rc: RawHq.RenderedCompacts? = renderedC
                if rc != nil {
                    do {
                        let willLunaHdr: Bool = shot.hdrExtra.isNotEmpty() && shot.hdrEvs != nil
                        fused = try MultiFrame.mergeCompacts(frames: rc!.frames, w: rc!.w, h: rc!.h, iso: m.iso.coerceAtLeast(50), progress: { (pct: Int32) -> Void in
                            progress?(40 &+ pct &* 60 / 100)
                        }, rawMode: true, hdrGain: (willLunaHdr ? nil : rc!.hdrGain), hdrW: (willLunaHdr ? 0 : rc!.hdrW), hdrH: (willLunaHdr ? 0 : rc!.hdrH), proc: { (b: IntArray, f: Int32, t: Int32) -> Void in
                            proc(b, f, t)
                        })
                        rawUsed = true
                    } catch {
                        rawFailed = true
                        fused = nil
                    }
                }
                if fused == nil {
                    fused = try (shot.trail ? MultiFrame.trail(paths: allPaths, region: region, progress: progress, proc: { (b: IntArray, f: Int32, t: Int32) -> Void in
                        proc(b, f, t)
                    }) : LunaPipeline.mergeWithRetry(allPaths, region, m.iso.coerceAtLeast(50), progress, { (b: IntArray, f: Int32, t: Int32) -> Void in
                        proc(b, f, t)
                    }))
                }
                if fused != nil && shot.hdrExtra.isNotEmpty() && shot.hdrEvs != nil {
                    do {
                        let hdrOut: Bitmap = LunaHdrEngine.fuseBracket(baseBmp: fused!, extraFiles: shot.hdrExtra, region: region, evOffsets: shot.hdrEvs!, toneStrength: shot.hdrToneStrength, algo: prefs.hdrAlgo)
                        if hdrOut !== fused {
                            fused!.recycle()
                        }
                        fused = hdrOut
                        hdrFusedOk = true
                    } catch {
                    }
                }
            } catch {
                fused = nil
            }
        }
        let burstOk: Bool = fused != nil && (normalBurstOk || normalRaw1xOk || hdrFusedOk)
        let merged: Bool = fused != nil && !shot.trail && !shot.burst && !shot.normalRaw1x && !hdrFusedOk
        let trailed: Bool = fused != nil && shot.trail
        let baseEngineTag: String = ((shot.fastMode) ? "FAST" : (hdrFusedOk) ? "HDR20S" : (rawUsed) ? "HQRAW" : (merged) ? (shot.up ? "UP" : "HQ") : (shot.extUsed) ? "EXT" : (normalRaw1xOk) ? "RAW1X" : (normalBurstOk) ? "BURST" : "1F")
        var engineTag: String = baseEngineTag
        let testSuffix: String = ""
        var base: String = (rawUsed ? "\(stampName)_HQRAW" : (merged ? "\(stampName)_\((shot.up ? (shot.upDeviceIsp ? "UPDEV" : "UP") : "HQ"))" : "\(stampName)\(testSuffix)"))
        let tMerged: Int64 = System.nanoTime()
        var tRefined: Int64 = tMerged
        var tCompressed: Int64 = tMerged
        let fuseMsg0: String? = ((!shot.wantFuse) ? nil : (burstOk) ? nil : (shot.burst || shot.normalRaw1x) ? tr("Ghép LUNA.4I không thành công — đã lưu ảnh 1 khung") : (trailed) ? nil : (shot.trail) ? (shot.extra.isEmpty() ? tr("Vệt sáng không thành công: chỉ nhận được 1 khung — đã lưu ảnh thường") : tr("Vệt sáng không thành công (lỗi căn chỉnh hoặc thiếu bộ nhớ) — đã lưu ảnh 1 khung")) : (merged && rawFailed) ? tr("HQ RAW không dùng được (máy chưa cho đủ dữ liệu RAW) — đã ghép bằng ảnh JPEG") : (merged) ? nil : (shot.extra.isEmpty()) ? tr("Ghép không thành công: chỉ nhận được 1 khung — đã lưu ảnh thường") : tr("Ghép không thành công (lỗi căn chỉnh hoặc thiếu bộ nhớ) — đã lưu ảnh 1 khung"))
        var bmp: Bitmap
        let fz: Bitmap? = fused
        var decodedDirect: Bool = false
        let canDirectDecode: Bool = fz == nil && (filter.isIdentity || filter.isPureAi || deferColor || cwi.toLong() &* i2l(chi) <= 20000000)
        if fz != nil {
            bmp = fz!
        } else if canDirectDecode {
            if reportCompact {
                progress?(14)
            }
            var direct: Bitmap? = nil
            while direct == nil {
                do {
                    let dOpts: BitmapFactory.Options = ({ (this_: BitmapFactory.Options) -> BitmapFactory.Options in
                        this_.inPreferredConfig = Bitmap.Config.ARGB_8888
                        this_.inMutable = true
                        this_.inSampleSize = sample
                        return this_
                    })(BitmapFactory.Options())
                    guard let q1 = dec.decodeRegion(region, dOpts) else {
                        throw LunaError(tr("decodeRegion trả về null"))
                    }
                    direct = q1
                } catch {
                    let e = error
                    sample &*= 2
                    if sample > 8 {
                        throw e
                    }
                }
            }
            bmp = direct!
            if !filter.isIdentity && !filter.isPureAi && !deferColor {
                if !bmp.isMutable {
                    let mBmp: Bitmap = bmp.copy(Bitmap.Config.ARGB_8888, true)
                    bmp.recycle()
                    bmp = mBmp
                }
                let dw: Int32 = bmp.width
                let dh: Int32 = bmp.height
                let coresDirect: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, 8)
                let stripH: Int32 = (2000000 / dw.coerceAtLeast(1)).coerceIn(128, dh)
                let sBuf: IntArray = IntArray(dw &* stripH)
                var sy: Int32 = 0
                while sy < dh {
                    let sh: Int32 = kmin(stripH, dh &- sy)
                    bmp.getPixels(sBuf, 0, dw, 0, sy, dw, sh)
                    let tot: Int32 = dw &* sh
                    let chunk: Int32 = (tot &+ coresDirect &- 1) / coresDirect
                    IntStream.range(0, coresDirect).parallel().forEach({ (k: Int32) -> Void in
                        let from: Int32 = k &* chunk
                        let to: Int32 = kmin(tot, from &+ chunk)
                        if from < to {
                            proc(sBuf, from, to)
                        }
                    })
                    bmp.setPixels(sBuf, 0, dw, 0, sy, dw, sh)
                    sy &+= sh
                }
            }
            decodedDirect = true
            if reportCompact {
                progress?(46)
            }
        } else {
            while true {
                do {
                    bmp = Bitmap.createBitmap(cwi / sample, chi / sample, Bitmap.Config.ARGB_8888)
                    break
                } catch {
                    let e = error
                    sample &*= 2
                    if sample > 8 {
                        throw e
                    }
                }
            }
        }
        let opts: BitmapFactory.Options = ({ (this_: BitmapFactory.Options) -> BitmapFactory.Options in
            this_.inPreferredConfig = Bitmap.Config.ARGB_8888
            this_.inSampleSize = sample
            return this_
        })(BitmapFactory.Options())
        let rowsSrc: Int32 = kmax(512, ((chi / 3 &+ 255) / 256) &* 256)
        var buf: IntArray = (fused == nil && !decodedDirect ? IntArray(bmp.width &* (rowsSrc / sample &+ 2)) : IntArray(0))
        var y: Int32 = 0
        let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, 8)
        while fused == nil && !decodedDirect && y < chi {
            let n: Int32 = kmin(rowsSrc, chi &- y)
            guard let strip = dec.decodeRegion(Rect(left, top &+ y, left &+ cwi, top &+ y &+ n), opts) else {
                throw LunaError(tr("decodeRegion trả về null"))
            }
            let sw: Int32 = strip.width
            let sh: Int32 = strip.height
            if buf.size < sw &* sh {
                buf = IntArray(sw &* sh)
            }
            strip.getPixels(buf, 0, sw, 0, 0, sw, sh)
            strip.recycle()
            if !deferColor {
                let total: Int32 = sw &* sh
                let chunk: Int32 = (total &+ cores &- 1) / cores
                let b: IntArray = buf
                IntStream.range(0, cores).parallel().forEach({ (k: Int32) -> Void in
                    let from: Int32 = k &* chunk
                    let to: Int32 = kmin(total, from &+ chunk)
                    if from < to {
                        proc(b, from, to)
                    }
                })
            }
            let dy: Int32 = y / sample
            let w2: Int32 = kmin(sw, bmp.width)
            let h2: Int32 = kmin(sh, bmp.height &- dy)
            if h2 > 0 {
                bmp.setPixels(buf, 0, sw, 0, dy, w2, h2)
            }
            y &+= n
            if reportCompact {
                progress?(10 &+ (y &* 36 / chi.coerceAtLeast(1)))
            }
        }
        dec.recycle()
        var colorAppliedEarly: Bool = false
        if merged {
            let iso: Int32 = m.iso.coerceAtLeast(50)
            let ll: Float = ((i2f(iso) - 200.0) / 800.0).coerceIn(0.0, 1.5)
            let pxCount: Int64 = bmp.width.toLong() &* i2l(bmp.height)
            MultiFrame.coreCap = 8
            if rawUsed {
                if pxCount <= 54000000 {
                    if !shot.up || iso >= 200 {
                        do {
                            MultiFrame.denoiseChroma(bmp: bmp, strength: 1.0)
                        } catch {
                        }
                    }
                    if !shot.up || iso >= 250 {
                        do {
                            MultiFrame.denoiseLuma(bmp: bmp, strength: (0.95 + 0.35 * ll).coerceAtMost(1.55), shadowOnly: true)
                        } catch {
                        }
                    }
                }
            } else if pxCount <= 54000000 {
                if iso >= 150 {
                    do {
                        MultiFrame.denoiseChroma(bmp: bmp, strength: (iso >= 400 ? 1.0 : 0.85))
                    } catch {
                    }
                }
                if iso >= 800 {
                    do {
                        MultiFrame.denoiseLuma(bmp: bmp, strength: (0.55 + 0.25 * ll).coerceAtMost(0.95), shadowOnly: true)
                    } catch {
                    }
                }
            }
            do {
                let sharpAtten: Float = (1.0 - 0.18 * ll).coerceAtLeast(0.68)
                let thrShift: Float = (rawUsed ? 6.0 : 5.0) * ll
                let filterBoost: Float = filter.sharp * (rawUsed ? 0.45 : 0.35)
                let baseS: Float = (shot.up ? (shot.upDeviceIsp ? 1.02 : (rawUsed ? 1.14 : 1.22)) : (rawUsed ? 1.10 : 1.25)) + filterBoost
                let thr: Float = (rawUsed ? 12.0 : (shot.up ? 10.0 : 8.0)) + thrShift
                let r: Bitmap = MultiFrame.refine(src: bmp, amount: baseS * sharpAtten, thr: thr, kern: MultiFrame.K_FINE)
                if r !== bmp {
                    bmp.recycle()
                    bmp = r
                }
            } catch {
            }
            if filter.aiMode != 0 {
                do {
                    let aiOut: Bitmap? = LunaAi.applyColorMode(src: bmp, iso: iso, mode: filter.aiMode, amount: filter.aiAmt)
                    if aiOut != nil && aiOut !== bmp {
                        bmp.recycle()
                        bmp = aiOut!
                    }
                } catch {
                }
            }
            let upMaxPx: Int64 = (bmp.height.toLong() &* 5 > bmp.width.toLong() &* 3 ? LunaPipeline.UP_MAX_PIXELS_X2D : LunaPipeline.UP_MAX_PIXELS)
            let upScale: Float = kmin(LunaPipeline.UP_OUT_SCALE, ksqrt(upMaxPx.toDouble() / l2d(bmp.width.toLong() &* i2l(bmp.height))).toFloat())
            if shot.up && upScale > 1.1 {
                if deferColor && !colorAppliedEarly {
                    do {
                        bmp = LunaPipeline.applyFinalColorOverlay(bmp, filter, shot.evStops, (shot.paletteSel ?? prefs.palette), rawUsed || normalRaw1xOk)
                        colorAppliedEarly = true
                    } catch {
                    }
                }
                do {
                    let tw: Int32 = ((i2f(bmp.width) * upScale).roundToInt() & -2).coerceAtLeast(bmp.width)
                    let th: Int32 = ((i2f(bmp.height) * upScale).roundToInt() & -2).coerceAtLeast(bmp.height)
                    let up: Bitmap = MultiFrame.upscale(src: bmp, outW: tw, outH: th, deblock: !rawUsed && !shot.upDeviceIsp)
                    if up !== bmp {
                        bmp.recycle()
                        bmp = up
                    }
                } catch {
                }
            }
        } else if bmp.width.toLong() &* i2l(bmp.height) > 32000000 {
            let iso: Int32 = m.iso.coerceAtLeast(50)
            MultiFrame.coreCap = 8
            do {
                if hdrFusedOk && iso >= 100 {
                    MultiFrame.denoiseChromaMultiScale(bmp, iso)
                } else if iso >= 150 {
                    MultiFrame.denoiseChroma(bmp: bmp, strength: (iso >= 400 ? 1.0 : 0.85))
                }
                if iso >= 800 {
                    MultiFrame.denoiseLuma(bmp: bmp, strength: ksqrt(i2d(iso) / 400.0).toFloat().coerceIn(0.8, 1.8))
                }
                if filter.sharp > 0.0 {
                    let r: Bitmap = MultiFrame.refine(src: bmp, amount: filter.sharp * 0.6, thr: 10.0, kern: MultiFrame.K_FINE)
                    if r !== bmp {
                        bmp.recycle()
                        bmp = r
                    }
                }
                if filter.aiMode != 0 {
                    let aiOut: Bitmap? = LunaAi.applyColorMode(src: bmp, iso: iso, mode: filter.aiMode, amount: filter.aiAmt)
                    if aiOut != nil && aiOut !== bmp {
                        bmp.recycle()
                        bmp = aiOut!
                    }
                }
            } catch {
            }
        } else if shot.fastMode {
            progress?(54)
            do {
                MultiFrame.coreCap = 8
                let iso: Int32 = m.iso.coerceAtLeast(50)
                if filter.aiMode != 0 {
                    let aiOut: Bitmap? = LunaAi.applyColorMode(src: bmp, iso: iso, mode: filter.aiMode, amount: filter.aiAmt, fastChromaDenoise: true)
                    if aiOut != nil && aiOut !== bmp {
                        bmp.recycle()
                        bmp = aiOut!
                    }
                } else {
                    let fastOut: Bitmap? = Luna4I.finishFast(src: bmp, iso: iso, filterSharp: filter.sharp)
                    if fastOut != nil && fastOut !== bmp {
                        bmp.recycle()
                        bmp = fastOut!
                    }
                }
            } catch {
            }
        } else {
            let iso: Int32 = m.iso.coerceAtLeast(50)
            let nk: Float = ksqrt(i2d(iso) / 200.0).toFloat().coerceIn(1.0, 2.8)
            let noisy: Bool = iso >= 500
            let sharpMul: Float = 1.0 + filter.sharp * 2.0
            var usedLowLight: Bool = false
            var lutApplied: Bool = false
            MultiFrame.coreCap = 8
            if reportCompact {
                progress?((normalRaw1xOk || normalBurstOk || hdrFusedOk ? 68 : 52))
            }
            if shot.extUsed {
                if iso >= 250 {
                    do {
                        let fin: Bitmap? = Luna4I.finishExt(src: bmp, iso: iso, filterSharp: filter.sharp, aiMode: filter.aiMode, aiAmt: filter.aiAmt)
                        if fin != nil {
                            if fin !== bmp {
                                bmp.recycle()
                            }
                            bmp = fin!
                            lutApplied = filter.aiMode != 0
                        }
                    } catch {
                    }
                } else if filter.sharp > 0.0 {
                    do {
                        let r: Bitmap = MultiFrame.refine(src: bmp, amount: filter.sharp * 0.45, thr: 10.0, kern: MultiFrame.K_FINE)
                        if r !== bmp {
                            bmp.recycle()
                            bmp = r
                        }
                    } catch {
                    }
                }
                usedLowLight = true
            } else if hdrFusedOk {
                do {
                    if iso >= 100 {
                        if !bmp.isMutable {
                            let mb: Bitmap = bmp.copy(Bitmap.Config.ARGB_8888, true)
                            bmp.recycle()
                            bmp = mb
                        }
                        MultiFrame.denoiseChromaMultiScale(bmp, iso)
                    }
                    let fin: Bitmap? = Luna4I.finishMerged1x(src: bmp, iso: iso, isRaw: false, filterSharp: filter.sharp, aiMode: filter.aiMode, aiAmt: filter.aiAmt, skipChromaPass: iso >= 100, isHdr: true)
                    if fin != nil {
                        if fin !== bmp {
                            bmp.recycle()
                        }
                        bmp = fin!
                        usedLowLight = true
                        lutApplied = filter.aiMode != 0
                    }
                } catch {
                }
            } else if normalRaw1xOk && iso < 220 {
                do {
                    let sAmt: Float = 0.28 + filter.sharp * 0.35
                    let r: Bitmap = MultiFrame.refine(src: bmp, amount: sAmt, thr: 8.0, kern: MultiFrame.K_FINE)
                    if r !== bmp {
                        bmp.recycle()
                        bmp = r
                    }
                    if filter.aiMode != 0 {
                        let aiOut: Bitmap? = LunaAi.applyColorMode(src: bmp, iso: iso, mode: filter.aiMode, amount: filter.aiAmt)
                        if aiOut != nil && aiOut !== bmp {
                            bmp.recycle()
                            bmp = aiOut!
                        }
                        lutApplied = true
                    }
                    usedLowLight = true
                } catch {
                }
            } else if normalRaw1xOk || normalBurstOk {
                do {
                    let fin: Bitmap? = Luna4I.finishMerged1x(src: bmp, iso: iso, isRaw: normalRaw1xOk, filterSharp: filter.sharp, aiMode: filter.aiMode, aiAmt: filter.aiAmt)
                    if fin != nil {
                        if fin !== bmp {
                            bmp.recycle()
                        }
                        bmp = fin!
                        usedLowLight = true
                        lutApplied = filter.aiMode != 0
                    }
                    let keepExactLook: Bool = true
                    if usedLowLight && !normalRaw1xOk && !keepExactLook {
                        let tier: Int32 = (shot.sceneTier >= 0 ? shot.sceneTier : LowLight.sceneTier(m.exposureNs, iso, m.aperture))
                        if tier == 3 {
                            let lit: Bitmap? = Luna4I.brightenDark(bmp)
                            if lit != nil {
                                bmp.recycle()
                                bmp = lit!
                            }
                        }
                    }
                } catch {
                }
            } else {
                do {
                    let tier: Int32 = (shot.sceneTier >= 0 ? shot.sceneTier : LowLight.sceneTier(m.exposureNs, iso, m.aperture))
                    if tier == 0 || tier == 1 {
                        let detailed: Bitmap? = Luna4I.processBright(src: bmp, indoor: (tier == 1), iso: iso, filterSharp: filter.sharp, aiMode: filter.aiMode, aiAmt: filter.aiAmt)
                        if detailed != nil {
                            if detailed !== bmp {
                                bmp.recycle()
                            }
                            bmp = detailed!
                            usedLowLight = true
                            lutApplied = filter.aiMode != 0
                        }
                    } else {
                        let hi: Float = ((i2f(iso) - 350.0) / 1200.0).coerceIn(0.0, 1.2)
                        let cleaned: Bitmap? = LowLight.clean(src: bmp, iso: iso, sharp: (0.86 - 0.12 * hi).coerceAtLeast(0.70) * sharpMul, detail: (0.82 - 0.10 * hi).coerceAtLeast(0.68), strength: (0.56 + 0.24 * hi).coerceAtMost(0.86), cstr: (0.95 + 0.35 * hi).coerceAtMost(1.35), mode: 1)
                        if cleaned != nil {
                            bmp.recycle()
                            bmp = cleaned!
                            usedLowLight = true
                        }
                        let keepExactLook: Bool = true
                        if usedLowLight && tier == 3 && !keepExactLook {
                            let lit: Bitmap? = Luna4I.brightenDark(bmp)
                            if lit != nil {
                                bmp.recycle()
                                bmp = lit!
                            }
                        }
                    }
                } catch {
                }
            }
            if !usedLowLight {
                do {
                    if prefs.appIsp {
                        MultiFrame.denoiseChroma(bmp: bmp)
                        if iso >= 400 {
                            MultiFrame.denoiseChroma(bmp: bmp)
                        }
                        MultiFrame.denoiseLuma(bmp: bmp, strength: nk)
                        var r: Bitmap = MultiFrame.refine(src: bmp, amount: 0.5, thr: 10.0 + 4.0 * (nk - 1.0))
                        if r !== bmp {
                            bmp.recycle()
                            bmp = r
                        }
                        r = MultiFrame.refine(src: bmp, amount: 0.8 / nk, thr: 10.0, kern: MultiFrame.K_FINE)
                        if r !== bmp {
                            bmp.recycle()
                            bmp = r
                        }
                    } else {
                        if noisy {
                            MultiFrame.denoiseChroma(bmp: bmp)
                        }
                        if iso >= 800 {
                            MultiFrame.denoiseLuma(bmp: bmp, strength: (nk * 0.7).coerceAtLeast(1.0))
                        }
                    }
                } catch {
                }
                if filter.sharp > 0.0 {
                    LunaPipeline.sharpen(bmp, filter.sharp * (prefs.appIsp ? 0.9 : 0.45) / nk)
                }
            }
            let alreadyChromaCleaned: Bool = normalRaw1xOk || normalBurstOk || (usedLowLight && (!shot.extUsed || iso >= 250))
            if iso >= 120 && !alreadyChromaCleaned {
                do {
                    MultiFrame.denoiseChroma(bmp: bmp, strength: (iso >= 250 ? 1.0 : 0.85))
                } catch {
                }
            }
            if reportCompact {
                progress?(78)
            }
            if filter.aiMode != 0 && !lutApplied && !merged && !trailed && !shot.fastMode && !shot.nightArt {
                do {
                    let aiOut: Bitmap? = LunaAi.applyColorMode(src: bmp, iso: iso, mode: filter.aiMode, amount: filter.aiAmt)
                    if aiOut != nil && aiOut !== bmp {
                        bmp.recycle()
                        bmp = aiOut!
                    }
                } catch {
                }
            }
        }
        let needShadowAi: Bool = (normalRaw1xOk ? m.iso >= 220 : m.iso >= 160 || (!normalBurstOk && !shot.extUsed && !merged))
        if needShadowAi && !trailed && !shot.fastMode && bmp.width.toLong() &* bmp.height.toLong() <= 54000000 {
            do {
                if !bmp.isMutable {
                    let mb: Bitmap = bmp.copy(Bitmap.Config.ARGB_8888, true)
                    bmp.recycle()
                    bmp = mb
                }
                _ = LunaDenoiseAi.processShadowNoise(bmp, m.iso.coerceAtLeast(50), m.exposureNs)
            } catch {
            }
        }
        if m.zoom >= 1.45 && !trailed && !shot.nightArt && bmp.width.toLong() &* bmp.height.toLong() <= 60000000 {
            do {
                if !bmp.isMutable {
                    let mb: Bitmap = bmp.copy(Bitmap.Config.ARGB_8888, true)
                    bmp.recycle()
                    bmp = mb
                }
                _ = LunaZoomSr.enhanceIfZoomed(bmp, m.zoom, m.iso.coerceAtLeast(50))
            } catch {
            }
        }
        if deferColor && !colorAppliedEarly {
            do {
                bmp = LunaPipeline.applyFinalColorOverlay(bmp, filter, shot.evStops, (shot.paletteSel ?? prefs.palette), rawUsed || normalRaw1xOk)
            } catch {
            }
        }
        tRefined = System.nanoTime()
        if reportCompact {
            progress?(84)
        }
        bmp = FilmFx.apply(bmp, filter)
        if shot.starStop > 0 {
            do {
                bmp = StarburstEngine.applyToBitmap(bmp: bmp, stop: shot.starStop, iso: m.iso, exposureNs: m.exposureNs, hdrCompressed: true)
            } catch {
            }
        }
        return Developed(bitmap: bmp, meta: m, suffix: base, engine: engineTag, note: fuseMsg0, merged: merged, rawUsed: rawUsed)
    }

    static func processLongExp(_ shot: Shot, _ filter: XpanFilter, _ prefs: PipelineOptions, _ progress: ((Int32) -> Void)?) throws -> Developed {
        guard let ses = shot.longExp else {
            throw LunaError(tr("Thiếu phiên phơi sáng lâu"))
        }
        let m0: ShotMeta = shot.meta
        let base: String = "_LE"
        let deferColor: Bool = filter.aiMode == 0 && !filter.isIdentity
        let proc: (IntArray, Int32, Int32) -> Void = (deferColor ? { (_: IntArray, _: Int32, _: Int32) -> Void in
        } : filter.processor())
        var bmp: Bitmap = try ses.finish({ (pct: Int32) -> Void in
            progress?(pct &* 80 / 100)
        }, { (b: IntArray, f: Int32, t: Int32) -> Void in
            proc(b, f, t)
        })
        let m: ShotMeta = ShotMeta(exposureNs: m0.exposureNs &* i2l(kmax(ses.used, 1)), iso: m0.iso, aperture: m0.aperture, focalMm: m0.focalMm, eq35: m0.eq35, zoom: m0.zoom, rotation: m0.rotation)
        do {
            MultiFrame.denoiseChroma(bmp: bmp)
            progress?(88)
            var r: Bitmap = MultiFrame.refine(src: bmp, amount: 0.6, thr: 14.0)
            if r !== bmp {
                bmp.recycle()
                bmp = r
            }
        } catch {
        }
        if filter.sharp > 0.0 {
            LunaPipeline.sharpen(bmp, filter.sharp * 0.4)
        }
        if deferColor {
            do {
                bmp = LunaPipeline.applyFinalColorOverlay(bmp, filter, shot.evStops, (shot.paletteSel ?? prefs.palette), false)
            } catch {
            }
        }
        progress?(96)
        bmp = FilmFx.apply(bmp, filter)
        if shot.starStop > 0 {
            do {
                bmp = StarburstEngine.applyToBitmap(bmp: bmp, stop: shot.starStop, iso: m.iso, exposureNs: m.exposureNs)
            } catch {
            }
        }
        return Developed(bitmap: bmp, meta: m, suffix: base, engine: "", note: nil, merged: false, rawUsed: false)
    }

    static func processNight(_ shot: Shot, _ filter: XpanFilter, _ prefs: PipelineOptions, _ progress: ((Int32) -> Void)?) throws -> Developed {
        let tP0: Int64 = SystemClock.elapsedRealtime()
        guard let ses = shot.night else {
            throw LunaError(tr("Thiếu phiên LUNA Night"))
        }
        let m0: ShotMeta = shot.meta
        let base: String = ""
        let deferColor: Bool = filter.aiMode == 0 && !filter.isIdentity
        let proc: (IntArray, Int32, Int32) -> Void = (deferColor ? { (_: IntArray, _: Int32, _: Int32) -> Void in
        } : filter.processor())
        var bmp: Bitmap = try ses.finish({ (pct: Int32) -> Void in
            progress?(pct &* 72 / 100)
        }, { (b: IntArray, f: Int32, t: Int32) -> Void in
            proc(b, f, t)
        })
        let m: ShotMeta = ShotMeta(exposureNs: m0.exposureNs &* i2l(kmax(ses.used, 1)), iso: m0.iso, aperture: m0.aperture, focalMm: m0.focalMm, eq35: m0.eq35, zoom: m0.zoom, rotation: m0.rotation)
        progress?(74)
        let tN0: Int64 = SystemClock.elapsedRealtime()
        do {
            MultiFrame.denoiseChroma(bmp: bmp)
            MultiFrame.denoiseChroma(bmp: bmp)
            progress?(80)
            MultiFrame.denoiseLuma(bmp: bmp, strength: 1.35)
            progress?(86)
            LunaPipeline.denoiseShadows(bmp, 2.6)
        } catch {
        }
        let tN1: Int64 = SystemClock.elapsedRealtime()
        do {
            progress?(91)
            var r: Bitmap = MultiFrame.refine(src: bmp, amount: 0.9, thr: 14.0)
            if r !== bmp {
                bmp.recycle()
                bmp = r
            }
            r = MultiFrame.refine(src: bmp, amount: 0.7, thr: 16.0, kern: MultiFrame.K_FINE)
            if r !== bmp {
                bmp.recycle()
                bmp = r
            }
        } catch {
        }
        let tN2: Int64 = SystemClock.elapsedRealtime()
        if LunaPipeline.NIGHT_OUT_SCALE > 1.001 {
            do {
                let up: Bitmap = MultiFrame.upscale(src: bmp, outW: (i2f(bmp.width) * LunaPipeline.NIGHT_OUT_SCALE).roundToInt(), outH: (i2f(bmp.height) * LunaPipeline.NIGHT_OUT_SCALE).roundToInt())
                if up !== bmp {
                    bmp.recycle()
                    bmp = up
                    let r2: Bitmap = MultiFrame.refine(src: bmp, amount: 1.0, thr: 16.0)
                    if r2 !== bmp {
                        bmp.recycle()
                        bmp = r2
                    }
                }
            } catch {
            }
        }
        if filter.sharp > 0.0 {
            LunaPipeline.sharpen(bmp, filter.sharp * 0.4)
        }
        if deferColor {
            do {
                bmp = LunaPipeline.applyFinalColorOverlay(bmp, filter, shot.evStops, (shot.paletteSel ?? prefs.palette), false)
            } catch {
            }
        }
        progress?(96)
        bmp = FilmFx.apply(bmp, filter)
        if shot.starStop > 0 {
            do {
                bmp = StarburstEngine.applyToBitmap(bmp: bmp, stop: shot.starStop, iso: m.iso, exposureNs: m.exposureNs)
            } catch {
            }
        }
        return Developed(bitmap: bmp, meta: m, suffix: base, engine: "", note: nil, merged: false, rawUsed: false)
    }

    static func applyFinalColorOverlay(_ src: Bitmap, _ filter: XpanFilter, _ evStops: Float, _ palFallback: PaletteSel?, _ isRaw: Bool) -> Bitmap {
        if filter.aiMode != 0 {
            return src
        }
        guard let fn = filter.finalOverlayProcessor(evStops: evStops, paletteFallback: palFallback, isRaw: isRaw) else {
            return src
        }
        var bmp: Bitmap = src
        if !bmp.isMutable {
            let mb: Bitmap = bmp.copy(Bitmap.Config.ARGB_8888, true)
            bmp.recycle()
            bmp = mb
        }
        let w: Int32 = bmp.width
        let h: Int32 = bmp.height
        if w <= 0 || h <= 0 {
            return bmp
        }
        let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, 8)
        let maxSh: Int32 = kmin(768, h)
        let stripH: Int32 = (3000000 / w.coerceAtLeast(1)).coerceIn(kmin(64, maxSh), maxSh)
        let sBuf: IntArray = IntArray(w &* stripH)
        var sy: Int32 = 0
        while sy < h {
            let sh: Int32 = kmin(stripH, h &- sy)
            bmp.getPixels(sBuf, 0, w, 0, sy, w, sh)
            let tot: Int32 = w &* sh
            let chunk: Int32 = (tot &+ cores &- 1) / cores
            DspPool.parallelWorkers(cores, { (k: Int32) -> Void in
                let from: Int32 = k &* chunk
                let to: Int32 = kmin(tot, from &+ chunk)
                if from < to {
                    fn(sBuf, from, to)
                }
            })
            bmp.setPixels(sBuf, 0, w, 0, sy, w, sh)
            sy &+= sh
        }
        return bmp
    }

    static func denoiseShadows(_ bmp: Bitmap, _ strength: Float) {
        let w: Int32 = bmp.width
        let h: Int32 = bmp.height
        let strong: Bitmap = bmp.copy(Bitmap.Config.ARGB_8888, true)
        do {
            defer {
                strong.recycle()
            }
            do {
                MultiFrame.denoiseLuma(bmp: strong, strength: strength)
                let sh: Int32 = 32
                let strips: Int32 = (h &+ sh &- 1) / sh
                IntStream.range(0, strips).parallel().forEach({ (si: Int32) -> Void in
                    let y0: Int32 = si &* sh
                    let rows: Int32 = kmin(sh, h &- y0)
                    let a: IntArray = IntArray(w &* rows)
                    let b: IntArray = IntArray(w &* rows)
                    do {
                        let m2 = Monitor(bmp); m2.enter(); defer { m2.leave() }
                        bmp.getPixels(a, 0, w, 0, y0, w, rows)
                    }
                    strong.getPixels(b, 0, w, 0, y0, w, rows)
                    for i in a.indices {
                        let pa: Int32 = a[i]
                        let t3: Int32 = 299 &* ((pa &>> 16) & 255) &+ 587 &* ((pa &>> 8) & 255)
                        let l: Int32 = (t3 &+ 114 &* (pa & 255)) / 1000
                        if l >= 150 {
                            continue
                        }
                        let t: Float = (l <= 70 ? 1.0 : i2f(150 &- l) / 80.0)
                        let k: Int32 = f2i(t * t * (3.0 - 2.0 * t) * 256.0)
                        if k <= 0 {
                            continue
                        }
                        let pb: Int32 = b[i]
                        let t4: Int32 = ((pa &>> 16) & 255) &* (256 &- k) &+ ((pb &>> 16) & 255) &* k
                        let r: Int32 = ((t4) &>> 8)
                        let t5: Int32 = ((pa &>> 8) & 255) &* (256 &- k) &+ ((pb &>> 8) & 255) &* k
                        let g: Int32 = ((t5) &>> 8)
                        let bl: Int32 = (((pa & 255) &* (256 &- k) &+ (pb & 255) &* k) &>> 8)
                        a[i] = ((pa & -16777216) | (r &<< 16) | (g &<< 8) | bl)
                    }
                    do {
                        let m6 = Monitor(bmp); m6.enter(); defer { m6.leave() }
                        bmp.setPixels(a, 0, w, 0, y0, w, rows)
                    }
                })
            }
        }
    }

    static func sharpen(_ bmp: Bitmap, _ amount: Float) {
        let w: Int32 = bmp.width
        let h: Int32 = bmp.height
        if w < 3 || h < 3 || amount <= 0.0 {
            return
        }
        let sh: Int32 = 64
        let strips: Int32 = (h &+ sh &- 1) / sh
        let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, MultiFrame.coreCap)
        let nextStrip: AtomicInteger = AtomicInteger(0)
        let out: Bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        IntStream.range(0, cores).parallel().forEach({ (_: Int32) -> Void in
            let inp: IntArray = IntArray(w &* (sh &+ 2))
            let lum: IntArray = IntArray(w &* (sh &+ 2))
            let res: IntArray = IntArray(w &* sh)
            while true {
                let si: Int32 = nextStrip.getAndIncrement()
                if si >= strips {
                    break
                }
                let y0: Int32 = si &* sh
                let y1: Int32 = kmin(h, y0 &+ sh)
                let bh: Int32 = y1 &- y0
                let r0: Int32 = kmax(0, y0 &- 1)
                let r1: Int32 = kmin(h, y1 &+ 1)
                let nr: Int32 = r1 &- r0
                do {
                    let m7 = Monitor(bmp); m7.enter(); defer { m7.leave() }
                    bmp.getPixels(inp, 0, w, 0, r0, w, nr)
                }
                for i in Swift.stride(from: Int32(0), to: nr &* w, by: 1) {
                    lum[i] = MultiFrame.luma(inp[i])
                }
                for j in Swift.stride(from: Int32(0), to: bh, by: 1) {
                    let ry: Int32 = y0 &+ j &- r0
                    let ru: Int32 = kmax(0, ry &- 1) &* w
                    let rc: Int32 = ry &* w
                    let rd: Int32 = kmin(nr &- 1, ry &+ 1) &* w
                    let ro: Int32 = j &* w
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let xl: Int32 = (x > 0 ? x &- 1 : 0)
                        let xr: Int32 = (x < w &- 1 ? x &+ 1 : x)
                        let cur: Int32 = lum[rc &+ x]
                        let t8: Int32 = lum[ru &+ x] &+ lum[rd &+ x] &+ lum[rc &+ xl]
                        let t9: Int32 = 4 &* cur &- (t8 &+ lum[rc &+ xr])
                        let dl: Float = i2f(t9) * 0.25
                        let ad: Float = (dl < 0.0 ? (-dl) : dl)
                        let add: Float = amount * dl * (ad / (ad + 6.0))
                        let c: Int32 = inp[rc &+ x]
                        let rr: Int32 = f2i(i2f((c &>> 16) & 255) + add).coerceIn(0, 255)
                        let gg: Int32 = f2i(i2f((c &>> 8) & 255) + add).coerceIn(0, 255)
                        let bb: Int32 = f2i(i2f(c & 255) + add).coerceIn(0, 255)
                        res[ro &+ x] = ((c & -16777216) | (rr &<< 16) | (gg &<< 8) | bb)
                    }
                }
                do {
                    let m10 = Monitor(out); m10.enter(); defer { m10.leave() }
                    out.setPixels(res, 0, w, 0, y0, w, bh)
                }
            }
        })
        let all: IntArray = IntArray(w &* h)
        out.getPixels(all, 0, w, 0, 0, w, h)
        bmp.setPixels(all, 0, w, 0, 0, w, h)
        out.recycle()
    }

}

