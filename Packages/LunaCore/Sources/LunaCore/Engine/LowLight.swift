// 由参考项目 LowLight.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

enum LowLight {
    /// 启动时一次算好的查找表。
    final class Tables {
        let SUP1: FloatArray = FloatArray(LowLight.UQ &* LowLight.UMAX &+ 1)
        let SUP2: FloatArray = FloatArray(LowLight.UQ &* LowLight.UMAX &+ 1)
        let TEX: FloatArray = FloatArray(LowLight.UQ &* LowLight.UMAX &+ 1)
        let BUMPR: FloatArray = FloatArray(LowLight.UQ &* LowLight.UMAX &+ 1)
        let BUMP: FloatArray = FloatArray(LowLight.BQ &* LowLight.BMAX &+ 1)
        let CKEEP: FloatArray = FloatArray(LowLight.UQ &* 3 &+ 1)
        let INVFY: FloatArray = FloatArray(256)
        let ISP_SUP: FloatArray = FloatArray(LowLight.UQ &* LowLight.UMAX &+ 1)
        let ISP_TEX: FloatArray = FloatArray(LowLight.UQ &* LowLight.UMAX &+ 1)
        let ISP_BUMPR: FloatArray = FloatArray(LowLight.UQ &* LowLight.UMAX &+ 1)
        let ISP_BUMP: FloatArray = FloatArray(LowLight.BQ &* LowLight.BMAX &+ 1)
        let ISP_F1: FloatArray = FloatArray(256)
        let ISP_F2: FloatArray = FloatArray(256)
        let ISP_INVFY: FloatArray = FloatArray(256)
        let ISP_SHB: FloatArray = FloatArray(256)
        let DAY_SUP1: FloatArray = FloatArray(LowLight.UQ &* LowLight.UMAX &+ 1)
        let DAY_SUP2: FloatArray = FloatArray(LowLight.UQ &* LowLight.UMAX &+ 1)
        let DAY_TEX: FloatArray = FloatArray(LowLight.UQ &* LowLight.UMAX &+ 1)
        let DAY_BUMPR: FloatArray = FloatArray(LowLight.UQ &* LowLight.UMAX &+ 1)
        let DAY_BUMP: FloatArray = FloatArray(LowLight.BQ &* LowLight.BMAX &+ 1)
        init() {
            for k in Swift.stride(from: Int32(0), through: LowLight.UQ &* LowLight.UMAX, by: 1) {
                let v: Float = i2f(k) / LowLight.UQ.toFloat()
                self.SUP1[k] = LowLight.core(v, 1.0, 3.2, LowLight.F1)
                self.SUP2[k] = LowLight.core(v, 1.0, 3.2, LowLight.F2)
                self.TEX[k] = LowLight.ss(LowLight.R_LO, LowLight.R_HI, v)
                self.BUMPR[k] = LowLight.ss(2.0, 4.0, v)
                self.ISP_SUP[k] = LowLight.ss(0.9, 2.5, v)
                self.ISP_TEX[k] = LowLight.ss(0.95, 2.1, v)
                self.ISP_BUMPR[k] = LowLight.ss(1.2, 2.5, v)
                self.DAY_SUP1[k] = LowLight.core(v, 0.8, 2.0, 0.55)
                self.DAY_SUP2[k] = LowLight.core(v, 0.8, 2.0, 0.72)
                self.DAY_TEX[k] = LowLight.ss(0.9, 1.8, v)
                self.DAY_BUMPR[k] = LowLight.ss(1.1, 2.2, v)
            }
            for k in Swift.stride(from: Int32(0), through: LowLight.BQ &* LowLight.BMAX, by: 1) {
                let v: Float = i2f(k) / LowLight.BQ.toFloat()
                self.BUMP[k] = LowLight.ss(2.0, 4.5, v) * (1.0 - LowLight.ss(30.0, 90.0, v))
                self.ISP_BUMP[k] = LowLight.ss(1.3, 3.0, v) * (1.0 - LowLight.ss(26.0, 80.0, v))
                self.DAY_BUMP[k] = LowLight.ss(1.0, 2.4, v) * (1.0 - LowLight.ss(16.0, 52.0, v))
            }
            for k in Swift.stride(from: Int32(0), through: LowLight.UQ &* 3, by: 1) {
                self.CKEEP[k] = LowLight.core(i2f(k) / LowLight.UQ.toFloat(), 1.0, 3.0, 0.0)
            }
            for c in Swift.stride(from: Int32(0), to: 256, by: 1) {
                self.INVFY[c] = 1.0 / (1.35 - 0.30 * i2f(c) / 255.0)
                let dark: Float = 1.0 - LowLight.ss(22.0, 92.0, c.toFloat())
                self.ISP_F1[c] = 0.76 - 0.46 * dark
                self.ISP_F2[c] = 0.86 - 0.40 * dark
                self.ISP_INVFY[c] = 1.0 / (0.80 + 0.60 * dark)
                self.ISP_SHB[c] = 0.20 + 0.80 * LowLight.ss(22.0, 72.0, c.toFloat())
            }
        }
    }
    static let tables = Tables()
    static let SUP1: FloatArray = tables.SUP1
    static let SUP2: FloatArray = tables.SUP2
    static let TEX: FloatArray = tables.TEX
    static let BUMPR: FloatArray = tables.BUMPR
    static let BUMP: FloatArray = tables.BUMP
    static let CKEEP: FloatArray = tables.CKEEP
    static let INVFY: FloatArray = tables.INVFY
    static let ISP_SUP: FloatArray = tables.ISP_SUP
    static let ISP_TEX: FloatArray = tables.ISP_TEX
    static let ISP_BUMPR: FloatArray = tables.ISP_BUMPR
    static let ISP_BUMP: FloatArray = tables.ISP_BUMP
    static let ISP_F1: FloatArray = tables.ISP_F1
    static let ISP_F2: FloatArray = tables.ISP_F2
    static let ISP_INVFY: FloatArray = tables.ISP_INVFY
    static let ISP_SHB: FloatArray = tables.ISP_SHB
    static let DAY_SUP1: FloatArray = tables.DAY_SUP1
    static let DAY_SUP2: FloatArray = tables.DAY_SUP2
    static let DAY_TEX: FloatArray = tables.DAY_TEX
    static let DAY_BUMPR: FloatArray = tables.DAY_BUMPR
    static let DAY_BUMP: FloatArray = tables.DAY_BUMP
    static let TIER_DAYLIGHT: Int32 = 0
    static let TIER_INDOOR: Int32 = 1
    static let TIER_DIM: Int32 = 2
    static let TIER_DARK: Int32 = 3
    static let MODE_RAW: Int32 = 0
    static let MODE_ISP: Int32 = 1
    static let MODE_DAYLIGHT: Int32 = 2
    static func ev100(_ exposureNs: Int64, _ iso: Int32, _ aperture: Float) -> Float {
        let tSec: Double = (l2d(exposureNs.coerceAtLeast(100000)) / 1e9)
        let n: Double = (aperture > 0.5 ? aperture : 2.0).toDouble()
        let isoSafe: Double = iso.coerceAtLeast(25).toDouble()
        let ev: Double = kln((n * n) / tSec) / kln(2.0)
        let isoShift: Double = kln(isoSafe / 100.0) / kln(2.0)
        return d2f(ev - isoShift)
    }

