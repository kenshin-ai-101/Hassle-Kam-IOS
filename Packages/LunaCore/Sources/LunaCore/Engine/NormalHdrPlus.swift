// 由参考项目 NormalHdrPlus.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

enum NormalHdrPlus {
    /// 启动时一次算好的查找表。
    final class Tables {
        let WIN2D: FloatArray = FloatArray(NormalHdrPlus.TILE &* NormalHdrPlus.TILE)
        let SQRT_WIN2D: FloatArray = FloatArray(NormalHdrPlus.TILE &* NormalHdrPlus.TILE)
        let FREQ_BOOST: FloatArray = FloatArray(NormalHdrPlus.TILE &* NormalHdrPlus.TILE)
        init() {
            let w1: FloatArray = FloatArray(NormalHdrPlus.TILE, { (x: Int32) -> Float in
                return d2f(0.5 - 0.5 * kcos(2.0 * Double.pi * (i2d(x) + 0.5) / i2d(NormalHdrPlus.TILE))).coerceAtLeast(1e-4)
            })
            for y in Swift.stride(from: Int32(0), to: NormalHdrPlus.TILE, by: 1) {
                for x in Swift.stride(from: Int32(0), to: NormalHdrPlus.TILE, by: 1) {
                    let w: Float = w1[y] * w1[x]
                    self.WIN2D[y &* NormalHdrPlus.TILE &+ x] = w
                    self.SQRT_WIN2D[y &* NormalHdrPlus.TILE &+ x] = ksqrt(w)
                    let freq: Float = ksqrt(i2f(y &* y &+ x &* x)) / (i2f(NormalHdrPlus.TILE) * 1.4142135)
                    self.FREQ_BOOST[y &* NormalHdrPlus.TILE &+ x] = (y == 0 && x == 0 ? 0.55 : 0.85 + 0.60 * freq)
                }
            }
        }
    }
    static let tables = Tables()
    static let WIN2D: FloatArray = tables.WIN2D
    static let SQRT_WIN2D: FloatArray = tables.SQRT_WIN2D
    static let FREQ_BOOST: FloatArray = tables.FREQ_BOOST
    static let TILE: Int32 = 8
    static let STEP: Int32 = 4
    static let ALIGN_STEP: Int32 = 32
    static let C1: Float = 0.49039264
    static let C2: Float = 0.46193977
    static let C3: Float = 0.41573481
    static let C5: Float = 0.27778512
    static let C6: Float = 0.19134172
    static let C7: Float = 0.09754516
    static let IS8: Float = 0.35355339
    static let COLOR_AT: KArray<IntArray> = KArray<IntArray>([IntArray([0, 1, 2, 3]), IntArray([1, 0, 3, 2]), IntArray([2, 3, 0, 1]), IntArray([3, 2, 1, 0])])
    static let OETF: FloatArray = DspPool.LIN_TO_SRGB_4096
    static let INV_OETF: FloatArray = DspPool.SRGB_TO_LIN_256
    final class Timings {
        var rawLoadMs: Int64
        var alignMs: Int64
        var wienerMergeMs: Int64
        var demosaicCcmMs: Int64
        var fusionTonemapMs: Int64
        init(rawLoadMs: Int64 = 0, alignMs: Int64 = 0, wienerMergeMs: Int64 = 0, demosaicCcmMs: Int64 = 0, fusionTonemapMs: Int64 = 0) {
            self.rawLoadMs = rawLoadMs
            self.alignMs = alignMs
            self.wienerMergeMs = wienerMergeMs
            self.demosaicCcmMs = demosaicCcmMs
            self.fusionTonemapMs = fusionTonemapMs
        }
    }

    final class Result {
        let bitmap: Bitmap
        let usedFrames: Int32
        let timings: NormalHdrPlus.Timings
        init(bitmap: Bitmap, usedFrames: Int32, timings: NormalHdrPlus.Timings) {
            self.bitmap = bitmap
            self.usedFrames = usedFrames
            self.timings = timings
        }
    }

    final class NoiseModel {
        let readVar: Float
        let shotSlope: Float
        init(readVar: Float, shotSlope: Float) {
            self.readVar = readVar
            self.shotSlope = shotSlope
        }
        func variance(_ y: Float) -> Float {
            return self.readVar + self.shotSlope * kmax(0.0, y)
        }
    }

    final class ColorLock {
        let wbR: Float
        let wbG: Float
        let wbB: Float
        let lut: FloatArray
        let cbGain: Float
        let crGain: Float
        let cbBias: Float
        let crBias: Float
        let ltmGain: FloatArray
        let ltmW: Int32
        let ltmH: Int32
        let needClipRecovery: Bool
        init(wbR: Float, wbG: Float, wbB: Float, lut: FloatArray, cbGain: Float, crGain: Float, cbBias: Float, crBias: Float, ltmGain: FloatArray, ltmW: Int32, ltmH: Int32, needClipRecovery: Bool) {
            self.wbR = wbR
            self.wbG = wbG
            self.wbB = wbB
            self.lut = lut
            self.cbGain = cbGain
            self.crGain = crGain
            self.cbBias = cbBias
            self.crBias = crBias
            self.ltmGain = ltmGain
            self.ltmW = ltmW
            self.ltmH = ltmH
            self.needClipRecovery = needClipRecovery
        }
    }

    static func ss(_ e0: Float, _ e1: Float, _ x: Float) -> Float {
        var t: Float = (x - e0) / (e1 - e0)
        if t < 0.0 {
            t = 0.0
        } else if t > 1.0 {
            t = 1.0
        }
        return t * t * (3.0 - 2.0 * t)
    }

    static func process(input: RawHq.Input, refJpeg: File, bw: Int32, bh: Int32, region: Rect, iso: Int32, zoom: Float, progress: ((Int32) -> Void)? = nil) throws -> NormalHdrPlus.Result {
        let timings: NormalHdrPlus.Timings = NormalHdrPlus.Timings()
        let m: RawHq.Meta = input.meta
        let sx: Float = input.w.toFloat() / i2f(bw)
        let sy: Float = input.h.toFloat() / i2f(bh)
        if kabs(sx - sy) > 0.03 * sx {
            throw LunaError("RAW aspect mismatch")
        }
        let x0: Int32 = (f2i(i2f(region.left) * sx) & -2)
        let y0: Int32 = (f2i(i2f(region.top) * sy) & -2)
        var cw: Int32 = (f2i(i2f(region.width()) * sx) / 2) &* 2
        var ch: Int32 = (f2i(i2f(region.height()) * sy) / 2) &* 2
        if x0 &+ cw > input.w {
            cw = ((input.w &- x0) / 2) &* 2
        }
        if y0 &+ ch > input.h {
            ch = ((input.h &- y0) / 2) &* 2
        }
        if cw < 64 || ch < 64 {
            throw LunaError("RAW crop too small")
        }
        let hw: Int32 = ushr(cw, 1)
        let hh: Int32 = ushr(ch, 1)
        let colorAt: IntArray = NormalHdrPlus.COLOR_AT[m.cfa]
        let hasShasta: Bool = input.shastaEvDelta < -0.15 && input.files.size >= 2
        let baseCount: Int32 = (hasShasta ? input.files.size &- 1 : input.files.size)
        let baseFiles: KList<File> = input.files.subList(0, baseCount)
        let shastaFile: File? = (hasShasta ? input.files[baseCount] : nil)
        let tLoad0: Int64 = System.nanoTime()
        let refIdx: Int32 = NormalHdrPlus.pickSharpestRefIndex(baseFiles, input.w, input.h, x0, y0, cw, ch, colorAt)
        let refPlanes: KArray<FloatArray> = try NormalHdrPlus.loadAndPreprocessBayer(f: baseFiles[refIdx], rw: input.w, rh: input.h, x0: x0, y0: y0, hw: hw, hh: hh, m: m, colorAt: colorAt)
        let noise: NormalHdrPlus.NoiseModel = NormalHdrPlus.estimateBayerNoiseModel(refPlanes, hw, hh, colorAt, iso)
        timings.rawLoadMs &+= (System.nanoTime() &- tLoad0) / 1000000
        progress?(16)
        let txCount: Int32 = kmax(1, (hw &- NormalHdrPlus.TILE &+ NormalHdrPlus.STEP &- 1) / NormalHdrPlus.STEP &+ 1)
        let tyCount: Int32 = kmax(1, (hh &- NormalHdrPlus.TILE &+ NormalHdrPlus.STEP &- 1) / NormalHdrPlus.STEP &+ 1)
        let axCount: Int32 = kmax(1, (hw &- NormalHdrPlus.ALIGN_STEP &+ NormalHdrPlus.ALIGN_STEP &- 1) / NormalHdrPlus.ALIGN_STEP &+ 1)
        let ayCount: Int32 = kmax(1, (hh &- NormalHdrPlus.ALIGN_STEP &+ NormalHdrPlus.ALIGN_STEP &- 1) / NormalHdrPlus.ALIGN_STEP &+ 1)
        let refPyr: NormalHdrPlus.Pyramid4 = NormalHdrPlus.buildPyramid4(planes: refPlanes, hw: hw, hh: hh, colorAt: colorAt)
        let accPlanes: KArray<FloatArray> = KArray<FloatArray>(4, { (_: Int32) -> FloatArray in
            return FloatArray(hw &* hh)
        })
        let wSum: FloatArray = FloatArray(hw &* hh)
        let nWorkers: Int32 = DspPool.maxWorkers
        let scratchPool: KArray<NormalHdrPlus.DctScratch> = KArray<NormalHdrPlus.DctScratch>(nWorkers, { (_: Int32) -> NormalHdrPlus.DctScratch in
            return NormalHdrPlus.DctScratch()
        })
        let useSabre: Bool = zoom >= 1.25
        var mergedCount: Int32 = 1
        var altScratch: KArray<FloatArray>? = nil
        var refToJpegDx: IntArray? = nil
        var refToJpegDy: IntArray? = nil
        var refToJpegValid: BooleanArray? = nil
        for p in Swift.stride(from: Int32(0), to: 4, by: 1) {
            System.arraycopy(refPlanes[p], 0, accPlanes[p], 0, hw &* hh)
        }
        Arrays.fill(wSum, 1.0)
        let altIndices: KList<Int32> = (Swift.stride(from: Int32(0), to: baseCount, by: 1)).filter({ (it: Int32) -> Bool in
            return it != refIdx
        })
        for d_ in altIndices.withIndex() {
            let stepIdx = d_.first
            let fi = d_.second
            let f: File = baseFiles[fi]
            let tL: Int64 = System.nanoTime()
            let altPlanes: KArray<FloatArray> = try NormalHdrPlus.loadAndPreprocessBayer(f: f, rw: input.w, rh: input.h, x0: x0, y0: y0, hw: hw, hh: hh, m: m, colorAt: colorAt, reuse: altScratch)
            altScratch = altPlanes
            do {
                _ = f.delete()
            } catch {
            }
            timings.rawLoadMs &+= (System.nanoTime() &- tL) / 1000000
            let tA: Int64 = System.nanoTime()
            let altPyr: NormalHdrPlus.Pyramid4 = NormalHdrPlus.buildPyramid4(planes: altPlanes, hw: hw, hh: hh, colorAt: colorAt)
            let dxGrid: IntArray = IntArray(axCount &* ayCount)
            let dyGrid: IntArray = IntArray(axCount &* ayCount)
            let subXGrid: FloatArray? = (useSabre ? FloatArray(axCount &* ayCount) : nil)
            let subYGrid: FloatArray? = (useSabre ? FloatArray(axCount &* ayCount) : nil)
            let validGrid: BooleanArray = BooleanArray(axCount &* ayCount)
            NormalHdrPlus.alignTilesPyramid4(refPyr, altPyr, hw, hh, axCount, ayCount, dxGrid, dyGrid, subXGrid, subYGrid, validGrid)
            NormalHdrPlus.medianFilter3x3(dxGrid, dyGrid, axCount, ayCount)
            if fi == 0 {
                refToJpegDx = dxGrid
                refToJpegDy = dyGrid
                refToJpegValid = validGrid
            }
            timings.alignMs &+= (System.nanoTime() &- tA) / 1000000
            let tM: Int64 = System.nanoTime()
            NormalHdrPlus.accumulateFrameWienerDct(refPlanes, altPlanes, accPlanes, wSum, hw, hh, txCount, tyCount, axCount, ayCount, dxGrid, dyGrid, subXGrid, subYGrid, validGrid, noise, scratchPool, useSabre)
            mergedCount &+= 1
            timings.wienerMergeMs &+= (System.nanoTime() &- tM) / 1000000
            progress?(16 &+ (stepIdx &+ 1) &* 32 / kmax(1, altIndices.size))
        }
        let tNorm0: Int64 = System.nanoTime()
        NormalHdrPlus.normalizeAccumulated(accPlanes, wSum, hw, hh)
        if mergedCount >= 2 && iso >= 800 {
            NormalHdrPlus.postMergeSpatialWiener(accPlanes, hw, hh, noise, mergedCount)
        }
        timings.wienerMergeMs &+= (System.nanoTime() &- tNorm0) / 1000000
        let refBmp: Bitmap = try NormalHdrPlus.decodeRefJpegQuarter(refJpeg, region)
        do {
            defer {
                refBmp.recycle()
            }
            do {
                if shastaFile != nil && shastaFile!.exists() {
                    if hasShasta {
                        let tSL: Int64 = System.nanoTime()
                        do {
                            let shortPlanes: KArray<FloatArray> = try NormalHdrPlus.loadAndPreprocessBayer(f: shastaFile!, rw: input.w, rh: input.h, x0: x0, y0: y0, hw: hw, hh: hh, m: m, colorAt: colorAt, reuse: altScratch)
                            do {
                                _ = shastaFile!.delete()
                            } catch {
                            }
                            let expScale: Float = Double(2.0).pow((-input.shastaEvDelta).toDouble()).toFloat().coerceIn(1.2, 8.0)
                            let shortPyr: NormalHdrPlus.Pyramid4 = NormalHdrPlus.buildPyramid4(planes: shortPlanes, hw: hw, hh: hh, colorAt: colorAt, scale: expScale)
                            let dxGrid: IntArray = IntArray(axCount &* ayCount)
                            let dyGrid: IntArray = IntArray(axCount &* ayCount)
                            let validGrid: BooleanArray = BooleanArray(axCount &* ayCount)
                            NormalHdrPlus.alignTilesPyramid4(refPyr, shortPyr, hw, hh, axCount, ayCount, dxGrid, dyGrid, nil, nil, validGrid)
                            NormalHdrPlus.medianFilter3x3(dxGrid, dyGrid, axCount, ayCount)
                            NormalHdrPlus.blendShastaHighlights(accPlanes, shortPlanes, hw, hh, axCount, ayCount, dxGrid, dyGrid, validGrid, expScale)
                        } catch {
                            do {
                                _ = shastaFile!.delete()
                            } catch {
                            }
                        }
                        timings.wienerMergeMs &+= (System.nanoTime() &- tSL) / 1000000
                    } else {
                        do {
                            _ = shastaFile!.delete()
                        } catch {
                        }
                    }
                }
                do {
                    _ = baseFiles[refIdx].delete()
                } catch {
                }
                progress?(54)
                let tDem0: Int64 = System.nanoTime()
                let rawPreMax: ByteArray = ByteArray(hw &* hh)
                let p0A: FloatArray = accPlanes[0]
                let p1A: FloatArray = accPlanes[1]
                let p2A: FloatArray = accPlanes[2]
                let p3A: FloatArray = accPlanes[3]
                let clipCounter: AtomicInteger = AtomicInteger(0)
                DspPool.parallelRange(count: hh, body: { (hy0: Int32, hy1: Int32, _: Int32) -> Void in
                    var localClip: Int32 = 0
                    for hy in Swift.stride(from: hy0, to: hy1, by: 1) {
                        let ro: Int32 = hy &* hw
                        for hx in Swift.stride(from: Int32(0), to: hw, by: 1) {
                            let i: Int32 = ro &+ hx
                            let mx: Float = kmax(kmax(p0A[i], p1A[i]), kmax(p2A[i], p3A[i]))
                            if mx >= 0.90 {
                                localClip &+= 1
                            }
                            rawPreMax[i] = f2i(mx.coerceIn(0.0, 1.0) * 255.0 + 0.5).toByte()
                        }
                    }
                    if localClip > 0 {
                        _ = clipCounter.addAndGet(localClip)
                    }
                })
                let rawClippedEnough: Bool = !hasShasta && clipCounter.get() >= kmax(64, (hw &* hh) / 400)
                let linR: FloatArray = FloatArray(cw &* ch)
                let linG: FloatArray = FloatArray(cw &* ch)
                let linB: FloatArray = FloatArray(cw &* ch)
                NormalHdrPlus.demosaicAndCcmLinear(accPlanes, rawPreMax, hw, hh, cw, ch, x0, y0, input.w, input.h, m, colorAt, linR, linG, linB)
                let colorLock: NormalHdrPlus.ColorLock = NormalHdrPlus.calibrateLiveViewColorLock(linR, linG, linB, rawPreMax, hw, hh, cw, ch, refBmp, rawClippedEnough)
                timings.demosaicCcmMs = (System.nanoTime() &- tDem0) / 1000000
                progress?(72)
                let refFullPx: IntArray? = (colorLock.needClipRecovery ? NormalHdrPlus.decodeRefJpegFull(refJpeg, region, cw, ch) : nil)
                let tFus0: Int64 = System.nanoTime()
                let outBmp: Bitmap = NormalHdrPlus.finishLinearWithFusionAndColorLock(linR, linG, linB, rawPreMax, hw, cw, ch, colorLock, iso, hasShasta, refFullPx, refToJpegDx, refToJpegDy, refToJpegValid, axCount, ayCount)
                timings.fusionTonemapMs = (System.nanoTime() &- tFus0) / 1000000
                progress?(96)
                return NormalHdrPlus.Result(bitmap: outBmp, usedFrames: mergedCount, timings: timings)
            }
        }
    }

