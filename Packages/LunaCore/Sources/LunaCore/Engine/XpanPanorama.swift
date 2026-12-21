// 由参考项目 XpanPanorama.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

enum XpanPanorama {
    struct PanoFrame {
        var file: File
        var yawDeg: Float
        var pitchDeg: Float
        var rollDeg: Float
        init(file: File, yawDeg: Float, pitchDeg: Float, rollDeg: Float) {
            self.file = file
            self.yawDeg = yawDeg
            self.pitchDeg = pitchDeg
            self.rollDeg = rollDeg
        }
        func copy(file: File? = nil, yawDeg: Float? = nil, pitchDeg: Float? = nil, rollDeg: Float? = nil) -> PanoFrame {
            PanoFrame(file: file ?? self.file, yawDeg: yawDeg ?? self.yawDeg, pitchDeg: pitchDeg ?? self.pitchDeg, rollDeg: rollDeg ?? self.rollDeg)
        }
    }

    static let MAX_FRAME_W: Int32 = 4096
    static let TARGET_MIN_WIDTH: Int32 = 5200
    static let MAX_SR_SCALE: Float = 1.15
    static func stitch(frames: KList<XpanPanorama.PanoFrame>, iso: Int32, rotation: Int32, filter: XpanFilter, hFovDeg: Float, progress: ((Int32) -> Void)? = nil) throws -> Bitmap {
        if !(frames.isNotEmpty()) { throw LunaError(tr("Không có khung ảnh để ghép Panorama")) }
        progress?(4)
        let ordered: KList<XpanPanorama.PanoFrame> = frames.sortedBy({ (it: XpanPanorama.PanoFrame) -> Float in
            return it.yawDeg
        })
        let baseYaw: Float = ordered.first().yawDeg
        let basePitch: Float = ordered.first().pitchDeg
        let safeFov: Float = hFovDeg.coerceIn(30.0, 86.0)
        let bitmaps: KList<Bitmap> = KList<Bitmap>(ordered.size)
        let yaws: FloatArray = FloatArray(ordered.size)
        let pitches: FloatArray = FloatArray(ordered.size)
        var focalPx: Double = 2800.0
        do {
            defer {
                for b in bitmaps {
                    do {
                        if !b.isRecycled {
                            b.recycle()
                        }
                    } catch {
                    }
                }
            }
            do {
                var refCylW: Int32 = 0
                var refCylH: Int32 = 0
                for idx in ordered.indices {
                    let f: XpanPanorama.PanoFrame = ordered[idx]
                    guard let raw = XpanPanorama.decodeUprightFullSensor(f.file, rotation) else {
                        throw LunaError(tr("Không đọc được khung Panorama"))
                    }
                    let roll: Float = f.rollDeg.coerceIn(-12.0, 12.0)
                    let d1: KPair<Bitmap, Double> = XpanPanorama.projectCylindricalBicubic(raw, safeFov, roll, refCylW, refCylH)
                    let cyl: Bitmap = d1.first
                    let fPx: Double = d1.second
                    if cyl !== raw {
                        raw.recycle()
                    }
                    if idx == 0 {
                        refCylW = cyl.width
                        refCylH = cyl.height
                        focalPx = fPx
                    }
                    _ = bitmaps.add(cyl)
                    yaws[idx] = f.yawDeg - baseYaw
                    pitches[idx] = f.pitchDeg - basePitch
                    progress?(6 &+ ((idx &+ 1) &* 20 / ordered.size))
                }
                let fw: Int32 = bitmaps[0].width
                let fh: Int32 = bitmaps[0].height
                let offsetsX: FloatArray = FloatArray(bitmaps.size)
                let offsetsY: FloatArray = FloatArray(bitmaps.size)
                let validKeep: BooleanArray = BooleanArray(bitmaps.size, { (_: Int32) -> Bool in
                    return true
                })
                let pxPerDeg: Float = d2f(focalPx * Double.pi / 180.0)
                var prevKept: Int32 = 0
                for i in Swift.stride(from: Int32(1), to: bitmaps.size, by: 1) {
                    let predDx: Float = ((yaws[i] - yaws[prevKept]) * pxPerDeg).coerceIn(i2f(fw) * 0.06, i2f(fw) * 0.72)
                    let predDy: Float = ((-(pitches[i] - pitches[prevKept])) * pxPerDeg).coerceIn(i2f(0 &- fh) * 0.16, i2f(fh) * 0.16)
                    let align: XpanPanorama.AlignResult = XpanPanorama.alignPairMultiScale(bitmaps[prevKept], bitmaps[i], predDx, predDy)
                    if align.score < 0.24 || kabs(align.dy) > i2f(fh) * 0.20 || align.dx < i2f(fw) * 0.04 {
                        validKeep[i] = false
                    } else {
                        offsetsX[i] = offsetsX[prevKept] + align.dx
                        offsetsY[i] = offsetsY[prevKept] + align.dy
                        prevKept = i
                    }
                    progress?(26 &+ (i &* 20 / kmax(1, bitmaps.size &- 1)))
                }
                let keptBmps: KList<Bitmap> = KList<Bitmap>()
                let keptOx: KList<Float> = KList<Float>()
                let keptOy: KList<Float> = KList<Float>()
                for i in bitmaps.indices {
                    if validKeep[i] {
                        _ = keptBmps.add(bitmaps[i])
                        _ = keptOx.add(offsetsX[i])
                        _ = keptOy.add(offsetsY[i])
                    } else {
                        bitmaps[i].recycle()
                    }
                }
                bitmaps.clear()
                if keptBmps.isEmpty() {
                    throw LunaError(tr("Không đủ khung hợp lệ để ghép Panorama"))
                }
                let gains: KArray<FloatArray> = KArray<FloatArray>(keptBmps.size, { (_: Int32) -> FloatArray in
                    return FloatArray([1.0, 1.0, 1.0])
                })
                for i in Swift.stride(from: Int32(1), to: keptBmps.size, by: 1) {
                    let dx: Int32 = (keptOx[i] - keptOx[i &- 1]).roundToInt()
                    let dy: Int32 = (keptOy[i] - keptOy[i &- 1]).roundToInt()
                    let g: FloatArray = XpanPanorama.estimateOverlapGain(keptBmps[i &- 1], keptBmps[i], dx, dy)
                    gains[i][0] = (gains[i &- 1][0] * g[0]).coerceIn(0.86, 1.16)
                    gains[i][1] = (gains[i &- 1][1] * g[1]).coerceIn(0.86, 1.16)
                    gains[i][2] = (gains[i &- 1][2] * g[2]).coerceIn(0.86, 1.16)
                }
                progress?(50)
                let stitched: Bitmap = XpanPanorama.composeTwoBandSeam(keptBmps, keptOx, keptOy, gains, { (p: Int32) -> Void in
                    progress?(50 &+ p &* 22 / 100)
                })
                for b in keptBmps {
                    if !b.isRecycled {
                        b.recycle()
                    }
                }
                keptBmps.clear()
                var outBmp: Bitmap = XpanPanorama.cropExactXpan6524(stitched)
                if outBmp !== stitched {
                    stitched.recycle()
                }
                progress?(75)
                outBmp = XpanPanorama.enhanceLuna4iCrisp(outBmp, iso.coerceAtLeast(50), filter, { (p: Int32) -> Void in
                    progress?(75 &+ p &* 17 / 100)
                })
                progress?(92)
                return outBmp
            }
        }
    }