    static func sceneTier(_ exposureNs: Int64, _ iso: Int32, _ aperture: Float) -> Int32 {
        let ev: Float = LowLight.ev100(exposureNs, iso, aperture)
        if ev >= 8.5 && iso <= 160 {
            return LowLight.TIER_DAYLIGHT
        } else if ev >= 5.5 && iso <= 380 {
            return LowLight.TIER_INDOOR
        } else if ev >= 2.5 && iso <= 1500 {
            return LowLight.TIER_DIM
        } else {
            return LowLight.TIER_DARK
        }
    }

    static func sceneTierStable(_ curTier: Int32, _ exposureNs: Int64, _ iso: Int32, _ aperture: Float) -> Int32 {
        if !(curTier >= LowLight.TIER_DAYLIGHT && curTier <= LowLight.TIER_DARK) {
            return LowLight.sceneTier(exposureNs, iso, aperture)
        }
        let ev: Float = LowLight.ev100(exposureNs, iso, aperture)
        if curTier == LowLight.TIER_DAYLIGHT {
            if ev >= 8.05 && iso <= 185 {
                return LowLight.TIER_DAYLIGHT
            } else if ev >= 5.5 && iso <= 380 {
                return LowLight.TIER_INDOOR
            } else if ev >= 2.5 && iso <= 1500 {
                return LowLight.TIER_DIM
            } else {
                return LowLight.TIER_DARK
            }
        } else if curTier == LowLight.TIER_INDOOR {
            if ev >= 8.95 && iso <= 140 {
                return LowLight.TIER_DAYLIGHT
            } else if ev >= 5.05 && iso <= 435 {
                return LowLight.TIER_INDOOR
            } else if ev >= 2.5 && iso <= 1500 {
                return LowLight.TIER_DIM
            } else {
                return LowLight.TIER_DARK
            }
        } else if curTier == LowLight.TIER_DIM {
            if ev >= 8.5 && iso <= 160 {
                return LowLight.TIER_DAYLIGHT
            } else if ev >= 5.95 && iso <= 330 {
                return LowLight.TIER_INDOOR
            } else if ev >= 2.05 && iso <= 1720 {
                return LowLight.TIER_DIM
            } else {
                return LowLight.TIER_DARK
            }
        } else {
            if ev >= 8.5 && iso <= 160 {
                return LowLight.TIER_DAYLIGHT
            } else if ev >= 5.5 && iso <= 380 {
                return LowLight.TIER_INDOOR
            } else if ev >= 2.95 && iso <= 1300 {
                return LowLight.TIER_DIM
            } else {
                return LowLight.TIER_DARK
            }
        }
    }

