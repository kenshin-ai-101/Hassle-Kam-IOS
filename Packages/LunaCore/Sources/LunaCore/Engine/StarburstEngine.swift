// 由参考项目 StarburstEngine.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

enum StarburstEngine {
    struct StopSpec {
        var stop: Int32
        var label: String
        var rays: Int32
        var rotDeg: Float
        var lenScale: Float
        var intensity: Float
        var thinness: Float
        init(stop: Int32, label: String, rays: Int32, rotDeg: Float, lenScale: Float, intensity: Float, thinness: Float) {
            self.stop = stop
            self.label = label
            self.rays = rays
            self.rotDeg = rotDeg
            self.lenScale = lenScale
            self.intensity = intensity
            self.thinness = thinness
        }
        func copy(stop: Int32? = nil, label: String? = nil, rays: Int32? = nil, rotDeg: Float? = nil, lenScale: Float? = nil, intensity: Float? = nil, thinness: Float? = nil) -> StopSpec {
            StopSpec(stop: stop ?? self.stop, label: label ?? self.label, rays: rays ?? self.rays, rotDeg: rotDeg ?? self.rotDeg, lenScale: lenScale ?? self.lenScale, intensity: intensity ?? self.intensity, thinness: thinness ?? self.thinness)
        }
    }

    static let STOPS: KList<StarburstEngine.StopSpec> = KList<StarburstEngine.StopSpec>([StarburstEngine.StopSpec(stop: 0, label: "f/1.48", rays: 0, rotDeg: 0.0, lenScale: 0.0, intensity: 0.0, thinness: 1.0), StarburstEngine.StopSpec(stop: 1, label: "f/1.8", rays: 6, rotDeg: 6.0, lenScale: 0.78, intensity: 0.84, thinness: 1.08), StarburstEngine.StopSpec(stop: 2, label: "f/2.8", rays: 8, rotDeg: 18.0, lenScale: 1.12, intensity: 0.94, thinness: 0.88), StarburstEngine.StopSpec(stop: 3, label: "f/4", rays: 10, rotDeg: 30.0, lenScale: 1.48, intensity: 1.00, thinness: 0.76)])
    static func spec(_ stop: Int32) -> StarburstEngine.StopSpec {
        return StarburstEngine.STOPS[stop.coerceIn(0, StarburstEngine.STOPS.lastIndex)]
    }

    struct LightSource {
        var nx: Float
        var ny: Float
        var radiusNorm: Float
        var strength: Float
        var r: Int32
        var g: Int32
        var b: Int32
        var alpha: Float
        init(nx: Float, ny: Float, radiusNorm: Float, strength: Float, r: Int32, g: Int32, b: Int32, alpha: Float = 1.0) {
            self.nx = nx
            self.ny = ny
            self.radiusNorm = radiusNorm
            self.strength = strength
            self.r = r
            self.g = g
            self.b = b
            self.alpha = alpha
        }
        func copy(nx: Float? = nil, ny: Float? = nil, radiusNorm: Float? = nil, strength: Float? = nil, r: Int32? = nil, g: Int32? = nil, b: Int32? = nil, alpha: Float? = nil) -> LightSource {
            LightSource(nx: nx ?? self.nx, ny: ny ?? self.ny, radiusNorm: radiusNorm ?? self.radiusNorm, strength: strength ?? self.strength, r: r ?? self.r, g: g ?? self.g, b: b ?? self.b, alpha: alpha ?? self.alpha)
        }
    }

