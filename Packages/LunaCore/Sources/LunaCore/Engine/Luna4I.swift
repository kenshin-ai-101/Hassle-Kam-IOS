// 由参考项目 Luna4I.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

enum Luna4I {
    static let HALO: Int32 = 12
    static let HB: Int32 = 512
    static func ss(_ e0: Float, _ e1: Float, _ x: Float) -> Float {
        var t: Float = (x - e0) / (e1 - e0)
        if t < 0.0 {
            t = 0.0
        } else if t > 1.0 {
            t = 1.0
        }
        return t * t * (3.0 - 2.0 * t)
    }

    static func blur3H(_ src: FloatArray, _ dst: FloatArray, _ w: Int32, _ nr: Int32) {
        for r in Swift.stride(from: Int32(0), to: nr, by: 1) {
            let base: Int32 = r &* w
            dst[base] = (3.0 * src[base] + src[base &+ 1]) * 0.25
            for x in Swift.stride(from: Int32(1), to: w &- 1, by: 1) {
                let i: Int32 = base &+ x
                dst[i] = (src[i &- 1] + 2.0 * src[i] + src[i &+ 1]) * 0.25
            }
            if w > 1 {
                let last: Int32 = base &+ w &- 1
                dst[last] = (src[last &- 1] + 3.0 * src[last]) * 0.25
            }
        }
    }