    static let F1: Float = 0.15
    static let K1: Float = 1.0
    static let BOOST1: Float = 1.1
    static let F2: Float = 0.28
    static let K2: Float = 1.0
    static let BOOST2: Float = 0.9
    static let R_LO: Float = 1.3
    static let R_HI: Float = 2.8
    static let TOL: Float = 4.0
    static let HALO: Int32 = 8
    static let HB: Int32 = 1024
    static let RATIO: FloatArray = FloatArray([1.0, 0.30, 0.16, 0.09])
    static let UQ: Int32 = 64
    static let UMAX: Int32 = 4
    static let BQ: Int32 = 16
    static let BMAX: Int32 = 90
    static func ss(_ e0: Float, _ e1: Float, _ x: Float) -> Float {
        var t: Float = (x - e0) / (e1 - e0)
        if t < 0.0 {
            t = 0.0
        } else if t > 1.0 {
            t = 1.0
        }
        return t * t * (3.0 - 2.0 * t)
    }

    static func core(_ u: Float, _ lo: Float, _ hi: Float, _ floor: Float) -> Float {
        return floor + (1.0 - floor) * LowLight.ss(lo, hi, u)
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
        hist[(b >= LowLight.HB ? LowLight.HB &- 1 : b)] &+= 1
    }

    static func madFromHist(_ hist: IntArray, _ total: Int64) -> Float {
        if total <= 0 {
            return 0.0
        }
        let half: Int64 = total / 2
        var acc: Int64 = 0
        for i in Swift.stride(from: Int32(0), to: LowLight.HB, by: 1) {
            acc &+= i2l(hist[i])
            if acc > half {
                return ((i2f(i) + 0.5) / 16.0) / 0.6745
            }
        }
        return 63.0 / 0.6745
    }

    static func chromaDn(_ c: FloatArray, _ lw: Int32, _ lh: Int32, _ levels: Int32, _ nk: Float, _ cstr: Float) -> FloatArray {
        let n: Int32 = lw &* lh
        var cur: FloatArray = c.copyOf()
        var nxt: FloatArray = FloatArray(n)
        let tmp: FloatArray = FloatArray(n)
        let acc: FloatArray = FloatArray(n)
        var sw1: Float = 0.5
        for j in Swift.stride(from: Int32(0), to: levels, by: 1) {
            LowLight.atrousH(cur, tmp, lw, lh, (1 &<< j))
            LowLight.atrousV(tmp, nxt, lw, lh, (1 &<< j))
            if j == 0 {
                let hist: IntArray = IntArray(LowLight.HB)
                for i in Swift.stride(from: Int32(0), to: n, by: 1) {
                    LowLight.addHist(hist, cur[i] - nxt[i])
                }
                sw1 = kmax(LowLight.madFromHist(hist, n.toLong()), 0.5)
            }
            let t: Float = kmax(sw1 * LowLight.RATIO[j] * 3.0 * cstr * (1.0 + 0.15 * (nk - 1.0)), 1e-3)
            let invT: Float = 1.0 / t
            let floor: Float = (j == 0 ? 0.0 : 0.05)
            for i in Swift.stride(from: Int32(0), to: n, by: 1) {
                let b: Float = cur[i] - nxt[i]
                acc[i] += b * LowLight.core(kabs(b) * invT, 0.8, 2.6, floor)
            }
            let swap: FloatArray = cur
            cur = nxt
            nxt = swap
        }
        for i in Swift.stride(from: Int32(0), to: n, by: 1) {
            cur[i] += acc[i]
        }
        return cur
    }