    static func decodeUprightFullSensor(_ file: File, _ fallbackRot: Int32) -> Bitmap? {
        let bounds: BitmapFactory.Options = ({ (this_: BitmapFactory.Options) -> BitmapFactory.Options in
            this_.inJustDecodeBounds = true
            return this_
        })(BitmapFactory.Options())
        _ = BitmapFactory.decodeFile(file.absolutePath, bounds)
        let bw: Int32 = bounds.outWidth
        let bh: Int32 = bounds.outHeight
        if bw <= 0 || bh <= 0 {
            return nil
        }
        let longSide: Int32 = kmax(bw, bh)
        var sample: Int32 = 1
        while longSide / (sample &* 2) >= XpanPanorama.MAX_FRAME_W {
            sample &*= 2
        }
        let opts: BitmapFactory.Options = ({ (this_: BitmapFactory.Options) -> BitmapFactory.Options in
            this_.inSampleSize = sample
            this_.inPreferredConfig = Bitmap.Config.ARGB_8888
            this_.inMutable = false
            return this_
        })(BitmapFactory.Options())
        guard let raw = BitmapFactory.decodeFile(file.absolutePath, opts) else {
            return nil
        }
        let deg: Int32 = fallbackRot
        if deg % 360 == 0 {
            return raw
        }
        let m: Matrix = ({ (this_: Matrix) -> Matrix in
            _ = this_.postRotate(deg.toFloat())
            return this_
        })(Matrix())
        let rot: Bitmap = Bitmap.createBitmap(raw, 0, 0, raw.width, raw.height, m, false)
        if rot !== raw {
            raw.recycle()
        }
        return rot
    }

    static func projectCylindricalBicubic(_ src: Bitmap, _ hFovDeg: Float, _ rollDeg: Float, _ forceW: Int32, _ forceH: Int32) -> KPair<Bitmap, Double> {
        let sw: Int32 = src.width
        let sh: Int32 = src.height
        let srcPx: IntArray = IntArray(sw &* sh)
        src.getPixels(srcPx, 0, sw, 0, 0, sw, sh)
        let halfFovRad: Double = (hFovDeg.toDouble() * Double.pi / 180.0) * 0.5
        let f: Double = (i2d(sw) * 0.5) / ktan(halfFovRad)
        let thetaMax: Double = katan((i2d(sw) * 0.5 - 2.0) / f)
        let absRollRad: Double = kabs(rollDeg.toDouble() * Double.pi / 180.0)
        let rollMargin: Double = (1.0 - ksin(absRollRad) * (sw.toDouble() / i2d(sh) + sh.toDouble() / i2d(sw)) * 0.36).coerceIn(0.86, 1.0)
        let autoW: Int32 = ((d2i(2.0 * f * thetaMax * rollMargin)) / 2) &* 2
        let autoH: Int32 = ((d2i(i2d(sh) * kcos(thetaMax) * rollMargin)) / 2) &* 2
        let dw: Int32 = (forceW > 0 ? forceW : autoW.coerceIn(sw / 2, sw))
        let dh: Int32 = (forceH > 0 ? forceH : autoH.coerceIn(sh / 2, sh))
        let dstPx: IntArray = IntArray(dw &* dh)
        let scx: Double = i2d(sw &- 1) * 0.5
        let scy: Double = i2d(sh &- 1) * 0.5
        let dcx: Double = i2d(dw &- 1) * 0.5
        let dcy: Double = i2d(dh &- 1) * 0.5
        let rollRad: Double = rollDeg.toDouble() * Double.pi / 180.0
        let cosR: Double = kcos(rollRad)
        let sinR: Double = ksin(rollRad)
        let tanTable: DoubleArray = DoubleArray(dw)
        let invCosTable: DoubleArray = DoubleArray(dw)
        for x in Swift.stride(from: Int32(0), to: dw, by: 1) {
            let theta: Double = (i2d(x) - dcx) / f
            tanTable[x] = f * ktan(theta)
            invCosTable[x] = 1.0 / kcos(theta)
        }
        let maxX: Int32 = sw &- 1
        let maxY: Int32 = sh &- 1
        IntStream.range(0, dh).parallel().forEach({ (y: Int32) -> Void in
            let dy: Double = i2d(y) - dcy
            let rowOff: Int32 = y &* dw
            for x in Swift.stride(from: Int32(0), to: dw, by: 1) {
                let rx: Double = tanTable[x]
                let ry: Double = dy * invCosTable[x]
                let sx: Double = (scx + rx * cosR - ry * sinR).coerceIn(0.0, maxX.toDouble())
                let sy: Double = (scy + rx * sinR + ry * cosR).coerceIn(0.0, maxY.toDouble())
                dstPx[rowOff &+ x] = XpanPanorama.sampleCatmullRom(srcPx, sw, sh, sx, sy)
            }
        })
        let dst: Bitmap = Bitmap.createBitmap(dw, dh, Bitmap.Config.ARGB_8888)
        dst.setPixels(dstPx, 0, dw, 0, 0, dw, dh)
        return KPair(dst, f)
    }