    static func pickSharpestRefIndex(_ files: KList<File>, _ rw: Int32, _ rh: Int32, _ x0: Int32, _ y0: Int32, _ cw: Int32, _ ch: Int32, _ colorAt: IntArray) -> Int32 {
        if files.size <= 1 {
            return 0
        }
        let checkN: Int32 = kmin(files.size, 3)
        let gPos: Int32 = colorAt.indexOfFirst({ (it: Int32) -> Bool in
            return it == 1
        }).coerceAtLeast(0)
        let gOy: Int32 = ushr(gPos, 1)
        let gOx: Int32 = (gPos & 1)
        let cx0: Int32 = ((x0 &+ cw / 4) & -2)
        let cy0: Int32 = ((y0 &+ ch / 4) & -2)
        let sw: Int32 = (kmin(cw / 2, 1024) & -2)
        let sh: Int32 = (kmin(ch / 2, 768) & -2)
        if sw < 32 || sh < 32 {
            return 0
        }
        var bestIdx: Int32 = 0
        var bestScore: Double = -1.0
        let rowA: ShortArray = ShortArray(sw)
        let rowB: ShortArray = ShortArray(sw)
        for i in Swift.stride(from: Int32(0), to: checkN, by: 1) {
            let f: File = files[i]
            if !f.exists() {
                continue
            }
            var score: Double = 0.0
            do {
                try RandomAccessFile(f, "r").use({ (raf: RandomAccessFile) -> Void in
                    let bb: RandomAccessFile = raf
                    let sb: ShortBuffer = raf.shorts()
                    var y: Int32 = 0
                    while y < sh &- 2 {
                        let gy0: Int32 = (cy0 &+ y &+ gOy).coerceIn(0, rh &- 1)
                        let gy1: Int32 = (cy0 &+ y &+ 2 &+ gOy).coerceIn(0, rh &- 1)
                        _ = sb.position(gy0 &* rw &+ cx0)
                        _ = sb.get(rowA, 0, sw)
                        _ = sb.position(gy1 &* rw &+ cx0)
                        _ = sb.get(rowB, 0, sw)
                        var x: Int32 = gOx
                        while x < sw &- 2 {
                            let c0: Int32 = (rowA[x].toInt() & 0xFFFF)
                            let cr: Int32 = (rowA[x &+ 2].toInt() & 0xFFFF)
                            let cd: Int32 = (rowB[x].toInt() & 0xFFFF)
                            score += i2d(kabs(cr &- c0) &+ kabs(cd &- c0))
                            x &+= 8
                        }
                        y &+= 8
                    }
                })
            } catch {
                score = -1.0
            }
            if score > bestScore {
                bestScore = score
                bestIdx = i
            }
        }
        return bestIdx
    }

    static func loadAndPreprocessBayer(f: File, rw: Int32, rh: Int32, x0: Int32, y0: Int32, hw: Int32, hh: Int32, m: RawHq.Meta, colorAt: IntArray, reuse: KArray<FloatArray>? = nil) throws -> KArray<FloatArray> {
        let planes: KArray<FloatArray> = (reuse != nil && reuse!.size == 4 && reuse![0].size == hw &* hh ? reuse! : KArray<FloatArray>(4, { (_: Int32) -> FloatArray in
            return FloatArray(hw &* hh)
        }))
        let inv: FloatArray = FloatArray(4, { (pos: Int32) -> Float in
            return 1.0 / kmax(1.0, i2f(m.white) - m.black[pos])
        })
        let bl: FloatArray = m.black
        let cw: Int32 = (hw &<< 1)
        try RandomAccessFile(f, "r").use({ (raf: RandomAccessFile) -> Void in
            let bb: RandomAccessFile = raf
            let sbMaster: ShortBuffer = raf.shorts()
            DspPool.parallelRange(count: hh, body: { (hy0: Int32, hy1: Int32, _: Int32) -> Void in
                let sb: ShortBuffer = sbMaster.duplicate()
                let row0: ShortArray = ShortArray(cw)
                let row1: ShortArray = ShortArray(cw)
                let p0: FloatArray = planes[0]
                let p1: FloatArray = planes[1]
                let p2: FloatArray = planes[2]
                let p3: FloatArray = planes[3]
                let bl0: Float = bl[0]
                let bl1: Float = bl[1]
                let bl2: Float = bl[2]
                let bl3: Float = bl[3]
                let inv0: Float = inv[0]
                let inv1: Float = inv[1]
                let inv2: Float = inv[2]
                let inv3: Float = inv[3]
                for hy in Swift.stride(from: hy0, to: hy1, by: 1) {
                    let gy: Int32 = y0 &+ (hy &<< 1)
                    _ = sb.position(gy &* rw &+ x0)
                    _ = sb.get(row0, 0, cw)
                    _ = sb.position((gy &+ 1) &* rw &+ x0)
                    _ = sb.get(row1, 0, cw)
                    let dstRo: Int32 = hy &* hw
                    for hx in Swift.stride(from: Int32(0), to: hw, by: 1) {
                        let rx: Int32 = (hx &<< 1)
                        let v0: Float = (i2f(row0[rx].toInt() & 0xFFFF) - bl0) * inv0
                        let v1: Float = (i2f(row0[rx &+ 1].toInt() & 0xFFFF) - bl1) * inv1
                        let v2: Float = (i2f(row1[rx].toInt() & 0xFFFF) - bl2) * inv2
                        let v3: Float = (i2f(row1[rx &+ 1].toInt() & 0xFFFF) - bl3) * inv3
                        p0[dstRo &+ hx] = (v0 < -0.15 ? -0.15 : v0)
                        p1[dstRo &+ hx] = (v1 < -0.15 ? -0.15 : v1)
                        p2[dstRo &+ hx] = (v2 < -0.15 ? -0.15 : v2)
                        p3[dstRo &+ hx] = (v3 < -0.15 ? -0.15 : v3)
                    }
                }
            })
        })
        NormalHdrPlus.fixBadPixels4Phase(planes, hw, hh)
        NormalHdrPlus.balanceBayerGreenSplit(planes, hw, hh, colorAt)
        return planes
    }

    static func fixBadPixels4Phase(_ planes: KArray<FloatArray>, _ hw: Int32, _ hh: Int32) {
        if hw < 4 || hh < 4 {
            return
        }
        DspPool.parallelRange(count: hh &- 2, body: { (r0: Int32, r1: Int32, _: Int32) -> Void in
            for p in Swift.stride(from: Int32(0), to: 4, by: 1) {
                let a: FloatArray = planes[p]
                for ry in Swift.stride(from: r0, to: r1, by: 1) {
                    let y: Int32 = ry &+ 1
                    let ro: Int32 = y &* hw
                    let ru: Int32 = ro &- hw
                    let rd: Int32 = ro &+ hw
                    for x in Swift.stride(from: Int32(1), to: hw &- 1, by: 1) {
                        let i: Int32 = ro &+ x
                        let c: Float = a[i]
                        let l: Float = a[i &- 1]
                        let r: Float = a[i &+ 1]
                        let u: Float = a[ru &+ x]
                        let d: Float = a[rd &+ x]
                        let mx: Float = kmax(kmax(l, r), kmax(u, d))
                        let mn: Float = kmin(kmin(l, r), kmin(u, d))
                        let span: Float = mx - mn
                        let hotThr: Float = kmax(0.018, 0.25 * mx + 0.55 * span)
                        let deadThr: Float = kmax(0.015, 0.22 * mn + 0.45 * span)
                        if c > mx + hotThr || c < mn - deadThr {
                            a[i] = (l + r + u + d) * 0.25
                        }
                    }
                }
            }
        })
    }

    static func balanceBayerGreenSplit(_ planes: KArray<FloatArray>, _ hw: Int32, _ hh: Int32, _ colorAt: IntArray) {
        let grPos: Int32 = colorAt.indexOfFirst({ (it: Int32) -> Bool in
            return it == 1
        })
        let gbPos: Int32 = colorAt.indexOfFirst({ (it: Int32) -> Bool in
            return it == 2
        })
        if grPos < 0 || gbPos < 0 {
            return
        }
        let gr: FloatArray = planes[grPos]
        let gb: FloatArray = planes[gbPos]
        var sumGr: Double = 0.0
        var sumGb: Double = 0.0
        var cnt: Int32 = 0
        var y: Int32 = 2
        while y < hh &- 2 {
            let ro: Int32 = y &* hw
            var x: Int32 = 2
            while x < hw &- 2 {
                let a: Float = gr[ro &+ x]
                let b: Float = gb[ro &+ x]
                if (a >= 0.03 && a <= 0.82) && (b >= 0.03 && b <= 0.82) && kabs(a - b) < 0.08 * kmax(a, 0.05) {
                    sumGr += f2d(a)
                    sumGb += f2d(b)
                    cnt &+= 1
                }
                x &+= 4
            }
            y &+= 4
        }
        if cnt < 64 || sumGr <= 0.1 || sumGb <= 0.1 {
            return
        }
        let ratio: Float = d2f(sumGr / sumGb).coerceIn(0.92, 1.08)
        if kabs(ratio - 1.0) < 0.0025 {
            return
        }
        let kGr: Float = ksqrt(1.0 / ratio)
        let kGb: Float = ksqrt(ratio)
        DspPool.parallelRange(count: hh, body: { (hy0: Int32, hy1: Int32, _: Int32) -> Void in
            let from: Int32 = hy0 &* hw
            let to: Int32 = hy1 &* hw
            for i in Swift.stride(from: from, to: to, by: 1) {
                gr[i] *= kGr
                gb[i] *= kGb
            }
        })
    }

    static func estimateBayerNoiseModel(_ planes: KArray<FloatArray>, _ hw: Int32, _ hh: Int32, _ colorAt: IntArray, _ iso: Int32) -> NormalHdrPlus.NoiseModel {
        let gPos: Int32 = colorAt.indexOfFirst({ (it: Int32) -> Bool in
            return it == 1
        }).coerceAtLeast(0)
        let g: FloatArray = planes[gPos]
        let bins: Int32 = 256
        let histLo: IntArray = IntArray(bins)
        let histMid: IntArray = IntArray(bins)
        var cntLo: Int64 = 0
        var sumYLo: Double = 0.0
        var cntMid: Int64 = 0
        var sumYMid: Double = 0.0
        let scaleBin: Float = 2000.0
        var y: Int32 = 2
        while y < hh &- 2 {
            let ro: Int32 = y &* hw
            var x: Int32 = 2
            while x < hw &- 2 {
                let c: Float = g[ro &+ x]
                if (c >= 0.004 && c <= 0.60) {
                    let t1: Float = 4.0 * c - g[ro &+ x &- 1] - g[ro &+ x &+ 1]
                    let t2: Float = t1 - g[ro &- hw &+ x] - g[ro &+ hw &+ x]
                    let lap: Float = kabs(t2) * 0.2236068
                    let b: Int32 = f2i(lap * scaleBin).coerceIn(0, bins &- 1)
                    if c < 0.12 {
                        histLo[b] &+= 1
                        sumYLo += f2d(c)
                        cntLo &+= 1
                    } else {
                        histMid[b] &+= 1
                        sumYMid += f2d(c)
                        cntMid &+= 1
                    }
                }
                x &+= 3
            }
            y &+= 3
        }
        func madSigma(_ h: IntArray, _ total: Int64, _ fallback: Float) -> Float {
            if total < 64 {
                return fallback
            }
            let half: Int64 = total / 2
            var acc: Int64 = 0
            for i in Swift.stride(from: Int32(0), to: bins, by: 1) {
                acc &+= i2l(h[i])
                if acc >= half {
                    return ((i2f(i) + 0.5) / scaleBin) / 0.6745
                }
            }
            return fallback
        }
        let isoF: Float = iso.coerceIn(50, 6400).toFloat()
        let priorRead: Float = (0.0008 + 0.000018 * isoF).coerceIn(0.001, 0.045)
        let priorShot: Float = (0.000012 * (isoF / 100.0)).coerceIn(0.000008, 0.0045)
        let sigLo: Float = madSigma(histLo, cntLo, priorRead).coerceIn(0.0008, 0.06)
        let sigMid: Float = madSigma(histMid, cntMid, ksqrt(priorRead * priorRead + priorShot * 0.25)).coerceIn(sigLo, 0.09)
        let yLo: Float = (cntLo > 0 ? d2f(sumYLo / l2d(cntLo)) : 0.05)
        let yMid: Float = (cntMid > 0 ? d2f(sumYMid / l2d(cntMid)) : 0.25)
        let vLo: Float = sigLo * sigLo
        let vMid: Float = sigMid * sigMid
        let slopeEst: Float = (yMid > yLo + 0.05 ? ((vMid - vLo) / (yMid - yLo)).coerceIn(priorShot * 0.35, priorShot * 3.5) : priorShot)
        let readEst: Float = (vLo - slopeEst * yLo).coerceIn(priorRead * priorRead * 0.25, priorRead * priorRead * 4.0)
        return NormalHdrPlus.NoiseModel(readVar: readEst, shotSlope: slopeEst)
    }

    final class Pyramid4 {
        let l0: FloatArray
        let w0: Int32
        let h0: Int32
        let l1: FloatArray
        let w1: Int32
        let h1: Int32
        let l2: FloatArray
        let w2: Int32
        let h2: Int32
        let l3: FloatArray
        let w3: Int32
        let h3: Int32
        init(l0: FloatArray, w0: Int32, h0: Int32, l1: FloatArray, w1: Int32, h1: Int32, l2: FloatArray, w2: Int32, h2: Int32, l3: FloatArray, w3: Int32, h3: Int32) {
            self.l0 = l0
            self.w0 = w0
            self.h0 = h0
            self.l1 = l1
            self.w1 = w1
            self.h1 = h1
            self.l2 = l2
            self.w2 = w2
            self.h2 = h2
            self.l3 = l3
            self.w3 = w3
            self.h3 = h3
        }
    }