    final class Work {
        let w: Int32
        let cap: Int32
        let pix: IntArray
        let ys: FloatArray
        let a1: FloatArray
        let a2: FloatArray
        let tmp: FloatArray
        let hmx: FloatArray
        let e1h: FloatArray
        let e2h: FloatArray
        let sq: FloatArray
        init(w: Int32, maxRows: Int32) {
            self.w = w
            self.cap = maxRows &* self.w
            self.pix = IntArray(self.cap)
            self.ys = FloatArray(self.cap)
            self.a1 = FloatArray(self.cap)
            self.a2 = FloatArray(self.cap)
            self.tmp = FloatArray(self.cap)
            self.hmx = FloatArray(self.cap)
            self.e1h = FloatArray(self.cap)
            self.e2h = FloatArray(self.cap)
            self.sq = FloatArray(self.w)
        }
        func load(_ src: Bitmap, _ ya: Int32, _ nr: Int32) {
            src.getPixels(self.pix, 0, self.w, 0, ya, self.w, nr)
            let n: Int32 = nr &* self.w
            for i in Swift.stride(from: Int32(0), to: n, by: 1) {
                let p: Int32 = self.pix[i]
                let t4: Int32 = 299 &* ((p &>> 16) & 255) &+ 587 &* ((p &>> 8) & 255)
                self.ys[i] = i2f(t4 &+ 114 &* (p & 255)) * 0.001
            }
        }
        func sumSq(_ x: FloatArray, _ y: FloatArray, _ dst: FloatArray, _ nr: Int32) {
            for r in Swift.stride(from: Int32(0), to: nr, by: 1) {
                let base: Int32 = r &* self.w
                for i in Swift.stride(from: Int32(0), to: self.w, by: 1) {
                    let d: Float = x[base &+ i] - y[base &+ i]
                    self.sq[i] = d * d
                }
                for i in Swift.stride(from: Int32(0), to: self.w, by: 1) {
                    var s: Float
                    if i >= 2 && i < self.w &- 2 {
                        let t5: Float = self.sq[i &- 2] + self.sq[i &- 1] + self.sq[i] + self.sq[i &+ 1]
                        s = t5 + self.sq[i &+ 2]
                    } else {
                        s = 0.0
                        for d in Swift.stride(from: Int32(-2), through: 2, by: 1) {
                            s += self.sq[kmin(self.w &- 1, kmax(0, i &+ d))]
                        }
                    }
                    dst[base &+ i] = s
                }
            }
        }
        func bands(_ nr: Int32) {
            LowLight.atrousH(self.ys, self.tmp, self.w, nr, 1)
            LowLight.atrousV(self.tmp, self.a1, self.w, nr, 1)
            LowLight.atrousH(self.a1, self.tmp, self.w, nr, 2)
            LowLight.atrousV(self.tmp, self.a2, self.w, nr, 2)
            self.sumSq(self.ys, self.a1, self.e1h, nr)
            self.sumSq(self.a1, self.a2, self.e2h, nr)
            for r in Swift.stride(from: Int32(0), to: nr, by: 1) {
                let base: Int32 = r &* self.w
                for i in Swift.stride(from: Int32(0), to: self.w, by: 1) {
                    var mn: Float
                    var mx: Float
                    if i >= 2 && i < self.w &- 2 {
                        let v0: Float = self.ys[base &+ i &- 2]
                        let v1: Float = self.ys[base &+ i &- 1]
                        let v2: Float = self.ys[base &+ i]
                        let v3: Float = self.ys[base &+ i &+ 1]
                        let v4: Float = self.ys[base &+ i &+ 2]
                        mn = kmin(kmin(kmin(v0, v1), kmin(v2, v3)), v4)
                        mx = kmax(kmax(kmax(v0, v1), kmax(v2, v3)), v4)
                    } else {
                        mn = Float.greatestFiniteMagnitude
                        mx = (-Float.greatestFiniteMagnitude)
                        for d in Swift.stride(from: Int32(-2), through: 2, by: 1) {
                            let v: Float = self.ys[base &+ kmin(self.w &- 1, kmax(0, i &+ d))]
                            if v < mn {
                                mn = v
                            }
                            if v > mx {
                                mx = v
                            }
                        }
                    }
                    self.tmp[base &+ i] = mn
                    self.hmx[base &+ i] = mx
                }
            }
        }
    }

    static func bil(_ a: FloatArray, _ lo0: Int32, _ lo1: Int32, _ xa: Int32, _ xb: Int32, _ wx: Float, _ wy: Float) -> Float {
        let top: Float = a[lo0 &+ xa] + (a[lo0 &+ xb] - a[lo0 &+ xa]) * wx
        let bot: Float = a[lo1 &+ xa] + (a[lo1 &+ xb] - a[lo1 &+ xa]) * wx
        return top + (bot - top) * wy
    }

    static func clean(src: Bitmap, iso: Int32, sharp: Float, detail: Float, strength: Float = 1.0, cstr: Float = 1.0, ispMode: Bool = false, mode: Int32? = nil) -> Bitmap? {
        let mode: Int32 = mode ?? (ispMode ? LowLight.MODE_ISP : LowLight.MODE_RAW)
        let w: Int32 = src.width
        let h: Int32 = src.height
        if w < 32 || h < 32 {
            return nil
        }
        do {
            return LowLight.process(src, w, h, iso, sharp, detail, strength, cstr, mode)
        } catch {
            return nil
        }
    }