    static func sampleCatmullRom(_ px: IntArray, _ w: Int32, _ h: Int32, _ sx: Double, _ sy: Double) -> Int32 {
        let ix: Int32 = kfloor(sx).toInt()
        let iy: Int32 = kfloor(sy).toInt()
        let fx: Float = d2f(sx - i2d(ix))
        let fy: Float = d2f(sy - i2d(iy))
        let fx2: Float = fx * fx
        let fx3: Float = fx2 * fx
        let wx0: Float = -0.5 * fx + fx2 - 0.5 * fx3
        let wx1: Float = 1.0 - 2.5 * fx2 + 1.5 * fx3
        let wx2: Float = 0.5 * fx + 2.0 * fx2 - 1.5 * fx3
        let wx3: Float = -0.5 * fx2 + 0.5 * fx3
        let fy2: Float = fy * fy
        let fy3: Float = fy2 * fy
        let wy0: Float = -0.5 * fy + fy2 - 0.5 * fy3
        let wy1: Float = 1.0 - 2.5 * fy2 + 1.5 * fy3
        let wy2: Float = 0.5 * fy + 2.0 * fy2 - 1.5 * fy3
        let wy3: Float = -0.5 * fy2 + 0.5 * fy3
        let maxX: Int32 = w &- 1
        let maxY: Int32 = h &- 1
        let x0: Int32 = (ix &- 1).coerceIn(0, maxX)
        let x1: Int32 = ix.coerceIn(0, maxX)
        let x2: Int32 = (ix &+ 1).coerceIn(0, maxX)
        let x3: Int32 = (ix &+ 2).coerceIn(0, maxX)
        var rSum: Float = 0.0
        var gSum: Float = 0.0
        var bSum: Float = 0.0
        for j in Swift.stride(from: Int32(0), through: 3, by: 1) {
            let wy: Float = ((j == 0) ? wy0 : (j == 1) ? wy1 : (j == 2) ? wy2 : wy3)
            let yy: Int32 = (iy &- 1 &+ j).coerceIn(0, maxY) &* w
            let c0: Int32 = px[yy &+ x0]
            let c1: Int32 = px[yy &+ x1]
            let c2: Int32 = px[yy &+ x2]
            let c3: Int32 = px[yy &+ x3]
            let t2: Float = i2f((ushr(c0, 16)) & 0xFF) * wx0 + i2f((ushr(c1, 16)) & 0xFF) * wx1
            let t3: Float = t2 + i2f((ushr(c2, 16)) & 0xFF) * wx2
            let rRow: Float = t3 + i2f((ushr(c3, 16)) & 0xFF) * wx3
            let t4: Float = i2f((ushr(c0, 8)) & 0xFF) * wx0 + i2f((ushr(c1, 8)) & 0xFF) * wx1
            let t5: Float = t4 + i2f((ushr(c2, 8)) & 0xFF) * wx2
            let gRow: Float = t5 + i2f((ushr(c3, 8)) & 0xFF) * wx3
            let t6: Float = i2f(c0 & 0xFF) * wx0 + i2f(c1 & 0xFF) * wx1
            let bRow: Float = t6 + i2f(c2 & 0xFF) * wx2 + i2f(c3 & 0xFF) * wx3
            rSum += rRow * wy
            gSum += gRow * wy
            bSum += bRow * wy
        }
        let rr: Int32 = rSum.roundToInt().coerceIn(0, 255)
        let rg: Int32 = gSum.roundToInt().coerceIn(0, 255)
        let rb: Int32 = bSum.roundToInt().coerceIn(0, 255)
        return ((0xFF &<< 24) | (rr &<< 16) | (rg &<< 8) | rb)
    }

    struct AlignResult {
        var dx: Float
        var dy: Float
        var score: Float
        init(dx: Float, dy: Float, score: Float) {
            self.dx = dx
            self.dy = dy
            self.score = score
        }
        func copy(dx: Float? = nil, dy: Float? = nil, score: Float? = nil) -> AlignResult {
            AlignResult(dx: dx ?? self.dx, dy: dy ?? self.dy, score: score ?? self.score)
        }
    }

    static func toFeatureSmall(_ b: Bitmap, _ targetW: Int32, _ edgeEnhance: Bool) -> KPair<FloatArray, KPair<Int32, Int32>> {
        let sw: Int32 = targetW.coerceAtMost(b.width)
        let sh: Int32 = kmax(16, l2i(b.height.toLong() &* i2l(sw) / i2l(b.width)))
        let small: Bitmap = Bitmap.createScaledBitmap(b, sw, sh, true)
        let px: IntArray = IntArray(sw &* sh)
        small.getPixels(px, 0, sw, 0, 0, sw, sh)
        if small !== b {
            small.recycle()
        }
        let luma: FloatArray = FloatArray(sw &* sh)
        for i in px.indices {
            let c: Int32 = px[i]
            let t7: Float = 0.299 * i2f((ushr(c, 16)) & 0xFF) + 0.587 * i2f((ushr(c, 8)) & 0xFF)
            luma[i] = t7 + 0.114 * i2f(c & 0xFF)
        }
        if !edgeEnhance {
            return KPair(luma, (KPair(sw, sh)))
        }
        let feat: FloatArray = FloatArray(sw &* sh)
        for y in Swift.stride(from: Int32(1), to: sh &- 1, by: 1) {
            let rU: Int32 = (y &- 1) &* sw
            let rC: Int32 = y &* sw
            let rD: Int32 = (y &+ 1) &* sw
            for x in Swift.stride(from: Int32(1), to: sw &- 1, by: 1) {
                let t8: Float = (-luma[rU &+ x &- 1]) + luma[rU &+ x &+ 1]
                let t9: Float = t8 - 2.0 * luma[rC &+ x &- 1]
                let t10: Float = t9 + 2.0 * luma[rC &+ x &+ 1]
                let gx: Float = t10 - luma[rD &+ x &- 1] + luma[rD &+ x &+ 1]
                let t11: Float = (-luma[rU &+ x &- 1]) - 2.0 * luma[rU &+ x]
                let t12: Float = t11 - luma[rU &+ x &+ 1] + luma[rD &+ x &- 1]
                let gy: Float = t12 + 2.0 * luma[rD &+ x] + luma[rD &+ x &+ 1]
                let mag: Float = (kabs(gx) + kabs(gy)) * 0.25
                feat[rC &+ x] = luma[rC &+ x] * 0.55 + mag * 0.45
            }
        }
        return KPair(feat, (KPair(sw, sh)))
    }