    static func downsample2x(_ src: FloatArray, _ w: Int32, _ h: Int32) -> KTriple<FloatArray, Int32, Int32> {
        let nw: Int32 = kmax(4, ushr(w, 1))
        let nh: Int32 = kmax(4, ushr(h, 1))
        let dst: FloatArray = FloatArray(nw &* nh)
        DspPool.parallelRange(count: nh, body: { (y0: Int32, y1: Int32, _: Int32) -> Void in
            for y in Swift.stride(from: y0, to: y1, by: 1) {
                let sy0: Int32 = kmin(h &- 1, (y &<< 1)) &* w
                let sy1: Int32 = kmin(h &- 1, (y &<< 1) &+ 1) &* w
                let dro: Int32 = y &* nw
                for x in Swift.stride(from: Int32(0), to: nw, by: 1) {
                    let sx0: Int32 = kmin(w &- 1, (x &<< 1))
                    let sx1: Int32 = kmin(w &- 1, sx0 &+ 1)
                    let t3: Float = src[sy0 &+ sx0] + src[sy0 &+ sx1] + src[sy1 &+ sx0]
                    dst[dro &+ x] = (t3 + src[sy1 &+ sx1]) * 0.25
                }
            }
        })
        return KTriple<FloatArray, Int32, Int32>(dst, nw, nh)
    }

    static func buildPyramid4(planes: KArray<FloatArray>, hw: Int32, hh: Int32, colorAt: IntArray, scale: Float = 1.0) -> NormalHdrPlus.Pyramid4 {
        let grPos: Int32 = colorAt.indexOfFirst({ (it: Int32) -> Bool in
            return it == 1
        }).coerceAtLeast(0)
        let gbPos: Int32 = colorAt.indexOfFirst({ (it: Int32) -> Bool in
            return it == 2
        }).coerceAtLeast(0)
        let gr: FloatArray = planes[grPos]
        let gb: FloatArray = planes[gbPos]
        let l0: FloatArray = FloatArray(hw &* hh)
        DspPool.parallelRange(count: hh, body: { (y0: Int32, y1: Int32, _: Int32) -> Void in
            let from: Int32 = y0 &* hw
            let to: Int32 = y1 &* hw
            for i in Swift.stride(from: from, to: to, by: 1) {
                let v: Float = (gr[i] + gb[i]) * 0.5 * scale
                l0[i] = (v > 1.2 ? 1.2 : v)
            }
        })
        let d4: KTriple<FloatArray, Int32, Int32> = NormalHdrPlus.downsample2x(l0, hw, hh)
        let l1: FloatArray = d4.first
        let w1: Int32 = d4.second
        let h1: Int32 = d4.third
        let d5: KTriple<FloatArray, Int32, Int32> = NormalHdrPlus.downsample2x(l1, w1, h1)
        let l2: FloatArray = d5.first
        let w2: Int32 = d5.second
        let h2: Int32 = d5.third
        let d6: KTriple<FloatArray, Int32, Int32> = NormalHdrPlus.downsample2x(l2, w2, h2)
        let l3: FloatArray = d6.first
        let w3: Int32 = d6.second
        let h3: Int32 = d6.third
        return NormalHdrPlus.Pyramid4(l0: l0, w0: hw, h0: hh, l1: l1, w1: w1, h1: h1, l2: l2, w2: w2, h2: h2, l3: l3, w3: w3, h3: h3)
    }

    static func alignTilesPyramid4(_ ref: NormalHdrPlus.Pyramid4, _ alt: NormalHdrPlus.Pyramid4, _ hw: Int32, _ hh: Int32, _ txCount: Int32, _ tyCount: Int32, _ dxOut: IntArray, _ dyOut: IntArray, _ subXOut: FloatArray?, _ subYOut: FloatArray?, _ validOut: BooleanArray) {
        let totalTiles: Int32 = txCount &* tyCount
        DspPool.parallelRange(count: totalTiles, body: { (from: Int32, to: Int32, _: Int32) -> Void in
            for ti in Swift.stride(from: from, to: to, by: 1) {
                let ty: Int32 = ti / txCount
                let tx: Int32 = ti &- ty &* txCount
                let bx0: Int32 = kmin(kmax(0, hw &- NormalHdrPlus.ALIGN_STEP), tx &* NormalHdrPlus.ALIGN_STEP)
                let by0: Int32 = kmin(kmax(0, hh &- NormalHdrPlus.ALIGN_STEP), ty &* NormalHdrPlus.ALIGN_STEP)
                var dx: Int32 = 0
                var dy: Int32 = 0
                do {
                    let r3: IntArray = NormalHdrPlus.searchL1(ref.l3, alt.l3, ref.w3, ref.h3, ushr(bx0, 3), ushr(by0, 3), 4, 0, 0, 4)
                    dx = (r3[0] &<< 1)
                    dy = (r3[1] &<< 1)
                }
                do {
                    let r2: IntArray = NormalHdrPlus.searchL1(ref.l2, alt.l2, ref.w2, ref.h2, ushr(bx0, 2), ushr(by0, 2), 8, dx, dy, 2)
                    dx = (r2[0] &<< 1)
                    dy = (r2[1] &<< 1)
                }
                do {
                    let r1: IntArray = NormalHdrPlus.searchL1(ref.l1, alt.l1, ref.w1, ref.h1, ushr(bx0, 1), ushr(by0, 1), 16, dx, dy, 2)
                    dx = (r1[0] &<< 1)
                    dy = (r1[1] &<< 1)
                }
                var bestDx: Int32 = dx
                var bestDy: Int32 = dy
                var bestSad: Float = Float.greatestFiniteMagnitude
                var sadL: Float = 0.0
                var sadR: Float = 0.0
                var sadU: Float = 0.0
                var sadD: Float = 0.0
                let sads: FloatArray? = (subXOut != nil ? FloatArray(25) : nil)
                var idx: Int32 = 0
                for oy in Swift.stride(from: Int32(-2), through: 2, by: 1) {
                    let cy: Int32 = dy &+ oy
                    for ox in Swift.stride(from: Int32(-2), through: 2, by: 1) {
                        let cx: Int32 = dx &+ ox
                        let sad: Float = NormalHdrPlus.tileSad(ref.l0, alt.l0, hw, hh, bx0, by0, NormalHdrPlus.ALIGN_STEP, cx, cy, 4)
                        if sads != nil {
                            sads![idx] = sad
                        }
                        if sad < bestSad {
                            bestSad = sad
                            bestDx = cx
                            bestDy = cy
                        }
                        idx &+= 1
                    }
                }
                dxOut[ti] = bestDx
                dyOut[ti] = bestDy
                validOut[ti] = kabs(bestDx) <= 28 && kabs(bestDy) <= 28 && bestSad < 0.24
                if subXOut != nil && subYOut != nil && sads != nil {
                    let relX: Int32 = bestDx &- dx &+ 2
                    let relY: Int32 = bestDy &- dy &+ 2
                    var fx: Float = 0.0
                    var fy: Float = 0.0
                    if (relX >= 1 && relX <= 3) && (relY >= 1 && relY <= 3) {
                        let c: Float = sads![relY &* 5 &+ relX]
                        sadL = sads![relY &* 5 &+ relX &- 1]
                        sadR = sads![relY &* 5 &+ relX &+ 1]
                        sadU = sads![(relY &- 1) &* 5 &+ relX]
                        sadD = sads![(relY &+ 1) &* 5 &+ relX]
                        let denX: Float = sadL - 2.0 * c + sadR
                        let denY: Float = sadU - 2.0 * c + sadD
                        if denX > 1e-5 {
                            fx = (0.5 * (sadL - sadR) / denX).coerceIn(-0.45, 0.45)
                        }
                        if denY > 1e-5 {
                            fy = (0.5 * (sadU - sadD) / denY).coerceIn(-0.45, 0.45)
                        }
                    }
                    subXOut![ti] = fx
                    subYOut![ti] = fy
                }
            }
        })
    }

    static func searchL1(_ ref: FloatArray, _ alt: FloatArray, _ w: Int32, _ h: Int32, _ x0: Int32, _ y0: Int32, _ sz: Int32, _ initDx: Int32, _ initDy: Int32, _ rad: Int32) -> IntArray {
        let bx: Int32 = x0.coerceIn(0, kmax(0, w &- sz))
        let by: Int32 = y0.coerceIn(0, kmax(0, h &- sz))
        var bestDx: Int32 = initDx
        var bestDy: Int32 = initDy
        var best: Float = Float.greatestFiniteMagnitude
        for oy in Swift.stride(from: (0 &- rad), through: rad, by: 1) {
            let cy: Int32 = initDy &+ oy
            for ox in Swift.stride(from: (0 &- rad), through: rad, by: 1) {
                let cx: Int32 = initDx &+ ox
                let s: Float = NormalHdrPlus.tileSad(ref, alt, w, h, bx, by, sz, cx, cy, 1)
                if s < best {
                    best = s
                    bestDx = cx
                    bestDy = cy
                }
            }
        }
        return IntArray([bestDx, bestDy])
    }

    static func tileSad(_ ref: FloatArray, _ alt: FloatArray, _ w: Int32, _ h: Int32, _ x0: Int32, _ y0: Int32, _ sz: Int32, _ dx: Int32, _ dy: Int32, _ stride: Int32) -> Float {
        if x0 &+ dx < 0 || x0 &+ dx &+ sz > w || y0 &+ dy < 0 || y0 &+ dy &+ sz > h {
            return Float.greatestFiniteMagnitude
        }
        var sum: Float = 0.0
        var cnt: Int32 = 0
        var y: Int32 = 0
        while y < sz {
            let rRo: Int32 = (y0 &+ y) &* w &+ x0
            let aRo: Int32 = (y0 &+ y &+ dy) &* w &+ x0 &+ dx
            var x: Int32 = 0
            while x < sz {
                sum += kabs(ref[rRo &+ x] - alt[aRo &+ x])
                cnt &+= 1
                x &+= stride
            }
            y &+= stride
        }
        return (cnt > 0 ? sum / i2f(cnt) : Float.greatestFiniteMagnitude)
    }

    static func medianFilter3x3(_ dx: IntArray, _ dy: IntArray, _ txCount: Int32, _ tyCount: Int32) {
        if txCount < 3 || tyCount < 3 {
            return
        }
        let ox: IntArray = dx.copyOf()
        let oy: IntArray = dy.copyOf()
        let bx: IntArray = IntArray(9)
        let by: IntArray = IntArray(9)
        for ty in Swift.stride(from: Int32(1), to: tyCount &- 1, by: 1) {
            for tx in Swift.stride(from: Int32(1), to: txCount &- 1, by: 1) {
                var k: Int32 = 0
                for j in Swift.stride(from: Int32(-1), through: 1, by: 1) {
                    let ro: Int32 = (ty &+ j) &* txCount &+ tx
                    for i in Swift.stride(from: Int32(-1), through: 1, by: 1) {
                        bx[k] = ox[ro &+ i]
                        by[k] = oy[ro &+ i]
                        k &+= 1
                    }
                }
                NormalHdrPlus.insertionSort9(bx)
                NormalHdrPlus.insertionSort9(by)
                dx[ty &* txCount &+ tx] = bx[4]
                dy[ty &* txCount &+ tx] = by[4]
            }
        }
    }

    static func insertionSort9(_ a: IntArray) {
        for i in Swift.stride(from: Int32(1), to: 9, by: 1) {
            let v: Int32 = a[i]
            var j: Int32 = i &- 1
            while j >= 0 && a[j] > v {
                a[j &+ 1] = a[j]
                j &-= 1
            }
            a[j &+ 1] = v
        }
    }

    final class DctScratch {
        let diffT: FloatArray
        let tmp: FloatArray
        let fDiff: FloatArray
        let outT: FloatArray
        init() {
            self.diffT = FloatArray(NormalHdrPlus.TILE &* NormalHdrPlus.TILE)
            self.tmp = FloatArray(NormalHdrPlus.TILE &* NormalHdrPlus.TILE)
            self.fDiff = FloatArray(NormalHdrPlus.TILE &* NormalHdrPlus.TILE)
            self.outT = FloatArray(NormalHdrPlus.TILE &* NormalHdrPlus.TILE)
        }
    }

    static func dct2dForward(_ src: FloatArray, _ tmp: FloatArray, _ dst: FloatArray) {
        for y in Swift.stride(from: Int32(0), to: 8, by: 1) {
            let o: Int32 = (y &<< 3)
            let x0: Float = src[o]
            let x1: Float = src[o &+ 1]
            let x2: Float = src[o &+ 2]
            let x3: Float = src[o &+ 3]
            let x4: Float = src[o &+ 4]
            let x5: Float = src[o &+ 5]
            let x6: Float = src[o &+ 6]
            let x7: Float = src[o &+ 7]
            let s0: Float = x0 + x7
            let d0: Float = x0 - x7
            let s1: Float = x1 + x6
            let d1: Float = x1 - x6
            let s2: Float = x2 + x5
            let d2: Float = x2 - x5
            let s3: Float = x3 + x4
            let d3: Float = x3 - x4
            let e0: Float = s0 + s3
            let e3: Float = s0 - s3
            let e1: Float = s1 + s2
            let e2: Float = s1 - s2
            tmp[o] = (e0 + e1) * NormalHdrPlus.IS8
            tmp[o &+ 1] = d0 * NormalHdrPlus.C1 + d1 * NormalHdrPlus.C3 + d2 * NormalHdrPlus.C5 + d3 * NormalHdrPlus.C7
            tmp[o &+ 2] = e3 * NormalHdrPlus.C2 + e2 * NormalHdrPlus.C6
            tmp[o &+ 3] = d0 * NormalHdrPlus.C3 - d1 * NormalHdrPlus.C7 - d2 * NormalHdrPlus.C1 - d3 * NormalHdrPlus.C5
            tmp[o &+ 4] = (e0 - e1) * NormalHdrPlus.IS8
            tmp[o &+ 5] = d0 * NormalHdrPlus.C5 - d1 * NormalHdrPlus.C1 + d2 * NormalHdrPlus.C7 + d3 * NormalHdrPlus.C3
            tmp[o &+ 6] = e3 * NormalHdrPlus.C6 - e2 * NormalHdrPlus.C2
            tmp[o &+ 7] = d0 * NormalHdrPlus.C7 - d1 * NormalHdrPlus.C5 + d2 * NormalHdrPlus.C3 - d3 * NormalHdrPlus.C1
        }
        for u in Swift.stride(from: Int32(0), to: 8, by: 1) {
            let x0: Float = tmp[u]
            let x1: Float = tmp[u &+ 8]
            let x2: Float = tmp[u &+ 16]
            let x3: Float = tmp[u &+ 24]
            let x4: Float = tmp[u &+ 32]
            let x5: Float = tmp[u &+ 40]
            let x6: Float = tmp[u &+ 48]
            let x7: Float = tmp[u &+ 56]
            let s0: Float = x0 + x7
            let d0: Float = x0 - x7
            let s1: Float = x1 + x6
            let d1: Float = x1 - x6
            let s2: Float = x2 + x5
            let d2: Float = x2 - x5
            let s3: Float = x3 + x4
            let d3: Float = x3 - x4
            let e0: Float = s0 + s3
            let e3: Float = s0 - s3
            let e1: Float = s1 + s2
            let e2: Float = s1 - s2
            dst[u] = (e0 + e1) * NormalHdrPlus.IS8
            dst[u &+ 8] = d0 * NormalHdrPlus.C1 + d1 * NormalHdrPlus.C3 + d2 * NormalHdrPlus.C5 + d3 * NormalHdrPlus.C7
            dst[u &+ 16] = e3 * NormalHdrPlus.C2 + e2 * NormalHdrPlus.C6
            dst[u &+ 24] = d0 * NormalHdrPlus.C3 - d1 * NormalHdrPlus.C7 - d2 * NormalHdrPlus.C1 - d3 * NormalHdrPlus.C5
            dst[u &+ 32] = (e0 - e1) * NormalHdrPlus.IS8
            dst[u &+ 40] = d0 * NormalHdrPlus.C5 - d1 * NormalHdrPlus.C1 + d2 * NormalHdrPlus.C7 + d3 * NormalHdrPlus.C3
            dst[u &+ 48] = e3 * NormalHdrPlus.C6 - e2 * NormalHdrPlus.C2
            dst[u &+ 56] = d0 * NormalHdrPlus.C7 - d1 * NormalHdrPlus.C5 + d2 * NormalHdrPlus.C3 - d3 * NormalHdrPlus.C1
        }
    }