    static func blur3V(_ src: FloatArray, _ dst: FloatArray, _ w: Int32, _ nr: Int32) {
        for r in Swift.stride(from: Int32(0), to: nr, by: 1) {
            let ru: Int32 = kmax(0, r &- 1) &* w
            let rc: Int32 = r &* w
            let rd: Int32 = kmin(nr &- 1, r &+ 1) &* w
            for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                dst[rc &+ x] = (src[ru &+ x] + 2.0 * src[rc &+ x] + src[rd &+ x]) * 0.25
            }
        }
    }

    static func atrousH(_ src: FloatArray, _ dst: FloatArray, _ w: Int32, _ nr: Int32, _ s: Int32) {
        let s2: Int32 = 2 &* s
        for r in Swift.stride(from: Int32(0), to: nr, by: 1) {
            let base: Int32 = r &* w
            for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                let i: Int32 = base &+ x
                if x >= s2 && x < w &- s2 {
                    let t1: Float = src[i &- s2] + src[i &+ s2] + 4.0 * (src[i &- s] + src[i &+ s])
                    dst[i] = (t1 + 6.0 * src[i]) * (1.0 / 16.0)
                } else {
                    let xa: Int32 = kmax(0, x &- s2)
                    let xb: Int32 = kmax(0, x &- s)
                    let xc: Int32 = kmin(w &- 1, x &+ s)
                    let xd: Int32 = kmin(w &- 1, x &+ s2)
                    let t2: Float = src[base &+ xa] + src[base &+ xd] + 4.0 * (src[base &+ xb] + src[base &+ xc])
                    dst[i] = (t2 + 6.0 * src[i]) * (1.0 / 16.0)
                }
            }
        }
    }

    static func atrousV(_ src: FloatArray, _ dst: FloatArray, _ w: Int32, _ nr: Int32, _ s: Int32) {
        for r in Swift.stride(from: Int32(0), to: nr, by: 1) {
            let a: Int32 = kmax(0, r &- 2 &* s) &* w
            let b: Int32 = kmax(0, r &- s) &* w
            let d: Int32 = kmin(nr &- 1, r &+ s) &* w
            let e: Int32 = kmin(nr &- 1, r &+ 2 &* s) &* w
            let c: Int32 = r &* w
            for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                let t3: Float = src[a &+ x] + src[e &+ x] + 4.0 * (src[b &+ x] + src[d &+ x])
                dst[c &+ x] = (t3 + 6.0 * src[c &+ x]) * (1.0 / 16.0)
            }
        }
    }

    static func addHist(_ hist: IntArray, _ v: Float) {
        let b: Int32 = f2i(kabs(v) * 16.0)
        hist[(b >= Luna4I.HB ? Luna4I.HB &- 1 : b)] &+= 1
    }

    static func madFromHist(_ hist: IntArray, _ total: Int64) -> Float {
        if total <= 0 {
            return 0.0
        }
        let half: Int64 = total / 2
        var acc: Int64 = 0
        for i in Swift.stride(from: Int32(0), to: Luna4I.HB, by: 1) {
            acc &+= i2l(hist[i])
            if acc > half {
                return ((i2f(i) + 0.5) / 16.0) / 0.6745
            }
        }
        return 31.0 / 0.6745
    }

    static func buildIllumMap(_ allSrcPx: IntArray, _ w: Int32, _ h: Int32, _ ds: Int32, _ sr: Float) -> KTriple<FloatArray, Int32, Int32> {
        let lw: Int32 = kmax(4, w / ds)
        let lh: Int32 = kmax(4, h / ds)
        let lo: FloatArray = FloatArray(lw &* lh)
        let inv: Float = 1.0 / i2f(ds &* ds)
        let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, MultiFrame.coreCap)
        DspPool.parallelWorkers(cores, { (tid: Int32) -> Void in
            let ly0: Int32 = (lh &* tid) / cores
            let ly1: Int32 = (lh &* (tid &+ 1)) / cores
            for ly in Swift.stride(from: ly0, to: ly1, by: 1) {
                let py0: Int32 = ly &* ds
                for lx in Swift.stride(from: Int32(0), to: lw, by: 1) {
                    let px0: Int32 = lx &* ds
                    var sum: Float = 0.0
                    for dy in Swift.stride(from: Int32(0), to: ds, by: 1) {
                        let ro: Int32 = (py0 &+ dy) &* w &+ px0
                        for dx in Swift.stride(from: Int32(0), to: ds, by: 1) {
                            let p: Int32 = allSrcPx[ro &+ dx]
                            let t4: Int32 = 299 &* ((p &>> 16) & 255) &+ 587 &* ((p &>> 8) & 255)
                            let t5: Float = i2f(t4 &+ 114 &* (p & 255)) * 0.001
                            sum += t5
                        }
                    }
                    lo[ly &* lw &+ lx] = sum * inv
                }
            }
        })
        let R: Int32 = 3
        let sp: FloatArray = FloatArray(2 &* R &+ 1, { (it: Int32) -> Float in
            return kexp(i2d((0 &- (it &- R)) &* (it &- R)) / (2.0 * 2.2 * 2.2)).toFloat()
        })
        let inv2Sr2: Float = 1.0 / (2.0 * sr * sr)
        var cur: FloatArray = lo
        let tmp: FloatArray = FloatArray(lw &* lh)
        var nxt: FloatArray = FloatArray(lw &* lh)
        for _ in Swift.stride(from: Int32(0), to: 2, by: 1) {
            for y in Swift.stride(from: Int32(0), to: lh, by: 1) {
                let ro: Int32 = y &* lw
                for x in Swift.stride(from: Int32(0), to: lw, by: 1) {
                    let vc: Float = cur[ro &+ x]
                    var s: Float = 0.0
                    var ws: Float = 0.0
                    for d in Swift.stride(from: (0 &- R), through: R, by: 1) {
                        let xx: Int32 = (x &+ d).coerceIn(0, lw &- 1)
                        let vv: Float = cur[ro &+ xx]
                        let df: Float = vv - vc
                        let wt: Float = sp[d &+ R] * kexp(f2d((-df) * df * inv2Sr2)).toFloat()
                        s += vv * wt
                        ws += wt
                    }
                    tmp[ro &+ x] = (ws > 1e-5 ? s / ws : vc)
                }
            }
            for y in Swift.stride(from: Int32(0), to: lh, by: 1) {
                let ro: Int32 = y &* lw
                for x in Swift.stride(from: Int32(0), to: lw, by: 1) {
                    let vc: Float = tmp[ro &+ x]
                    var s: Float = 0.0
                    var ws: Float = 0.0
                    for d in Swift.stride(from: (0 &- R), through: R, by: 1) {
                        let yy: Int32 = (y &+ d).coerceIn(0, lh &- 1)
                        let vv: Float = tmp[yy &* lw &+ x]
                        let df: Float = vv - vc
                        let wt: Float = sp[d &+ R] * kexp(f2d((-df) * df * inv2Sr2)).toFloat()
                        s += vv * wt
                        ws += wt
                    }
                    nxt[ro &+ x] = (ws > 1e-5 ? s / ws : vc)
                }
            }
            let sw: FloatArray = cur
            cur = nxt
            nxt = sw
        }
        return KTriple<FloatArray, Int32, Int32>(cur, lw, lh)
    }

    static func bilatSample(_ a: FloatArray, _ lo0: Int32, _ lo1: Int32, _ xa: Int32, _ xb: Int32, _ wx: Float, _ wy: Float) -> Float {
        let top: Float = a[lo0 &+ xa] + (a[lo0 &+ xb] - a[lo0 &+ xa]) * wx
        let bot: Float = a[lo1 &+ xa] + (a[lo1 &+ xb] - a[lo1 &+ xa]) * wx
        return top + (bot - top) * wy
    }

    static func lumaPercentiles(_ lo: FloatArray) -> FloatArray {
        let hist: IntArray = IntArray(256)
        for v in lo {
            hist[v.toInt().coerceIn(0, 255)] &+= 1
        }
        let tot: Int32 = kmax(1, lo.size)
        func pct(_ p: Float) -> Float {
            let tgt: Int32 = f2i(i2f(tot) * p)
            var acc: Int32 = 0
            for i in Swift.stride(from: Int32(0), to: 256, by: 1) {
                acc &+= hist[i]
                if acc >= tgt {
                    return i.toFloat()
                }
            }
            return 255.0
        }
        return FloatArray([pct(0.05), pct(0.25), pct(0.50), pct(0.95)])
    }

    static let CH_SP: FloatArray = FloatArray([0.249, 0.569, 0.882, 1.0, 0.882, 0.569, 0.249])
    static let CH_RW: FloatArray = FloatArray(256, { (it: Int32) -> Float in
        return kexp(i2d(0 &- (it &* it)) / (2.0 * 20.0 * 20.0)).toFloat()
    })
    static func processBright(src: Bitmap, indoor: Bool, iso: Int32 = 100, filterSharp: Float = 0.0, aiMode: Int32 = 0, aiAmt: Float = 1.0) -> Bitmap? {
        let w: Int32 = src.width
        let h: Int32 = src.height
        if w < 48 || h < 48 {
            return nil
        }
        let isoT: Float = ((i2f(iso) - 80.0) / 800.0).coerceIn(0.0, 1.0)
        let strBase: Float = (indoor ? 0.96 : 0.88) + 0.14 * isoT
        let f1Hi: Float = (indoor ? 0.86 : 0.90) - 0.08 * isoT
        let f2Hi: Float = (indoor ? 0.94 : 0.96) - 0.04 * isoT
        let sharpBase: Float = (indoor ? 0.66 : 0.70) * (1.0 - 0.12 * isoT) + filterSharp * 0.45
        do {
            return Luna4I.runStarletCore(src: src, w: w, h: h, iso: iso, strBase: strBase, f1Hi: f1Hi, f1Dark: 0.78, f2Hi: f2Hi, f2Dark: 0.90, sharpBase: sharpBase, skipChroma: false, chromaMid: (indoor || iso >= 140 ? (0.55 + 0.33 * isoT).coerceAtMost(0.88) : 0.0), aiMode: aiMode, aiAmt: aiAmt)
        } catch {
            return nil
        }
    }

    static func finishMerged1x(src: Bitmap, iso: Int32, isRaw: Bool, filterSharp: Float = 0.0, aiMode: Int32 = 0, aiAmt: Float = 1.0, skipChromaPass: Bool = false, isHdr: Bool = false) -> Bitmap? {
        let w: Int32 = src.width
        let h: Int32 = src.height
        if w < 48 || h < 48 {
            return nil
        }
        let isoT: Float = ((i2f(iso) - 100.0) / 1000.0).coerceIn(0.0, 1.2)
        let strBase: Float = (isHdr ? 1.06 + 0.14 * isoT : 0.96 + 0.12 * isoT)
        let f1Hi: Float = (isHdr ? (0.38 - 0.14 * isoT).coerceIn(0.18, 0.50) : (0.54 - 0.14 * isoT).coerceIn(0.32, 0.68))
        let f1Dark: Float = (isHdr ? (0.28 - 0.10 * isoT).coerceIn(0.16, 0.36) : (0.44 - 0.10 * isoT).coerceIn(0.28, 0.56))
        let f2Hi: Float = (isHdr ? (0.24 - 0.08 * isoT).coerceIn(0.12, 0.34) : (0.42 - 0.12 * isoT).coerceIn(0.24, 0.58))
        let f2Dark: Float = (isHdr ? (0.16 - 0.04 * isoT).coerceIn(0.12, 0.24) : (0.34 - 0.08 * isoT).coerceIn(0.22, 0.46))
        let sharpBase: Float = (isRaw ? 0.72 : (isHdr ? 0.64 : 0.68)) * (1.0 - 0.14 * isoT.coerceAtMost(1.0)) + filterSharp * 0.45
        let needChromaBilateral: Bool = !skipChromaPass && iso >= 160
        do {
            return Luna4I.runStarletCore(src: src, w: w, h: h, iso: iso, strBase: strBase, f1Hi: f1Hi, f1Dark: f1Dark, f2Hi: f2Hi, f2Dark: f2Dark, sharpBase: sharpBase, skipChroma: !needChromaBilateral, chromaMid: (needChromaBilateral ? (0.58 + 0.34 * isoT.coerceAtMost(1.0)).coerceAtMost(0.92) : 0.0), aiMode: aiMode, aiAmt: aiAmt, useBand3: isHdr && iso >= 180)
        } catch {
            return nil
        }
    }

    static func finishExt(src: Bitmap, iso: Int32, filterSharp: Float = 0.0, aiMode: Int32 = 0, aiAmt: Float = 1.0) -> Bitmap? {
        let w: Int32 = src.width
        let h: Int32 = src.height
        if w < 48 || h < 48 {
            return nil
        }
        let isoT: Float = ((i2f(iso) - 200.0) / 1000.0).coerceIn(0.0, 1.0)
        let strBase: Float = 0.94 + 0.14 * isoT
        let f1Hi: Float = (0.86 - 0.08 * isoT).coerceIn(0.76, 0.88)
        let f2Hi: Float = (0.94 - 0.04 * isoT).coerceIn(0.90, 0.96)
        let sharpBase: Float = (0.44 * (1.0 - 0.14 * isoT)) + filterSharp * 0.45
        do {
            return Luna4I.runStarletCore(src: src, w: w, h: h, iso: iso, strBase: strBase, f1Hi: f1Hi, f1Dark: 0.78, f2Hi: f2Hi, f2Dark: 0.90, sharpBase: sharpBase, skipChroma: false, chromaMid: (0.56 + 0.32 * isoT).coerceAtMost(0.88), aiMode: aiMode, aiAmt: aiAmt)
        } catch {
            return nil
        }
    }

    static func runStarletCore(src: Bitmap, w: Int32, h: Int32, iso: Int32, strBase: Float, f1Hi: Float, f1Dark: Float, f2Hi: Float, f2Dark: Float, sharpBase: Float, skipChroma: Bool, chromaMid: Float, aiMode: Int32 = 0, aiAmt: Float = 1.0, useBand3: Bool = false) -> Bitmap {
        let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, MultiFrame.coreCap)
        let sH: Int32 = kmax(64, kmin(128, 480000 / w))
        let nStrips: Int32 = (h &+ sH &- 1) / sH
        let allSrcPx: IntArray = IntArray(w &* h)
        src.getPixels(allSrcPx, 0, w, 0, 0, w, h)
        let h1Dk: IntArray = IntArray(Luna4I.HB)
        let h2Dk: IntArray = IntArray(Luna4I.HB)
        let h3Dk: IntArray = IntArray(Luna4I.HB)
        let h1Md: IntArray = IntArray(Luna4I.HB)
        let h2Md: IntArray = IntArray(Luna4I.HB)
        let h3Md: IntArray = IntArray(Luna4I.HB)
        let h1All: IntArray = IntArray(Luna4I.HB)
        let h2All: IntArray = IntArray(Luna4I.HB)
        let h3All: IntArray = IntArray(Luna4I.HB)
        var n1Dk: Int64 = 0
        var n1Md: Int64 = 0
        var n1All: Int64 = 0
        do {
            let kSamples: Int32 = kmin(6, nStrips)
            let rowsS: Int32 = 36
            let ysS: FloatArray = FloatArray(w &* rowsS)
            let tS: FloatArray = FloatArray(w &* rowsS)
            let a1S: FloatArray = FloatArray(w &* rowsS)
            let a2S: FloatArray = FloatArray(w &* rowsS)
            let a3S: FloatArray = (useBand3 ? FloatArray(w &* rowsS) : FloatArray(0))
            for k in Swift.stride(from: Int32(0), to: kSamples, by: 1) {
                let si: Int32 = l2i((nStrips.toLong() &* i2l(2 &* k &+ 1)) / i2l(2 &* kSamples))
                let y0: Int32 = (si &* sH).coerceIn(0, kmax(0, h &- rowsS))
                let nr: Int32 = kmin(rowsS, h &- y0)
                if nr < 16 {
                    continue
                }
                let srcOff: Int32 = y0 &* w
                let nPix: Int32 = nr &* w
                for i in Swift.stride(from: Int32(0), to: nPix, by: 1) {
                    let p: Int32 = allSrcPx[srcOff &+ i]
                    let r: Int32 = ((p &>> 16) & 255)
                    let g: Int32 = ((p &>> 8) & 255)
                    let b: Int32 = (p & 255)
                    ysS[i] = i2f(299 &* r &+ 587 &* g &+ 114 &* b) * 0.001
                }
                Luna4I.atrousH(ysS, tS, w, nr, 1)
                Luna4I.atrousV(tS, a1S, w, nr, 1)
                Luna4I.atrousH(a1S, tS, w, nr, 2)
                Luna4I.atrousV(tS, a2S, w, nr, 2)
                if useBand3 {
                    Luna4I.atrousH(a2S, tS, w, nr, 4)
                    Luna4I.atrousV(tS, a3S, w, nr, 4)
                }
                let rPad: Int32 = (useBand3 ? 8 : 6)
                for r in Swift.stride(from: rPad, to: nr &- rPad, by: 2) {
                    let ro: Int32 = r &* w
                    let ru: Int32 = (r &- 1) &* w
                    let rd: Int32 = (r &+ 1) &* w
                    var x: Int32 = 4
                    while x < w &- 4 {
                        let idx: Int32 = ro &+ x
                        let gFlat: Float = kabs(a1S[idx &+ 1] - a1S[idx &- 1]) + kabs(a1S[rd &+ x] - a1S[ru &+ x])
                        if gFlat <= 14.0 {
                            let d1: Float = ysS[idx] - a1S[idx]
                            let d2: Float = a1S[idx] - a2S[idx]
                            let d3: Float = (useBand3 ? a2S[idx] - a3S[idx] : 0.0)
                            let yC: Float = a2S[idx]
                            Luna4I.addHist(h1All, d1)
                            Luna4I.addHist(h2All, d2)
                            if useBand3 {
                                Luna4I.addHist(h3All, d3)
                            }
                            n1All &+= 1
                            if yC < 85.0 {
                                Luna4I.addHist(h1Dk, d1)
                                Luna4I.addHist(h2Dk, d2)
                                if useBand3 {
                                    Luna4I.addHist(h3Dk, d3)
                                }
                                n1Dk &+= 1
                            } else if yC < 215.0 {
                                Luna4I.addHist(h1Md, d1)
                                Luna4I.addHist(h2Md, d2)
                                if useBand3 {
                                    Luna4I.addHist(h3Md, d3)
                                }
                                n1Md &+= 1
                            }
                        }
                        x &+= 2
                    }
                }
            }
        }
        let isoBump: Float = ((i2f(iso) - 100.0) / 600.0).coerceIn(0.0, 1.5)
        let s1All: Float = Luna4I.madFromHist(h1All, n1All).coerceIn(0.70, 5.2 + 2.2 * isoBump)
        let s2All: Float = Luna4I.madFromHist(h2All, n1All).coerceIn(0.50, 4.0 + 1.8 * isoBump)
        let s3All: Float = (useBand3 ? Luna4I.madFromHist(h3All, n1All).coerceIn(0.40, 3.2 + 1.4 * isoBump) : 1.0)
        let s1Dk: Float = (n1Dk >= 120 ? Luna4I.madFromHist(h1Dk, n1Dk).coerceIn(0.70, 5.5 + 2.2 * isoBump) : s1All)
        let s2Dk: Float = (n1Dk >= 120 ? Luna4I.madFromHist(h2Dk, n1Dk).coerceIn(0.50, 4.2 + 1.8 * isoBump) : s2All)
        let s3Dk: Float = (useBand3 && n1Dk >= 120 ? Luna4I.madFromHist(h3Dk, n1Dk).coerceIn(0.40, 3.4 + 1.4 * isoBump) : s3All)
        let s1Md: Float = (n1Md >= 120 ? Luna4I.madFromHist(h1Md, n1Md).coerceIn(0.70, 5.5 + 2.2 * isoBump) : s1All)
        let s2Md: Float = (n1Md >= 120 ? Luna4I.madFromHist(h2Md, n1Md).coerceIn(0.50, 4.2 + 1.8 * isoBump) : s2All)
        let s3Md: Float = (useBand3 && n1Md >= 120 ? Luna4I.madFromHist(h3Md, n1Md).coerceIn(0.40, 3.4 + 1.4 * isoBump) : s3All)
        let sig1Tab: FloatArray = FloatArray(256)
        let invN1Tab: FloatArray = FloatArray(256)
        let invN2Tab: FloatArray = FloatArray(256)
        let invN3Tab: FloatArray = FloatArray(256)
        let f1Tab: FloatArray = FloatArray(256)
        let f2Tab: FloatArray = FloatArray(256)
        let f3Tab: FloatArray = FloatArray(256)
        let hpThrTab: FloatArray = FloatArray(256)
        let shAttTab: FloatArray = FloatArray(256)
        let chBlendTab: FloatArray = FloatArray(256)
        let f1Drop: Float = (f1Hi - f1Dark).coerceAtLeast(0.0)
        let f2Drop: Float = (f2Hi - f2Dark).coerceAtLeast(0.0)
        let isoT: Float = ((i2f(iso) - 100.0) / 1000.0).coerceIn(0.0, 1.2)
        let strMul: Float = strBase.coerceIn(0.82, 1.30)
        for c in Swift.stride(from: Int32(0), to: 256, by: 1) {
            let cf: Float = c.toFloat()
            let dk: Float = 1.0 - Luna4I.ss(40.0, 128.0, cf)
            let s1: Float = kmax((s1Md + (s1Dk - s1Md) * dk) * strMul * (1.02 + 0.10 * dk), 0.72)
            let s2: Float = kmax((s2Md + (s2Dk - s2Md) * dk) * strMul * (1.04 + 0.12 * dk), 0.52)
            let s3: Float = kmax((s3Md + (s3Dk - s3Md) * dk) * strMul * (1.04 + 0.10 * dk), 0.42)
            sig1Tab[c] = s1
            invN1Tab[c] = 1.0 / s1
            invN2Tab[c] = 1.0 / s2
            invN3Tab[c] = 1.0 / s3
            f1Tab[c] = (f1Hi - f1Drop * dk).coerceIn(0.16, 0.92)
            f2Tab[c] = (f2Hi - f2Drop * dk).coerceIn(0.12, 0.96)
            f3Tab[c] = ((0.48 - 0.12 * isoT) - 0.06 * dk).coerceIn(0.34, 0.82)
            hpThrTab[c] = kmax(s1 * (1.22 + 0.48 * dk), 1.60)
            shAttTab[c] = 0.40 + 0.60 * Luna4I.ss(26.0, 92.0, cf)
            chBlendTab[c] = (skipChroma ? 0.0 : kmax(dk * 0.96, chromaMid))
        }
        let amt: Float = aiAmt.coerceIn(0.0, 1.5)
        let doAi: Bool = aiMode != 0 && amt > 0.001
        let doBlend: Bool = kabs(amt - 1.0) > 0.01
        let lut3d: FloatArray?
        if doAi {
            let stats: LunaAi.SceneStats = LunaAi.analyzeScene(allSrcPx, w, h, iso)
            lut3d = LunaAi.buildAdaptiveLut3D(aiMode, stats)
        } else {
            lut3d = nil
        }
        let lutStrideR: Int32 = 17 &* 17 &* 3
        let lutStrideG: Int32 = 17 &* 3
        let useVig: Bool = doAi && aiMode == 1
        let vigStr: Float = amt.coerceAtMost(1.1)
        let vigX: FloatArray? = (useVig ? LunaAi.buildVignetteAxis(w) : nil)
        let vigY: FloatArray? = (useVig ? LunaAi.buildVignetteAxis(h) : nil)
        let allOutPx: IntArray = IntArray(w &* h)
        let nextStrip: AtomicInteger = AtomicInteger(0)
        let maxRows: Int32 = sH &+ 2 &* Luna4I.HALO
        DspPool.parallelWorkers(cores, { (_: Int32) -> Void in
            let cap: Int32 = maxRows &* w
            let ys: FloatArray = FloatArray(cap)
            let yi: IntArray = IntArray(cap)
            let tmp: FloatArray = FloatArray(cap)
            let a1: FloatArray = FloatArray(cap)
            let a2: FloatArray = FloatArray(cap)
            let a3: FloatArray = (useBand3 ? FloatArray(cap) : FloatArray(0))
            let e1h: FloatArray = FloatArray(cap)
            let e2h: FloatArray = FloatArray(cap)
            let e3h: FloatArray = (useBand3 ? FloatArray(cap) : FloatArray(0))
            let structP: FloatArray = FloatArray(cap)
            let yDn: FloatArray = FloatArray(cap)
            let hp: FloatArray = FloatArray(cap)
            let ahp: FloatArray = FloatArray(cap)
            let cb: FloatArray = FloatArray(cap)
            let cr: FloatArray = FloatArray(cap)
            let tCb: FloatArray = (skipChroma ? FloatArray(0) : FloatArray(cap))
            let tCr: FloatArray = (skipChroma ? FloatArray(0) : FloatArray(cap))
            let sq: FloatArray = FloatArray(w)
            while true {
                let si: Int32 = nextStrip.getAndIncrement()
                if si >= nStrips {
                    break
                }
                let y0: Int32 = si &* sH
                let y1: Int32 = kmin(h, y0 &+ sH)
                let ya: Int32 = kmax(0, y0 &- Luna4I.HALO)
                let yb: Int32 = kmin(h, y1 &+ Luna4I.HALO)
                let nr: Int32 = yb &- ya
                let nPix: Int32 = nr &* w
                let srcBase: Int32 = ya &* w
                for i in Swift.stride(from: Int32(0), to: nPix, by: 1) {
                    let p: Int32 = allSrcPx[srcBase &+ i]
                    let r0: Int32 = ((p &>> 16) & 255)
                    let g0: Int32 = ((p &>> 8) & 255)
                    let b0: Int32 = (p & 255)
                    let yv: Float = i2f(299 &* r0 &+ 587 &* g0 &+ 114 &* b0) * 0.001
                    ys[i] = yv
                    yi[i] = yv.toInt().coerceIn(0, 255)
                    cb[i] = i2f(b0) - yv
                    cr[i] = i2f(r0) - yv
                }
                Luna4I.atrousH(ys, tmp, w, nr, 1)
                Luna4I.atrousV(tmp, a1, w, nr, 1)
                Luna4I.atrousH(a1, tmp, w, nr, 2)
                Luna4I.atrousV(tmp, a2, w, nr, 2)
                if useBand3 {
                    Luna4I.atrousH(a2, tmp, w, nr, 4)
                    Luna4I.atrousV(tmp, a3, w, nr, 4)
                }
                for r in Swift.stride(from: Int32(0), to: nr, by: 1) {
                    let base: Int32 = r &* w
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let d1: Float = ys[base &+ x] - a1[base &+ x]
                        sq[x] = d1 * d1
                    }
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        if x >= 2 && x < w &- 2 {
                            let t6: Float = sq[x &- 2] + sq[x &- 1] + sq[x] + sq[x &+ 1]
                            e1h[base &+ x] = t6 + sq[x &+ 2]
                        } else {
                            var s: Float = 0.0
                            for d in Swift.stride(from: Int32(-2), through: 2, by: 1) {
                                s += sq[(x &+ d).coerceIn(0, w &- 1)]
                            }
                            e1h[base &+ x] = s
                        }
                    }
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let d2: Float = a1[base &+ x] - a2[base &+ x]
                        sq[x] = d2 * d2
                    }
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        if x >= 2 && x < w &- 2 {
                            let t7: Float = sq[x &- 2] + sq[x &- 1] + sq[x] + sq[x &+ 1]
                            e2h[base &+ x] = t7 + sq[x &+ 2]
                        } else {
                            var s: Float = 0.0
                            for d in Swift.stride(from: Int32(-2), through: 2, by: 1) {
                                s += sq[(x &+ d).coerceIn(0, w &- 1)]
                            }
                            e2h[base &+ x] = s
                        }
                    }
                    if useBand3 {
                        for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                            let d3: Float = a2[base &+ x] - a3[base &+ x]
                            sq[x] = d3 * d3
                        }
                        for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                            if x >= 2 && x < w &- 2 {
                                let t8: Float = sq[x &- 2] + sq[x &- 1] + sq[x] + sq[x &+ 1]
                                e3h[base &+ x] = t8 + sq[x &+ 2]
                            } else {
                                var s: Float = 0.0
                                for d in Swift.stride(from: Int32(-2), through: 2, by: 1) {
                                    s += sq[(x &+ d).coerceIn(0, w &- 1)]
                                }
                                e3h[base &+ x] = s
                            }
                        }
                    }
                }
                for r in Swift.stride(from: Int32(0), to: nr, by: 1) {
                    let ra: Int32 = kmax(0, r &- 2) &* w
                    let rb: Int32 = kmax(0, r &- 1) &* w
                    let rc: Int32 = r &* w
                    let rd: Int32 = kmin(nr &- 1, r &+ 1) &* w
                    let re: Int32 = kmin(nr &- 1, r &+ 2) &* w
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let i: Int32 = rc &+ x
                        let c2: Float = a2[i]
                        let ci: Int32 = c2.toInt().coerceIn(0, 255)
                        let iN1: Float = invN1Tab[ci]
                        let iN2: Float = invN2Tab[ci]
                        let s1: Float = sig1Tab[ci]
                        let w1: Float = ys[i] - a1[i]
                        let w2: Float = a1[i] - c2
                        let t9: Float = e1h[ra &+ x] + e1h[rb &+ x] + e1h[i] + e1h[rd &+ x]
                        let e1: Float = (t9 + e1h[re &+ x]) * (1.0 / 25.0)
                        let t10: Float = e2h[ra &+ x] + e2h[rb &+ x] + e2h[i] + e2h[rd &+ x]
                        let e2: Float = (t10 + e2h[re &+ x]) * (1.0 / 25.0)
                        let xm: Int32 = (x > 0 ? x &- 1 : 0)
                        let xp: Int32 = (x &+ 1 < w ? x &+ 1 : w &- 1)
                        let gxA: Float = a1[rc &+ xp] - a1[rc &+ xm]
                        let gyA: Float = a1[rd &+ x] - a1[rb &+ x]
                        let gMag: Float = ksqrt(f2d(gxA * gxA + gyA * gyA)).toFloat() * 0.5
                        let edgeProt: Float = Luna4I.ss(s1 * 2.2 + 2.8, s1 * 4.8 + 7.5, gMag)
                        let r1: Float = ksqrt(e1) * iN1
                        let r2: Float = ksqrt(e2) * iN2
                        let u1: Float = kabs(w1) * (iN1 * (1.0 / 1.15))
                        let u2: Float = kabs(w2) * (iN2 * (1.0 / 1.10))
                        let f1: Float = f1Tab[ci]
                        let f2: Float = f2Tab[ci]
                        let sup1: Float = f1 + (1.0 - f1) * Luna4I.ss(1.40, 2.80, u1)
                        let sup2: Float = f2 + (1.0 - f2) * Luna4I.ss(1.30, 2.60, u2)
                        let tex1: Float = kmax(Luna4I.ss(1.35, 2.25, r1), edgeProt * 0.94)
                        let tex2: Float = kmax(Luna4I.ss(1.28, 2.15, r2), edgeProt * 0.96)
                        let g1: Float = kmax(sup1, tex1)
                        let g2: Float = kmax(sup2, tex2)
                        structP[i] = kmax(tex1, edgeProt)
                        if useBand3 {
                            let c3: Float = a3[i]
                            let w3: Float = c2 - c3
                            let iN3: Float = invN3Tab[ci]
                            let t11: Float = e3h[ra &+ x] + e3h[rb &+ x] + e3h[i] + e3h[rd &+ x]
                            let e3: Float = (t11 + e3h[re &+ x]) * (1.0 / 25.0)
                            let r3: Float = ksqrt(e3) * iN3
                            let u3: Float = kabs(w3) * (iN3 * (1.0 / 1.15))
                            let f3: Float = f3Tab[ci]
                            let sup3: Float = f3 + (1.0 - f3) * Luna4I.ss(1.40, 2.75, u3)
                            let tex3: Float = kmax(Luna4I.ss(1.42, 2.35, r3), edgeProt)
                            let g3: Float = kmax(sup3, tex3)
                            yDn[i] = (c3 + w3 * g3 + w2 * g2 + w1 * g1).coerceIn(0.0, 255.0)
                        } else {
                            yDn[i] = (c2 + w2 * g2 + w1 * g1).coerceIn(0.0, 255.0)
                        }
                    }
                }
                if !skipChroma {
                    for r in Swift.stride(from: Int32(0), to: nr, by: 1) {
                        let ro: Int32 = r &* w
                        for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                            let gc: Int32 = yi[ro &+ x]
                            if chBlendTab[gc] <= 0.01 {
                                tCb[ro &+ x] = cb[ro &+ x]
                                tCr[ro &+ x] = cr[ro &+ x]
                                continue
                            }
                            var sb: Float = 0.0
                            var sr: Float = 0.0
                            var sw: Float = 0.0
                            for d in Swift.stride(from: Int32(-3), through: 3, by: 1) {
                                let xx: Int32 = (x &+ d).coerceIn(0, w &- 1)
                                let wg: Float = Luna4I.CH_SP[d &+ 3] * Luna4I.CH_RW[kabs(yi[ro &+ xx] &- gc)]
                                sb += cb[ro &+ xx] * wg
                                sr += cr[ro &+ xx] * wg
                                sw += wg
                            }
                            tCb[ro &+ x] = sb / sw
                            tCr[ro &+ x] = sr / sw
                        }
                    }
                }
                Luna4I.blur3H(yDn, tmp, w, nr)
                Luna4I.blur3V(tmp, a1, w, nr)
                for i in Swift.stride(from: Int32(0), to: nPix, by: 1) {
                    let d: Float = yDn[i] - a1[i]
                    hp[i] = d
                    ahp[i] = kabs(d)
                }
                for y in Swift.stride(from: y0, to: y1, by: 1) {
                    let r0: Int32 = y &- ya
                    let ru: Int32 = kmax(0, r0 &- 1) &* w
                    let rc: Int32 = r0 &* w
                    let rd: Int32 = kmin(nr &- 1, r0 &+ 1) &* w
                    let outRow: Int32 = y &* w
                    let vy2: Float = (vigY != nil ? vigY![y] : 0.0)
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let i: Int32 = rc &+ x
                        let yBase: Float = yDn[i]
                        let hpv: Float = hp[i]
                        let ah: Float = ahp[i]
                        let c2i: Int32 = a2[i].toInt().coerceIn(0, 255)
                        let thr: Float = hpThrTab[c2i]
                        var yn: Float = yBase
                        let xm: Int32 = (x > 0 ? x &- 1 : 0)
                        let xp: Int32 = (x &+ 1 < w ? x &+ 1 : w &- 1)
                        var isSpike: Bool = false
                        if yBase < 110.0 {
                            let n0: Float = yDn[ru &+ xm]
                            let n1: Float = yDn[ru &+ x]
                            let n2: Float = yDn[ru &+ xp]
                            let n3: Float = yDn[rc &+ xm]
                            let n5: Float = yDn[rc &+ xp]
                            let n6: Float = yDn[rd &+ xm]
                            let n7: Float = yDn[rd &+ x]
                            let n8: Float = yDn[rd &+ xp]
                            let mx8: Float = kmax(kmax(kmax(n0, n1), kmax(n2, n3)), kmax(kmax(n5, n6), kmax(n7, n8)))
                            let mn8: Float = kmin(kmin(kmin(n0, n1), kmin(n2, n3)), kmin(kmin(n5, n6), kmin(n7, n8)))
                            let spThr: Float = 7.0 + 0.06 * yBase
                            if yBase > mx8 + spThr {
                                yn = mx8 + 1.0
                                isSpike = true
                            } else if yBase < mn8 - spThr - 2.0 {
                                yn = mn8 - 1.0
                                isSpike = true
                            }
                        }
                        let sp: Float = structP[i]
                        if !isSpike && sp > 0.04 && ah > thr * 0.90 && sharpBase > 0.01 {
                            let t12: Float = ahp[ru &+ xm] + ahp[ru &+ x] + ahp[ru &+ xp]
                            let t13: Float = t12 + ahp[rc &+ xm] + ahp[rc &+ xp]
                            let t14: Float = t13 + ahp[rd &+ xm] + ahp[rd &+ x]
                            let nbr: Float = (t14 + ahp[rd &+ xp]) * 0.125
                            let denom: Float = kmax(ah * 0.55, 0.5)
                            let coh: Float = Luna4I.ss(0.45, 1.15, nbr / denom)
                            let gate: Float = Luna4I.ss(thr * 0.95, thr * 2.35, ah) * coh * sp
                            let taper: Float = 1.0 - Luna4I.ss(12.0, 28.0, ah)
                            let gain: Float = sharpBase * gate * taper * shAttTab[c2i]
                            if gain > 0.001 {
                                yn = yBase + hpv * gain
                                let v0: Float = yDn[ru &+ xm]
                                let v1: Float = yDn[ru &+ x]
                                let v2: Float = yDn[ru &+ xp]
                                let v3: Float = yDn[rc &+ xm]
                                let v4: Float = yBase
                                let v5: Float = yDn[rc &+ xp]
                                let v6: Float = yDn[rd &+ xm]
                                let v7: Float = yDn[rd &+ x]
                                let v8: Float = yDn[rd &+ xp]
                                var mn: Float = kmin(kmin(v0, v1), kmin(v2, v3))
                                mn = kmin(mn, kmin(kmin(v4, v5), kmin(kmin(v6, v7), v8)))
                                var mx: Float = kmax(kmax(v0, v1), kmax(v2, v3))
                                mx = kmax(mx, kmax(kmax(v4, v5), kmax(kmax(v6, v7), v8)))
                                if yn < mn - 1.2 {
                                    yn = mn - 1.2
                                } else if yn > mx + 1.2 {
                                    yn = mx + 1.2
                                }
                            }
                        }
                        yn = yn.coerceIn(0.0, 255.0)
                        var cbn: Float = cb[i]
                        var crn: Float = cr[i]
                        if !skipChroma {
                            let gc: Int32 = yi[i]
                            let chW: Float = chBlendTab[gc]
                            if chW > 0.01 {
                                var sb: Float = 0.0
                                var sr: Float = 0.0
                                var sw: Float = 0.0
                                for d in Swift.stride(from: Int32(-3), through: 3, by: 1) {
                                    let rr: Int32 = (r0 &+ d).coerceIn(0, nr &- 1)
                                    let idx: Int32 = rr &* w &+ x
                                    let wg: Float = Luna4I.CH_SP[d &+ 3] * Luna4I.CH_RW[kabs(yi[idx] &- gc)]
                                    sb += tCb[idx] * wg
                                    sr += tCr[idx] * wg
                                    sw += wg
                                }
                                cbn += (sb / sw - cbn) * chW
                                crn += (sr / sw - crn) * chW
                            }
                        }
                        var rr: Float = yn + crn
                        var bb: Float = yn + cbn
                        rr = (rr < 0.0 ? 0.0 : (rr > 255.0 ? 255.0 : rr))
                        bb = (bb < 0.0 ? 0.0 : (bb > 255.0 ? 255.0 : bb))
                        var gg: Float = (yn * 1000.0 - 299.0 * rr - 114.0 * bb) * (1.0 / 587.0)
                        gg = (gg < 0.0 ? 0.0 : (gg > 255.0 ? 255.0 : gg))
                        if lut3d != nil {
                            let rPre: Float = rr
                            let gPre: Float = gg
                            let bPre: Float = bb
                            let fr: Float = rr * (16.0 / 255.0)
                            let fg: Float = gg * (16.0 / 255.0)
                            let fb: Float = bb * (16.0 / 255.0)
                            let r0i: Int32 = fr.toInt().coerceIn(0, 15)
                            let g0i: Int32 = fg.toInt().coerceIn(0, 15)
                            let b0i: Int32 = fb.toInt().coerceIn(0, 15)
                            let dr: Float = fr - i2f(r0i)
                            let dg: Float = fg - i2f(g0i)
                            let db: Float = fb - i2f(b0i)
                            let base0: Int32 = r0i &* lutStrideR &+ g0i &* lutStrideG &+ b0i &* 3
                            let i000: Int32 = base0
                            let i001: Int32 = base0 &+ 3
                            let i010: Int32 = base0 &+ lutStrideG
                            let i011: Int32 = i010 &+ 3
                            let i100: Int32 = base0 &+ lutStrideR
                            let i101: Int32 = i100 &+ 3
                            let i110: Int32 = i100 &+ lutStrideG
                            let i111: Int32 = i110 &+ 3
                            let c00r: Float = lut3d![i000] + (lut3d![i001] - lut3d![i000]) * db
                            let c01r: Float = lut3d![i010] + (lut3d![i011] - lut3d![i010]) * db
                            let c10r: Float = lut3d![i100] + (lut3d![i101] - lut3d![i100]) * db
                            let c11r: Float = lut3d![i110] + (lut3d![i111] - lut3d![i110]) * db
                            let t15: Float = (c10r + (c11r - c10r) * dg) - (c00r + (c01r - c00r) * dg)
                            rr = (c00r + (c01r - c00r) * dg) + (t15) * dr
                            let c00g: Float = lut3d![i000 &+ 1] + (lut3d![i001 &+ 1] - lut3d![i000 &+ 1]) * db
                            let c01g: Float = lut3d![i010 &+ 1] + (lut3d![i011 &+ 1] - lut3d![i010 &+ 1]) * db
                            let c10g: Float = lut3d![i100 &+ 1] + (lut3d![i101 &+ 1] - lut3d![i100 &+ 1]) * db
                            let c11g: Float = lut3d![i110 &+ 1] + (lut3d![i111 &+ 1] - lut3d![i110 &+ 1]) * db
                            let t16: Float = (c10g + (c11g - c10g) * dg) - (c00g + (c01g - c00g) * dg)
                            gg = (c00g + (c01g - c00g) * dg) + (t16) * dr
                            let c00b: Float = lut3d![i000 &+ 2] + (lut3d![i001 &+ 2] - lut3d![i000 &+ 2]) * db
                            let c01b: Float = lut3d![i010 &+ 2] + (lut3d![i011 &+ 2] - lut3d![i010 &+ 2]) * db
                            let c10b: Float = lut3d![i100 &+ 2] + (lut3d![i101 &+ 2] - lut3d![i100 &+ 2]) * db
                            let c11b: Float = lut3d![i110 &+ 2] + (lut3d![i111 &+ 2] - lut3d![i110 &+ 2]) * db
                            let t17: Float = (c10b + (c11b - c10b) * dg) - (c00b + (c01b - c00b) * dg)
                            bb = (c00b + (c01b - c00b) * dg) + (t17) * dr
                            if vigX != nil {
                                let vig: Float = LunaAi.vignetteGain(r2: vigX![x] + vy2, strength: vigStr)
                                rr *= vig
                                gg *= vig
                                bb *= vig
                            }
                            if doBlend {
                                rr = rPre + (rr - rPre) * amt
                                gg = gPre + (gg - gPre) * amt
                                bb = bPre + (bb - bPre) * amt
                            }
                        }
                        let t18: Int32 = ((0xFF &<< 24) | (f2i(rr + 0.5).coerceIn(0, 255) &<< 16) | (f2i(gg + 0.5).coerceIn(0, 255) &<< 8))
                        allOutPx[outRow &+ x] = (t18 | f2i(bb + 0.5).coerceIn(0, 255))
                    }
                }
            }
        })
        let out: Bitmap = (src.isMutable ? src : Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888))
        out.setPixels(allOutPx, 0, w, 0, 0, w, h)
        return out
    }

    static func brightenDark(_ src: Bitmap) -> Bitmap? {
        let w: Int32 = src.width
        let h: Int32 = src.height
        if w < 48 || h < 48 {
            return nil
        }
        do {
            return Luna4I.runBrightenDark(src, w, h)
        } catch {
            return nil
        }
    }

    static func runBrightenDark(_ src: Bitmap, _ w: Int32, _ h: Int32) -> Bitmap? {
        let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, MultiFrame.coreCap)
        let allPx: IntArray = IntArray(w &* h)
        src.getPixels(allPx, 0, w, 0, 0, w, h)
        let ds: Int32 = 8
        let d19: KTriple<FloatArray, Int32, Int32> = Luna4I.buildIllumMap(allPx, w, h, ds, 28.0)
        let illum: FloatArray = d19.first
        let lw: Int32 = d19.second
        let lh: Int32 = d19.third
        let pcts: FloatArray = Luna4I.lumaPercentiles(illum)
        let p50: Float = pcts[2]
        if p50 >= 48.0 {
            return nil
        }
        let need: Float = ((58.0 - p50) / 42.0).coerceIn(0.15, 0.85)
        let xi0: IntArray = IntArray(w)
        let xi1: IntArray = IntArray(w)
        let xw: FloatArray = FloatArray(w)
        for x in Swift.stride(from: Int32(0), to: w, by: 1) {
            let fx: Float = (i2f(x) + 0.5) / i2f(ds) - 0.5
            let i0: Int32 = kfloor(fx.toDouble()).toInt()
            xw[x] = fx - i2f(i0)
            xi0[x] = i0.coerceIn(0, lw &- 1)
            xi1[x] = (i0 &+ 1).coerceIn(0, lw &- 1)
        }
        let yi0: IntArray = IntArray(h)
        let yi1: IntArray = IntArray(h)
        let yw: FloatArray = FloatArray(h)
        for y in Swift.stride(from: Int32(0), to: h, by: 1) {
            let fy: Float = (i2f(y) + 0.5) / i2f(ds) - 0.5
            let i0: Int32 = kfloor(fy.toDouble()).toInt()
            yw[y] = fy - i2f(i0)
            yi0[y] = i0.coerceIn(0, lh &- 1)
            yi1[y] = (i0 &+ 1).coerceIn(0, lh &- 1)
        }
        DspPool.parallelWorkers(cores, { (tid: Int32) -> Void in
            let y0: Int32 = (h &* tid) / cores
            let y1: Int32 = (h &* (tid &+ 1)) / cores
            for y in Swift.stride(from: y0, to: y1, by: 1) {
                let lo0: Int32 = yi0[y] &* lw
                let lo1: Int32 = yi1[y] &* lw
                let wy: Float = yw[y]
                let ro: Int32 = y &* w
                for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                    let p: Int32 = allPx[ro &+ x]
                    let r0: Int32 = ((p &>> 16) & 255)
                    let g0: Int32 = ((p &>> 8) & 255)
                    let b0: Int32 = (p & 255)
                    let yv: Float = 0.299 * i2f(r0) + 0.587 * i2f(g0) + 0.114 * i2f(b0)
                    if yv < 0.5 {
                        continue
                    }
                    let ill: Float = Luna4I.bilatSample(illum, lo0, lo1, xi0[x], xi1[x], xw[x], wy)
                    let blackAnchor: Float = Luna4I.ss(14.0, 40.0, yv)
                    let localW: Float = 1.0 - Luna4I.ss(24.0, 170.0, ill)
                    let globalW: Float = 1.0 - Luna4I.ss(48.0, 200.0, yv)
                    let boost: Float = need * (0.55 * localW + 0.22 * globalW) * blackAnchor
                    let yLifted: Float = yv * (1.0 + boost)
                    let yOut: Float
                    if yLifted > 205.0 {
                        let over: Float = yLifted - 205.0
                        yOut = (205.0 + 50.0 * (over / (over + 50.0))).coerceAtMost(255.0)
                    } else {
                        yOut = yLifted.coerceIn(0.0, 255.0)
                    }
                    let k: Float = (yOut / yv).coerceAtMost(2.2)
                    let sat: Float = 1.00 - 0.16 * Luna4I.ss(205.0, 250.0, yOut)
                    let ks: Float = k * sat
                    let rr: Int32 = f2i(yOut + (i2f(r0) - yv) * ks + 0.5).coerceIn(0, 255)
                    let gg: Int32 = f2i(yOut + (i2f(g0) - yv) * ks + 0.5).coerceIn(0, 255)
                    let bb: Int32 = f2i(yOut + (i2f(b0) - yv) * ks + 0.5).coerceIn(0, 255)
                    allPx[ro &+ x] = ((0xFF &<< 24) | (rr &<< 16) | (gg &<< 8) | bb)
                }
            }
        })
        let out: Bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        out.setPixels(allPx, 0, w, 0, 0, w, h)
        return out
    }

    static func finishFast(src: Bitmap, iso: Int32, filterSharp: Float = 0.0) -> Bitmap? {
        let w: Int32 = src.width
        let h: Int32 = src.height
        if w < 32 || h < 32 {
            return nil
        }
        do {
            let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, MultiFrame.coreCap)
            let px: IntArray = IntArray(w &* h)
            src.getPixels(px, 0, w, 0, 0, w, h)
            let isoNorm: Float = (kln(kmax(50.0, iso.toFloat()) / 100.0) / (kln(Float(2.0)) * 6.0)).coerceIn(0.0, 1.0)
            let cw: Int32 = kmax(8, w / 4)
            let ch: Int32 = kmax(8, h / 4)
            let cY: FloatArray = FloatArray(cw &* ch)
            let cCb: FloatArray = FloatArray(cw &* ch)
            let cCr: FloatArray = FloatArray(cw &* ch)
            let tCb: FloatArray = FloatArray(cw &* ch)
            let tCr: FloatArray = FloatArray(cw &* ch)
            let oCb: FloatArray = FloatArray(cw &* ch)
            let oCr: FloatArray = FloatArray(cw &* ch)
            for y in Swift.stride(from: Int32(0), to: ch, by: 1) {
                let sRow: Int32 = kmin(h &- 1, y &* 4) &* w
                let ro: Int32 = y &* cw
                for x in Swift.stride(from: Int32(0), to: cw, by: 1) {
                    let p: Int32 = px[sRow &+ kmin(w &- 1, x &* 4)]
                    let r: Int32 = ((p &>> 16) & 255)
                    let g: Int32 = ((p &>> 8) & 255)
                    let b: Int32 = (p & 255)
                    let yv: Float = i2f(299 &* r &+ 587 &* g &+ 114 &* b) * 0.001
                    cY[ro &+ x] = yv
                    cCb[ro &+ x] = i2f(b) - yv
                    cCr[ro &+ x] = i2f(r) - yv
                }
            }
            let cSig: Float = 18.0 + 18.0 * isoNorm
            let cRw: FloatArray = FloatArray(256, { (it: Int32) -> Float in
                return kexp(i2d(0 &- (it &* it)) / (2.0 * f2d(cSig) * f2d(cSig))).toFloat()
            })
            let sp5: FloatArray = FloatArray([0.45, 0.85, 1.0, 0.85, 0.45])
            DspPool.parallelWorkers(cores, { (tid: Int32) -> Void in
                let y0: Int32 = (ch &* tid) / cores
                let y1: Int32 = (ch &* (tid &+ 1)) / cores
                for y in Swift.stride(from: y0, to: y1, by: 1) {
                    let ro: Int32 = y &* cw
                    for x in Swift.stride(from: Int32(0), to: cw, by: 1) {
                        let gc: Float = cY[ro &+ x]
                        var sb: Float = 0.0
                        var sr: Float = 0.0
                        var sw: Float = 0.0
                        for d in Swift.stride(from: Int32(-2), through: 2, by: 1) {
                            let xx: Int32 = (x &+ d).coerceIn(0, cw &- 1)
                            let ww: Float = sp5[d &+ 2] * cRw[kabs(cY[ro &+ xx] - gc).toInt().coerceIn(0, 255)]
                            sb += cCb[ro &+ xx] * ww
                            sr += cCr[ro &+ xx] * ww
                            sw += ww
                        }
                        let inv: Float = 1.0 / sw
                        tCb[ro &+ x] = sb * inv
                        tCr[ro &+ x] = sr * inv
                    }
                }
            })
            DspPool.parallelWorkers(cores, { (tid: Int32) -> Void in
                let y0: Int32 = (ch &* tid) / cores
                let y1: Int32 = (ch &* (tid &+ 1)) / cores
                for y in Swift.stride(from: y0, to: y1, by: 1) {
                    let ro: Int32 = y &* cw
                    for x in Swift.stride(from: Int32(0), to: cw, by: 1) {
                        let gc: Float = cY[ro &+ x]
                        var sb: Float = 0.0
                        var sr: Float = 0.0
                        var sw: Float = 0.0
                        for d in Swift.stride(from: Int32(-2), through: 2, by: 1) {
                            let yy: Int32 = (y &+ d).coerceIn(0, ch &- 1)
                            let idx: Int32 = yy &* cw &+ x
                            let ww: Float = sp5[d &+ 2] * cRw[kabs(cY[idx] - gc).toInt().coerceIn(0, 255)]
                            sb += tCb[idx] * ww
                            sr += tCr[idx] * ww
                            sw += ww
                        }
                        let inv: Float = 1.0 / sw
                        oCb[ro &+ x] = sb * inv
                        oCr[ro &+ x] = sr * inv
                    }
                }
            })
            let yPlane: FloatArray = FloatArray(w &* h)
            DspPool.parallelWorkers(cores, { (tid: Int32) -> Void in
                let yStart: Int32 = (h &* tid) / cores
                let yEnd: Int32 = (h &* (tid &+ 1)) / cores
                for y in Swift.stride(from: yStart, to: yEnd, by: 1) {
                    let ro: Int32 = y &* w
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let p: Int32 = px[ro &+ x]
                        let t20: Int32 = 299 &* ((p &>> 16) & 255) &+ 587 &* ((p &>> 8) & 255)
                        yPlane[ro &+ x] = i2f(t20 &+ 114 &* (p & 255)) * 0.001
                    }
                }
            })
            let dnBase: Float = 0.28 + 0.22 * isoNorm
            let sharpGain: Float = (0.34 - 0.10 * isoNorm) + filterSharp * 0.35
            let cMix: Float = 0.78 + 0.14 * isoNorm
            let baseThr: Float = 2.6 + 4.4 * isoNorm
            DspPool.parallelWorkers(cores, { (tid: Int32) -> Void in
                let yStart: Int32 = (h &* tid) / cores
                let yEnd: Int32 = (h &* (tid &+ 1)) / cores
                for y in Swift.stride(from: yStart, to: yEnd, by: 1) {
                    let ru: Int32 = kmax(0, y &- 1) &* w
                    let rc: Int32 = y &* w
                    let rd: Int32 = kmin(h &- 1, y &+ 1) &* w
                    let cyRow: Int32 = (y &>> 2).coerceIn(0, ch &- 1) &* cw
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let i: Int32 = rc &+ x
                        let xm: Int32 = (x > 0 ? x &- 1 : 0)
                        let xp: Int32 = (x &+ 1 < w ? x &+ 1 : w &- 1)
                        let yc: Float = yPlane[i]
                        let v0: Float = yPlane[ru &+ xm]
                        let v1: Float = yPlane[ru &+ x]
                        let v2: Float = yPlane[ru &+ xp]
                        let v3: Float = yPlane[rc &+ xm]
                        let v5: Float = yPlane[rc &+ xp]
                        let v6: Float = yPlane[rd &+ xm]
                        let v7: Float = yPlane[rd &+ x]
                        let v8: Float = yPlane[rd &+ xp]
                        let t21: Float = yc * 4.0 + (v1 + v3 + v5 + v7) * 2.0
                        let t22: Float = t21 + (v0 + v2 + v6 + v8)
                        let yAvg: Float = (t22) * (1.0 / 16.0)
                        let hp: Float = yc - yAvg
                        let ah: Float = kabs(hp)
                        let dk: Float = 1.0 - Luna4I.ss(24.0, 110.0, yc)
                        let thr: Float = baseThr * (1.0 + 0.65 * dk)
                        var yn: Float = yc
                        if ah < thr {
                            let wDn: Float = dnBase * (1.0 - ah / thr) * (0.75 + 0.40 * dk)
                            yn = yc - hp * wDn
                        } else if sharpGain > 0.01 {
                            let t23: Float = kabs(v1 - yc) + kabs(v3 - yc) + kabs(v5 - yc)
                            let grad: Float = (t23 + kabs(v7 - yc)) * 0.25
                            let edgeGate: Float = Luna4I.ss(thr * 0.85, thr * 2.1, grad) * (1.0 - Luna4I.ss(22.0, 44.0, ah))
                            let shAtt: Float = 0.25 + 0.75 * Luna4I.ss(28.0, 88.0, yc)
                            let g: Float = sharpGain * edgeGate * shAtt
                            if g > 0.005 {
                                yn = yc + hp * g
                                var mn: Float = kmin(kmin(v0, v1), kmin(v2, v3))
                                mn = kmin(mn, kmin(kmin(yc, v5), kmin(kmin(v6, v7), v8)))
                                var mx: Float = kmax(kmax(v0, v1), kmax(v2, v3))
                                mx = kmax(mx, kmax(kmax(yc, v5), kmax(kmax(v6, v7), v8)))
                                if yn < mn - 2.0 {
                                    yn = mn - 2.0
                                } else if yn > mx + 2.0 {
                                    yn = mx + 2.0
                                }
                            }
                        }
                        yn = yn.coerceIn(0.0, 255.0)
                        let p: Int32 = px[i]
                        let r0: Int32 = ((p &>> 16) & 255)
                        let b0: Int32 = (p & 255)
                        let cIdx: Int32 = cyRow &+ (x &>> 2).coerceIn(0, cw &- 1)
                        let cb: Float = (i2f(b0) - yc) * (1.0 - cMix) + oCb[cIdx] * cMix
                        let cr: Float = (i2f(r0) - yc) * (1.0 - cMix) + oCr[cIdx] * cMix
                        var rr: Float = yn + cr
                        var bb: Float = yn + cb
                        rr = (rr < 0.0 ? 0.0 : (rr > 255.0 ? 255.0 : rr))
                        bb = (bb < 0.0 ? 0.0 : (bb > 255.0 ? 255.0 : bb))
                        var gg: Float = (yn * 1000.0 - 299.0 * rr - 114.0 * bb) * (1.0 / 587.0)
                        gg = (gg < 0.0 ? 0.0 : (gg > 255.0 ? 255.0 : gg))
                        let t24: Int32 = ((0xFF &<< 24) | (f2i(rr + 0.5) &<< 16) | (f2i(gg + 0.5) &<< 8))
                        px[i] = (t24 | f2i(bb + 0.5))
                    }
                }
            })
            if src.isMutable && src.config == Bitmap.Config.ARGB_8888 {
                src.setPixels(px, 0, w, 0, 0, w, h)
                return src
            } else {
                let out: Bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
                out.setPixels(px, 0, w, 0, 0, w, h)
                return out
            }
        } catch {
            return nil
        }
    }

}