    static func alignPairMultiScale(_ a: Bitmap, _ b: Bitmap, _ predDx: Float, _ predDy: Float) -> XpanPanorama.AlignResult {
        let cW: Int32 = 240
        let scale1: Float = cW.toFloat() / a.width.toFloat()
        let d13: KPair<FloatArray, KPair<Int32, Int32>> = XpanPanorama.toFeatureSmall(a, cW, false)
        let la1: FloatArray = d13.first
        let dim1: KPair<Int32, Int32> = d13.second
        let d14: KPair<FloatArray, KPair<Int32, Int32>> = XpanPanorama.toFeatureSmall(b, cW, false)
        let lb1: FloatArray = d14.first
        let w1: Int32 = dim1.first
        let h1: Int32 = dim1.second
        let cx0: Int32 = (predDx * scale1).roundToInt()
        let cy0: Int32 = (predDy * scale1).roundToInt()
        let radX: Int32 = kmax(20, (i2f(w1) * 0.28).roundToInt())
        let radY: Int32 = kmax(12, (i2f(h1) * 0.16).roundToInt())
        var bestX1: Int32 = cx0
        var bestY1: Int32 = cy0
        var best1: Float = -1.0
        let minDx: Int32 = kmax(8, cx0 &- radX)
        let maxDx: Int32 = kmin(f2i(i2f(w1) * 0.80), cx0 &+ radX)
        let minDy: Int32 = kmax((0 &- f2i(i2f(h1) * 0.22)), cy0 &- radY)
        let maxDy: Int32 = kmin(f2i(i2f(h1) * 0.22), cy0 &+ radY)
        var dx: Int32 = minDx
        while dx <= maxDx {
            var dy: Int32 = minDy
            while dy <= maxDy {
                let sc: Float = XpanPanorama.zncc(la1, lb1, w1, h1, dx, dy, 2)
                if sc > best1 {
                    best1 = sc
                    bestX1 = dx
                    bestY1 = dy
                }
                dy &+= 2
            }
            dx &+= 2
        }
        let mW: Int32 = 560
        let scale2: Float = mW.toFloat() / a.width.toFloat()
        let d15: KPair<FloatArray, KPair<Int32, Int32>> = XpanPanorama.toFeatureSmall(a, mW, true)
        let la2: FloatArray = d15.first
        let dim2: KPair<Int32, Int32> = d15.second
        let d16: KPair<FloatArray, KPair<Int32, Int32>> = XpanPanorama.toFeatureSmall(b, mW, true)
        let lb2: FloatArray = d16.first
        let w2: Int32 = dim2.first
        let h2: Int32 = dim2.second
        let x2Start: Int32 = (i2f(bestX1) * (scale2 / scale1)).roundToInt()
        let y2Start: Int32 = (i2f(bestY1) * (scale2 / scale1)).roundToInt()
        var bestX2: Int32 = x2Start
        var bestY2: Int32 = y2Start
        var best2: Float = -1.0
        for ox in Swift.stride(from: Int32(-6), through: 6, by: 1) {
            for oy in Swift.stride(from: Int32(-6), through: 6, by: 1) {
                let sc: Float = XpanPanorama.zncc(la2, lb2, w2, h2, x2Start &+ ox, y2Start &+ oy, 2)
                if sc > best2 {
                    best2 = sc
                    bestX2 = x2Start &+ ox
                    bestY2 = y2Start &+ oy
                }
            }
        }
        let fW: Int32 = 1280
        let scale3: Float = fW.toFloat() / a.width.toFloat()
        let d17: KPair<FloatArray, KPair<Int32, Int32>> = XpanPanorama.toFeatureSmall(a, fW, true)
        let la3: FloatArray = d17.first
        let dim3: KPair<Int32, Int32> = d17.second
        let d18: KPair<FloatArray, KPair<Int32, Int32>> = XpanPanorama.toFeatureSmall(b, fW, true)
        let lb3: FloatArray = d18.first
        let w3: Int32 = dim3.first
        let h3: Int32 = dim3.second
        let x3Start: Int32 = (i2f(bestX2) * (scale3 / scale2)).roundToInt()
        let y3Start: Int32 = (i2f(bestY2) * (scale3 / scale2)).roundToInt()
        var bestX3: Int32 = x3Start
        var bestY3: Int32 = y3Start
        var best3: Float = -1.0
        for ox in Swift.stride(from: Int32(-4), through: 4, by: 1) {
            for oy in Swift.stride(from: Int32(-4), through: 4, by: 1) {
                let sc: Float = XpanPanorama.zncc(la3, lb3, w3, h3, x3Start &+ ox, y3Start &+ oy, 3)
                if sc > best3 {
                    best3 = sc
                    bestX3 = x3Start &+ ox
                    bestY3 = y3Start &+ oy
                }
            }
        }
        let sL: Float = XpanPanorama.zncc(la3, lb3, w3, h3, bestX3 &- 1, bestY3, 2)
        let sC: Float = XpanPanorama.zncc(la3, lb3, w3, h3, bestX3, bestY3, 2)
        let sR: Float = XpanPanorama.zncc(la3, lb3, w3, h3, bestX3 &+ 1, bestY3, 2)
        let sU: Float = XpanPanorama.zncc(la3, lb3, w3, h3, bestX3, bestY3 &- 1, 2)
        let sD: Float = XpanPanorama.zncc(la3, lb3, w3, h3, bestX3, bestY3 &+ 1, 2)
        let denomX: Float = (sL - 2.0 * sC + sR)
        let subX: Float = (kabs(denomX) > 1e-5 ? ((sL - sR) / (2.0 * denomX)).coerceIn(-0.5, 0.5) : 0.0)
        let denomY: Float = (sU - 2.0 * sC + sD)
        let subY: Float = (kabs(denomY) > 1e-5 ? ((sU - sD) / (2.0 * denomY)).coerceIn(-0.5, 0.5) : 0.0)
        return XpanPanorama.AlignResult(dx: (i2f(bestX3) + subX) / scale3, dy: (i2f(bestY3) + subY) / scale3, score: kmax(best2, kmax(best3, sC)))
    }