    static let PSF_SIZE: Int32 = 256
    static let psfCache: KArray<Bitmap?> = KArray<Bitmap?>(4) { _ in nil }
    static func getPsfBitmap(_ stop: Int32) -> Bitmap? {
        if !(stop >= 1 && stop <= 3) {
            return nil
        }
        let cached: Bitmap? = StarburstEngine.psfCache[stop]
        if cached != nil && !cached!.isRecycled {
            return cached
        }
        let sp: StarburstEngine.StopSpec = StarburstEngine.spec(stop)
        let axes: Int32 = sp.rays / 2
        if axes <= 0 {
            return nil
        }
        let size: Int32 = StarburstEngine.PSF_SIZE
        let half: Float = i2f(size &- 1) * 0.5
        let invHalf: Float = 1.0 / half
        let px: IntArray = IntArray(size &* size)
        let cosArr: FloatArray = FloatArray(axes)
        let sinArr: FloatArray = FloatArray(axes)
        let lenArr: FloatArray = FloatArray(axes)
        let aArr: FloatArray = FloatArray(axes)
        let stepRad: Double = Double.pi / i2d(axes)
        for k in Swift.stride(from: Int32(0), to: axes, by: 1) {
            let ang: Double = i2d(k) * stepRad
            cosArr[k] = kcos(ang).toFloat()
            sinArr[k] = ksin(ang).toFloat()
            lenArr[k] = ((axes >= 4 && (k & 1) == 1) ? 0.86 : (axes >= 5 && (k % 3) == 2) ? 0.93 : 1.0)
            aArr[k] = (axes >= 4 && (k & 1) == 1 ? 0.88 : 1.0)
        }
        let chromatic: Float = (stop >= 2 ? 0.048 : 0.018)
        let thin: Float = sp.thinness
        for y in Swift.stride(from: Int32(0), to: size, by: 1) {
            let dy: Float = (i2f(y) - half) * invHalf
            let row: Int32 = y &* size
            for x in Swift.stride(from: Int32(0), to: size, by: 1) {
                let dx: Float = (i2f(x) - half) * invHalf
                let r2: Float = dx * dx + dy * dy
                if r2 >= 1.0 {
                    px[row &+ x] = 0
                    continue
                }
                let r: Float = ksqrt(r2)
                let edgeFade: Float = (1.0 - r) * (1.0 - r)
                let airyCore: Float = 0.88 * kexp((-r2) * 105.0)
                let innerHalo: Float = 0.36 * kexp((-r) * 6.8) * (1.0 - r)
                let veilGlow: Float = 0.13 * kexp((-r) * 3.0) * edgeFade
                var accR: Float = airyCore + innerHalo + veilGlow
                var accG: Float = airyCore + innerHalo + veilGlow
                var accB: Float = airyCore + innerHalo + veilGlow
                for k in Swift.stride(from: Int32(0), to: axes, by: 1) {
                    let ca: Float = cosArr[k]
                    let sa: Float = sinArr[k]
                    let uRaw: Float = kabs(dx * ca + dy * sa) / lenArr[k]
                    if uRaw >= 1.0 {
                        continue
                    }
                    let v: Float = kabs((-dx) * sa + dy * ca)
                    let sigCore: Float = (0.0052 + 0.0145 * uRaw) * thin
                    let sigWing: Float = (0.0165 + 0.0480 * uRaw) * thin
                    let vCore: Float = v / sigCore
                    let vWing: Float = v / sigWing
                    let gCore: Float = (vCore < 4.5 ? kexp(-0.5 * vCore * vCore) : 0.0)
                    let gWing: Float = (vWing < 4.5 ? kexp(-0.5 * vWing * vWing) : 0.0)
                    let trans: Float = 0.78 * gCore + 0.24 * gWing
                    if trans < 0.0005 {
                        continue
                    }
                    let wA: Float = aArr[k]
                    let uG: Float = uRaw
                    let fadeG: Float = kexp(-3.55 * uG) * (1.0 - uG) * (1.0 - uG)
                    let valG: Float = fadeG * trans * wA
                    let uR: Float = (uRaw * (1.0 - chromatic)).coerceAtMost(1.0)
                    let uB: Float = (uRaw * (1.0 + chromatic)).coerceAtMost(1.0)
                    let fadeR: Float = kexp(-3.55 * uR) * (1.0 - uR) * (1.0 - uR)
                    let fadeB: Float = kexp(-3.55 * uB) * (1.0 - uB) * (1.0 - uB)
                    accR += (valG * 0.78 + fadeR * trans * wA * 0.22)
                    accG += valG
                    accB += (valG * 0.78 + fadeB * trans * wA * 0.22)
                }
                let cr: Float = (1.0 - kexp((-accR) * 1.42)).coerceIn(0.0, 1.0)
                let cg: Float = (1.0 - kexp((-accG) * 1.42)).coerceIn(0.0, 1.0)
                let cb: Float = (1.0 - kexp((-accB) * 1.42)).coerceIn(0.0, 1.0)
                let maxC: Float = kmax(cr, kmax(cg, cb))
                let aInt: Int32 = (maxC * 255.0).roundToInt().coerceIn(0, 255)
                if aInt <= 0 {
                    px[row &+ x] = 0
                } else {
                    let invA: Float = 255.0 / i2f(aInt)
                    let rInt: Int32 = (cr * 255.0 * invA).roundToInt().coerceIn(0, 255)
                    let gInt: Int32 = (cg * 255.0 * invA).roundToInt().coerceIn(0, 255)
                    let bInt: Int32 = (cb * 255.0 * invA).roundToInt().coerceIn(0, 255)
                    px[row &+ x] = ((aInt &<< 24) | (rInt &<< 16) | (gInt &<< 8) | bInt)
                }
            }
        }
        let bmp: Bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        bmp.setPixels(px, 0, size, 0, 0, size, size)
        StarburstEngine.psfCache[stop] = bmp
        return bmp
    }

    static func scorePeakLight(_ f: FloatArray) -> Float {
        let w1: FloatArray = StarburstNetWeights.W1
        let b1: FloatArray = StarburstNetWeights.B1
        let h1: FloatArray = FloatArray(36)
        for j in Swift.stride(from: Int32(0), to: 36, by: 1) {
            var s: Float = b1[j]
            for i in Swift.stride(from: Int32(0), to: 24, by: 1) {
                s += f[i] * w1[i &* 36 &+ j]
            }
            h1[j] = (s > 0.0 ? s : 0.0)
        }
        let w2: FloatArray = StarburstNetWeights.W2
        let b2: FloatArray = StarburstNetWeights.B2
        let h2: FloatArray = FloatArray(18)
        for j in Swift.stride(from: Int32(0), to: 18, by: 1) {
            var s: Float = b2[j]
            for i in Swift.stride(from: Int32(0), to: 36, by: 1) {
                s += h1[i] * w2[i &* 18 &+ j]
            }
            h2[j] = (s > 0.0 ? s : 0.0)
        }
        let w3: FloatArray = StarburstNetWeights.W3
        var out: Float = StarburstNetWeights.B3
        for i in Swift.stride(from: Int32(0), to: 18, by: 1) {
            out += h2[i] * w3[i]
        }
        return d2f(1.0 / (1.0 + kexp((-out.coerceIn(-20.0, 20.0).toDouble()))))
    }

    static func computeEnvDarkness(_ median: Int32, _ p90: Int32, _ brightFrac: Float, _ iso: Int32, _ exposureNs: Int64) -> Float {
        let dMed: Float = ((118.0 - i2f(median)) / 100.0).coerceIn(0.0, 1.0)
        let dP90: Float = ((185.0 - i2f(p90)) / 135.0).coerceIn(0.0, 1.0)
        let dBf: Float = ((0.30 - brightFrac) / 0.28).coerceIn(0.0, 1.0)
        let frameDark: Float = 0.30 * dMed + 0.40 * dP90 + 0.30 * dBf
        if iso > 0 && exposureNs > 0 {
            let ev: Double = kln((1e9 / kmax(exposureNs, 100000).toDouble()) * (100.0 / kmax(iso, 25).toDouble())) / kln(Double(2.0))
            let evDark: Float = d2f((7.6 - ev) / 5.0).coerceIn(0.0, 1.0)
            let blended: Float = (0.55 * frameDark + 0.45 * evDark).coerceIn(0.0, 1.0)
            return (frameDark >= 0.65 ? kmax(blended, frameDark * 0.86).coerceIn(0.0, 1.0) : blended)
        }
        return frameDark.coerceIn(0.0, 1.0)
    }