    static func dct2dInverse(_ src: FloatArray, _ tmp: FloatArray, _ dst: FloatArray) {
        for v in Swift.stride(from: Int32(0), to: 8, by: 1) {
            let o: Int32 = (v &<< 3)
            let c0: Float = src[o]
            let c1: Float = src[o &+ 1]
            let c2: Float = src[o &+ 2]
            let c3: Float = src[o &+ 3]
            let c4: Float = src[o &+ 4]
            let c5: Float = src[o &+ 5]
            let c6: Float = src[o &+ 6]
            let c7: Float = src[o &+ 7]
            let s0: Float = (c0 + c4) * NormalHdrPlus.IS8
            let s1: Float = (c0 - c4) * NormalHdrPlus.IS8
            let s2: Float = c2 * NormalHdrPlus.C2 + c6 * NormalHdrPlus.C6
            let s3: Float = c2 * NormalHdrPlus.C6 - c6 * NormalHdrPlus.C2
            let e0: Float = s0 + s2
            let e3: Float = s0 - s2
            let e1: Float = s1 + s3
            let e2: Float = s1 - s3
            let o0: Float = c1 * NormalHdrPlus.C1 + c3 * NormalHdrPlus.C3 + c5 * NormalHdrPlus.C5 + c7 * NormalHdrPlus.C7
            let o1: Float = c1 * NormalHdrPlus.C3 - c3 * NormalHdrPlus.C7 - c5 * NormalHdrPlus.C1 - c7 * NormalHdrPlus.C5
            let o2: Float = c1 * NormalHdrPlus.C5 - c3 * NormalHdrPlus.C1 + c5 * NormalHdrPlus.C7 + c7 * NormalHdrPlus.C3
            let o3: Float = c1 * NormalHdrPlus.C7 - c3 * NormalHdrPlus.C5 + c5 * NormalHdrPlus.C3 - c7 * NormalHdrPlus.C1
            tmp[o] = e0 + o0
            tmp[o &+ 1] = e1 + o1
            tmp[o &+ 2] = e2 + o2
            tmp[o &+ 3] = e3 + o3
            tmp[o &+ 4] = e3 - o3
            tmp[o &+ 5] = e2 - o2
            tmp[o &+ 6] = e1 - o1
            tmp[o &+ 7] = e0 - o0
        }
        for x in Swift.stride(from: Int32(0), to: 8, by: 1) {
            let c0: Float = tmp[x]
            let c1: Float = tmp[x &+ 8]
            let c2: Float = tmp[x &+ 16]
            let c3: Float = tmp[x &+ 24]
            let c4: Float = tmp[x &+ 32]
            let c5: Float = tmp[x &+ 40]
            let c6: Float = tmp[x &+ 48]
            let c7: Float = tmp[x &+ 56]
            let s0: Float = (c0 + c4) * NormalHdrPlus.IS8
            let s1: Float = (c0 - c4) * NormalHdrPlus.IS8
            let s2: Float = c2 * NormalHdrPlus.C2 + c6 * NormalHdrPlus.C6
            let s3: Float = c2 * NormalHdrPlus.C6 - c6 * NormalHdrPlus.C2
            let e0: Float = s0 + s2
            let e3: Float = s0 - s2
            let e1: Float = s1 + s3
            let e2: Float = s1 - s3
            let o0: Float = c1 * NormalHdrPlus.C1 + c3 * NormalHdrPlus.C3 + c5 * NormalHdrPlus.C5 + c7 * NormalHdrPlus.C7
            let o1: Float = c1 * NormalHdrPlus.C3 - c3 * NormalHdrPlus.C7 - c5 * NormalHdrPlus.C1 - c7 * NormalHdrPlus.C5
            let o2: Float = c1 * NormalHdrPlus.C5 - c3 * NormalHdrPlus.C1 + c5 * NormalHdrPlus.C7 + c7 * NormalHdrPlus.C3
            let o3: Float = c1 * NormalHdrPlus.C7 - c3 * NormalHdrPlus.C5 + c5 * NormalHdrPlus.C3 - c7 * NormalHdrPlus.C1
            dst[x] = e0 + o0
            dst[x &+ 8] = e1 + o1
            dst[x &+ 16] = e2 + o2
            dst[x &+ 24] = e3 + o3
            dst[x &+ 32] = e3 - o3
            dst[x &+ 40] = e2 - o2
            dst[x &+ 48] = e1 - o1
            dst[x &+ 56] = e0 - o0
        }
    }

    static func accumulateFrameWienerDct(_ refPlanes: KArray<FloatArray>, _ altPlanes: KArray<FloatArray>, _ accPlanes: KArray<FloatArray>, _ wSum: FloatArray, _ hw: Int32, _ hh: Int32, _ txCount: Int32, _ tyCount: Int32, _ axCount: Int32, _ ayCount: Int32, _ dxGrid: IntArray, _ dyGrid: IntArray, _ subXGrid: FloatArray?, _ subYGrid: FloatArray?, _ validGrid: BooleanArray, _ noise: NormalHdrPlus.NoiseModel, _ scratchPool: KArray<NormalHdrPlus.DctScratch>, _ useSabre: Bool) {
        let cWiener: Float = 8.5
        for phase in Swift.stride(from: Int32(0), to: 4, by: 1) {
            let pY: Int32 = ushr(phase, 1)
            let pX: Int32 = (phase & 1)
            let nY: Int32 = ushr((tyCount &- pY &+ 1), 1)
            let nX: Int32 = ushr((txCount &- pX &+ 1), 1)
            let phaseTiles: Int32 = nY &* nX
            if phaseTiles <= 0 {
                continue
            }
            DspPool.parallelRange(count: phaseTiles, body: { (from: Int32, to: Int32, wid: Int32) -> Void in
                let sc: NormalHdrPlus.DctScratch = scratchPool[wid]
                let diffT: FloatArray = sc.diffT
                let tmp: FloatArray = sc.tmp
                let fDiff: FloatArray = sc.fDiff
                let outT: FloatArray = sc.outT
                for pi in Swift.stride(from: from, to: to, by: 1) {
                    let ty: Int32 = pY &+ (pi / nX) &* 2
                    let tx: Int32 = pX &+ (pi % nX) &* 2
                    let bx0: Int32 = kmin(hw &- NormalHdrPlus.TILE, tx &* NormalHdrPlus.STEP)
                    let by0: Int32 = kmin(hh &- NormalHdrPlus.TILE, ty &* NormalHdrPlus.STEP)
                    let axIdx: Int32 = (bx0 / NormalHdrPlus.ALIGN_STEP).coerceIn(0, axCount &- 1)
                    let ayIdx: Int32 = (by0 / NormalHdrPlus.ALIGN_STEP).coerceIn(0, ayCount &- 1)
                    let ai: Int32 = ayIdx &* axCount &+ axIdx
                    let valid: Bool = validGrid[ai]
                    let dx: Int32 = (valid ? dxGrid[ai] : 0)
                    let dy: Int32 = (valid ? dyGrid[ai] : 0)
                    let ax0: Int32 = bx0 &+ dx
                    let ay0: Int32 = by0 &+ dy
                    let inBounds: Bool = valid && ax0 >= 0 && ax0 &+ NormalHdrPlus.TILE <= hw && ay0 >= 0 && ay0 &+ NormalHdrPlus.TILE <= hh
                    if !inBounds {
                        for p in Swift.stride(from: Int32(0), to: 4, by: 1) {
                            let rP: FloatArray = refPlanes[p]
                            let aP: FloatArray = accPlanes[p]
                            for y in Swift.stride(from: Int32(0), to: NormalHdrPlus.TILE, by: 1) {
                                let ro: Int32 = (by0 &+ y) &* hw &+ bx0
                                let wRo: Int32 = y &* NormalHdrPlus.TILE
                                for x in Swift.stride(from: Int32(0), to: NormalHdrPlus.TILE, by: 1) {
                                    let w: Float = NormalHdrPlus.WIN2D[wRo &+ x]
                                    aP[ro &+ x] += rP[ro &+ x] * w
                                    if p == 0 {
                                        wSum[ro &+ x] += w
                                    }
                                }
                            }
                        }
                        continue
                    }
                    let sfx: Float = (useSabre && subXGrid != nil ? subXGrid![ai] : 0.0)
                    let sfy: Float = (useSabre && subYGrid != nil ? subYGrid![ai] : 0.0)
                    let doSabreTile: Bool = useSabre && (kabs(sfx) > 0.12 || kabs(sfy) > 0.12) && ax0 >= 1 && ax0 &+ NormalHdrPlus.TILE &+ 1 <= hw && ay0 >= 1 && ay0 &+ NormalHdrPlus.TILE &+ 1 <= hh
                    for p in Swift.stride(from: Int32(0), to: 4, by: 1) {
                        let rP: FloatArray = refPlanes[p]
                        let sP: FloatArray = altPlanes[p]
                        let aP: FloatArray = accPlanes[p]
                        var meanY: Float = 0.0
                        for y in Swift.stride(from: Int32(0), to: NormalHdrPlus.TILE, by: 1) {
                            let rRo: Int32 = (by0 &+ y) &* hw &+ bx0
                            let aRo: Int32 = (ay0 &+ y) &* hw &+ ax0
                            let tRo: Int32 = y &* NormalHdrPlus.TILE
                            for x in Swift.stride(from: Int32(0), to: NormalHdrPlus.TILE, by: 1) {
                                let rv: Float = rP[rRo &+ x]
                                meanY += rv
                                let av: Float = (doSabreTile ? NormalHdrPlus.sampleSabreDirectional(sP, hw, ax0 &+ x, ay0 &+ y, sfx, sfy) : sP[aRo &+ x])
                                diffT[tRo &+ x] = (av - rv) * NormalHdrPlus.SQRT_WIN2D[tRo &+ x]
                            }
                        }
                        meanY *= (1.0 / i2f(NormalHdrPlus.TILE &* NormalHdrPlus.TILE))
                        let baseVar: Float = noise.variance(meanY).coerceAtLeast(1e-7)
                        NormalHdrPlus.dct2dForward(diffT, tmp, fDiff)
                        let d0: Float = fDiff[0]
                        let d0Sq: Float = d0 * d0
                        let dcNoise: Float = cWiener * 0.45 * baseVar * i2f(NormalHdrPlus.TILE)
                        let a0: Float = d0Sq / (d0Sq + dcNoise)
                        let motionBoost: Float = 1.0 + 3.0 * a0 * a0
                        fDiff[0] = (1.0 - a0) * d0
                        for k in Swift.stride(from: Int32(1), to: NormalHdrPlus.TILE &* NormalHdrPlus.TILE, by: 1) {
                            let d: Float = fDiff[k]
                            let dSq: Float = d * d
                            let nVar: Float = cWiener * baseVar * NormalHdrPlus.FREQ_BOOST[k] * motionBoost
                            fDiff[k] = (nVar / (dSq + nVar)) * d
                        }
                        NormalHdrPlus.dct2dInverse(fDiff, tmp, outT)
                        for y in Swift.stride(from: Int32(0), to: NormalHdrPlus.TILE, by: 1) {
                            let ro: Int32 = (by0 &+ y) &* hw &+ bx0
                            let tRo: Int32 = y &* NormalHdrPlus.TILE
                            for x in Swift.stride(from: Int32(0), to: NormalHdrPlus.TILE, by: 1) {
                                let sw: Float = NormalHdrPlus.SQRT_WIN2D[tRo &+ x]
                                let w: Float = NormalHdrPlus.WIN2D[tRo &+ x]
                                aP[ro &+ x] += rP[ro &+ x] * w + outT[tRo &+ x] * sw
                                if p == 0 {
                                    wSum[ro &+ x] += w
                                }
                            }
                        }
                    }
                }
            })
        }
    }

    static func sampleSabreDirectional(_ plane: FloatArray, _ hw: Int32, _ x: Int32, _ y: Int32, _ fx: Float, _ fy: Float) -> Float {
        let i: Int32 = y &* hw &+ x
        let gx: Float = plane[i &+ 1] - plane[i &- 1]
        let gy: Float = plane[i &+ hw] - plane[i &- hw]
        let mag2: Float = gx * gx + gy * gy
        var nx: Float = 0.0
        var ny: Float = 0.0
        var aniso: Float = 0.0
        if mag2 > 1e-5 {
            let invM: Float = 1.0 / ksqrt(mag2)
            nx = gx * invM
            ny = gy * invM
            aniso = NormalHdrPlus.ss(0.015, 0.08, ksqrt(mag2)) * 2.2
        }
        let baseInv2S2: Float = 2.6
        var acc: Float = 0.0
        var wAcc: Float = 0.0
        for dy in Swift.stride(from: Int32(-1), through: 1, by: 1) {
            let ro: Int32 = (y &+ dy) &* hw &+ x
            let ry: Float = i2f(dy) - fy
            for dx in Swift.stride(from: Int32(-1), through: 1, by: 1) {
                let rx: Float = i2f(dx) - fx
                let dAlong: Float = rx * nx + ry * ny
                let dPerp2: Float = rx * rx + ry * ry
                let exponent: Float = (-(dPerp2 * baseInv2S2 + dAlong * dAlong * aniso))
                let wt: Float = kexp(exponent.toDouble()).toFloat()
                acc += plane[ro &+ dx] * wt
                wAcc += wt
            }
        }
        return (wAcc > 1e-6 ? acc / wAcc : plane[i])
    }

    static func normalizeAccumulated(_ accPlanes: KArray<FloatArray>, _ wSum: FloatArray, _ hw: Int32, _ hh: Int32) {
        DspPool.parallelRange(count: hh, body: { (y0: Int32, y1: Int32, _: Int32) -> Void in
            let from: Int32 = y0 &* hw
            let to: Int32 = y1 &* hw
            let p0: FloatArray = accPlanes[0]
            let p1: FloatArray = accPlanes[1]
            let p2: FloatArray = accPlanes[2]
            let p3: FloatArray = accPlanes[3]
            for i in Swift.stride(from: from, to: to, by: 1) {
                let w: Float = wSum[i]
                if w > 1e-5 {
                    let invW: Float = 1.0 / w
                    p0[i] *= invW
                    p1[i] *= invW
                    p2[i] *= invW
                    p3[i] *= invW
                }
            }
        })
    }