    static func zncc(_ a: FloatArray, _ b: FloatArray, _ w: Int32, _ h: Int32, _ dx: Int32, _ dy: Int32, _ step: Int32) -> Float {
        let xStart: Int32 = kmax(1, dx &+ 1)
        let xEnd: Int32 = kmin(w &- 1, w &+ dx &- 1)
        let yStart: Int32 = kmax(1, dy &+ 1)
        let yEnd: Int32 = kmin(h &- 1, h &+ dy &- 1)
        if xEnd &- xStart < w / 7 || yEnd &- yStart < h / 2 {
            return -1.0
        }
        var sumA: Double = 0.0
        var sumB: Double = 0.0
        var count: Int32 = 0
        var y: Int32 = yStart
        while y < yEnd {
            let rowA: Int32 = y &* w
            let rowB: Int32 = (y &- dy) &* w &- dx
            var x: Int32 = xStart
            while x < xEnd {
                sumA += f2d(a[rowA &+ x])
                sumB += f2d(b[rowB &+ x])
                count &+= 1
                x &+= step
            }
            y &+= step
        }
        if count < 40 {
            return -1.0
        }
        let meanA: Float = d2f(sumA / i2d(count))
        let meanB: Float = d2f(sumB / i2d(count))
        var num: Double = 0.0
        var denA: Double = 0.0
        var denB: Double = 0.0
        y = yStart
        while y < yEnd {
            let rowA: Int32 = y &* w
            let rowB: Int32 = (y &- dy) &* w &- dx
            var x: Int32 = xStart
            while x < xEnd {
                let da: Float = a[rowA &+ x] - meanA
                let db: Float = b[rowB &+ x] - meanB
                num += f2d(da * db)
                denA += f2d(da * da)
                denB += f2d(db * db)
                x &+= step
            }
            y &+= step
        }
        let denom: Double = ksqrt(denA * denB)
        return (denom > 1e-4 ? d2f(num / denom) : -1.0)
    }

    static func estimateOverlapGain(_ a: Bitmap, _ b: Bitmap, _ dx: Int32, _ dy: Int32) -> FloatArray {
        let w: Int32 = a.width
        let h: Int32 = a.height
        let xStart: Int32 = kmax(0, dx)
        let xEnd: Int32 = kmin(w, w &+ dx)
        let yStart: Int32 = kmax(0, dy)
        let yEnd: Int32 = kmin(h, h &+ dy)
        if xEnd &- xStart < 32 || yEnd &- yStart < 32 {
            return FloatArray([1.0, 1.0, 1.0])
        }
        let stepX: Int32 = kmax(4, (xEnd &- xStart) / 48)
        let stepY: Int32 = kmax(4, (yEnd &- yStart) / 36)
        var rA: Double = 0.0
        var gA: Double = 0.0
        var bA: Double = 0.0
        var rB: Double = 0.0
        var gB: Double = 0.0
        var bB: Double = 0.0
        var y: Int32 = yStart
        while y < yEnd {
            var x: Int32 = xStart
            while x < xEnd {
                let ca: Int32 = a.getPixel(x, y)
                let cb: Int32 = b.getPixel(x &- dx, y &- dy)
                rA += i2d((ushr(ca, 16)) & 0xFF)
                gA += i2d((ushr(ca, 8)) & 0xFF)
                bA += i2d(ca & 0xFF)
                rB += i2d((ushr(cb, 16)) & 0xFF)
                gB += i2d((ushr(cb, 8)) & 0xFF)
                bB += i2d(cb & 0xFF)
                x &+= stepX
            }
            y &+= stepY
        }
        return FloatArray([(rB > 100.0 ? d2f(rA / rB).coerceIn(0.88, 1.14) : 1.0), (gB > 100.0 ? d2f(gA / gB).coerceIn(0.88, 1.14) : 1.0), (bB > 100.0 ? d2f(bA / bB).coerceIn(0.88, 1.14) : 1.0)])
    }