    static func isNearPrevTrack(_ nx: Float, _ ny: Float, _ prevTracks: FloatArray?) -> Bool {
        if prevTracks == nil || prevTracks!.size < 2 {
            return false
        }
        let maxD2: Float = 0.095 * 0.095
        var i: Int32 = 0
        while i &+ 1 < prevTracks!.size {
            let dx: Float = nx - prevTracks![i]
            let dy: Float = ny - prevTracks![i &+ 1]
            if dx * dx + dy * dy <= maxD2 {
                return true
            }
            i &+= 2
        }
        return false
    }

    static func detectSources(src: Bitmap, maxSources: Int32 = 16, iso: Int32 = -1, exposureNs: Int64 = -1, prevTracks: FloatArray? = nil, hdrCompressed: Bool = false) -> KList<StarburstEngine.LightSource> {
        let sw: Int32 = src.width
        let sh: Int32 = src.height
        if sw < 16 || sh < 16 {
            return KList<StarburstEngine.LightSource>()
        }
        let targetW: Int32 = 160
        let mw: Int32
        let mh: Int32
        let small: Bitmap
        let created: Bool
        if sw > targetW {
            mw = targetW
            mh = kmax(16, (sh.toFloat() * i2f(targetW) / i2f(sw)).roundToInt())
            small = Bitmap.createScaledBitmap(src, mw, mh, true)
            created = true
        } else {
            mw = sw
            mh = sh
            small = src
            created = false
        }
        let pixels: IntArray = IntArray(mw &* mh)
        small.getPixels(pixels, 0, mw, 0, 0, mw, mh)
        if created {
            small.recycle()
        }
        let n: Int32 = mw &* mh
        let lumaArr: IntArray = IntArray(n)
        let maxChArr: IntArray = IntArray(n)
        let hist: IntArray = IntArray(256)
        var histTotal: Int32 = 0
        var brightCnt: Int32 = 0
        for y in Swift.stride(from: Int32(0), to: mh, by: 1) {
            let row: Int32 = y &* mw
            let sampleRow: Bool = (y & 1) == 0
            for x in Swift.stride(from: Int32(0), to: mw, by: 1) {
                let c: Int32 = pixels[row &+ x]
                let r: Int32 = ((c &>> 16) & 255)
                let g: Int32 = ((c &>> 8) & 255)
                let b: Int32 = (c & 255)
                let luma: Int32 = ((77 &* r &+ 150 &* g &+ 29 &* b) &>> 8)
                let mx: Int32 = kmax(r, kmax(g, b))
                lumaArr[row &+ x] = luma
                maxChArr[row &+ x] = mx
                if sampleRow && (x & 1) == 0 {
                    hist[luma.coerceIn(0, 255)] &+= 1
                    histTotal &+= 1
                    if luma > 130 {
                        brightCnt &+= 1
                    }
                }
            }
        }
        var acc: Int32 = 0
        var median: Int32 = 64
        var p90: Int32 = 180
        let half: Int32 = histTotal / 2
        let pct90: Int32 = (histTotal &* 9) / 10
        var gotMed: Bool = false
        for i in Swift.stride(from: Int32(0), through: 255, by: 1) {
            acc &+= hist[i]
            if !gotMed && acc >= half {
                median = i
                gotMed = true
            }
            if acc >= pct90 {
                p90 = i
                break
            }
        }
        let brightFrac: Float = (histTotal > 0 ? brightCnt.toFloat() / i2f(histTotal) : 0.5)
        let envDark: Float = StarburstEngine.computeEnvDarkness(median, p90, brightFrac, iso, exposureNs)
        let trueNight: Bool = (p90 < 122 && brightFrac < 0.10) || envDark >= 0.62
        let brightRoom: Bool = envDark < 0.26 && !trueNight
        if hdrCompressed {
            var maxL: Int32 = 0
            for i in Swift.stride(from: Int32(0), to: n, by: 1) {
                if lumaArr[i] > maxL {
                    maxL = lumaArr[i]
                }
            }
            if (maxL >= 190 && maxL <= 247) && p90 <= 205 {
                let anchor: Float = 178.0
                let scale: Float = (255.0 - anchor) / (i2f(maxL) - anchor).coerceAtLeast(12.0)
                for i in Swift.stride(from: Int32(0), to: n, by: 1) {
                    let lv: Int32 = lumaArr[i]
                    if lv > 178 {
                        lumaArr[i] = (anchor + (i2f(lv) - anchor) * scale).roundToInt().coerceIn(0, 255)
                    }
                    let mv: Int32 = maxChArr[i]
                    if mv > 178 {
                        maxChArr[i] = (anchor + (i2f(mv) - anchor) * scale).roundToInt().coerceIn(0, 255)
                    }
                }
            }
        }
        let peak: IntArray = IntArray(n)
        if trueNight {
            for i in Swift.stride(from: Int32(0), to: n, by: 1) {
                let l: Int32 = lumaArr[i]
                let m: Int32 = maxChArr[i]
                peak[i] = kmax(l, (m &* 72 &+ l &* 28) / 100)
            }
        } else {
            System.arraycopy(lumaArr, 0, peak, 0, n)
        }
        let thresh: Int32 = (trueNight ? 206 : 228)
        let shortSide: Float = kmin(mw, mh).toFloat()
        let maxBlobArea: Int32 = f2i(i2f(n) * 0.028).coerceAtLeast(36)
        let maxBlobDim: Int32 = f2i(shortSide * 0.22).coerceAtLeast(16)
        let visited: BooleanArray = BooleanArray(n)
        let queueCap: Int32 = kmax(maxBlobArea &+ 32, 420)
        let queue: IntArray = IntArray(queueCap)
        let blobXs: IntArray = IntArray(maxBlobArea &+ 8)
        let blobYs: IntArray = IntArray(maxBlobArea &+ 8)
        let blobWs: FloatArray = FloatArray(maxBlobArea &+ 8)
        let ringBuf: FloatArray = FloatArray(16)
        let feat: FloatArray = FloatArray(24)
        let out: KList<StarburstEngine.LightSource> = KList<StarburstEngine.LightSource>(16)
        func sampleRingStats(_ cx: Float, _ cy: Float, _ radius: Float, _ count: Int32, _ res: FloatArray) {
            var cnt: Int32 = 0
            var sum: Float = 0.0
            var brSum: Float = 0.0
            let step: Double = 2.0 * Double.pi / i2d(count)
            for k in Swift.stride(from: Int32(0), to: count, by: 1) {
                let ang: Double = i2d(k) * step
                let rx: Int32 = (cx + kcos(ang).toFloat() * radius).roundToInt()
                let ry: Int32 = (cy + ksin(ang).toFloat() * radius).roundToInt()
                if (rx >= 0 && rx < mw) && (ry >= 0 && ry < mh) {
                    let idx: Int32 = ry &* mw &+ rx
                    let v: Float = lumaArr[idx].toFloat()
                    let col: Int32 = pixels[idx]
                    let pr: Int32 = ((col &>> 16) & 255)
                    let pb: Int32 = (col & 255)
                    ringBuf[postInc(&cnt)] = v
                    sum += v
                    brSum += i2f(pb &- pr)
                }
            }
            if cnt == 0 {
                res[0] = 255.0
                res[1] = 255.0
                res[2] = 90.0
                res[3] = 255.0
                res[4] = 255.0
                res[5] = 0.0
                return
            }
            let avg: Float = sum / i2f(cnt)
            var varSum: Float = 0.0
            for k in Swift.stride(from: Int32(0), to: cnt, by: 1) {
                let d: Float = ringBuf[k] - avg
                varSum += d * d
            }
            for a in Swift.stride(from: Int32(1), to: cnt, by: 1) {
                let key: Float = ringBuf[a]
                var b: Int32 = a &- 1
                while b >= 0 && ringBuf[b] > key {
                    ringBuf[b &+ 1] = ringBuf[b]
                    b &-= 1
                }
                ringBuf[b &+ 1] = key
            }
            let p25: Float = ringBuf[cnt / 4]
            let p75: Float = ringBuf[kmin(cnt &- 1, (cnt &* 3) / 4)]
            res[0] = avg
            res[1] = p75
            res[2] = ksqrt((varSum / i2f(cnt)).coerceAtLeast(0.0))
            res[3] = p25
            res[4] = ringBuf[cnt &- 1]
            res[5] = brSum / i2f(cnt)
        }
        func computeLocalTextClutter(_ cx: Float, _ cy: Float, _ coreRad: Float) -> Float {
            let rIn: Float = kmax(coreRad * 1.55, 2.2)
            let rIn2: Float = rIn * rIn
            let rOut: Int32 = kmin(kmax(coreRad * 5.2, 10.0), 15.0).roundToInt()
            let rOut2: Int32 = rOut &* rOut
            let cxi: Int32 = cx.roundToInt()
            let cyi: Int32 = cy.roundToInt()
            var tot: Int32 = 0
            var clut: Int32 = 0
            var dy: Int32 = (0 &- rOut)
            while dy <= rOut {
                let yy: Int32 = cyi &+ dy
                if (yy >= 1 && yy < (mh &- 1)) {
                    let row: Int32 = yy &* mw
                    let rowUp: Int32 = row &- mw
                    let rowDn: Int32 = row &+ mw
                    var dx: Int32 = (0 &- rOut)
                    while dx <= rOut {
                        let d2: Int32 = dx &* dx &+ dy &* dy
                        if i2f(d2) >= rIn2 && d2 <= rOut2 {
                            let xx: Int32 = cxi &+ dx
                            if (xx >= 1 && xx < (mw &- 1)) {
                                let gx: Int32 = kabs(lumaArr[row &+ xx &+ 1] &- lumaArr[row &+ xx &- 1])
                                let gy: Int32 = kabs(lumaArr[rowDn &+ xx] &- lumaArr[rowUp &+ xx])
                                tot &+= 1
                                if gx &+ gy >= 68 {
                                    clut &+= 1
                                }
                            }
                        }
                        dx &+= 2
                    }
                }
                dy &+= 2
            }
            return (tot > 0 ? clut.toFloat() / tot.toFloat() : 0.0)
        }
        let rs1: FloatArray = FloatArray(6)
        let rs2: FloatArray = FloatArray(6)
        let rs3: FloatArray = FloatArray(6)
        let rs4: FloatArray = FloatArray(6)
        func evaluateCandidate(_ area: Int32, _ bw: Int32, _ bh: Int32, _ cx: Float, _ cy: Float, _ sumW: Double, _ coreMean: Float, _ maxPk: Int32, _ clipFrac: Float, _ ptsX: IntArray, _ ptsY: IntArray, _ ptsW: FloatArray) {
            if area > maxBlobArea || bw > maxBlobDim || bh > maxBlobDim {
                return
            }
            if !trueNight && area < 3 {
                return
            }
            if trueNight && area == 1 && (median >= 38 || p90 >= 70) {
                return
            }
            let candNx: Float = (cx + 0.5) / i2f(mw)
            let candNy: Float = (cy + 0.5) / i2f(mh)
            let lockedBefore: Bool = StarburstEngine.isNearPrevTrack(candNx, candNy, prevTracks)
            var mu20: Double = 0.0
            var mu02: Double = 0.0
            var mu11: Double = 0.0
            var maxD2: Float = 0.0
            for k in Swift.stride(from: Int32(0), to: area, by: 1) {
                let dx: Float = i2f(ptsX[k]) - cx
                let dy: Float = i2f(ptsY[k]) - cy
                let w0: Double = ptsW[k].toDouble()
                mu20 += f2d(dx * dx) * w0
                mu02 += f2d(dy * dy) * w0
                mu11 += f2d(dx * dy) * w0
                let d2: Float = dx * dx + dy * dy
                if d2 > maxD2 {
                    maxD2 = d2
                }
            }
            let m20: Double = mu20 / sumW + 0.08333
            let m02: Double = mu02 / sumW + 0.08333
            let m11: Double = mu11 / sumW
            let trM: Double = m20 + m02
            let detM: Double = (m20 * m02 - m11 * m11).coerceAtLeast(0.0)
            let disc: Double = ksqrt((trM * trM * 0.25 - detM).coerceAtLeast(0.0))
            let l1: Double = trM * 0.5 + disc
            let l2: Double = (trM * 0.5 - disc).coerceAtLeast(1e-4)
            let eigRatio: Float = ksqrt(l2 / l1.coerceAtLeast(1e-4)).toFloat().coerceIn(0.0, 1.0)
            let maxD: Float = ksqrt(maxD2) + 0.5
            let radFill: Float = (area.toFloat() / (Double.pi.toFloat() * maxD * maxD)).coerceIn(0.0, 1.0)
            let minEig: Float = (lockedBefore ? (trueNight ? 0.48 : 0.54) : (trueNight ? 0.56 : 0.62))
            let minFill: Float = (lockedBefore ? (trueNight ? 0.34 : 0.38) : (trueNight ? 0.40 : 0.45))
            if area >= 3 && (eigRatio < minEig || radFill < minFill) {
                return
            }
            if !lockedBefore {
                if !trueNight && maxPk < 238 && clipFrac < 0.30 {
                    return
                }
                if trueNight && maxPk < 224 && clipFrac < 0.22 {
                    return
                }
            } else {
                if !trueNight && maxPk < 230 && clipFrac < 0.18 {
                    return
                }
                if trueNight && maxPk < 214 && clipFrac < 0.12 {
                    return
                }
            }
            let rad: Float = ksqrt(area.toFloat() / Double.pi.toFloat()).coerceAtLeast(0.85)
            let radNorm: Float = (rad / shortSide).coerceIn(0.004, 0.105)
            sampleRingStats(cx, cy, kmax(rad * 1.50, 2.3), 12, rs1)
            sampleRingStats(cx, cy, kmin(kmax(rad * 2.55, 5.0), shortSide * 0.26), 16, rs2)
            sampleRingStats(cx, cy, kmin(kmax(rad * 3.90, 8.8), shortSide * 0.40), 16, rs3)
            sampleRingStats(cx, cy, kmin(kmax(rad * 5.60, 14.0), shortSide * 0.54), 16, rs4)
            let r1Avg: Float = rs1[0]
            let r1Std: Float = rs1[2]
            let r1P25: Float = rs1[3]
            let r1Max: Float = rs1[4]
            let r2Avg: Float = rs2[0]
            let r2P75: Float = rs2[1]
            let r2Std: Float = rs2[2]
            let r2BlueRed: Float = rs2[5]
            let r3Avg: Float = rs3[0]
            let r3P75: Float = rs3[1]
            let r4Avg: Float = rs4[0]
            let bloomPad: Float = (lockedBefore ? 18.0 : 0.0)
            let isDirectBloomEmitter: Bool = (eigRatio >= (lockedBefore ? 0.56 : 0.64) && radFill >= (lockedBefore ? 0.40 : 0.46) && coreMean >= (236.0 - bloomPad * 0.5) && r1Std <= (40.0 + bloomPad) && r2Std <= (50.0 + bloomPad) && coreMean > r1Avg + (16.0 - bloomPad * 0.4) && r1Avg > r2Avg + (8.0 - bloomPad * 0.4) && r2Avg > r3Avg + (8.0 - bloomPad * 0.4) && coreMean - r3Avg >= (84.0 - bloomPad) && r3Avg <= (160.0 + bloomPad) && r4Avg <= (152.0 + bloomPad))
            if !isDirectBloomEmitter {
                let pad: Float = (lockedBefore ? 18.0 : 0.0)
                let maxR2: Float
                let maxR2P75: Float
                let maxR3: Float
                let maxR4: Float
                let minDiff: Float
                if trueNight {
                    maxR2 = 136.0 + pad
                    maxR2P75 = 186.0 + pad
                    maxR3 = 124.0 + pad
                    maxR4 = 122.0 + pad
                    minDiff = 82.0 - pad
                } else if !brightRoom {
                    maxR2 = 140.0 + pad
                    maxR2P75 = 180.0 + pad
                    maxR3 = 108.0 + pad
                    maxR4 = 98.0 + pad
                    minDiff = 94.0 - pad
                } else {
                    maxR2 = 76.0 + pad
                    maxR2P75 = 102.0 + pad
                    maxR3 = 70.0 + pad
                    maxR4 = 80.0 + pad
                    minDiff = 152.0 - pad
                }
                if r2Avg > maxR2 || r2P75 > maxR2P75 || r3Avg > maxR3 || r4Avg > maxR4 {
                    return
                }
                if coreMean - r2Avg < minDiff {
                    return
                }
                if r1Avg < r3Avg - (6.0 + pad * 0.5) {
                    return
                }
            }
            let mono: Float
            if coreMean > r1Avg + 10.0 && r1Avg >= r2Avg - 4.0 && r2Avg >= r3Avg - 12.0 {
                mono = 1.0
            } else if coreMean > r1Avg + 5.0 && r1Avg >= r2Avg - 10.0 {
                mono = 0.72
            } else if coreMean > r2Avg + 35.0 {
                mono = 0.42
            } else {
                mono = 0.0
            }
            let haloSmooth: Float = ((r1Avg - r2Avg) / kmax(coreMean - r2Avg, 1.0)).coerceIn(0.0, 1.0)
            feat[0] = i2f(maxPk) / 255.0
            feat[1] = coreMean / 255.0
            feat[2] = clipFrac.coerceIn(0.0, 1.0)
            feat[3] = ((coreMean - r1Avg) / 255.0).coerceIn(0.0, 1.0)
            feat[4] = ((coreMean - r2Avg) / 255.0).coerceIn(0.0, 1.0)
            feat[5] = ((coreMean - r3Avg) / 255.0).coerceIn(0.0, 1.0)
            feat[6] = ((coreMean - r4Avg) / 255.0).coerceIn(0.0, 1.0)
            feat[7] = mono
            feat[8] = (1.0 - r1Std / 85.0).coerceIn(0.0, 1.0)
            feat[9] = (1.0 - r2Std / 85.0).coerceIn(0.0, 1.0)
            feat[10] = eigRatio
            feat[11] = radFill
            feat[12] = (radNorm / 0.11).coerceIn(0.0, 1.0)
            feat[13] = ((185.0 - r2P75) / 185.0).coerceIn(0.0, 1.0)
            feat[14] = ((150.0 - r3P75) / 150.0).coerceIn(0.0, 1.0)
            feat[15] = ((150.0 - r4Avg) / 150.0).coerceIn(0.0, 1.0)
            let r1HaloLift: Float = ((r1P25 - r3Avg) / 140.0).coerceIn(0.0, 1.0)
            let r1AzimSym: Float = (1.0 - (r1Max - r1P25) / 180.0).coerceIn(0.0, 1.0)
            let r2HaloDecay: Float = ((r2Avg - r4Avg) / 90.0).coerceIn(0.0, 1.0)
            let textClutter: Float = computeLocalTextClutter(cx, cy, rad).coerceIn(0.0, 1.0)
            let screenBlueCast: Float = (r2BlueRed / 36.0).coerceIn(0.0, 1.0)
            let coreSolidSat: Float = (clipFrac.coerceIn(0.0, 1.0) * 0.65 + ((coreMean - 200.0) / 55.0).coerceIn(0.0, 1.0) * 0.35).coerceIn(0.0, 1.0)
            feat[16] = envDark
            feat[17] = haloSmooth
            feat[18] = r1HaloLift
            feat[19] = r1AzimSym
            feat[20] = r2HaloDecay
            feat[21] = textClutter
            feat[22] = screenBlueCast
            feat[23] = coreSolidSat
            let prob: Float = StarburstEngine.scorePeakLight(feat)
            let probGate: Float = (lockedBefore ? 0.36 : 0.68)
            if prob < probGate {
                return
            }
            let rHalo: Float = kmax(rad * 1.4, 2.0)
            var crSum: Float = 0.0
            var cgSum: Float = 0.0
            var cbSum: Float = 0.0
            var cCnt: Float = 0.0
            for k in Swift.stride(from: Int32(0), to: 10, by: 1) {
                let ang: Double = i2d(k) * (2.0 * Double.pi / 10.0)
                let rx: Int32 = (cx + kcos(ang).toFloat() * rHalo).roundToInt()
                let ry: Int32 = (cy + ksin(ang).toFloat() * rHalo).roundToInt()
                if (rx >= 0 && rx < mw) && (ry >= 0 && ry < mh) {
                    let col: Int32 = pixels[ry &* mw &+ rx]
                    let pr: Float = i2f((col &>> 16) & 255)
                    let pg: Float = i2f((col &>> 8) & 255)
                    let pb: Float = i2f(col & 255)
                    let w0: Float = (kmax(pr, kmax(pg, pb)) / 255.0).coerceAtLeast(0.15)
                    crSum += pr * w0
                    cgSum += pg * w0
                    cbSum += pb * w0
                    cCnt += w0
                }
            }
            let coreCol: Int32 = pixels[cy.roundToInt().coerceIn(0, mh &- 1) &* mw &+ cx.roundToInt().coerceIn(0, mw &- 1)]
            var tr: Float = (cCnt > 0.0 ? crSum / cCnt : i2f((coreCol &>> 16) & 255))
            var tg: Float = (cCnt > 0.0 ? cgSum / cCnt : i2f((coreCol &>> 8) & 255))
            var tb: Float = (cCnt > 0.0 ? cbSum / cCnt : i2f(coreCol & 255))
            let maxC: Float = kmax(tr, kmax(tg, tb)).coerceAtLeast(1.0)
            let gain: Float = 255.0 / maxC
            tr = (tr * gain).coerceIn(0.0, 255.0)
            tg = (tg * gain).coerceIn(0.0, 255.0)
            tb = (tb * gain).coerceIn(0.0, 255.0)
            let mixW: Float = 0.28
            let fr: Int32 = (tr * (1.0 - mixW) + 255.0 * mixW).roundToInt().coerceIn(0, 255)
            let fg: Int32 = (tg * (1.0 - mixW) + 255.0 * mixW).roundToInt().coerceIn(0, 255)
            let fb: Int32 = (tb * (1.0 - mixW) + 255.0 * mixW).roundToInt().coerceIn(0, 255)
            let contrastScore: Float = ((coreMean - r3Avg - 90.0) / 140.0).coerceIn(0.0, 1.0)
            let strength: Float = (prob * 0.55 + contrastScore * 0.45).coerceIn(0.45, 1.0)
            _ = out.add(StarburstEngine.LightSource(nx: candNx, ny: candNy, radiusNorm: radNorm, strength: strength, r: fr, g: fg, b: fb, alpha: 1.0))
        }
        func extractAndEvalHotCore(_ bx0: Int32, _ by0: Int32, _ bx1: Int32, _ by1: Int32, _ hotTh: Int32, _ allowTighten: Bool) {
            let subW: Int32 = bx1 &- bx0 &+ 1
            let subH: Int32 = by1 &- by0 &+ 1
            if subW <= 0 || subH <= 0 || subW &* subH > 4096 {
                return
            }
            let subVis: BooleanArray = BooleanArray(subW &* subH)
            let subQ: IntArray = IntArray(kmin(subW &* subH &+ 4, maxBlobArea &+ 64))
            let sXs: IntArray = IntArray(maxBlobArea &+ 8)
            let sYs: IntArray = IntArray(maxBlobArea &+ 8)
            let sWs: FloatArray = FloatArray(maxBlobArea &+ 8)
            for yy in Swift.stride(from: by0, through: by1, by: 1) {
                for xx in Swift.stride(from: bx0, through: bx1, by: 1) {
                    let li: Int32 = (yy &- by0) &* subW &+ (xx &- bx0)
                    if subVis[li] || lumaArr[yy &* mw &+ xx] < hotTh {
                        continue
                    }
                    var sh2: Int32 = 0
                    var st2: Int32 = 0
                    subQ[postInc(&st2)] = yy &* mw &+ xx
                    subVis[li] = true
                    var sArea: Int32 = 0
                    var sOv: Bool = false
                    var sMinX: Int32 = xx
                    var sMaxX: Int32 = xx
                    var sMinY: Int32 = yy
                    var sMaxY: Int32 = yy
                    var sSumX: Double = 0.0
                    var sSumY: Double = 0.0
                    var sSumW: Double = 0.0
                    var sSumPk: Double = 0.0
                    var sMaxPk: Int32 = 0
                    var sClip: Int32 = 0
                    while sh2 < st2 {
                        let cur: Int32 = subQ[postInc(&sh2)]
                        let px: Int32 = cur % mw
                        let py: Int32 = cur / mw
                        let lv: Int32 = lumaArr[cur]
                        if lv > sMaxPk {
                            sMaxPk = lv
                        }
                        sSumPk += i2d(lv)
                        if lv >= 242 {
                            sClip &+= 1
                        }
                        let wgt: Float = i2f(lv &- hotTh &+ 1).coerceAtLeast(1.0)
                        if sArea < sXs.size {
                            sXs[sArea] = px
                            sYs[sArea] = py
                            sWs[sArea] = wgt
                        } else {
                            sOv = true
                        }
                        sSumX += f2d(i2f(px) * wgt)
                        sSumY += f2d(i2f(py) * wgt)
                        sSumW += f2d(wgt)
                        if px < sMinX {
                            sMinX = px
                        }
                        if px > sMaxX {
                            sMaxX = px
                        }
                        if py < sMinY {
                            sMinY = py
                        }
                        if py > sMaxY {
                            sMaxY = py
                        }
                        sArea &+= 1
                        let n0: Int32 = (px > bx0 ? cur &- 1 : -1)
                        let n1: Int32 = (px < bx1 ? cur &+ 1 : -1)
                        let n2: Int32 = (py > by0 ? cur &- mw : -1)
                        let n3: Int32 = (py < by1 ? cur &+ mw : -1)
                        for nb in IntArray([n0, n1, n2, n3]) {
                            if nb >= 0 {
                                let nx2: Int32 = nb % mw
                                let ny2: Int32 = nb / mw
                                let nli: Int32 = (ny2 &- by0) &* subW &+ (nx2 &- bx0)
                                if !subVis[nli] && lumaArr[nb] >= hotTh {
                                    subVis[nli] = true
                                    if st2 < subQ.size {
                                        subQ[postInc(&st2)] = nb
                                    } else {
                                        sOv = true
                                    }
                                }
                            }
                        }
                    }
                    if sArea < 2 {
                        continue
                    }
                    let sbw: Int32 = sMaxX &- sMinX &+ 1
                    let sbh: Int32 = sMaxY &- sMinY &+ 1
                    if (sOv || sArea > maxBlobArea || sbw > maxBlobDim || sbh > maxBlobDim) && allowTighten && sMaxPk >= 248 {
                        extractAndEvalHotCore(sMinX, sMinY, sMaxX, sMaxY, 248, false)
                    } else if !sOv {
                        let scx: Float = d2f(sSumX / sSumW)
                        let scy: Float = d2f(sSumY / sSumW)
                        evaluateCandidate(sArea, sbw, sbh, scx, scy, sSumW, d2f(sSumPk / i2d(sArea)), sMaxPk, sClip.toFloat() / sArea.toFloat(), sXs, sYs, sWs)
                    }
                }
            }
        }
        for i in Swift.stride(from: Int32(0), to: n, by: 1) {
            if visited[i] || peak[i] < thresh {
                continue
            }
            var head: Int32 = 0
            var tail: Int32 = 0
            queue[postInc(&tail)] = i
            visited[i] = true
            var area: Int32 = 0
            var minX: Int32 = mw
            var maxX: Int32 = 0
            var minY: Int32 = mh
            var maxY: Int32 = 0
            var sumX: Double = 0.0
            var sumY: Double = 0.0
            var sumW: Double = 0.0
            var sumPk: Double = 0.0
            var maxPk: Int32 = 0
            var maxLumaInBlob: Int32 = 0
            var clipCnt: Int32 = 0
            var overflow: Bool = false
            while head < tail {
                let cur: Int32 = queue[postInc(&head)]
                let px: Int32 = cur % mw
                let py: Int32 = cur / mw
                let pk: Int32 = peak[cur]
                let lv: Int32 = lumaArr[cur]
                if pk > maxPk {
                    maxPk = pk
                }
                if lv > maxLumaInBlob {
                    maxLumaInBlob = lv
                }
                sumPk += i2d(pk)
                if pk >= 242 {
                    clipCnt &+= 1
                }
                let wgt: Float = i2f(pk &- thresh &+ 1)
                if area < blobXs.size {
                    blobXs[area] = px
                    blobYs[area] = py
                    blobWs[area] = wgt
                } else {
                    overflow = true
                }
                sumX += f2d(i2f(px) * wgt)
                sumY += f2d(i2f(py) * wgt)
                sumW += f2d(wgt)
                if px < minX {
                    minX = px
                }
                if px > maxX {
                    maxX = px
                }
                if py < minY {
                    minY = py
                }
                if py > maxY {
                    maxY = py
                }
                area &+= 1
                let nb0: Int32 = (px > 0 ? cur &- 1 : -1)
                let nb1: Int32 = (px &+ 1 < mw ? cur &+ 1 : -1)
                let nb2: Int32 = (py > 0 ? cur &- mw : -1)
                let nb3: Int32 = (py &+ 1 < mh ? cur &+ mw : -1)
                for nb in IntArray([nb0, nb1, nb2, nb3]) {
                    if nb >= 0 && !visited[nb] && peak[nb] >= thresh {
                        visited[nb] = true
                        if tail < queue.size {
                            queue[postInc(&tail)] = nb
                        } else {
                            overflow = true
                        }
                    }
                }
            }
            let bw: Int32 = maxX &- minX &+ 1
            let bh: Int32 = maxY &- minY &+ 1
            let bloatedOrDistorted: Bool = overflow || area > maxBlobArea || bw > maxBlobDim || bh > maxBlobDim
            if bloatedOrDistorted {
                if maxLumaInBlob >= 242 {
                    extractAndEvalHotCore(minX, minY, maxX, maxY, 242, true)
                }
                continue
            }
            let cx: Float = d2f(sumX / sumW)
            let cy: Float = d2f(sumY / sumW)
            let prevOutSize: Int32 = out.size
            evaluateCandidate(area, bw, bh, cx, cy, sumW, d2f(sumPk / i2d(area)), maxPk, clipCnt.toFloat() / area.toFloat(), blobXs, blobYs, blobWs)
            if out.size == prevOutSize && area >= 10 && maxLumaInBlob >= 242 {
                extractAndEvalHotCore(minX, minY, maxX, maxY, 242, true)
            }
        }
        if out.size <= 1 {
            return out
        }
        out.sortByDescending({ (it: StarburstEngine.LightSource) -> Float in
            return it.strength * (0.65 + it.radiusNorm * 14.0)
        })
        let filtered: KList<StarburstEngine.LightSource> = KList<StarburstEngine.LightSource>(kmin(out.size, maxSources))
        for s in out {
            var near: Bool = false
            for k in filtered {
                let dx: Float = s.nx - k.nx
                let dy: Float = s.ny - k.ny
                let minD: Float = kmax(0.028, (s.radiusNorm + k.radiusNorm) * 1.15)
                if dx * dx + dy * dy < minD * minD {
                    near = true
                    break
                }
            }
            if !near {
                _ = filtered.add(s)
                if filtered.size >= maxSources {
                    break
                }
            }
        }
        return filtered
    }