    static func process(_ src: Bitmap, _ w: Int32, _ h: Int32, _ iso: Int32, _ sharp: Float, _ detail: Float, _ strength: Float, _ cstr: Float, _ mode: Int32) -> Bitmap {
        let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, MultiFrame.coreCap)
        let nk: Float = ksqrt(i2d(iso.coerceAtLeast(50)) / 200.0).toFloat().coerceIn(1.0, 2.8)
        let f: Int32 = (w >= 2400 ? 4 : 2)
        let lw: Int32 = w / f
        let lh: Int32 = h / f
        let rowsTarget: Int32 = kmax(LowLight.HALO &* 2 &+ 24, 480000 / w)
        let sH: Int32 = (rowsTarget &- LowLight.HALO &* 2).coerceIn(24, 128)
        let nStrips: Int32 = (h &+ sH &- 1) / sH
        let cbl: FloatArray = FloatArray(lw &* lh)
        let crl: FloatArray = FloatArray(lw &* lh)
        let inv: Float = 1.0 / i2f(f &* f)
        let blk: Int32 = 8
        let nBlk: Int32 = (lh &+ blk &- 1) / blk
        let nextBlk: AtomicInteger = AtomicInteger(0)
        IntStream.range(0, cores).parallel().forEach({ (_: Int32) -> Void in
            let buf: IntArray = IntArray(w &* f &* blk)
            while true {
                let bi: Int32 = nextBlk.getAndIncrement()
                if bi >= nBlk {
                    break
                }
                let ly0: Int32 = bi &* blk
                let ly1: Int32 = kmin(lh, ly0 &+ blk)
                src.getPixels(buf, 0, w, 0, ly0 &* f, w, (ly1 &- ly0) &* f)
                for ly in Swift.stride(from: ly0, to: ly1, by: 1) {
                    let rb: Int32 = (ly &- ly0) &* f &* w
                    for lx in Swift.stride(from: Int32(0), to: lw, by: 1) {
                        var sb: Float = 0.0
                        var sr: Float = 0.0
                        for dy in Swift.stride(from: Int32(0), to: f, by: 1) {
                            let ro: Int32 = rb &+ dy &* w &+ lx &* f
                            for dx in Swift.stride(from: Int32(0), to: f, by: 1) {
                                let p: Int32 = buf[ro &+ dx]
                                let r: Int32 = ((p &>> 16) & 255)
                                let g: Int32 = ((p &>> 8) & 255)
                                let b: Int32 = (p & 255)
                                let y: Float = i2f(299 &* r &+ 587 &* g &+ 114 &* b) * 0.001
                                sb += i2f(b) - y
                                sr += i2f(r) - y
                            }
                        }
                        cbl[ly &* lw &+ lx] = sb * inv
                        crl[ly &* lw &+ lx] = sr * inv
                    }
                }
            }
        })
        let xi0: IntArray = IntArray(w)
        let xi1: IntArray = IntArray(w)
        let xw: FloatArray = FloatArray(w)
        for x in Swift.stride(from: Int32(0), to: w, by: 1) {
            let fx: Float = (i2f(x) + 0.5) / i2f(f) - 0.5
            let i0: Int32 = kfloor(fx.toDouble()).toInt()
            xw[x] = fx - i2f(i0)
            xi0[x] = kmin(lw &- 1, kmax(0, i0))
            xi1[x] = kmin(lw &- 1, kmax(0, i0 &+ 1))
        }
        let yi0: IntArray = IntArray(h)
        let yi1: IntArray = IntArray(h)
        let yw: FloatArray = FloatArray(h)
        for y in Swift.stride(from: Int32(0), to: h, by: 1) {
            let fy: Float = (i2f(y) + 0.5) / i2f(f) - 0.5
            let i0: Int32 = kfloor(fy.toDouble()).toInt()
            yw[y] = fy - i2f(i0)
            yi0[y] = kmin(lh &- 1, kmax(0, i0))
            yi1[y] = kmin(lh &- 1, kmax(0, i0 &+ 1))
        }
        let h1: IntArray = IntArray(LowLight.HB)
        let h2: IntArray = IntArray(LowLight.HB)
        let hcb: IntArray = IntArray(LowLight.HB)
        let hcr: IntArray = IntArray(LowLight.HB)
        let cnt: LongArray = LongArray(3)
        let kSamples: Int32 = kmin(6, nStrips)
        let nextK: AtomicInteger = AtomicInteger(0)
        IntStream.range(0, kmin(cores, kSamples)).parallel().forEach({ (_: Int32) -> Void in
            let wk: LowLight.Work = LowLight.Work(w: w, maxRows: sH &+ 2 &* LowLight.HALO)
            let l1: IntArray = IntArray(LowLight.HB)
            let l2: IntArray = IntArray(LowLight.HB)
            let lcb: IntArray = IntArray(LowLight.HB)
            let lcr: IntArray = IntArray(LowLight.HB)
            var n1: Int64 = 0
            var n2: Int64 = 0
            var nc: Int64 = 0
            while true {
                let k: Int32 = nextK.getAndIncrement()
                if k >= kSamples {
                    break
                }
                let si: Int32 = l2i((nStrips.toLong() &* i2l(2 &* k &+ 1)) / i2l(2 &* kSamples))
                let y0: Int32 = si &* sH
                let y1: Int32 = kmin(h, y0 &+ sH)
                let ya: Int32 = kmax(0, y0 &- LowLight.HALO)
                let yb: Int32 = kmin(h, y1 &+ LowLight.HALO)
                let nr: Int32 = yb &- ya
                wk.load(src, ya, nr)
                wk.bands(nr)
                var y: Int32 = y0
                while y < y1 {
                    let ri: Int32 = (y &- ya) &* w
                    let lo0: Int32 = yi0[y] &* lw
                    let lo1: Int32 = yi1[y] &* lw
                    let wy: Float = yw[y]
                    var x: Int32 = 0
                    while x < w {
                        let i: Int32 = ri &+ x
                        LowLight.addHist(l1, wk.ys[i] - wk.a1[i])
                        n1 &+= 1
                        LowLight.addHist(l2, wk.a1[i] - wk.a2[i])
                        n2 &+= 1
                        let p: Int32 = wk.pix[i]
                        let yy: Float = wk.ys[i]
                        let ocb: Float = LowLight.bil(cbl, lo0, lo1, xi0[x], xi1[x], xw[x], wy)
                        let ocr: Float = LowLight.bil(crl, lo0, lo1, xi0[x], xi1[x], xw[x], wy)
                        LowLight.addHist(lcb, (i2f(p & 255) - yy) - ocb)
                        LowLight.addHist(lcr, (i2f((p &>> 16) & 255) - yy) - ocr)
                        nc &+= 1
                        x &+= 2
                    }
                    y &+= 2
                }
            }
            do {
                let m6 = Monitor(h1); m6.enter(); defer { m6.leave() }
                for i in Swift.stride(from: Int32(0), to: LowLight.HB, by: 1) {
                    h1[i] &+= l1[i]
                    h2[i] &+= l2[i]
                    hcb[i] &+= lcb[i]
                    hcr[i] &+= lcr[i]
                }
                cnt[0] &+= n1
                cnt[1] &+= n2
                cnt[2] &+= nc
            }
        })
        var s1: Float = kmax(LowLight.madFromHist(h1, cnt[0]), (mode == LowLight.MODE_RAW ? 0.8 : 0.35))
        var s2: Float = kmax(LowLight.madFromHist(h2, cnt[1]), (mode == LowLight.MODE_RAW ? 0.4 : 0.20))
        if mode == LowLight.MODE_DAYLIGHT {
            s1 = kmin(s1, 1.05)
            s2 = kmin(s2, 0.70)
        }
        s1 = kmin(s1, 3.0 + 2.5 * nk)
        s2 = kmin(s2, 2.0 + 1.8 * nk)
        let nsb: Float = kmax(LowLight.madFromHist(hcb, cnt[2]), 0.8)
        let nsr: Float = kmax(LowLight.madFromHist(hcr, cnt[2]), 0.8)
        let iS1: Float = 1.0 / kmax(s1 * strength, 1e-3)
        let iS2: Float = 1.0 / kmax(s2 * strength, 1e-3)
        let iTcb: Float = i2f(LowLight.UQ) / (nsb * 2.2 * cstr)
        let iTcr: Float = i2f(LowLight.UQ) / (nsr * 2.2 * cstr)
        let levels: Int32 = (iso < 800 ? 2 : (iso < 1600 ? 3 : 4))
        let dn: KArray<FloatArray?> = KArray<FloatArray?>(2) { _ in nil }
        IntStream.range(0, 2).parallel().forEach({ (c: Int32) -> Void in
            dn[c] = LowLight.chromaDn((c == 0 ? cbl : crl), lw, lh, levels, nk, cstr)
        })
        let dcb: FloatArray = dn[0]!
        let dcr: FloatArray = dn[1]!
        for i in dcb.indices {
            dcb[i] -= cbl[i]
            dcr[i] -= crl[i]
        }
        let out: Bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        let nextStrip: AtomicInteger = AtomicInteger(0)
        let boost1: Float = ((mode == LowLight.MODE_DAYLIGHT) ? 0.72 * sharp : (mode == LowLight.MODE_ISP) ? 0.55 * sharp : LowLight.BOOST1 * sharp)
        let boost2: Float = ((mode == LowLight.MODE_DAYLIGHT) ? 0.45 * detail : (mode == LowLight.MODE_ISP) ? 0.45 * detail : LowLight.BOOST2 * detail)
        let tol: Float = ((mode == LowLight.MODE_DAYLIGHT) ? 2.5 : (mode == LowLight.MODE_ISP) ? 3.0 : LowLight.TOL)
        IntStream.range(0, cores).parallel().forEach({ (_: Int32) -> Void in
            let wk: LowLight.Work = LowLight.Work(w: w, maxRows: sH &+ 2 &* LowLight.HALO)
            let res: IntArray = IntArray(sH &* w)
            while true {
                let si: Int32 = nextStrip.getAndIncrement()
                if si >= nStrips {
                    break
                }
                let y0: Int32 = si &* sH
                let y1: Int32 = kmin(h, y0 &+ sH)
                let ya: Int32 = kmax(0, y0 &- LowLight.HALO)
                let yb: Int32 = kmin(h, y1 &+ LowLight.HALO)
                let nr: Int32 = yb &- ya
                wk.load(src, ya, nr)
                wk.bands(nr)
                let ysA: FloatArray = wk.ys
                let a1A: FloatArray = wk.a1
                let a2A: FloatArray = wk.a2
                let e1A: FloatArray = wk.e1h
                let e2A: FloatArray = wk.e2h
                let mnA: FloatArray = wk.tmp
                let mxA: FloatArray = wk.hmx
                let pixA: IntArray = wk.pix
                for y in Swift.stride(from: y0, to: y1, by: 1) {
                    let r0: Int32 = y &- ya
                    let ra: Int32 = kmax(0, r0 &- 2) &* w
                    let rb: Int32 = kmax(0, r0 &- 1) &* w
                    let rc: Int32 = r0 &* w
                    let rd: Int32 = kmin(nr &- 1, r0 &+ 1) &* w
                    let re: Int32 = kmin(nr &- 1, r0 &+ 2) &* w
                    let lo0: Int32 = yi0[y] &* lw
                    let lo1: Int32 = yi1[y] &* lw
                    let wy: Float = yw[y]
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let i: Int32 = rc &+ x
                        let yv: Float = ysA[i]
                        let c2: Float = a2A[i]
                        let w1: Float = yv - a1A[i]
                        let w2: Float = a1A[i] - c2
                        let t7: Float = e1A[ra &+ x] + e1A[rb &+ x] + e1A[i] + e1A[rd &+ x]
                        let e1: Float = (t7 + e1A[re &+ x]) * (1.0 / 25.0)
                        let t8: Float = e2A[ra &+ x] + e2A[rb &+ x] + e2A[i] + e2A[rd &+ x]
                        let e2: Float = (t8 + e2A[re &+ x]) * (1.0 / 25.0)
                        let ci: Int32 = (c2 < 0.0 ? 0.0 : (c2 > 255.0 ? 255.0 : c2)).toInt()
                        let ifx: Float = ((mode == LowLight.MODE_DAYLIGHT) ? 1.0 : (mode == LowLight.MODE_ISP) ? LowLight.ISP_INVFY[ci] : LowLight.INVFY[ci])
                        let iT1: Float = iS1 * ifx
                        let iT2: Float = iS2 * ifx
                        let u1: Float = kabs(w1) * iT1
                        let r1: Float = ksqrt(e1) * iT1
                        let u2: Float = kabs(w2) * iT2
                        let r2: Float = ksqrt(e2) * iT2
                        let iu1: Int32 = f2i(u1 * i2f(LowLight.UQ))
                        let ir1: Int32 = f2i(r1 * i2f(LowLight.UQ))
                        let iu2: Int32 = f2i(u2 * i2f(LowLight.UQ))
                        let ir2: Int32 = f2i(r2 * i2f(LowLight.UQ))
                        let g1: Float
                        let g2: Float
                        let bump1: Float
                        let bump2: Float
                        let ib1: Int32 = f2i(u1 * i2f(LowLight.BQ))
                        let ib2: Int32 = f2i(u2 * i2f(LowLight.BQ))
                        if mode == LowLight.MODE_DAYLIGHT {
                            let sup1: Float = (iu1 >= LowLight.UQ &* LowLight.UMAX ? 1.0 : LowLight.DAY_SUP1[iu1])
                            let sup2: Float = (iu2 >= LowLight.UQ &* LowLight.UMAX ? 1.0 : LowLight.DAY_SUP2[iu2])
                            let tex1: Float = (ir1 >= LowLight.UQ &* LowLight.UMAX ? 1.0 : LowLight.DAY_TEX[ir1])
                            let tex2: Float = (ir2 >= LowLight.UQ &* LowLight.UMAX ? 1.0 : LowLight.DAY_TEX[ir2])
                            g1 = kmax(sup1, tex1)
                            g2 = kmax(sup2, tex2)
                            bump1 = (ib1 >= LowLight.BQ &* LowLight.BMAX ? 0.0 : LowLight.DAY_BUMP[ib1]) * (ir1 >= LowLight.UQ &* LowLight.UMAX ? 1.0 : LowLight.DAY_BUMPR[ir1])
                            bump2 = (ib2 >= LowLight.BQ &* LowLight.BMAX ? 0.0 : LowLight.DAY_BUMP[ib2]) * (ir2 >= LowLight.UQ &* LowLight.UMAX ? 1.0 : LowLight.DAY_BUMPR[ir2])
                        } else if mode == LowLight.MODE_ISP {
                            let b1: Float = (iu1 >= LowLight.UQ &* LowLight.UMAX ? 1.0 : LowLight.ISP_SUP[iu1])
                            let b2: Float = (iu2 >= LowLight.UQ &* LowLight.UMAX ? 1.0 : LowLight.ISP_SUP[iu2])
                            let f1c: Float = LowLight.ISP_F1[ci]
                            let f2c: Float = LowLight.ISP_F2[ci]
                            let sup1: Float = f1c + (1.0 - f1c) * b1
                            let sup2: Float = f2c + (1.0 - f2c) * b2
                            let tex1: Float = (ir1 >= LowLight.UQ &* LowLight.UMAX ? 1.0 : LowLight.ISP_TEX[ir1])
                            let tex2: Float = (ir2 >= LowLight.UQ &* LowLight.UMAX ? 1.0 : LowLight.ISP_TEX[ir2])
                            g1 = kmax(sup1, tex1)
                            g2 = kmax(sup2, tex2)
                            let shB: Float = LowLight.ISP_SHB[ci]
                            let t9: Float = (ib1 >= LowLight.BQ &* LowLight.BMAX ? 0.0 : LowLight.ISP_BUMP[ib1]) * (ir1 >= LowLight.UQ &* LowLight.UMAX ? 1.0 : LowLight.ISP_BUMPR[ir1])
                            bump1 = t9 * shB
                            let t10: Float = (ib2 >= LowLight.BQ &* LowLight.BMAX ? 0.0 : LowLight.ISP_BUMP[ib2]) * (ir2 >= LowLight.UQ &* LowLight.UMAX ? 1.0 : LowLight.ISP_BUMPR[ir2])
                            bump2 = t10 * shB
                        } else {
                            let sup1: Float = (iu1 >= LowLight.UQ &* LowLight.UMAX ? 1.0 : LowLight.SUP1[iu1])
                            let sup2: Float = (iu2 >= LowLight.UQ &* LowLight.UMAX ? 1.0 : LowLight.SUP2[iu2])
                            let tex1: Float = (ir1 >= LowLight.UQ &* LowLight.UMAX ? 1.0 : LowLight.TEX[ir1])
                            let tex2: Float = (ir2 >= LowLight.UQ &* LowLight.UMAX ? 1.0 : LowLight.TEX[ir2])
                            g1 = kmax(sup1, LowLight.K1 * tex1)
                            g2 = kmax(sup2, LowLight.K2 * tex2)
                            bump1 = (ib1 >= LowLight.BQ &* LowLight.BMAX ? 0.0 : LowLight.BUMP[ib1]) * (ir1 >= LowLight.UQ &* LowLight.UMAX ? 1.0 : LowLight.BUMPR[ir1])
                            bump2 = (ib2 >= LowLight.BQ &* LowLight.BMAX ? 0.0 : LowLight.BUMP[ib2]) * (ir2 >= LowLight.UQ &* LowLight.UMAX ? 1.0 : LowLight.BUMPR[ir2])
                        }
                        let t11: Float = c2 + w1 * g1 * (1.0 + boost1 * bump1)
                        var yn: Float = t11 + w2 * g2 * (1.0 + boost2 * bump2)
                        let mn: Float = kmin(kmin(kmin(mnA[ra &+ x], mnA[rb &+ x]), kmin(mnA[i], mnA[rd &+ x])), mnA[re &+ x])
                        let mx: Float = kmax(kmax(kmax(mxA[ra &+ x], mxA[rb &+ x]), kmax(mxA[i], mxA[rd &+ x])), mxA[re &+ x])
                        if yn < mn - tol {
                            yn = mn - tol
                        } else if yn > mx + tol {
                            yn = mx + tol
                        }
                        let p: Int32 = pixA[i]
                        let cb: Float = i2f(p & 255) - yv
                        let cr: Float = i2f((p &>> 16) & 255) - yv
                        let xa: Int32 = xi0[x]
                        let xb: Int32 = xi1[x]
                        let wx: Float = xw[x]
                        let ocb: Float = LowLight.bil(cbl, lo0, lo1, xa, xb, wx, wy)
                        let ocr: Float = LowLight.bil(crl, lo0, lo1, xa, xb, wx, wy)
                        let dcbv: Float = LowLight.bil(dcb, lo0, lo1, xa, xb, wx, wy)
                        let dcrv: Float = LowLight.bil(dcr, lo0, lo1, xa, xb, wx, wy)
                        let rbv: Float = cb - ocb
                        let rrv: Float = cr - ocr
                        let jb: Int32 = f2i(kabs(rbv) * iTcb)
                        let jr: Int32 = f2i(kabs(rrv) * iTcr)
                        let kb: Float = (jb >= LowLight.UQ &* 3 ? 1.0 : LowLight.CKEEP[jb])
                        let kr: Float = (jr >= LowLight.UQ &* 3 ? 1.0 : LowLight.CKEEP[jr])
                        let cbn: Float = (cb + dcbv - rbv * (1.0 - kb)) * 1.02
                        let crn: Float = (cr + dcrv - rrv * (1.0 - kr)) * 1.02
                        var rr: Float = yn + crn
                        var bb: Float = yn + cbn
                        rr = (rr < 0.0 ? 0.0 : (rr > 255.0 ? 255.0 : rr))
                        bb = (bb < 0.0 ? 0.0 : (bb > 255.0 ? 255.0 : bb))
                        var gg: Float = (yn * 1000.0 - 299.0 * rr - 114.0 * bb) * (1.0 / 587.0)
                        gg = (gg < 0.0 ? 0.0 : (gg > 255.0 ? 255.0 : gg))
                        let t12: Int32 = ((0xFF &<< 24) | (f2i(rr + 0.5) &<< 16) | (f2i(gg + 0.5) &<< 8))
                        res[(y &- y0) &* w &+ x] = (t12 | f2i(bb + 0.5))
                    }
                }
                do {
                    let m13 = Monitor(out); m13.enter(); defer { m13.leave() }
                    out.setPixels(res, 0, w, 0, y0, w, y1 &- y0)
                }
            }
        })
        return out
    }

}