    static func composeTwoBandSeam(_ bmps: KList<Bitmap>, _ oxList: KList<Float>, _ oyList: KList<Float>, _ gains: KArray<FloatArray>, _ progress: @escaping (Int32) -> Void) -> Bitmap {
        let fw: Int32 = bmps[0].width
        let fh: Int32 = bmps[0].height
        let n: Int32 = bmps.size
        if n == 1 {
            return bmps[0].copy(Bitmap.Config.ARGB_8888, true)
        }
        var minY: Float = Float.infinity
        var maxY: Float = -Float.infinity
        for i in Swift.stride(from: Int32(0), to: n, by: 1) {
            minY = kmin(minY, oyList[i])
            maxY = kmax(maxY, oyList[i])
        }
        let validTop: Int32 = maxY.roundToInt()
        let validBottom: Int32 = (minY + i2f(fh)).roundToInt()
        let outH: Int32 = (validBottom &- validTop).coerceIn(fh / 2, fh)
        let outW: Int32 = (oxList.last() + i2f(fw)).roundToInt().coerceAtLeast(fw)
        let seams: KArray<IntArray> = KArray<IntArray>(n &- 1, { (_: Int32) -> IntArray in
            return IntArray(outH)
        })
        let ovLefts: IntArray = IntArray(n &- 1)
        let ovRights: IntArray = IntArray(n &- 1)
        for k in Swift.stride(from: Int32(1), to: n, by: 1) {
            let oxPrev: Int32 = oxList[k &- 1].roundToInt()
            let oxCurr: Int32 = oxList[k].roundToInt()
            let ovL: Int32 = kmax(oxPrev, oxCurr)
            let ovR: Int32 = kmin(oxPrev &+ fw, oxCurr &+ fw)
            ovLefts[k &- 1] = ovL
            ovRights[k &- 1] = ovR
            seams[k &- 1] = XpanPanorama.findOptimalSeamGradient(bmps[k &- 1], bmps[k], oxPrev, oyList[k &- 1].roundToInt(), oxCurr, oyList[k].roundToInt(), validTop, outH, ovL, ovR)
            progress(k &* 28 / (n &- 1))
        }
        let out: Bitmap = Bitmap.createBitmap(outW, outH, Bitmap.Config.ARGB_8888)
        let rowBuf: IntArray = IntArray(outW)
        let frameRows: KArray<IntArray> = KArray<IntArray>(n, { (_: Int32) -> IntArray in
            return IntArray(fw)
        })
        let oxInt: IntArray = IntArray(n, { (it: Int32) -> Int32 in
            return oxList[it].roundToInt()
        })
        let oyInt: IntArray = IntArray(n, { (it: Int32) -> Int32 in
            return oyList[it].roundToInt()
        })
        let maxBand: Int32 = 320
        let c1R: FloatArray = FloatArray(maxBand)
        let c1G: FloatArray = FloatArray(maxBand)
        let c1B: FloatArray = FloatArray(maxBand)
        let c2R: FloatArray = FloatArray(maxBand)
        let c2G: FloatArray = FloatArray(maxBand)
        let c2B: FloatArray = FloatArray(maxBand)
        let lo1R: FloatArray = FloatArray(maxBand)
        let lo1G: FloatArray = FloatArray(maxBand)
        let lo1B: FloatArray = FloatArray(maxBand)
        let lo2R: FloatArray = FloatArray(maxBand)
        let lo2G: FloatArray = FloatArray(maxBand)
        let lo2B: FloatArray = FloatArray(maxBand)
        for y in Swift.stride(from: Int32(0), to: outH, by: 1) {
            let gy: Int32 = validTop &+ y
            for k in Swift.stride(from: Int32(0), to: n, by: 1) {
                let sy: Int32 = (gy &- oyInt[k]).coerceIn(0, fh &- 1)
                bmps[k].getPixels(frameRows[k], 0, fw, 0, sy, fw, 1)
            }
            let r0: IntArray = frameRows[0]
            let start0: Int32 = oxInt[0]
            let len0: Int32 = kmin(fw, outW &- start0)
            if len0 > 0 {
                System.arraycopy(r0, 0, rowBuf, start0, len0)
            }
            for k in Swift.stride(from: Int32(1), to: n, by: 1) {
                let ox: Int32 = oxInt[k]
                let seamX: Int32 = seams[k &- 1][y]
                let ovW: Int32 = kmax(16, ovRights[k &- 1] &- ovLefts[k &- 1])
                let halfLow: Int32 = (i2f(ovW) * 0.14).roundToInt().coerceIn(36, 72)
                let halfHigh: Int32 = (i2f(ovW) * 0.015).roundToInt().coerceIn(5, 8)
                let pad: Int32 = 24
                let bLeft: Int32 = kmax(ox, seamX &- halfLow)
                let bRight: Int32 = kmin(kmin(outW, ox &+ fw), seamX &+ halfLow)
                let rk: IntArray = frameRows[k]
                let gr: Float = gains[k][0]
                let gg: Float = gains[k][1]
                let gb: Float = gains[k][2]
                if bRight > bLeft {
                    let regL: Int32 = kmax(ox, bLeft &- pad)
                    let regR: Int32 = kmin(kmin(outW, ox &+ fw), bRight &+ pad)
                    let len: Int32 = kmin(maxBand, regR &- regL)
                    if len > 0 {
                        for i in Swift.stride(from: Int32(0), to: len, by: 1) {
                            let gx: Int32 = regL &+ i
                            let p1: Int32 = rowBuf[gx]
                            let p2: Int32 = rk[gx &- ox]
                            c1R[i] = i2f((ushr(p1, 16)) & 0xFF)
                            c1G[i] = i2f((ushr(p1, 8)) & 0xFF)
                            c1B[i] = i2f(p1 & 0xFF)
                            c2R[i] = (i2f((ushr(p2, 16)) & 0xFF) * gr).coerceIn(0.0, 255.0)
                            c2G[i] = (i2f((ushr(p2, 8)) & 0xFF) * gg).coerceIn(0.0, 255.0)
                            c2B[i] = (i2f(p2 & 0xFF) * gb).coerceIn(0.0, 255.0)
                        }
                        let blurR: Int32 = kmin(20, kmax(4, len / 6))
                        XpanPanorama.boxBlur1D(c1R, lo1R, len, blurR)
                        XpanPanorama.boxBlur1D(c1G, lo1G, len, blurR)
                        XpanPanorama.boxBlur1D(c1B, lo1B, len, blurR)
                        XpanPanorama.boxBlur1D(c2R, lo2R, len, blurR)
                        XpanPanorama.boxBlur1D(c2G, lo2G, len, blurR)
                        XpanPanorama.boxBlur1D(c2B, lo2B, len, blurR)
                        let lowSpan: Float = kmax(1, bRight &- bLeft).toFloat()
                        let hiLeft: Int32 = seamX &- halfHigh
                        let hiSpan: Float = kmax(1, halfHigh &* 2).toFloat()
                        for gx in Swift.stride(from: bLeft, to: kmin(regL &+ len, bRight), by: 1) {
                            let i: Int32 = gx &- regL
                            let tLow: Float = (i2f(gx &- bLeft) / lowSpan).coerceIn(0.0, 1.0)
                            let wLow2: Float = 0.5 - 0.5 * kcos(f2d(tLow) * Double.pi).toFloat()
                            let wLow1: Float = 1.0 - wLow2
                            let tHi: Float = (i2f(gx &- hiLeft) / hiSpan).coerceIn(0.0, 1.0)
                            let wHi2: Float = 0.5 - 0.5 * kcos(f2d(tHi) * Double.pi).toFloat()
                            let wHi1: Float = 1.0 - wHi2
                            let rLow: Float = lo1R[i] * wLow1 + lo2R[i] * wLow2
                            let gLow: Float = lo1G[i] * wLow1 + lo2G[i] * wLow2
                            let bLow: Float = lo1B[i] * wLow1 + lo2B[i] * wLow2
                            let rHi: Float = (c1R[i] - lo1R[i]) * wHi1 + (c2R[i] - lo2R[i]) * wHi2
                            let gHi: Float = (c1G[i] - lo1G[i]) * wHi1 + (c2G[i] - lo2G[i]) * wHi2
                            let bHi: Float = (c1B[i] - lo1B[i]) * wHi1 + (c2B[i] - lo2B[i]) * wHi2
                            let rr: Int32 = (rLow + rHi).roundToInt().coerceIn(0, 255)
                            let rg: Int32 = (gLow + gHi).roundToInt().coerceIn(0, 255)
                            let rb: Int32 = (bLow + bHi).roundToInt().coerceIn(0, 255)
                            rowBuf[gx] = ((0xFF &<< 24) | (rr &<< 16) | (rg &<< 8) | rb)
                        }
                    }
                }
                for x in Swift.stride(from: kmax(ox, bRight), to: kmin(outW, ox &+ fw), by: 1) {
                    let sx: Int32 = x &- ox
                    let c2: Int32 = rk[sx]
                    let rr: Int32 = (i2f((ushr(c2, 16)) & 0xFF) * gr).roundToInt().coerceIn(0, 255)
                    let rg: Int32 = (i2f((ushr(c2, 8)) & 0xFF) * gg).roundToInt().coerceIn(0, 255)
                    let rb: Int32 = (i2f(c2 & 0xFF) * gb).roundToInt().coerceIn(0, 255)
                    rowBuf[x] = ((0xFF &<< 24) | (rr &<< 16) | (rg &<< 8) | rb)
                }
            }
            out.setPixels(rowBuf, 0, outW, 0, y, outW, 1)
            if y % 64 == 0 {
                progress(28 &+ (y &* 72 / kmax(1, outH)))
            }
        }
        return out
    }