    static func postMergeSpatialWiener(_ planes: KArray<FloatArray>, _ hw: Int32, _ hh: Int32, _ noise: NormalHdrPlus.NoiseModel, _ nFrames: Int32) {
        if hw < 4 || hh < 4 {
            return
        }
        let invN: Float = 0.32 / i2f(kmax(1, nFrames))
        for p in Swift.stride(from: Int32(0), to: 4, by: 1) {
            let src: FloatArray = planes[p]
            let dst: FloatArray = FloatArray(hw &* hh)
            System.arraycopy(src, 0, dst, 0, hw &* hh)
            DspPool.parallelRange(count: hh &- 2, body: { (r0: Int32, r1: Int32, _: Int32) -> Void in
                for ry in Swift.stride(from: r0, to: r1, by: 1) {
                    let y: Int32 = ry &+ 1
                    let ro: Int32 = y &* hw
                    let ru: Int32 = ro &- hw
                    let rd: Int32 = ro &+ hw
                    for x in Swift.stride(from: Int32(1), to: hw &- 1, by: 1) {
                        let i: Int32 = ro &+ x
                        let v0: Float = src[ru &+ x &- 1]
                        let v1: Float = src[ru &+ x]
                        let v2: Float = src[ru &+ x &+ 1]
                        let v3: Float = src[i &- 1]
                        let v4: Float = src[i]
                        let v5: Float = src[i &+ 1]
                        let v6: Float = src[rd &+ x &- 1]
                        let v7: Float = src[rd &+ x]
                        let v8: Float = src[rd &+ x &+ 1]
                        let t7: Float = v0 + v1 + v2 + v3 + v4 + v5
                        let mean: Float = (t7 + v6 + v7 + v8) * (1.0 / 9.0)
                        let t8: Float = (v0 - mean) * (v0 - mean) + (v1 - mean) * (v1 - mean)
                        let t9: Float = t8 + (v2 - mean) * (v2 - mean)
                        let t10: Float = t9 + (v3 - mean) * (v3 - mean)
                        let t11: Float = t10 + (v4 - mean) * (v4 - mean)
                        let t12: Float = t11 + (v5 - mean) * (v5 - mean)
                        let t13: Float = t12 + (v6 - mean) * (v6 - mean)
                        let t14: Float = t13 + (v7 - mean) * (v7 - mean)
                        let t15: Float = t14 + (v8 - mean) * (v8 - mean)
                        let varLoc: Float = (t15) * (1.0 / 9.0)
                        let nVar: Float = noise.variance(mean) * invN
                        if varLoc > nVar {
                            let gain: Float = ((varLoc - nVar) / varLoc).coerceIn(0.72, 1.0)
                            dst[i] = mean + gain * (v4 - mean)
                        } else {
                            dst[i] = mean + 0.72 * (v4 - mean)
                        }
                    }
                }
            })
            planes[p] = dst
        }
    }

    static func blendShastaHighlights(_ merged: KArray<FloatArray>, _ shortP: KArray<FloatArray>, _ hw: Int32, _ hh: Int32, _ txCount: Int32, _ tyCount: Int32, _ dxGrid: IntArray, _ dyGrid: IntArray, _ validGrid: BooleanArray, _ expScale: Float) {
        let m0: FloatArray = merged[0]
        let m1: FloatArray = merged[1]
        let m2: FloatArray = merged[2]
        let m3: FloatArray = merged[3]
        let s0: FloatArray = shortP[0]
        let s1: FloatArray = shortP[1]
        let s2: FloatArray = shortP[2]
        let s3: FloatArray = shortP[3]
        DspPool.parallelRange(count: hh, body: { (y0: Int32, y1: Int32, _: Int32) -> Void in
            for y in Swift.stride(from: y0, to: y1, by: 1) {
                let ty: Int32 = (y / NormalHdrPlus.ALIGN_STEP).coerceIn(0, tyCount &- 1)
                let ro: Int32 = y &* hw
                for x in Swift.stride(from: Int32(0), to: hw, by: 1) {
                    let i: Int32 = ro &+ x
                    let mx: Float = kmax(kmax(m0[i], m1[i]), kmax(m2[i], m3[i]))
                    if mx <= 0.78 {
                        continue
                    }
                    let tx: Int32 = (x / NormalHdrPlus.ALIGN_STEP).coerceIn(0, txCount &- 1)
                    let ti: Int32 = ty &* txCount &+ tx
                    if !validGrid[ti] {
                        continue
                    }
                    let ax: Int32 = x &+ dxGrid[ti]
                    let ay: Int32 = y &+ dyGrid[ti]
                    if ax < 0 || ax >= hw || ay < 0 || ay >= hh {
                        continue
                    }
                    let ai: Int32 = ay &* hw &+ ax
                    let t: Float = NormalHdrPlus.ss(0.78, 0.94, mx)
                    let r0: Float = s0[ai] * expScale
                    let r1: Float = s1[ai] * expScale
                    let r2: Float = s2[ai] * expScale
                    let r3: Float = s3[ai] * expScale
                    if kmax(kmax(r0, r1), kmax(r2, r3)) >= mx * 0.65 {
                        m0[i] = m0[i] + (r0 - m0[i]) * t
                        m1[i] = m1[i] + (r1 - m1[i]) * t
                        m2[i] = m2[i] + (r2 - m2[i]) * t
                        m3[i] = m3[i] + (r3 - m3[i]) * t
                    }
                }
            }
        })
    }

    static func demosaicAndCcmLinear(_ planes: KArray<FloatArray>, _ rawPreMax: ByteArray, _ hw: Int32, _ hh: Int32, _ cw: Int32, _ ch: Int32, _ x0: Int32, _ y0: Int32, _ rw: Int32, _ rh: Int32, _ m: RawHq.Meta, _ colorAt: IntArray, _ outR: FloatArray, _ outG: FloatArray, _ outB: FloatArray) {
        let bayer: FloatArray = FloatArray(cw &* ch)
        let shade: KArray<FloatArray>? = m.shade
        let sCols: Int32 = m.shadeCols
        let sRows: Int32 = m.shadeRows
        let cx0: IntArray = IntArray((shade != nil ? cw : 0))
        let cfx: FloatArray = FloatArray((shade != nil ? cw : 0))
        if shade != nil {
            for x in Swift.stride(from: Int32(0), to: cw, by: 1) {
                let gx: Float = (i2f(x0 &+ x) + 0.5) / i2f(rw) * i2f(sCols &- 1)
                let c0: Int32 = gx.toInt().coerceIn(0, sCols &- 2)
                cx0[x] = c0
                cfx[x] = (gx - i2f(c0)).coerceIn(0.0, 1.0)
            }
        }
        let gains: FloatArray = m.gains
        let p0: FloatArray = planes[0]
        let p1: FloatArray = planes[1]
        let p2: FloatArray = planes[2]
        let p3: FloatArray = planes[3]
        DspPool.parallelRange(count: hh, body: { (hy0: Int32, hy1: Int32, _: Int32) -> Void in
            for hy in Swift.stride(from: hy0, to: hy1, by: 1) {
                let yA: Int32 = (hy &<< 1)
                let yB: Int32 = yA &+ 1
                let roA: Int32 = yA &* cw
                let roB: Int32 = yB &* cw
                let srcRo: Int32 = hy &* hw
                var ryA: Int32 = 0
                var fyA: Float = 0.0
                var ryB: Int32 = 0
                var fyB: Float = 0.0
                if shade != nil {
                    let gA: Float = (i2f(y0 &+ yA) + 0.5) / i2f(rh) * i2f(sRows &- 1)
                    ryA = gA.toInt().coerceIn(0, sRows &- 2)
                    fyA = (gA - i2f(ryA)).coerceIn(0.0, 1.0)
                    let gB: Float = (i2f(y0 &+ yB) + 0.5) / i2f(rh) * i2f(sRows &- 1)
                    ryB = gB.toInt().coerceIn(0, sRows &- 2)
                    fyB = (gB - i2f(ryB)).coerceIn(0.0, 1.0)
                }
                let c0: Int32 = colorAt[0]
                let c1: Int32 = colorAt[1]
                let c2: Int32 = colorAt[2]
                let c3: Int32 = colorAt[3]
                let g0: Float = gains[c0]
                let g1: Float = gains[c1]
                let g2: Float = gains[c2]
                let g3: Float = gains[c3]
                for hx in Swift.stride(from: Int32(0), to: hw, by: 1) {
                    let xA: Int32 = (hx &<< 1)
                    let xB: Int32 = xA &+ 1
                    var sA0: Float = g0
                    var sA1: Float = g1
                    var sB0: Float = g2
                    var sB1: Float = g3
                    if shade != nil {
                        sA0 *= NormalHdrPlus.sampleShade(shade![c0], sCols, cx0[xA], cfx[xA], ryA, fyA)
                        sA1 *= NormalHdrPlus.sampleShade(shade![c1], sCols, cx0[xB], cfx[xB], ryA, fyA)
                        sB0 *= NormalHdrPlus.sampleShade(shade![c2], sCols, cx0[xA], cfx[xA], ryB, fyB)
                        sB1 *= NormalHdrPlus.sampleShade(shade![c3], sCols, cx0[xB], cfx[xB], ryB, fyB)
                    }
                    let bA0: Float = p0[srcRo &+ hx] * sA0
                    let bA1: Float = p1[srcRo &+ hx] * sA1
                    let bB0: Float = p2[srcRo &+ hx] * sB0
                    let bB1: Float = p3[srcRo &+ hx] * sB1
                    bayer[roA &+ xA] = (bA0 < 0.0 ? 0.0 : bA0)
                    bayer[roA &+ xB] = (bA1 < 0.0 ? 0.0 : bA1)
                    bayer[roB &+ xA] = (bB0 < 0.0 ? 0.0 : bB0)
                    bayer[roB &+ xB] = (bB1 < 0.0 ? 0.0 : bB1)
                }
            }
        })
        let gPlane: FloatArray = FloatArray(cw &* ch)
        DspPool.parallelRange(count: ch, body: { (yStart: Int32, yEnd: Int32, _: Int32) -> Void in
            for y in Swift.stride(from: yStart, to: yEnd, by: 1) {
                let ro: Int32 = y &* cw
                let yPar: Int32 = ((y & 1) &<< 1)
                let innerY: Bool = (y >= 2 && y < ch &- 2)
                for x in Swift.stride(from: Int32(0), to: cw, by: 1) {
                    let i: Int32 = ro &+ x
                    let col: Int32 = colorAt[(yPar | (x & 1))]
                    if col == 1 || col == 2 {
                        gPlane[i] = bayer[i]
                    } else if innerY && (x >= 2 && x < cw &- 2) {
                        let c0: Float = bayer[i]
                        let l1: Float = bayer[i &- 1]
                        let r1: Float = bayer[i &+ 1]
                        let u1: Float = bayer[i &- cw]
                        let d1: Float = bayer[i &+ cw]
                        let t16: Float = 2.0 * c0 - bayer[i &- 2] - bayer[i &+ 2]
                        let gh: Float = (l1 + r1) * 0.5 + (t16) * 0.25
                        let t17: Float = 2.0 * c0 - bayer[i &- 2 &* cw] - bayer[i &+ 2 &* cw]
                        let gv: Float = (u1 + d1) * 0.5 + (t17) * 0.25
                        let dh: Float = kabs(l1 - r1) + kabs(2.0 * c0 - bayer[i &- 2] - bayer[i &+ 2])
                        let t18: Float = 2.0 * c0 - bayer[i &- 2 &* cw] - bayer[i &+ 2 &* cw]
                        let dv: Float = kabs(u1 - d1) + kabs(t18)
                        let gvOut: Float = (dh < dv ? gh : (dh > dv ? gv : (gh + gv) * 0.5))
                        gPlane[i] = (gvOut < 0.0 ? 0.0 : gvOut)
                    } else {
                        let xm: Int32 = kmax(0, x &- 1)
                        let xp: Int32 = kmin(cw &- 1, x &+ 1)
                        let ym: Int32 = kmax(0, y &- 1) &* cw
                        let yp: Int32 = kmin(ch &- 1, y &+ 1) &* cw
                        let t19: Float = bayer[ro &+ xm] + bayer[ro &+ xp] + bayer[ym &+ x]
                        gPlane[i] = (t19 + bayer[yp &+ x]) * 0.25
                    }
                }
            }
        })
        let cc: FloatArray = m.ccm
        DspPool.parallelRange(count: ch, body: { (yStart: Int32, yEnd: Int32, _: Int32) -> Void in
            for y in Swift.stride(from: yStart, to: yEnd, by: 1) {
                let ro: Int32 = y &* cw
                let yPar: Int32 = ((y & 1) &<< 1)
                let ym: Int32 = kmax(0, y &- 1) &* cw
                let yp: Int32 = kmin(ch &- 1, y &+ 1) &* cw
                for x in Swift.stride(from: Int32(0), to: cw, by: 1) {
                    let i: Int32 = ro &+ x
                    let xm: Int32 = kmax(0, x &- 1)
                    let xp: Int32 = kmin(cw &- 1, x &+ 1)
                    let col: Int32 = colorAt[(yPar | (x & 1))]
                    let g: Float = gPlane[i]
                    let r: Float
                    let b: Float
                    if col == 0 {
                        r = bayer[i]
                        let t20: Float = (bayer[ym &+ xm] - gPlane[ym &+ xm]) + (bayer[ym &+ xp] - gPlane[ym &+ xp])
                        let t21: Float = t20 + (bayer[yp &+ xm] - gPlane[yp &+ xm])
                        let t22: Float = t21 + (bayer[yp &+ xp] - gPlane[yp &+ xp])
                        let d: Float = (t22) * 0.25
                        b = kmax(0.0, g + d)
                    } else if col == 3 {
                        b = bayer[i]
                        let t23: Float = (bayer[ym &+ xm] - gPlane[ym &+ xm]) + (bayer[ym &+ xp] - gPlane[ym &+ xp])
                        let t24: Float = t23 + (bayer[yp &+ xm] - gPlane[yp &+ xm])
                        let t25: Float = t24 + (bayer[yp &+ xp] - gPlane[yp &+ xp])
                        let d: Float = (t25) * 0.25
                        r = kmax(0.0, g + d)
                    } else if col == 1 {
                        let t26: Float = (bayer[ro &+ xm] - gPlane[ro &+ xm]) + (bayer[ro &+ xp] - gPlane[ro &+ xp])
                        r = kmax(0.0, g + (t26) * 0.5)
                        let t27: Float = (bayer[ym &+ x] - gPlane[ym &+ x]) + (bayer[yp &+ x] - gPlane[yp &+ x])
                        b = kmax(0.0, g + (t27) * 0.5)
                    } else {
                        let t28: Float = (bayer[ro &+ xm] - gPlane[ro &+ xm]) + (bayer[ro &+ xp] - gPlane[ro &+ xp])
                        b = kmax(0.0, g + (t28) * 0.5)
                        let t29: Float = (bayer[ym &+ x] - gPlane[ym &+ x]) + (bayer[yp &+ x] - gPlane[yp &+ x])
                        r = kmax(0.0, g + (t29) * 0.5)
                    }
                    let preMax: Float = i2f(rawPreMax[(ushr(y, 1)) &* hw &+ (ushr(x, 1))].toInt() & 0xFF) * (1.0 / 255.0)
                    var r0: Float = NormalHdrPlus.softClipChannel(r)
                    var g0: Float = NormalHdrPlus.softClipChannel(g)
                    var b0: Float = NormalHdrPlus.softClipChannel(b)
                    if preMax > 0.92 {
                        let cW: Float = NormalHdrPlus.ss(0.92, 0.995, preMax)
                        let mnC: Float = kmin(r0, kmin(g0, b0))
                        let mxC: Float = kmax(r0, kmax(g0, b0))
                        if mxC > 1.02 && mxC > mnC + 0.05 {
                            let neu: Float = (r0 + g0 + b0) * 0.33333334
                            let pull: Float = cW * NormalHdrPlus.ss(1.02, 1.55, mxC) * 0.72
                            r0 += (neu - r0) * pull
                            g0 += (neu - g0) * pull
                            b0 += (neu - b0) * pull
                        }
                    }
                    let lr: Float = cc[0] * r0 + cc[1] * g0 + cc[2] * b0
                    let lg: Float = cc[3] * r0 + cc[4] * g0 + cc[5] * b0
                    let lb: Float = cc[6] * r0 + cc[7] * g0 + cc[8] * b0
                    outR[i] = (lr < 0.0 ? 0.0 : lr)
                    outG[i] = (lg < 0.0 ? 0.0 : lg)
                    outB[i] = (lb < 0.0 ? 0.0 : lb)
                }
            }
        })
    }

    static func sampleShade(_ arr: FloatArray, _ cols: Int32, _ cx0: Int32, _ fx: Float, _ ry0: Int32, _ fy: Float) -> Float {
        let i0: Int32 = ry0 &* cols &+ cx0
        let a: Float = arr[i0] * (1.0 - fx) + arr[i0 &+ 1] * fx
        let b: Float = arr[i0 &+ cols] * (1.0 - fx) + arr[i0 &+ cols &+ 1] * fx
        return a * (1.0 - fy) + b * fy
    }