    static func drawStarbursts(c: Canvas, w: Float, h: Float, sources: KList<StarburstEngine.LightSource>, fromStop: Int32, toStop: Int32, morphT: Float, rotDegOverride: Float? = nil, clipTop: Float = 0.0, clipBottom: Float? = nil) {
        let clipBottom: Float = clipBottom ?? h
        if sources.isEmpty() {
            return
        }
        let fSpec: StarburstEngine.StopSpec = StarburstEngine.spec(fromStop)
        let tSpec: StarburstEngine.StopSpec = StarburstEngine.spec(toStop)
        if fSpec.rays == 0 && tSpec.rays == 0 {
            return
        }
        let mt: Float = morphT.coerceIn(0.0, 1.0)
        let rotDeg: Float = (rotDegOverride ?? fSpec.rotDeg + (tSpec.rotDeg - fSpec.rotDeg) * mt)
        let save: Int32 = c.save()
        if clipTop > 0.5 || clipBottom < h - 0.5 {
            _ = c.clipRect(0.0, clipTop, w, clipBottom)
        }
        let bmpPaint: Paint = ({ (this_: Paint) -> Paint in
            this_.xfermode = PorterDuffXfermode(PorterDuff.Mode.SCREEN)
            return this_
        })(Paint((1 | 2)))
        let mat: Matrix = Matrix()
        let shortSide: Float = kmin(w, h)
        if mt >= 0.995 || fSpec.stop == tSpec.stop {
            if tSpec.rays > 0 {
                StarburstEngine.drawPsfLayer(c, bmpPaint, mat, w, h, shortSide, sources, tSpec, rotDeg, 1.0)
            }
        } else {
            if fSpec.rays > 0 {
                StarburstEngine.drawPsfLayer(c, bmpPaint, mat, w, h, shortSide, sources, fSpec, rotDeg, 1.0 - mt)
            }
            if tSpec.rays > 0 {
                StarburstEngine.drawPsfLayer(c, bmpPaint, mat, w, h, shortSide, sources, tSpec, rotDeg, mt)
            }
        }
        c.restoreToCount(save)
    }