    static func boxBlur1D(_ src: FloatArray, _ dst: FloatArray, _ len: Int32, _ radius: Int32) {
        var acc: Float = 0.0
        let win: Int32 = radius &* 2 &+ 1
        for k in Swift.stride(from: (0 &- radius), through: radius, by: 1) {
            acc += src[k.coerceIn(0, len &- 1)]
        }
        dst[0] = acc / i2f(win)
        for i in Swift.stride(from: Int32(1), to: len, by: 1) {
            let outIdx: Int32 = (i &- radius &- 1).coerceIn(0, len &- 1)
            let inIdx: Int32 = (i &+ radius).coerceIn(0, len &- 1)
            acc += src[inIdx] - src[outIdx]
            dst[i] = acc / i2f(win)
        }
    }

    static func findOptimalSeamGradient(_ a: Bitmap, _ b: Bitmap, _ oxA: Int32, _ oyA: Int32, _ oxB: Int32, _ oyB: Int32, _ validTop: Int32, _ outH: Int32, _ ovL: Int32, _ ovR: Int32) -> IntArray {
        let mid: Int32 = (ovL &+ ovR) / 2
        let ovW: Int32 = ovR &- ovL
        if ovW < 32 {
            return IntArray(outH, { (_: Int32) -> Int32 in
                return mid
            })
        }
        let cols: Int32 = 96
        let rows: Int32 = 144
        let cost: KArray<FloatArray> = KArray<FloatArray>(rows, { (_: Int32) -> FloatArray in
            return FloatArray(cols)
        })
        let back: KArray<IntArray> = KArray<IntArray>(rows, { (_: Int32) -> IntArray in
            return IntArray(cols)
        })
        let margin: Int32 = f2i(i2f(ovW) * 0.12)
        let span: Int32 = kmax(12, ovW &- 2 &* margin)
        let lumaA: KArray<FloatArray> = KArray<FloatArray>(rows, { (_: Int32) -> FloatArray in
            return FloatArray(cols)
        })
        let lumaB: KArray<FloatArray> = KArray<FloatArray>(rows, { (_: Int32) -> FloatArray in
            return FloatArray(cols)
        })
        let colorDiff: KArray<FloatArray> = KArray<FloatArray>(rows, { (_: Int32) -> FloatArray in
            return FloatArray(cols)
        })
        for r in Swift.stride(from: Int32(0), to: rows, by: 1) {
            let gy: Int32 = validTop &+ (r &* (outH &- 1) / kmax(1, rows &- 1))
            let ya: Int32 = (gy &- oyA).coerceIn(0, a.height &- 1)
            let yb: Int32 = (gy &- oyB).coerceIn(0, b.height &- 1)
            for c in Swift.stride(from: Int32(0), to: cols, by: 1) {
                let gx: Int32 = ovL &+ margin &+ (c &* span / kmax(1, cols &- 1))
                let xa: Int32 = (gx &- oxA).coerceIn(0, a.width &- 1)
                let xb: Int32 = (gx &- oxB).coerceIn(0, b.width &- 1)
                let ca: Int32 = a.getPixel(xa, ya)
                let cb: Int32 = b.getPixel(xb, yb)
                let ra: Int32 = ((ushr(ca, 16)) & 0xFF)
                let ga: Int32 = ((ushr(ca, 8)) & 0xFF)
                let ba: Int32 = (ca & 0xFF)
                let rb: Int32 = ((ushr(cb, 16)) & 0xFF)
                let gb: Int32 = ((ushr(cb, 8)) & 0xFF)
                let bb: Int32 = (cb & 0xFF)
                lumaA[r][c] = 0.299 * i2f(ra) + 0.587 * i2f(ga) + 0.114 * i2f(ba)
                lumaB[r][c] = 0.299 * i2f(rb) + 0.587 * i2f(gb) + 0.114 * i2f(bb)
                let t19: Float = i2f(kabs(ra &- rb)) * 0.30 + i2f(kabs(ga &- gb)) * 0.55
                colorDiff[r][c] = t19 + i2f(kabs(ba &- bb)) * 0.15
            }
        }
        for r in Swift.stride(from: Int32(0), to: rows, by: 1) {
            let rU: Int32 = kmax(0, r &- 1)
            let rD: Int32 = kmin(rows &- 1, r &+ 1)
            for c in Swift.stride(from: Int32(0), to: cols, by: 1) {
                let cL: Int32 = kmax(0, c &- 1)
                let cR: Int32 = kmin(cols &- 1, c &+ 1)
                let gradAx: Float = lumaA[r][cR] - lumaA[r][cL]
                let gradAy: Float = lumaA[rD][c] - lumaA[rU][c]
                let gradBx: Float = lumaB[r][cR] - lumaB[r][cL]
                let gradBy: Float = lumaB[rD][c] - lumaB[rU][c]
                let gradDiff: Float = (kabs(gradAx - gradBx) + kabs(gradAy - gradBy)) * 0.65
                let centerBias: Float = kabs(i2f(c) - i2f(cols) / 2.0) * 0.45
                let energy: Float = colorDiff[r][c] + gradDiff + centerBias
                if r == 0 {
                    cost[0][c] = energy
                } else {
                    var bestP: Int32 = c
                    var bestV: Float = cost[r &- 1][c]
                    if c > 0 {
                        let vL: Float = cost[r &- 1][c &- 1] + 1.2
                        if vL < bestV {
                            bestV = vL
                            bestP = c &- 1
                        }
                    }
                    if c &+ 1 < cols {
                        let vR: Float = cost[r &- 1][c &+ 1] + 1.2
                        if vR < bestV {
                            bestV = vR
                            bestP = c &+ 1
                        }
                    }
                    cost[r][c] = energy + bestV
                    back[r][c] = bestP
                }
            }
        }
        var bestEnd: Int32 = cols / 2
        var bestVal: Float = Float.infinity
        for c in Swift.stride(from: Int32(0), to: cols, by: 1) {
            if cost[rows &- 1][c] < bestVal {
                bestVal = cost[rows &- 1][c]
                bestEnd = c
            }
        }
        let coarseX: FloatArray = FloatArray(rows)
        var cur: Int32 = bestEnd
        for r in Swift.stride(from: rows &- 1, through: 0, by: -1) {
            coarseX[r] = i2f(ovL &+ margin &+ (cur &* span / kmax(1, cols &- 1)))
            cur = back[r][cur]
        }
        let smoothX: FloatArray = FloatArray(rows)
        for r in Swift.stride(from: Int32(0), to: rows, by: 1) {
            var s: Float = 0.0
            var cnt: Int32 = 0
            for k in Swift.stride(from: Int32(-2), through: 2, by: 1) {
                let rr: Int32 = (r &+ k).coerceIn(0, rows &- 1)
                s += coarseX[rr]
                cnt &+= 1
            }
            smoothX[r] = s / i2f(cnt)
        }
        let seam: IntArray = IntArray(outH)
        for y in Swift.stride(from: Int32(0), to: outH, by: 1) {
            let rf: Float = y.toFloat() * i2f(rows &- 1) / i2f(kmax(1, outH &- 1))
            let r0: Int32 = rf.toInt().coerceIn(0, rows &- 2)
            let frac: Float = rf - i2f(r0)
            seam[y] = (smoothX[r0] * (1.0 - frac) + smoothX[r0 &+ 1] * frac).roundToInt()
        }
        return seam
    }