    static func softClipChannel(_ v: Float) -> Float {
        if v <= 1.45 {
            return v
        }
        let over: Float = v - 1.45
        return 1.45 + 0.85 * (over / (over + 0.85))
    }

    static func decodeRefJpegQuarter(_ jpeg: File, _ region: Rect) throws -> Bitmap {
        let dec: BitmapRegionDecoder = try BitmapRegionDecoder.newInstance(jpeg.absolutePath, false)
        let o: BitmapFactory.Options = ({ (this_: BitmapFactory.Options) -> BitmapFactory.Options in
            this_.inSampleSize = 4
            this_.inPreferredConfig = Bitmap.Config.ARGB_8888
            return this_
        })(BitmapFactory.Options())
        guard let q30 = ({ () -> Bitmap? in
            do {
                defer {
                    dec.recycle()
                }
                do {
                    return dec.decodeRegion(region, o)
                }
            }
        })() else {
            throw LunaError("Cannot decode 1/4 reference JPEG")
        }
        return q30
    }

    static func decodeRefJpegFull(_ jpeg: File, _ region: Rect, _ cw: Int32, _ ch: Int32) -> IntArray? {
        do {
            let dec: BitmapRegionDecoder = try BitmapRegionDecoder.newInstance(jpeg.absolutePath, false)
            let o: BitmapFactory.Options = ({ (this_: BitmapFactory.Options) -> BitmapFactory.Options in
                this_.inPreferredConfig = Bitmap.Config.ARGB_8888
                return this_
            })(BitmapFactory.Options())
            guard let raw = ({ () -> Bitmap? in
                do {
                    defer {
                        dec.recycle()
                    }
                    do {
                        let safeReg: Rect = Rect(region.left.coerceIn(0, dec.width &- 1), region.top.coerceIn(0, dec.height &- 1), region.right.coerceIn(1, dec.width), region.bottom.coerceIn(1, dec.height))
                        return dec.decodeRegion(safeReg, o)
                    }
                }
            })() else {
                return nil
            }
            let matched: Bitmap = (raw.width == cw && raw.height == ch ? raw : ({ (it: Bitmap) -> Bitmap in
                raw.recycle()
                return it
            })(Bitmap.createScaledBitmap(raw, cw, ch, true)))
            let px: IntArray = IntArray(cw &* ch)
            matched.getPixels(px, 0, cw, 0, 0, cw, ch)
            matched.recycle()
            return px
        } catch {
            return nil
        }
    }