    static func drawPsfLayer(_ c: Canvas, _ bmpPaint: Paint, _ mat: Matrix, _ w: Float, _ h: Float, _ shortSide: Float, _ sources: KList<StarburstEngine.LightSource>, _ sp: StarburstEngine.StopSpec, _ rotDeg: Float, _ alphaScale: Float) {
        if alphaScale <= 0.01 || sp.rays <= 0 {
            return
        }
        guard let psf = StarburstEngine.getPsfBitmap(sp.stop) else {
            return
        }
        let halfPsf: Float = i2f(psf.width) * 0.5
        for src in sources {
            let sAlpha: Float = src.alpha
            if sAlpha <= 0.01 {
                continue
            }
            let cx: Float = src.nx * w
            let cy: Float = src.ny * h
            let sizeBoost: Float = (0.44 + (src.radiusNorm / 0.016).pow(0.58).coerceIn(0.35, 2.95) * 0.56).coerceIn(0.64, 2.10)
            let rayLen: Float = shortSide * (0.105 + 0.175 * src.strength) * sp.lenScale * sizeBoost
            if rayLen < 6.0 {
                continue
            }
            let effA: Float = (src.strength * sp.intensity * alphaScale * sAlpha).coerceIn(0.0, 1.0)
            let aInt: Int32 = (effA * 255.0).roundToInt().coerceIn(0, 255)
            if aInt <= 1 {
                continue
            }
            let tintRgb: Int32 = ((src.r &<< 16) | (src.g &<< 8) | src.b)
            bmpPaint.colorFilter = LightingColorFilter(tintRgb, 0)
            bmpPaint.alpha = aInt
            let scale: Float = rayLen / halfPsf
            mat.reset()
            _ = mat.postTranslate((-halfPsf), (-halfPsf))
            _ = mat.postScale(scale, scale)
            _ = mat.postRotate(rotDeg)
            _ = mat.postTranslate(cx, cy)
            c.drawBitmap(psf, mat, bmpPaint)
        }
        bmpPaint.colorFilter = nil
        bmpPaint.alpha = 255
    }

    static func applyToBitmap(bmp: Bitmap, stop: Int32, iso: Int32 = -1, exposureNs: Int64 = -1, hdrCompressed: Bool = false) -> Bitmap {
        if stop <= 0 {
            return bmp
        }
        let target: Bitmap = (bmp.isMutable ? bmp : ({ (it: Bitmap) -> Bitmap in
            bmp.recycle()
            return it
        })(bmp.copy(Bitmap.Config.ARGB_8888, true)))
        let sources: KList<StarburstEngine.LightSource> = StarburstEngine.detectSources(src: target, maxSources: 20, iso: iso, exposureNs: exposureNs, hdrCompressed: hdrCompressed)
        if sources.isEmpty() {
            return target
        }
        let c: Canvas = Canvas(target)
        StarburstEngine.drawStarbursts(c: c, w: target.width.toFloat(), h: target.height.toFloat(), sources: sources, fromStop: stop, toStop: stop, morphT: 1.0)
        return target
    }

}