    static func cropExactXpan6524(_ src: Bitmap) -> Bitmap {
        let targetRatio: Float = 65.0 / 24.0
        let w: Int32 = src.width
        let h: Int32 = src.height
        let curRatio: Float = w.toFloat() / h.toFloat()
        var cw: Int32 = w
        var ch: Int32 = h
        if curRatio > targetRatio {
            cw = (i2f(h) * targetRatio).roundToInt().coerceAtMost(w)
        } else {
            ch = (i2f(w) / targetRatio).roundToInt().coerceAtMost(h)
        }
        cw = (cw / 2) &* 2
        ch = (ch / 2) &* 2
        let x0: Int32 = kmax(0, (w &- cw) / 2)
        let y0: Int32 = kmax(0, (h &- ch) / 2)
        if x0 == 0 && y0 == 0 && cw == w && ch == h {
            return src
        }
        return Bitmap.createBitmap(src, x0, y0, cw, ch)
    }

    static func enhanceLuna4iCrisp(_ src: Bitmap, _ iso: Int32, _ filter: XpanFilter, _ progress: @escaping (Int32) -> Void) -> Bitmap {
        var bmp: Bitmap = src
        MultiFrame.coreCap = 8
        if !filter.isIdentity && !filter.isPureAi {
            let w: Int32 = bmp.width
            let h: Int32 = bmp.height
            let px: IntArray = IntArray(w &* h)
            bmp.getPixels(px, 0, w, 0, 0, w, h)
            let proc: (IntArray, Int32, Int32) -> Void = filter.processor()
            let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, 8)
            let chunk: Int32 = (px.size &+ cores &- 1) / cores
            IntStream.range(0, cores).parallel().forEach({ (k: Int32) -> Void in
                let from: Int32 = k &* chunk
                let to: Int32 = kmin(px.size, from &+ chunk)
                if from < to {
                    proc(px, from, to)
                }
            })
            bmp.setPixels(px, 0, w, 0, 0, w, h)
        }
        progress(25)
        do {
            if iso >= 250 {
                MultiFrame.denoiseChroma(bmp: bmp, strength: (iso >= 800 ? 0.78 : 0.60))
            }
            let sharpAmt: Float = (1.18 + filter.sharp * 0.48).coerceIn(0.95, 1.68)
            let refined: Bitmap = MultiFrame.refine(src: bmp, amount: sharpAmt, thr: 7.5, kern: MultiFrame.K_FINE)
            if refined !== bmp {
                bmp.recycle()
                bmp = refined
            }
        } catch {
        }
        progress(58)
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
        progress(78)
        if bmp.width < XpanPanorama.TARGET_MIN_WIDTH {
            let srScale: Float = kmin(XpanPanorama.MAX_SR_SCALE, XpanPanorama.TARGET_MIN_WIDTH.toFloat() / bmp.width.toFloat())
            if srScale > 1.04 {
                do {
                    let tw: Int32 = ((i2f(bmp.width) * srScale).roundToInt() / 2) &* 2
                    let th: Int32 = ((i2f(bmp.height) * srScale).roundToInt() / 2) &* 2
                    let up: Bitmap = MultiFrame.upscale(src: bmp, outW: tw, outH: th)
                    if up !== bmp {
                        bmp.recycle()
                        bmp = up
                    }
                } catch {
                }
            }
        }
        progress(92)
        bmp = FilmFx.apply(bmp, filter)
        progress(100)
        return bmp
    }

}