    static func bilateralGuided2d(_ src: FloatArray, _ guide: FloatArray, _ w: Int32, _ h: Int32, _ rad: Int32, _ sigS: Float, _ sigR: Float) -> FloatArray {
        let out: FloatArray = FloatArray(w &* h)
        let inv2s2: Float = 1.0 / (2.0 * sigS * sigS)
        let inv2r2: Float = 1.0 / (2.0 * sigR * sigR)
        let side: Int32 = 2 &* rad &+ 1
        let spW: FloatArray = FloatArray(side &* side)
        for dy in Swift.stride(from: (0 &- rad), through: rad, by: 1) {
            for dx in Swift.stride(from: (0 &- rad), through: rad, by: 1) {
                spW[(dy &+ rad) &* side &+ (dx &+ rad)] = kexp(f2d(i2f(0 &- (dx &* dx &+ dy &* dy)) * inv2s2)).toFloat()
            }
        }
        for y in Swift.stride(from: Int32(0), to: h, by: 1) {
            let ro: Int32 = y &* w
            for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                let gc: Float = guide[ro &+ x]
                var num: Float = 0.0
                var den: Float = 0.0
                for dy in Swift.stride(from: (0 &- rad), through: rad, by: 1) {
                    let yy: Int32 = (y &+ dy).coerceIn(0, h &- 1) &* w
                    let spRo: Int32 = (dy &+ rad) &* side
                    for dx in Swift.stride(from: (0 &- rad), through: rad, by: 1) {
                        let xx: Int32 = (x &+ dx).coerceIn(0, w &- 1)
                        let i: Int32 = yy &+ xx
                        let dg: Float = guide[i] - gc
                        let wt: Float = spW[spRo &+ dx &+ rad] * kexp(f2d((-(dg * dg)) * inv2r2)).toFloat()
                        num += src[i] * wt
                        den += wt
                    }
                }
                out[ro &+ x] = (den > 1e-6 ? num / den : src[ro &+ x])
            }
        }
        return out
    }

    static func calibrateLiveViewColorLock(_ linR: FloatArray, _ linG: FloatArray, _ linB: FloatArray, _ rawPreMax: ByteArray, _ hw: Int32, _ hh: Int32, _ cw: Int32, _ ch: Int32, _ refBmp: Bitmap, _ rawClippedEnough: Bool) -> NormalHdrPlus.ColorLock {
        let sw: Int32 = refBmp.width
        let sh: Int32 = refBmp.height
        let n: Int32 = sw &* sh
        let refPx: IntArray = IntArray(n)
        refBmp.getPixels(refPx, 0, sw, 0, 0, sw, sh)
        let rawR: FloatArray = FloatArray(n)
        let rawG: FloatArray = FloatArray(n)
        let rawB: FloatArray = FloatArray(n)
        let preQ: FloatArray = FloatArray(n)
        var unclippedRefOnRawClip: Int32 = 0
        for oy in Swift.stride(from: Int32(0), to: sh, by: 1) {
            let sy: Int32 = l2i((oy.toLong() &* i2l(ch)) / i2l(sh)).coerceIn(0, ch &- 1)
            let syRo: Int32 = sy &* cw
            let pyRo: Int32 = (ushr(sy, 1)).coerceIn(0, hh &- 1) &* hw
            let dstRo: Int32 = oy &* sw
            for ox in Swift.stride(from: Int32(0), to: sw, by: 1) {
                let sx: Int32 = l2i((ox.toLong() &* i2l(cw)) / i2l(sw)).coerceIn(0, cw &- 1)
                let si: Int32 = syRo &+ sx
                rawR[dstRo &+ ox] = linR[si]
                rawG[dstRo &+ ox] = linG[si]
                rawB[dstRo &+ ox] = linB[si]
                let pm: Float = i2f(rawPreMax[pyRo &+ (ushr(sx, 1)).coerceIn(0, hw &- 1)].toInt() & 0xFF) * (1.0 / 255.0)
                preQ[dstRo &+ ox] = pm
                if rawClippedEnough && pm >= 0.90 {
                    let p1: Int32 = refPx[dstRo &+ ox]
                    let t31: Int32 = 77 &* ((p1 &>> 16) & 255) &+ 150 &* ((p1 &>> 8) & 255)
                    let y1: Int32 = ushr((t31 &+ 29 &* (p1 & 255)), 8)
                    if y1 < 246 {
                        unclippedRefOnRawClip &+= 1
                    }
                }
            }
        }
        let needClipRecovery: Bool = rawClippedEnough && unclippedRefOnRawClip >= kmax(24, n / 500)
        let histBins: Int32 = 512
        let hR: IntArray = IntArray(histBins)
        let hG: IntArray = IntArray(histBins)
        let hB: IntArray = IntArray(histBins)
        var wbCnt: Int32 = 0
        func addRatio(_ h: IntArray, _ ratio: Float) {
            let b: Int32 = f2i((ratio - 0.35) * (i2f(histBins) / 3.50)).coerceIn(0, histBins &- 1)
            h[b] &+= 1
        }
        func medianRatio(_ h: IntArray, _ total: Int32) -> Float {
            let half: Int32 = ushr(total, 1)
            var acc: Int32 = 0
            for b in Swift.stride(from: Int32(0), to: histBins, by: 1) {
                acc &+= h[b]
                if acc >= half {
                    return 0.35 + (i2f(b) + 0.5) * (3.50 / i2f(histBins))
                }
            }
            return 1.0
        }
        var i: Int32 = 0
        while i < n {
            let p1: Int32 = refPx[i]
            let r1: Int32 = ((p1 &>> 16) & 255)
            let g1: Int32 = ((p1 &>> 8) & 255)
            let b1: Int32 = (p1 & 255)
            let y1: Int32 = (299 &* r1 &+ 587 &* g1 &+ 114 &* b1) / 1000
            let rr: Float = rawR[i]
            let rg: Float = rawG[i]
            let rb: Float = rawB[i]
            let mn: Float = kmin(rr, kmin(rg, rb))
            if (y1 >= 28 && y1 <= 218) && mn >= 0.008 && preQ[i] < 0.86 {
                addRatio(hR, NormalHdrPlus.INV_OETF[r1] / rr)
                addRatio(hG, NormalHdrPlus.INV_OETF[g1] / rg)
                addRatio(hB, NormalHdrPlus.INV_OETF[b1] / rb)
                wbCnt &+= 1
            }
            i &+= 2
        }
        if wbCnt < 60 {
            Arrays.fill(hR, 0)
            Arrays.fill(hG, 0)
            Arrays.fill(hB, 0)
            wbCnt = 0
            i = 0
            while i < n {
                let p1: Int32 = refPx[i]
                let r1: Int32 = ((p1 &>> 16) & 255)
                let g1: Int32 = ((p1 &>> 8) & 255)
                let b1: Int32 = (p1 & 255)
                let y1: Int32 = (299 &* r1 &+ 587 &* g1 &+ 114 &* b1) / 1000
                let rr: Float = rawR[i]
                let rg: Float = rawG[i]
                let rb: Float = rawB[i]
                let mn: Float = kmin(rr, kmin(rg, rb))
                if (y1 >= 16 && y1 <= 242) && mn >= 0.004 {
                    addRatio(hR, NormalHdrPlus.INV_OETF[r1] / rr)
                    addRatio(hG, NormalHdrPlus.INV_OETF[g1] / rg)
                    addRatio(hB, NormalHdrPlus.INV_OETF[b1] / rb)
                    wbCnt &+= 1
                }
                i &+= 2
            }
        }
        let wbR: Float = (wbCnt >= 32 ? medianRatio(hR, wbCnt).coerceIn(0.45, 3.60) : 1.0)
        let wbG: Float = (wbCnt >= 32 ? medianRatio(hG, wbCnt).coerceIn(0.45, 3.20) : 1.0)
        let wbB: Float = (wbCnt >= 32 ? medianRatio(hB, wbCnt).coerceIn(0.45, 3.60) : 1.0)
        let ds: Int32 = kmax(4, kmax(sw, sh) / 140)
        let ltmW: Int32 = kmax(12, sw / ds)
        let ltmH: Int32 = kmax(12, sh / ds)
        let rawLo: FloatArray = FloatArray(ltmW &* ltmH)
        let refLo: FloatArray = FloatArray(ltmW &* ltmH)
        let invCell: Float = 1.0 / i2f(ds &* ds)
        for gy in Swift.stride(from: Int32(0), to: ltmH, by: 1) {
            let yBase: Int32 = gy &* ds
            let gRo: Int32 = gy &* ltmW
            for gx in Swift.stride(from: Int32(0), to: ltmW, by: 1) {
                let xBase: Int32 = gx &* ds
                var sRaw: Float = 0.0
                var sRef: Float = 0.0
                for dy in Swift.stride(from: Int32(0), to: ds, by: 1) {
                    let ro: Int32 = (yBase &+ dy) &* sw &+ xBase
                    for dx in Swift.stride(from: Int32(0), to: ds, by: 1) {
                        let idx: Int32 = ro &+ dx
                        let t32: Float = 0.2126 * rawR[idx] * wbR + 0.7152 * rawG[idx] * wbG
                        sRaw += t32 + 0.0722 * rawB[idx] * wbB
                        let p1: Int32 = refPx[idx]
                        let t33: Float = 0.2126 * NormalHdrPlus.INV_OETF[((p1 &>> 16) & 255)] + 0.7152 * NormalHdrPlus.INV_OETF[((p1 &>> 8) & 255)]
                        sRef += t33 + 0.0722 * NormalHdrPlus.INV_OETF[(p1 & 255)]
                    }
                }
                rawLo[gRo &+ gx] = sRaw * invCell
                refLo[gRo &+ gx] = sRef * invCell
            }
        }
        let guide: FloatArray = FloatArray(ltmW &* ltmH, { (idx: Int32) -> Float in
            return ksqrt(refLo[idx].coerceIn(0.0, 1.0))
        })
        let rawIll: FloatArray = NormalHdrPlus.bilateralGuided2d(NormalHdrPlus.bilateralGuided2d(rawLo, guide, ltmW, ltmH, 3, 2.2, 0.14), guide, ltmW, ltmH, 3, 2.2, 0.14)
        let refIll: FloatArray = NormalHdrPlus.bilateralGuided2d(NormalHdrPlus.bilateralGuided2d(refLo, guide, ltmW, ltmH, 3, 2.2, 0.14), guide, ltmW, ltmH, 3, 2.2, 0.14)
        let ltmRaw: FloatArray = FloatArray(ltmW &* ltmH, { (idx: Int32) -> Float in
            let ratio: Float = ((refIll[idx] + 0.010) / (rawIll[idx] + 0.010)).coerceIn(0.22, 1.40)
            let shAnchor: Float = NormalHdrPlus.ss(0.008, 0.040, rawIll[idx])
            let wBlend: Float = (ratio < 1.0 ? 0.96 : 0.80 * shAnchor)
            return 1.0 + (ratio - 1.0) * wBlend
        })
        let ltmGain: FloatArray = NormalHdrPlus.bilateralGuided2d(ltmRaw, guide, ltmW, ltmH, 2, 1.4, 0.16)
        let kneeCal: Float = 0.88
        let hrCal: Float = 0.115
        let srcHist: IntArray = IntArray(256)
        let refHist: IntArray = IntArray(256)
        let rawSrgbR: FloatArray = FloatArray(n)
        let rawSrgbG: FloatArray = FloatArray(n)
        let rawSrgbB: FloatArray = FloatArray(n)
        let ltmScaleX: Float = ltmW.toFloat() / i2f(kmax(1, sw))
        let ltmScaleY: Float = ltmH.toFloat() / i2f(kmax(1, sh))
        for oy in Swift.stride(from: Int32(0), to: sh, by: 1) {
            let fy: Float = (i2f(oy) + 0.5) * ltmScaleY - 0.5
            let y0g: Int32 = fy.toInt().coerceIn(0, ltmH &- 1)
            let y1g: Int32 = kmin(ltmH &- 1, y0g &+ 1)
            let wy: Float = (fy - i2f(y0g)).coerceIn(0.0, 1.0)
            let gRo0: Int32 = y0g &* ltmW
            let gRo1: Int32 = y1g &* ltmW
            let ro: Int32 = oy &* sw
            for ox in Swift.stride(from: Int32(0), to: sw, by: 1) {
                let k: Int32 = ro &+ ox
                let fx: Float = (i2f(ox) + 0.5) * ltmScaleX - 0.5
                let x0g: Int32 = fx.toInt().coerceIn(0, ltmW &- 1)
                let x1g: Int32 = kmin(ltmW &- 1, x0g &+ 1)
                let wx: Float = (fx - i2f(x0g)).coerceIn(0.0, 1.0)
                let lg: Float = NormalHdrPlus.bilinear(ltmGain, gRo0, gRo1, x0g, x1g, wx, wy)
                var r: Float = rawR[k] * wbR * lg
                var g: Float = rawG[k] * wbG * lg
                var b: Float = rawB[k] * wbB * lg
                let mx: Float = kmax(r, kmax(g, b))
                if mx > kneeCal {
                    let over: Float = mx - kneeCal
                    let tgt: Float = kneeCal + hrCal * (over / (over + hrCal))
                    let sc: Float = tgt / mx
                    r *= sc
                    g *= sc
                    b *= sc
                }
                let r8: Float = NormalHdrPlus.OETF[f2i(r.coerceIn(0.0, 1.0) * 4095.0)]
                let g8: Float = NormalHdrPlus.OETF[f2i(g.coerceIn(0.0, 1.0) * 4095.0)]
                let b8: Float = NormalHdrPlus.OETF[f2i(b.coerceIn(0.0, 1.0) * 4095.0)]
                rawSrgbR[k] = r8
                rawSrgbG[k] = g8
                rawSrgbB[k] = b8
                let y0: Int32 = f2i(0.299 * r8 + 0.587 * g8 + 0.114 * b8).coerceIn(0, 255)
                srcHist[y0] &+= 1
                let p1: Int32 = refPx[k]
                let t34: Int32 = 299 &* ((p1 &>> 16) & 255) &+ 587 &* ((p1 &>> 8) & 255)
                let t35: Int32 = (t34 &+ 114 &* (p1 & 255)) / 1000
                let y1: Int32 = (t35).coerceIn(0, 255)
                refHist[y1] &+= 1
            }
        }
        let lut: FloatArray = NormalHdrPlus.buildSmoothMatchLut(srcHist, refHist)
        var sumCb0: Double = 0.0
        var sumCb1: Double = 0.0
        var sumCr0: Double = 0.0
        var sumCr1: Double = 0.0
        var sumCb0Sq: Double = 0.0
        var sumCb1Sq: Double = 0.0
        var sumCr0Sq: Double = 0.0
        var sumCr1Sq: Double = 0.0
        var chCnt: Int32 = 0
        var k: Int32 = 0
        while k < n {
            let r8: Float = rawSrgbR[k]
            let g8: Float = rawSrgbG[k]
            let b8: Float = rawSrgbB[k]
            let y0: Float = 0.299 * r8 + 0.587 * g8 + 0.114 * b8
            let p1: Int32 = refPx[k]
            let r1: Int32 = ((p1 &>> 16) & 255)
            let g1: Int32 = ((p1 &>> 8) & 255)
            let b1: Int32 = (p1 & 255)
            let y1: Float = 0.299 * i2f(r1) + 0.587 * i2f(g1) + 0.114 * i2f(b1)
            if (y0 >= 20.0 && y0 <= 238.0) && (y1 >= 20.0 && y1 <= 238.0) {
                let yi: Int32 = y0.toInt().coerceIn(0, 254)
                let fr: Float = y0 - i2f(yi)
                let yo: Float = lut[yi] * (1.0 - fr) + lut[yi &+ 1] * fr
                let kGain: Float = (yo / kmax(1.0, y0)).coerceIn(0.60, 1.80)
                let kChr: Float = (1.0 + (kGain - 1.0) * 0.78).coerceIn(0.75, 1.45)
                let cb0: Double = f2d((b8 - y0) * kChr)
                let cr0: Double = f2d((r8 - y0) * kChr)
                let cb1: Double = f2d(i2f(b1) - y1)
                let cr1: Double = f2d(i2f(r1) - y1)
                sumCb0 += cb0
                sumCb1 += cb1
                sumCr0 += cr0
                sumCr1 += cr1
                sumCb0Sq += cb0 * cb0
                sumCb1Sq += cb1 * cb1
                sumCr0Sq += cr0 * cr0
                sumCr1Sq += cr1 * cr1
                chCnt &+= 1
            }
            k &+= 2
        }
        var cbGain: Float = 1.0
        var crGain: Float = 1.0
        var cbBias: Float = 0.0
        var crBias: Float = 0.0
        if chCnt >= 100 {
            let mCb0: Double = sumCb0 / i2d(chCnt)
            let mCb1: Double = sumCb1 / i2d(chCnt)
            let mCr0: Double = sumCr0 / i2d(chCnt)
            let mCr1: Double = sumCr1 / i2d(chCnt)
            let stdCb0: Double = ksqrt(kmax(0.0, sumCb0Sq / i2d(chCnt) - mCb0 * mCb0))
            let stdCb1: Double = ksqrt(kmax(0.0, sumCb1Sq / i2d(chCnt) - mCb1 * mCb1))
            let stdCr0: Double = ksqrt(kmax(0.0, sumCr0Sq / i2d(chCnt) - mCr0 * mCr0))
            let stdCr1: Double = ksqrt(kmax(0.0, sumCr1Sq / i2d(chCnt) - mCr1 * mCr1))
            if stdCb0 > 2.0 {
                cbGain = 1.0 + (d2f(stdCb1 / stdCb0).coerceIn(0.84, 1.38) - 1.0) * 0.90
            }
            if stdCr0 > 2.0 {
                crGain = 1.0 + (d2f(stdCr1 / stdCr0).coerceIn(0.84, 1.38) - 1.0) * 0.90
            }
            cbBias = d2f(mCb1 - mCb0 * f2d(cbGain)).coerceIn(-12.0, 12.0)
            crBias = d2f(mCr1 - mCr0 * f2d(crGain)).coerceIn(-12.0, 12.0)
        }
        return NormalHdrPlus.ColorLock(wbR: wbR, wbG: wbG, wbB: wbB, lut: lut, cbGain: cbGain, crGain: crGain, cbBias: cbBias, crBias: crBias, ltmGain: ltmGain, ltmW: ltmW, ltmH: ltmH, needClipRecovery: needClipRecovery)
    }

    static func buildSmoothMatchLut(_ src: IntArray, _ ref: IntArray) -> FloatArray {
        let ts: Int64 = kmax(1, src.fold(Int64(0), { (a: Int64, v: Int32) -> Int64 in
            return a &+ i2l(v)
        }))
        let tr: Int64 = kmax(1, ref.fold(Int64(0), { (a: Int64, v: Int32) -> Int64 in
            return a &+ i2l(v)
        }))
        let cs: DoubleArray = DoubleArray(256)
        let cr: DoubleArray = DoubleArray(256)
        var a: Int64 = 0
        var b: Int64 = 0
        for i in Swift.stride(from: Int32(0), to: 256, by: 1) {
            a &+= i2l(src[i])
            b &+= i2l(ref[i])
            cs[i] = a.toDouble() / l2d(ts)
            cr[i] = b.toDouble() / l2d(tr)
        }
        let rawLut: FloatArray = FloatArray(256)
        var j: Int32 = 0
        for i in Swift.stride(from: Int32(0), to: 256, by: 1) {
            while j < 255 && cr[j] < cs[i] {
                j &+= 1
            }
            rawLut[i] = j.toFloat()
        }
        let capped: FloatArray = FloatArray(256, { (i: Int32) -> Float in
            let x: Float = i.toFloat()
            if i == 0 {
                return 0.0
            } else {
                let toe: Float = NormalHdrPlus.ss(0.0, 26.0, x)
                let hiT: Float = ((x - 180.0) / 75.0).coerceIn(0.0, 1.0)
                let maxGain: Float = 1.10 + 0.65 * toe
                let minGain: Float = 0.68 + 0.24 * hiT
                let clamped: Float = rawLut[i].coerceIn(x * minGain, kmin(255.0, x * maxGain))
                return (0.82 * clamped + 0.18 * x).coerceIn(0.0, 255.0)
            }
        })
        let sm: FloatArray = FloatArray(256, { (i: Int32) -> Float in
            if i == 0 {
                return 0.0
            } else {
                let rad: Int32 = (i < 16 ? 1 : (i < 32 ? 2 : 3))
                var s: Float = 0.0
                var cnt: Int32 = 0
                for d in Swift.stride(from: (0 &- rad), through: rad, by: 1) {
                    s += capped[(i &+ d).coerceIn(0, 255)]
                    cnt &+= 1
                }
                return s / i2f(cnt)
            }
        })
        var refP01: Int32 = 0
        do {
            let tgt: Int32 = f2i(l2f(tr) * 0.01).coerceAtLeast(1)
            var acc: Int64 = 0
            for i in Swift.stride(from: Int32(0), to: 256, by: 1) {
                acc &+= i2l(ref[i])
                if acc >= i2l(tgt) {
                    refP01 = i
                    break
                }
            }
        }
        if refP01 <= 12 {
            for i in Swift.stride(from: Int32(1), through: 20, by: 1) {
                let u: Float = i2f(i) / 20.0
                let maxAllowed: Float = i2f(refP01) * (1.0 - u) + sm[20] * u * u
                if sm[i] > maxAllowed {
                    sm[i] = maxAllowed
                }
            }
        }
        sm[0] = 0.0
        for i in Swift.stride(from: Int32(1), to: 256, by: 1) {
            let minSlope: Float = ((i >= 165 && i <= 248) ? 0.76 : 0.32)
            let lo: Float = sm[i &- 1] + minSlope
            if sm[i] < lo {
                sm[i] = kmin(255.0, lo)
            }
        }
        sm[255] = 255.0
        return sm
    }

    static func finishLinearWithFusionAndColorLock(_ linR: FloatArray, _ linG: FloatArray, _ linB: FloatArray, _ rawPreMax: ByteArray, _ hw: Int32, _ cw: Int32, _ ch: Int32, _ lock: NormalHdrPlus.ColorLock, _ iso: Int32, _ hasShasta: Bool, _ refFullPx: IntArray?, _ refToJpegDx: IntArray?, _ refToJpegDy: IntArray?, _ refToJpegValid: BooleanArray?, _ axCount: Int32, _ ayCount: Int32) -> Bitmap {
        let n: Int32 = cw &* ch
        let wbR: Float = lock.wbR
        let wbG: Float = lock.wbG
        let wbB: Float = lock.wbB
        let ltmGain: FloatArray = lock.ltmGain
        let ltmW: Int32 = lock.ltmW
        let ltmH: Int32 = lock.ltmH
        let ltmScaleX: Float = ltmW.toFloat() / i2f(kmax(1, cw))
        let ltmScaleY: Float = ltmH.toFloat() / i2f(kmax(1, ch))
        let kneeFin: Float = 0.88
        let hrFin: Float = 0.115
        let doFusion: Bool = hasShasta || iso >= 600
        let fw: Int32 = kmax(16, ushr(cw, 2))
        let fh: Int32 = kmax(16, ushr(ch, 2))
        let sShort: FloatArray?
        let fusedLo: FloatArray?
        if doFusion {
            let isoT: Float = ((i2f(iso) - 200.0) / 2800.0).coerceIn(0.0, 1.0)
            let gainLong: Float = (1.50 - 0.25 * isoT).coerceIn(1.25, 1.50)
            let ssArr: FloatArray = FloatArray(fw &* fh)
            let slArr: FloatArray = FloatArray(fw &* fh)
            let wsArr: FloatArray = FloatArray(fw &* fh)
            let wlArr: FloatArray = FloatArray(fw &* fh)
            DspPool.parallelRange(count: fh, body: { (fy0: Int32, fy1: Int32, _: Int32) -> Void in
                for fy in Swift.stride(from: fy0, to: fy1, by: 1) {
                    let syFull: Int32 = kmin(ch &- 1, (fy &<< 2))
                    let sy: Int32 = syFull &* cw
                    let lyf: Float = (i2f(syFull) + 0.5) * ltmScaleY - 0.5
                    let ly0: Int32 = lyf.toInt().coerceIn(0, ltmH &- 1)
                    let ly1: Int32 = kmin(ltmH &- 1, ly0 &+ 1)
                    let lwy: Float = (lyf - i2f(ly0)).coerceIn(0.0, 1.0)
                    let lRo0: Int32 = ly0 &* ltmW
                    let lRo1: Int32 = ly1 &* ltmW
                    let fro: Int32 = fy &* fw
                    for fx in Swift.stride(from: Int32(0), to: fw, by: 1) {
                        let sxFull: Int32 = kmin(cw &- 1, (fx &<< 2))
                        let lxf: Float = (i2f(sxFull) + 0.5) * ltmScaleX - 0.5
                        let lx0: Int32 = lxf.toInt().coerceIn(0, ltmW &- 1)
                        let lx1: Int32 = kmin(ltmW &- 1, lx0 &+ 1)
                        let lwx: Float = (lxf - i2f(lx0)).coerceIn(0.0, 1.0)
                        let lg: Float = NormalHdrPlus.bilinear(ltmGain, lRo0, lRo1, lx0, lx1, lwx, lwy)
                        let si: Int32 = sy &+ sxFull
                        let r: Float = linR[si] * wbR * lg
                        let g: Float = linG[si] * wbG * lg
                        let b: Float = linB[si] * wbB * lg
                        let yLin: Float = 0.2126 * r + 0.7152 * g + 0.0722 * b
                        let yShLin: Float
                        if yLin > kneeFin {
                            let over: Float = yLin - kneeFin
                            yShLin = kneeFin + hrFin * (over / (over + hrFin))
                        } else {
                            yShLin = yLin
                        }
                        let shVal: Float = NormalHdrPlus.linToSrgb01(yShLin)
                        let yLoLin: Float = yLin * gainLong
                        let yLoComp: Float
                        if yLoLin > kneeFin {
                            let over: Float = yLoLin - kneeFin
                            yLoComp = kneeFin + hrFin * (over / (over + hrFin))
                        } else {
                            yLoComp = yLoLin
                        }
                        let loVal: Float = NormalHdrPlus.linToSrgb01(yLoComp)
                        ssArr[fro &+ fx] = shVal
                        slArr[fro &+ fx] = loVal
                        let hiLock: Float = NormalHdrPlus.ss(0.55, 0.78, shVal)
                        let wsRaw: Float = NormalHdrPlus.wellExposedWeight(shVal) + 0.15
                        let wlRaw: Float = NormalHdrPlus.wellExposedWeight(loVal) * (1.0 - hiLock) * (1.0 - NormalHdrPlus.ss(0.70, 0.92, loVal))
                        let ws: Float = wsRaw + hiLock * 4.0
                        let wSum2: Float = ws + wlRaw + 1e-5
                        wsArr[fro &+ fx] = ws / wSum2
                        wlArr[fro &+ fx] = wlRaw / wSum2
                    }
                }
            })
            sShort = ssArr
            fusedLo = NormalHdrPlus.laplacianExposureFusion5(ssArr, slArr, wsArr, wlArr, fw, fh)
        } else {
            sShort = nil
            fusedLo = nil
        }
        let outPx: IntArray = IntArray(n)
        let lut: FloatArray = lock.lut
        let cbGain: Float = lock.cbGain
        let crGain: Float = lock.crGain
        let cbBias: Float = lock.cbBias
        let crBias: Float = lock.crBias
        let fusionBlend: Float = (hasShasta ? 0.16 : 0.11)
        DspPool.parallelRange(count: ch, body: { (y0: Int32, y1: Int32, _: Int32) -> Void in
            for y in Swift.stride(from: y0, to: y1, by: 1) {
                let ro: Int32 = y &* cw
                let hy: Int32 = ushr(y, 1)
                let preRo: Int32 = hy &* hw
                let lyf: Float = (i2f(y) + 0.5) * ltmScaleY - 0.5
                let ly0: Int32 = lyf.toInt().coerceIn(0, ltmH &- 1)
                let ly1: Int32 = kmin(ltmH &- 1, ly0 &+ 1)
                let lwy: Float = (lyf - i2f(ly0)).coerceIn(0.0, 1.0)
                let lRo0: Int32 = ly0 &* ltmW
                let lRo1: Int32 = ly1 &* ltmW
                let fyf: Float = (doFusion ? (i2f(y) + 0.5) * 0.25 - 0.5 : 0.0)
                let fy0: Int32 = (doFusion ? fyf.toInt().coerceIn(0, fh &- 1) : 0)
                let fy1: Int32 = (doFusion ? kmin(fh &- 1, fy0 &+ 1) : 0)
                let wy: Float = (doFusion ? (fyf - i2f(fy0)).coerceIn(0.0, 1.0) : 0.0)
                let fRo0: Int32 = fy0 &* fw
                let fRo1: Int32 = fy1 &* fw
                let ayIdx: Int32 = (hy / NormalHdrPlus.ALIGN_STEP).coerceIn(0, ayCount &- 1)
                for x in Swift.stride(from: Int32(0), to: cw, by: 1) {
                    let i: Int32 = ro &+ x
                    let lxf: Float = (i2f(x) + 0.5) * ltmScaleX - 0.5
                    let lx0: Int32 = lxf.toInt().coerceIn(0, ltmW &- 1)
                    let lx1: Int32 = kmin(ltmW &- 1, lx0 &+ 1)
                    let lwx: Float = (lxf - i2f(lx0)).coerceIn(0.0, 1.0)
                    let lg: Float = NormalHdrPlus.bilinear(ltmGain, lRo0, lRo1, lx0, lx1, lwx, lwy)
                    var r: Float = linR[i] * wbR * lg
                    var g: Float = linG[i] * wbG * lg
                    var b: Float = linB[i] * wbB * lg
                    let mx: Float = kmax(r, kmax(g, b))
                    if mx > kneeFin {
                        let over: Float = mx - kneeFin
                        let tgt: Float = kneeFin + hrFin * (over / (over + hrFin))
                        let sc: Float = tgt / mx
                        r *= sc
                        g *= sc
                        b *= sc
                        if mx > 1.15 {
                            let dT: Float = NormalHdrPlus.ss(1.15, 1.85, mx) * 0.42
                            r += (tgt - r) * dT
                            g += (tgt - g) * dT
                            b += (tgt - b) * dT
                        }
                    }
                    let r8: Float = NormalHdrPlus.OETF[f2i(r.coerceIn(0.0, 1.0) * 4095.0)]
                    let g8: Float = NormalHdrPlus.OETF[f2i(g.coerceIn(0.0, 1.0) * 4095.0)]
                    let b8: Float = NormalHdrPlus.OETF[f2i(b.coerceIn(0.0, 1.0) * 4095.0)]
                    let yBase: Float = 0.299 * r8 + 0.587 * g8 + 0.114 * b8
                    let yo: Float
                    let cb: Float
                    let cr: Float
                    if yBase < 0.5 {
                        yo = yBase
                        cb = b8 - yBase
                        cr = r8 - yBase
                    } else {
                        let yi: Int32 = yBase.toInt().coerceIn(0, 254)
                        let fr: Float = yBase - i2f(yi)
                        let yLut: Float = (lut[yi] * (1.0 - fr) + lut[yi &+ 1] * fr).coerceIn(0.0, 255.0)
                        if fusedLo != nil && sShort != nil {
                            let fxf: Float = (i2f(x) + 0.5) * 0.25 - 0.5
                            let fx0: Int32 = fxf.toInt().coerceIn(0, fw &- 1)
                            let fx1: Int32 = kmin(fw &- 1, fx0 &+ 1)
                            let wx: Float = (fxf - i2f(fx0)).coerceIn(0.0, 1.0)
                            let fusVal: Float = NormalHdrPlus.bilinear(fusedLo!, fRo0, fRo1, fx0, fx1, wx, wy)
                            let shRef: Float = NormalHdrPlus.bilinear(sShort!, fRo0, fRo1, fx0, fx1, wx, wy)
                            let deltaRatio: Float = (fusVal / kmax(0.02, shRef)).coerceIn(0.90, 1.20)
                            let diff: Float = deltaRatio - 1.0
                            let effBlend: Float
                            if diff > 0.0 {
                                let shadowGate: Float = NormalHdrPlus.ss(22.0, 54.0, yLut) * (1.0 - NormalHdrPlus.ss(130.0, 190.0, yLut))
                                effBlend = fusionBlend * shadowGate
                            } else {
                                effBlend = fusionBlend * (0.35 + 0.65 * NormalHdrPlus.ss(195.0, 244.0, yLut))
                            }
                            yo = (yLut * (1.0 + diff * effBlend)).coerceIn(0.0, 255.0)
                        } else {
                            yo = yLut
                        }
                        let k: Float = (yo / yBase).coerceIn(0.60, 1.80)
                        let kChr: Float = (1.0 + (k - 1.0) * 0.78).coerceIn(0.75, 1.45)
                        let lockW: Float = NormalHdrPlus.ss(10.0, 22.0, yo) * (1.0 - NormalHdrPlus.ss(240.0, 254.0, yo))
                        let effCbGain: Float = 1.0 + (cbGain - 1.0) * lockW
                        let effCrGain: Float = 1.0 + (crGain - 1.0) * lockW
                        cb = (b8 - yBase) * kChr * effCbGain + cbBias * lockW
                        cr = (r8 - yBase) * kChr * effCrGain + crBias * lockW
                    }
                    var nr: Int32 = f2i(yo + cr + 0.5).coerceIn(0, 255)
                    var ng: Int32 = f2i(yo - 0.5094 * cr - 0.1942 * cb + 0.5).coerceIn(0, 255)
                    var nb: Int32 = f2i(yo + cb + 0.5).coerceIn(0, 255)
                    if refFullPx != nil {
                        let pm: Float = i2f(rawPreMax[preRo &+ (ushr(x, 1))].toInt() & 0xFF) * (1.0 / 255.0)
                        if pm > 0.86 {
                            var rx: Int32 = x
                            var ry: Int32 = y
                            if refToJpegDx != nil && refToJpegDy != nil && refToJpegValid != nil {
                                let ai: Int32 = ayIdx &* axCount &+ ((ushr(x, 1)) / NormalHdrPlus.ALIGN_STEP).coerceIn(0, axCount &- 1)
                                if refToJpegValid![ai] {
                                    rx = (x &+ (refToJpegDx![ai] &<< 1)).coerceIn(0, cw &- 1)
                                    ry = (y &+ (refToJpegDy![ai] &<< 1)).coerceIn(0, ch &- 1)
                                }
                            }
                            let rp: Int32 = refFullPx![ry &* cw &+ rx]
                            let rrJ: Int32 = ((rp &>> 16) & 255)
                            let rgJ: Int32 = ((rp &>> 8) & 255)
                            let rbJ: Int32 = (rp & 255)
                            let rYJ: Int32 = ushr((77 &* rrJ &+ 150 &* rgJ &+ 29 &* rbJ), 8)
                            let clipW: Float = NormalHdrPlus.ss(0.86, 0.96, pm) * (1.0 - NormalHdrPlus.ss(244.0, 254.0, rYJ.toFloat()))
                            if clipW > 0.01 {
                                nr = f2i(i2f(nr) + i2f(rrJ &- nr) * clipW + 0.5).coerceIn(0, 255)
                                ng = f2i(i2f(ng) + i2f(rgJ &- ng) * clipW + 0.5).coerceIn(0, 255)
                                nb = f2i(i2f(nb) + i2f(rbJ &- nb) * clipW + 0.5).coerceIn(0, 255)
                            }
                        }
                    }
                    outPx[i] = ((0xFF &<< 24) | (nr &<< 16) | (ng &<< 8) | nb)
                }
            }
        })
        let outBmp: Bitmap = Bitmap.createBitmap(cw, ch, Bitmap.Config.ARGB_8888)
        outBmp.setPixels(outPx, 0, cw, 0, 0, cw, ch)
        return outBmp
    }

    static func linToSrgb01(_ v: Float) -> Float {
        return NormalHdrPlus.OETF[f2i(v.coerceIn(0.0, 1.0) * 4095.0)] * (1.0 / 255.0)
    }

    static func wellExposedWeight(_ v: Float) -> Float {
        let d: Float = v - 0.5
        return kexp(f2d((-d) * d / (2.0 * 0.22 * 0.22))).toFloat()
    }

    static func bilinear(_ a: FloatArray, _ r0: Int32, _ r1: Int32, _ x0: Int32, _ x1: Int32, _ wx: Float, _ wy: Float) -> Float {
        let top: Float = a[r0 &+ x0] + (a[r0 &+ x1] - a[r0 &+ x0]) * wx
        let bot: Float = a[r1 &+ x0] + (a[r1 &+ x1] - a[r1 &+ x0]) * wx
        return top + (bot - top) * wy
    }

    static func laplacianExposureFusion5(_ s0: FloatArray, _ s1: FloatArray, _ w0: FloatArray, _ w1: FloatArray, _ w: Int32, _ h: Int32) -> FloatArray {
        let levels: Int32 = 5
        let ws: IntArray = IntArray(levels)
        let hs: IntArray = IntArray(levels)
        let gS0: KArray<FloatArray?> = KArray<FloatArray?>(levels) { _ in nil }
        let gS1: KArray<FloatArray?> = KArray<FloatArray?>(levels) { _ in nil }
        let gW0: KArray<FloatArray?> = KArray<FloatArray?>(levels) { _ in nil }
        let gW1: KArray<FloatArray?> = KArray<FloatArray?>(levels) { _ in nil }
        ws[0] = w
        hs[0] = h
        gS0[0] = s0
        gS1[0] = s1
        gW0[0] = w0
        gW1[0] = w1
        for lv in Swift.stride(from: Int32(1), to: levels, by: 1) {
            let pw: Int32 = ws[lv &- 1]
            let ph: Int32 = hs[lv &- 1]
            let nw: Int32 = kmax(4, ushr((pw &+ 1), 1))
            let nh: Int32 = kmax(4, ushr((ph &+ 1), 1))
            ws[lv] = nw
            hs[lv] = nh
            gS0[lv] = NormalHdrPlus.pyrDown(gS0[lv &- 1]!, pw, ph, nw, nh)
            gS1[lv] = NormalHdrPlus.pyrDown(gS1[lv &- 1]!, pw, ph, nw, nh)
            gW0[lv] = NormalHdrPlus.pyrDown(gW0[lv &- 1]!, pw, ph, nw, nh)
            gW1[lv] = NormalHdrPlus.pyrDown(gW1[lv &- 1]!, pw, ph, nw, nh)
        }
        let botN: Int32 = ws[levels &- 1] &* hs[levels &- 1]
        var cur: FloatArray = FloatArray(botN)
        let bs0: FloatArray = gS0[levels &- 1]!
        let bs1: FloatArray = gS1[levels &- 1]!
        let bw0: FloatArray = gW0[levels &- 1]!
        let bw1: FloatArray = gW1[levels &- 1]!
        for i in Swift.stride(from: Int32(0), to: botN, by: 1) {
            let denom: Float = bw0[i] + bw1[i] + 1e-5
            cur[i] = (bs0[i] * bw0[i] + bs1[i] * bw1[i]) / denom
        }
        for lv in Swift.stride(from: levels &- 2, through: 0, by: -1) {
            let cwL: Int32 = ws[lv]
            let chL: Int32 = hs[lv]
            let pwL: Int32 = ws[lv &+ 1]
            let phL: Int32 = hs[lv &+ 1]
            let upCur: FloatArray = NormalHdrPlus.pyrUp(cur, pwL, phL, cwL, chL)
            let upS0: FloatArray = NormalHdrPlus.pyrUp(gS0[lv &+ 1]!, pwL, phL, cwL, chL)
            let upS1: FloatArray = NormalHdrPlus.pyrUp(gS1[lv &+ 1]!, pwL, phL, cwL, chL)
            let cs0: FloatArray = gS0[lv]!
            let cs1: FloatArray = gS1[lv]!
            let cw0: FloatArray = gW0[lv]!
            let cw1: FloatArray = gW1[lv]!
            let next: FloatArray = FloatArray(cwL &* chL)
            DspPool.parallelRange(count: chL, body: { (y0: Int32, y1: Int32, _: Int32) -> Void in
                let from: Int32 = y0 &* cwL
                let to: Int32 = y1 &* cwL
                for i in Swift.stride(from: from, to: to, by: 1) {
                    let l0: Float = cs0[i] - upS0[i]
                    let l1: Float = cs1[i] - upS1[i]
                    let denom: Float = cw0[i] + cw1[i] + 1e-5
                    let lap: Float = (l0 * cw0[i] + l1 * cw1[i]) / denom
                    next[i] = (upCur[i] + lap).coerceIn(0.0, 1.05)
                }
            })
            cur = next
        }
        return cur
    }

    static func pyrDown(_ src: FloatArray, _ w: Int32, _ h: Int32, _ nw: Int32, _ nh: Int32) -> FloatArray {
        let tmp: FloatArray = FloatArray(nw &* h)
        DspPool.parallelRange(count: h, body: { (y0: Int32, y1: Int32, _: Int32) -> Void in
            for y in Swift.stride(from: y0, to: y1, by: 1) {
                let sRo: Int32 = y &* w
                let tRo: Int32 = y &* nw
                for nx in Swift.stride(from: Int32(0), to: nw, by: 1) {
                    let x: Int32 = (nx &<< 1)
                    let xm2: Int32 = kmax(0, x &- 2)
                    let xm1: Int32 = kmax(0, x &- 1)
                    let xp1: Int32 = kmin(w &- 1, x &+ 1)
                    let xp2: Int32 = kmin(w &- 1, x &+ 2)
                    let t36: Float = src[sRo &+ xm2] + 4.0 * src[sRo &+ xm1] + 6.0 * src[sRo &+ kmin(w &- 1, x)]
                    let t37: Float = t36 + 4.0 * src[sRo &+ xp1] + src[sRo &+ xp2]
                    tmp[tRo &+ nx] = (t37) * (1.0 / 16.0)
                }
            }
        })
        let dst: FloatArray = FloatArray(nw &* nh)
        DspPool.parallelRange(count: nh, body: { (y0: Int32, y1: Int32, _: Int32) -> Void in
            for ny in Swift.stride(from: y0, to: y1, by: 1) {
                let y: Int32 = (ny &<< 1)
                let ym2: Int32 = kmax(0, y &- 2) &* nw
                let ym1: Int32 = kmax(0, y &- 1) &* nw
                let yc: Int32 = kmin(h &- 1, y) &* nw
                let yp1: Int32 = kmin(h &- 1, y &+ 1) &* nw
                let yp2: Int32 = kmin(h &- 1, y &+ 2) &* nw
                let dRo: Int32 = ny &* nw
                for nx in Swift.stride(from: Int32(0), to: nw, by: 1) {
                    let t38: Float = tmp[ym2 &+ nx] + 4.0 * tmp[ym1 &+ nx] + 6.0 * tmp[yc &+ nx]
                    let t39: Float = t38 + 4.0 * tmp[yp1 &+ nx] + tmp[yp2 &+ nx]
                    dst[dRo &+ nx] = (t39) * (1.0 / 16.0)
                }
            }
        })
        return dst
    }

    static func pyrUp(_ src: FloatArray, _ sw: Int32, _ sh: Int32, _ dw: Int32, _ dh: Int32) -> FloatArray {
        let dst: FloatArray = FloatArray(dw &* dh)
        DspPool.parallelRange(count: dh, body: { (y0: Int32, y1: Int32, _: Int32) -> Void in
            for y in Swift.stride(from: y0, to: y1, by: 1) {
                let syf: Float = (i2f(y) + 0.5) * 0.5 - 0.5
                let sy0: Int32 = syf.toInt().coerceIn(0, sh &- 1)
                let sy1: Int32 = kmin(sh &- 1, sy0 &+ 1)
                let wy: Float = (syf - i2f(sy0)).coerceIn(0.0, 1.0)
                let sRo0: Int32 = sy0 &* sw
                let sRo1: Int32 = sy1 &* sw
                let dRo: Int32 = y &* dw
                for x in Swift.stride(from: Int32(0), to: dw, by: 1) {
                    let sxf: Float = (i2f(x) + 0.5) * 0.5 - 0.5
                    let sx0: Int32 = sxf.toInt().coerceIn(0, sw &- 1)
                    let sx1: Int32 = kmin(sw &- 1, sx0 &+ 1)
                    let wx: Float = (sxf - i2f(sx0)).coerceIn(0.0, 1.0)
                    let top: Float = src[sRo0 &+ sx0] + (src[sRo0 &+ sx1] - src[sRo0 &+ sx0]) * wx
                    let bot: Float = src[sRo1 &+ sx0] + (src[sRo1 &+ sx1] - src[sRo1 &+ sx0]) * wx
                    dst[dRo &+ x] = top + (bot - top) * wy
                }
            }
        })
        return dst
    }

}

