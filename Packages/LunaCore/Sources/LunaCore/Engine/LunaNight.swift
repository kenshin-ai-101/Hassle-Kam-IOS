// 由参考项目 LunaNight.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

enum LunaNight {
    static let MAX_PX: Int64 = 9000000
    static let MAX_USED: Int32 = 28
    static let MAX_INFLIGHT: Int32 = 3
    static let KEY: Float = 0.06
    static let A_MIN: Float = 0.50
    static let BP_MAX: Float = 0.004
    static let SAT: Float = 1.0
    static let WB_STRENGTH: Float = 0.25
    static let GRADE_CONTRAST: Float = 0.22
    static let BPC_MAX: Float = 0.006
    static let CH0: Float = 0.0006
    static let CH1: Float = 0.008
    static let G0: Float = 0.25
    static let G1: Float = 0.70
    static let KNEE: Float = 0.80
    static let KAPPA: Float = 1.20
    static let LN2: Float = 0.6931472
    static let HB: Int32 = 4096
    static let RL: Int32 = 4096
    static let ENC_N: Int32 = 16384
    static let LIN: FloatArray = FloatArray(256, { (i: Int32) -> Float in
        let c: Double = i2d(i) / 255.0
        return (c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055).pow(2.4)).toFloat()
    })
    static let ENC: IntArray = IntArray(LunaNight.ENC_N &+ 1, { (i: Int32) -> Int32 in
        let v: Double = i.toDouble() / i2d(LunaNight.ENC_N)
        let c: Double = (v <= 0.0031308 ? 12.92 * v : 1.055 * v.pow(1.0 / 2.4) - 0.055)
        return d2i(c * 255.0 + 0.5).coerceIn(0, 255)
    })
    static func sstep(_ a: Float, _ b: Float, _ x: Float) -> Float {
        let t: Float = ((x - a) / (b - a)).coerceIn(0.0, 1.0)
        return t * t * (3.0 - 2.0 * t)
    }

    final class Img {
        let px: IntArray
        let w: Int32
        let h: Int32
        init(px: IntArray, w: Int32, h: Int32) {
            self.px = px
            self.w = w
            self.h = h
        }
    }

    static func decode(_ path: String, _ rg: Rect, _ sample: Int32) throws -> LunaNight.Img? {
        let dec: BitmapRegionDecoder = try BitmapRegionDecoder.newInstance(path, false)
        do {
            defer {
                dec.recycle()
            }
            do {
                let o: BitmapFactory.Options = ({ (this_: BitmapFactory.Options) -> BitmapFactory.Options in
                    this_.inPreferredConfig = Bitmap.Config.ARGB_8888
                    this_.inSampleSize = sample
                    return this_
                })(BitmapFactory.Options())
                guard let b = dec.decodeRegion(rg, o) else {
                    return nil
                }
                let bw: Int32 = b.width
                let bh: Int32 = b.height
                let out: IntArray = IntArray(bw &* bh)
                b.getPixels(out, 0, bw, 0, 0, bw, bh)
                b.recycle()
                return LunaNight.Img(px: out, w: bw, h: bh)
            }
        }
    }

    final class Session {
        let zoom: Float
        let rotation: Int32
        let pool: ExecutorService
        let inFlight: AtomicInteger
        let accepted: AtomicInteger
        let finished: AtomicInteger
        let baseReady: CountDownLatch
        let pendingFiles: ConcurrentLinkedQueue<File>
        let lock: AnyObject
        var aborted: Bool
        var failure: Error?
        var used: Int32
        var dropped: Int32
        var region: Rect?
        var sample: Int32
        var w: Int32
        var h: Int32
        var base: IntArray?
        var baseS: FloatArray?
        var baseL: ByteArray?
        var baseMean: Float
        var gain: Float
        var sBest: Float
        let thr: FloatArray
        var accR: FloatArray?
        var accG: FloatArray?
        var accB: FloatArray?
        var accW: FloatArray?
        var waitMs: Int64
        var toneMs: Int64
        init(zoom: Float, rotation: Int32) {
            self.zoom = zoom
            self.rotation = rotation
            self.pool = Executors.newFixedThreadPool(2)
            self.inFlight = AtomicInteger(0)
            self.accepted = AtomicInteger(0)
            self.finished = AtomicInteger(0)
            self.baseReady = CountDownLatch(1)
            self.pendingFiles = ConcurrentLinkedQueue<File>()
            self.lock = NSObject()
            self.aborted = false
            self.failure = nil
            self.used = 0
            self.dropped = 0
            self.region = nil
            self.sample = 1
            self.w = 0
            self.h = 0
            self.base = nil
            self.baseS = nil
            self.baseL = nil
            self.baseMean = 0.0
            self.gain = 1.0
            self.sBest = 0.0
            self.thr = FloatArray(256)
            self.accR = nil
            self.accG = nil
            self.accB = nil
            self.accW = nil
            self.waitMs = 0
            self.toneMs = 0
        }
        func add(_ f: File) {
            if self.aborted {
                _ = f.delete()
                return
            }
            let n: Int32 = self.accepted.get()
            if n > 0 && (self.inFlight.get() >= LunaNight.MAX_INFLIGHT || n >= LunaNight.MAX_USED) {
                _ = f.delete()
                self.dropped &+= 1
                return
            }
            let idx: Int32 = self.accepted.getAndIncrement()
            _ = self.inFlight.incrementAndGet()
            _ = self.pendingFiles.add(f)
            do {
                self.pool.execute({ () -> Void in
                    do {
                        defer {
                            _ = self.pendingFiles.remove(f)
                            _ = f.delete()
                            _ = self.inFlight.decrementAndGet()
                            _ = self.finished.incrementAndGet()
                        }
                        do {
                            if idx == 0 {
                                try self.setup(f)
                            } else {
                                try self.accumulateFrame(f)
                            }
                        } catch {
                            let t = error
                            if idx == 0 {
                                self.failure = t
                            }
                        }
                    }
                })
            } catch {
                _ = self.pendingFiles.remove(f)
                _ = f.delete()
                _ = self.inFlight.decrementAndGet()
                _ = self.finished.incrementAndGet()
            }
        }
        func abort() {
            self.aborted = true
            _ = self.pool.shutdownNow()
            for f in self.pendingFiles {
                _ = f.delete()
            }
            self.pendingFiles.clear()
            self.baseReady.countDown()
            self.base = nil
            self.baseS = nil
            self.baseL = nil
            self.accR = nil
            self.accG = nil
            self.accB = nil
            self.accW = nil
        }
        func setup(_ f: File) throws {
            do {
                defer {
                    self.baseReady.countDown()
                }
                do {
                    let dec: BitmapRegionDecoder = try BitmapRegionDecoder.newInstance(f.absolutePath, false)
                    let bw: Int32 = dec.width
                    let bh: Int32 = dec.height
                    dec.recycle()
                    let z: Float = self.zoom.coerceAtLeast(1.0)
                    let aspect: Float = Body.ratio
                    var cw: Float = i2f(bw) / z
                    var ch: Float = cw / aspect
                    if ch > i2f(bh) / z {
                        ch = i2f(bh) / z
                        cw = ch * aspect
                    }
                    let rawPx: Int64 = cw.toLong() &* ch.toLong()
                    self.sample = (rawPx <= LunaNight.MAX_PX ? 1 : (rawPx / 4 <= LunaNight.MAX_PX ? 2 : 4))
                    let al: Int32 = 8 &* self.sample
                    let cwi: Int32 = (cw.toInt() / al) &* al
                    let chi: Int32 = (ch.toInt() / al) &* al
                    let left: Int32 = ((bw &- cwi) / 2) / 2 &* 2
                    let top: Int32 = ((bh &- chi) / 2) / 2 &* 2
                    let rg: Rect = Rect(left, top, left &+ cwi, top &+ chi)
                    guard let img = try LunaNight.decode(f.absolutePath, rg, self.sample) else {
                        throw LunaError(tr("decodeRegion trả về null"))
                    }
                    self.w = img.w
                    self.h = img.h
                    self.region = rg
                    let px: IntArray = img.px
                    let n: Int32 = self.w &* self.h
                    let bl: ByteArray = ByteArray(n)
                    var sum: Int64 = 0
                    for i in Swift.stride(from: Int32(0), to: n, by: 1) {
                        let l: Int32 = MultiFrame.luma(px[i])
                        bl[i] = l.toByte()
                        sum &+= i2l(l)
                    }
                    self.baseL = bl
                    self.baseMean = sum.toFloat() / i2f(n)
                    self.gain = (100.0 / kmax(self.baseMean, 4.0)).coerceIn(1.0, 12.0)
                    self.baseS = MultiFrame.lumaDown(px: px, w: self.w, h: self.h, s: 4, gain: self.gain)
                    let sg: Float = self.noiseSigma(bl, self.w, self.h)
                    for l in Swift.stride(from: Int32(0), through: 255, by: 1) {
                        self.thr[l] = kmax(18.0, 5.0 * sg * ksqrt(1.0 + i2f(l) / 40.0))
                    }
                    self.accR = FloatArray(n)
                    self.accG = FloatArray(n)
                    self.accB = FloatArray(n)
                    self.accW = FloatArray(n)
                    self.base = px
                    self.sBest = self.sharpness(px)
                    do {
                        let m1 = Monitor(self.lock); m1.enter(); defer { m1.leave() }
                        self.accumulate(px, 0.0, 0.0, 1.0, 1.0, true)
                    }
                    self.used = 1
                }
            }
        }
        func accumulateFrame(_ f: File) throws {
            self.baseReady.await()
            if self.aborted {
                return
            }
            guard let rg = self.region else {
                return
            }
            guard let b = self.base else {
                return
            }
            guard let bs = self.baseS else {
                return
            }
            guard let img = try LunaNight.decode(f.absolutePath, rg, self.sample) else {
                return
            }
            if img.w != self.w || img.h != self.h {
                return
            }
            let cur: IntArray = img.px
            let cs: FloatArray = MultiFrame.lumaDown(px: cur, w: self.w, h: self.h, s: 4, gain: self.gain)
            let c: IntArray = MultiFrame.coarse(bs, cs, self.w / 4, self.h / 4)
            let sh: FloatArray = MultiFrame.refine(base: b, cur: cur, w: self.w, h: self.h, init: c, gain: self.gain)
            if kabs(sh[0]) > 24.0 || kabs(sh[1]) > 24.0 {
                return
            }
            var s: Int64 = 0
            var cnt: Int32 = 0
            var i: Int32 = 0
            while i < cur.size {
                s &+= i2l(MultiFrame.luma(cur[i]))
                cnt &+= 1
                i &+= 13
            }
            let curMean: Float = s.toFloat() / i2f(kmax(cnt, 1))
            let ratio: Float = self.baseMean / kmax(curMean, 1.0)
            var es: Float = ratio.toDouble().pow(2.2).toFloat().coerceIn(0.7, 1.4)
            if kabs(es - 1.0) < 0.03 {
                es = 1.0
            }
            let sp: Float = self.sharpness(cur)
            do {
                let m2 = Monitor(self.lock); m2.enter(); defer { m2.leave() }
                if self.aborted {
                    return
                }
                if sp > self.sBest {
                    self.sBest = sp
                }
                let q: Float = sp / kmax(self.sBest, 1e-3)
                if q < 0.72 {
                    return
                }
                let q2: Float = q * q
                self.accumulate(cur, sh[0], sh[1], es, q2 * q2, false)
                self.used &+= 1
            }
        }
        func accumulate(_ cur: IntArray, _ dx: Float, _ dy: Float, _ es: Float, _ fw: Float, _ isBase: Bool) {
            guard let ar = self.accR else {
                return
            }
            guard let ag = self.accG else {
                return
            }
            guard let ab = self.accB else {
                return
            }
            guard let aw = self.accW else {
                return
            }
            guard let bl = self.baseL else {
                return
            }
            let w: Int32 = self.w
            let h: Int32 = self.h
            let ox: Int32 = kfloor(dx).toInt()
            let oy: Int32 = kfloor(dy).toInt()
            let fx: Float = dx - i2f(ox)
            let fy: Float = dy - i2f(oy)
            let w00: Float = (1.0 - fx) * (1.0 - fy)
            let w01: Float = fx * (1.0 - fy)
            let w10: Float = (1.0 - fx) * fy
            let w11: Float = fx * fy
            let esG: Float = es.toDouble().pow(1.0 / 2.2).toFloat()
            let thrT: FloatArray = self.thr
            let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, 4)
            IntStream.range(0, cores).parallel().forEach({ (c: Int32) -> Void in
                let yA: Int32 = h &* c / cores
                let yB: Int32 = h &* (c &+ 1) / cores
                for y in Swift.stride(from: yA, to: yB, by: 1) {
                    let ra: Int32 = (y &+ oy).coerceIn(0, h &- 1) &* w
                    let rb: Int32 = (y &+ oy &+ 1).coerceIn(0, h &- 1) &* w
                    let o: Int32 = y &* w
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let xa: Int32 = (x &+ ox).coerceIn(0, w &- 1)
                        let xb: Int32 = (x &+ ox &+ 1).coerceIn(0, w &- 1)
                        let p00: Int32 = cur[ra &+ xa]
                        let p01: Int32 = cur[ra &+ xb]
                        let p10: Int32 = cur[rb &+ xa]
                        let p11: Int32 = cur[rb &+ xb]
                        let t3: Float = i2f((p00 &>> 16) & 255) * w00 + i2f((p01 &>> 16) & 255) * w01
                        let t4: Float = t3 + i2f((p10 &>> 16) & 255) * w10
                        let r8: Float = t4 + i2f((p11 &>> 16) & 255) * w11
                        let t5: Float = i2f((p00 &>> 8) & 255) * w00 + i2f((p01 &>> 8) & 255) * w01
                        let t6: Float = t5 + i2f((p10 &>> 8) & 255) * w10
                        let g8: Float = t6 + i2f((p11 &>> 8) & 255) * w11
                        let t7: Float = i2f(p00 & 255) * w00 + i2f(p01 & 255) * w01
                        let b8: Float = t7 + i2f(p10 & 255) * w10 + i2f(p11 & 255) * w11
                        var wt: Float = 1.0
                        if !isBase {
                            let l8: Float = (0.299 * r8 + 0.587 * g8 + 0.114 * b8) * esG
                            let bv: Int32 = (bl[o &+ x].toInt() & 255)
                            let q: Float = kabs(l8 - i2f(bv)) / thrT[bv]
                            let q2: Float = q * q
                            wt = fw / (1.0 + q2 * q2)
                        }
                        let i: Int32 = o &+ x
                        ar[i] += wt * es * LunaNight.LIN[f2i(r8 + 0.5).coerceIn(0, 255)]
                        ag[i] += wt * es * LunaNight.LIN[f2i(g8 + 0.5).coerceIn(0, 255)]
                        ab[i] += wt * es * LunaNight.LIN[f2i(b8 + 0.5).coerceIn(0, 255)]
                        aw[i] += wt
                    }
                }
            })
        }
        func sharpness(_ px: IntArray) -> Float {
            let x0: Int32 = (self.w / 4) / 2 &* 2
            let x1: Int32 = (self.w &* 3 / 4) / 2 &* 2 &- 2
            let y0: Int32 = (self.h / 4) / 2 &* 2
            let y1: Int32 = (self.h &* 3 / 4) / 2 &* 2 &- 2
            var s: Int64 = 0
            var n: Int32 = 0
            var y: Int32 = y0
            while y < y1 {
                var x: Int32 = x0
                while x < x1 {
                    let i: Int32 = y &* self.w &+ x
                    let a: Int32 = MultiFrame.luma(px[i]) &+ MultiFrame.luma(px[i &+ 1]) &+ MultiFrame.luma(px[i &+ self.w]) &+ MultiFrame.luma(px[i &+ self.w &+ 1])
                    let j: Int32 = i &+ 2
                    let b: Int32 = MultiFrame.luma(px[j]) &+ MultiFrame.luma(px[j &+ 1]) &+ MultiFrame.luma(px[j &+ self.w]) &+ MultiFrame.luma(px[j &+ self.w &+ 1])
                    let k: Int32 = i &+ 2 &* self.w
                    let c: Int32 = MultiFrame.luma(px[k]) &+ MultiFrame.luma(px[k &+ 1]) &+ MultiFrame.luma(px[k &+ self.w]) &+ MultiFrame.luma(px[k &+ self.w &+ 1])
                    s &+= i2l(kabs(a &- b) &+ kabs(a &- c))
                    n &+= 1
                    x &+= 2
                }
                y &+= 2
            }
            return (n > 0 ? s.toFloat() / i2f(n) : 0.0)
        }
        func noiseSigma(_ l: ByteArray, _ w: Int32, _ h: Int32) -> Float {
            if w < 8 || h < 8 {
                return 3.0
            }
            var sum: Double = 0.0
            var cnt: Int64 = 0
            var y: Int32 = 1
            while y < h &- 1 {
                var x: Int32 = 1
                while x < w &- 1 {
                    let i: Int32 = y &* w &+ x
                    let t8: Int32 = (l[i &- w &- 1].toInt() & 255) &- 2 &* (l[i &- w].toInt() & 255)
                    let t9: Int32 = t8 &+ (l[i &- w &+ 1].toInt() & 255)
                    let t10: Int32 = t9 &- 2 &* (l[i &- 1].toInt() & 255)
                    let t11: Int32 = t10 &+ 4 &* (l[i].toInt() & 255) &- 2 &* (l[i &+ 1].toInt() & 255)
                    let t12: Int32 = t11 &+ (l[i &+ w &- 1].toInt() & 255)
                    let t13: Int32 = t12 &- 2 &* (l[i &+ w].toInt() & 255)
                    let v: Int32 = t13 &+ (l[i &+ w &+ 1].toInt() & 255)
                    let a: Int32 = kabs(v)
                    if a < 90 {
                        sum += i2d(a)
                        cnt &+= 1
                    }
                    x &+= 3
                }
                y &+= 3
            }
            if cnt == 0 {
                return 3.0
            }
            return d2f(ksqrt(Double.pi / 2.0) * sum / (6.0 * l2d(cnt))).coerceIn(1.5, 9.0)
        }
        func finish(_ progress: ((Int32) -> Void)?, _ proc: @escaping (IntArray, Int32, Int32) -> Void) throws -> Bitmap {
            let tf0: Int64 = SystemClock.elapsedRealtime()
            self.pool.shutdown()
            while !self.pool.awaitTermination(120, TimeUnit.MILLISECONDS) {
                progress?(40 &* self.finished.get() / kmax(self.accepted.get(), 1))
            }
            progress?(40)
            self.waitMs = SystemClock.elapsedRealtime() &- tf0
            let fl: Error? = self.failure
            if fl != nil {
                throw fl!
            }
            if self.aborted || self.used < 1 || self.accR == nil {
                throw LunaError(tr("Không có khung nào để ghép"))
            }
            let tt0: Int64 = SystemClock.elapsedRealtime()
            let out: Bitmap = self.toneMap(progress, proc)
            self.toneMs = SystemClock.elapsedRealtime() &- tt0
            self.base = nil
            self.baseS = nil
            self.baseL = nil
            self.accR = nil
            self.accG = nil
            self.accB = nil
            self.accW = nil
            return out
        }
        func toneMap(_ progress: ((Int32) -> Void)?, _ proc: @escaping (IntArray, Int32, Int32) -> Void) -> Bitmap {
            let w: Int32 = self.w
            let h: Int32 = self.h
            let n: Int32 = w &* h
            let ar: FloatArray = self.accR!
            let ag: FloatArray = self.accG!
            let ab: FloatArray = self.accB!
            let yv: FloatArray = self.accW!
            let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, 6)
            let histAll: IntArray = IntArray(LunaNight.HB)
            let histR: IntArray = IntArray(LunaNight.HB)
            let histG: IntArray = IntArray(LunaNight.HB)
            let histB: IntArray = IntArray(LunaNight.HB)
            let wbSum: DoubleArray = DoubleArray(4)
            IntStream.range(0, cores).parallel().forEach({ (c: Int32) -> Void in
                let from: Int32 = l2i(n.toLong() &* i2l(c) / i2l(cores))
                let to: Int32 = l2i(n.toLong() &* i2l(c &+ 1) / i2l(cores))
                let hl: IntArray = IntArray(LunaNight.HB)
                let hR: IntArray = IntArray(LunaNight.HB)
                let hG: IntArray = IntArray(LunaNight.HB)
                let hB: IntArray = IntArray(LunaNight.HB)
                var sr: Double = 0.0
                var sg: Double = 0.0
                var sb: Double = 0.0
                var sc: Int64 = 0
                for i in Swift.stride(from: from, to: to, by: 1) {
                    let inv: Float = 1.0 / yv[i]
                    let r: Float = ar[i] * inv
                    let g: Float = ag[i] * inv
                    let b: Float = ab[i] * inv
                    ar[i] = r
                    ag[i] = g
                    ab[i] = b
                    let y: Float = 0.2126 * r + 0.7152 * g + 0.0722 * b
                    yv[i] = y
                    hl[f2i(ksqrt(y.coerceIn(0.0, 1.0)) * i2f(LunaNight.HB &- 1))] &+= 1
                    hR[f2i(ksqrt(r.coerceIn(0.0, 1.0)) * i2f(LunaNight.HB &- 1))] &+= 1
                    hG[f2i(ksqrt(g.coerceIn(0.0, 1.0)) * i2f(LunaNight.HB &- 1))] &+= 1
                    hB[f2i(ksqrt(b.coerceIn(0.0, 1.0)) * i2f(LunaNight.HB &- 1))] &+= 1
                    if y > 0.04 && y < 0.6 {
                        sr += f2d(r)
                        sg += f2d(g)
                        sb += f2d(b)
                        sc &+= 1
                    }
                }
                do {
                    let m14 = Monitor(histAll); m14.enter(); defer { m14.leave() }
                    wbSum[0] += sr
                    wbSum[1] += sg
                    wbSum[2] += sb
                    wbSum[3] += sc.toDouble()
                    for k in Swift.stride(from: Int32(0), to: LunaNight.HB, by: 1) {
                        histAll[k] &+= hl[k]
                        histR[k] &+= hR[k]
                        histG[k] &+= hG[k]
                        histB[k] &+= hB[k]
                    }
                }
            })
            progress?(48)
            func pctH(_ hist: IntArray, _ p: Float) -> Float {
                let target: Int64 = f2l(i2f(n) * p)
                var acc: Int64 = 0
                for k in Swift.stride(from: Int32(0), to: LunaNight.HB, by: 1) {
                    acc &+= i2l(hist[k])
                    if acc >= target {
                        let s: Float = i2f(k) / (i2f(LunaNight.HB) - 1.0)
                        return s * s
                    }
                }
                return 1.0
            }
            func pct(_ p: Float) -> Float {
                return pctH(histAll, p)
            }
            let bpR: Float = kmin(pctH(histR, 0.002) * 0.9, LunaNight.BPC_MAX)
            let bpG: Float = kmin(pctH(histG, 0.002) * 0.9, LunaNight.BPC_MAX)
            let bpB: Float = kmin(pctH(histB, 0.002) * 0.9, LunaNight.BPC_MAX)
            var wR: Float = 1.0
            var wG: Float = 1.0
            var wB: Float = 1.0
            if wbSum[3] > i2d(n) * 0.02 {
                let mr: Float = d2f(wbSum[0] / wbSum[3])
                let mg: Float = d2f(wbSum[1] / wbSum[3])
                let mb: Float = d2f(wbSum[2] / wbSum[3])
                if mr > 1e-4 && mg > 1e-4 && mb > 1e-4 {
                    wR = f2d(mg / mr).pow(LunaNight.WB_STRENGTH.toDouble()).toFloat().coerceIn(0.85, 1.18)
                    wB = f2d(mg / mb).pow(LunaNight.WB_STRENGTH.toDouble()).toFloat().coerceIn(0.85, 1.18)
                    let k: Float = 1.0 / (0.2126 * wR + 0.7152 + 0.0722 * wB)
                    wR *= k
                    wG = k
                    wB *= k
                }
            }
            let invR: Float = 1.0 / (1.0 - bpR)
            let invG: Float = 1.0 / (1.0 - bpG)
            let invB: Float = 1.0 / (1.0 - bpB)
            let bp: Float = kmin(pct(0.002) * 0.8, LunaNight.BP_MAX)
            let invBp: Float = 1.0 / (1.0 - bp)
            let medY: Float = kmax((pct(0.5) - bp) * invBp, 1e-4)
            let a: Float = (medY < LunaNight.KEY ? (kln(LunaNight.KEY) / kln(medY)).coerceIn(LunaNight.A_MIN, 1.0) : 1.0)
            let satEff: Float = 1.0 + (LunaNight.SAT - 1.0) * ((1.0 - a) / (1.0 - LunaNight.A_MIN)).coerceIn(0.0, 1.0)
            let gw: Int32 = kmax(w / 8, 1)
            let gh: Int32 = kmax(h / 8, 1)
            let grid: FloatArray = FloatArray(gw &* gh)
            let gm: FloatArray = FloatArray(gw &* gh)
            IntStream.range(0, gh).parallel().forEach({ (gy: Int32) -> Void in
                for gx in Swift.stride(from: Int32(0), to: gw, by: 1) {
                    var mn: Float = Float.greatestFiniteMagnitude
                    var tot: Float = 0.0
                    for sy in Swift.stride(from: Int32(0), through: 1, by: 1) {
                        for sx in Swift.stride(from: Int32(0), through: 1, by: 1) {
                            var s: Float = 0.0
                            for j in Swift.stride(from: Int32(0), to: 4, by: 1) {
                                let t15: Int32 = kmin(gy &* 8 &+ sy &* 4 &+ j, h &- 1) &* w
                                let row: Int32 = t15 &+ gx &* 8 &+ sx &* 4
                                for i in Swift.stride(from: Int32(0), to: 4, by: 1) {
                                    s += yv[kmin(row &+ i, n &- 1)]
                                }
                            }
                            let m: Float = s * (1.0 / 16.0)
                            tot += m
                            if m < mn {
                                mn = m
                            }
                        }
                    }
                    let yb: Float = kmax(0.0, mn - bp) * invBp
                    grid[gy &* gw &+ gx] = kln(kmax(yb, 1e-4)) / LunaNight.LN2
                    gm[gy &* gw &+ gx] = kln(kmax(kmax(0.0, tot * 0.25 - bp) * invBp, 1e-4)) / LunaNight.LN2
                }
            })
            let rr: Int32 = 6
            let side: Int32 = 2 &* rr &+ 1
            let spat: FloatArray = FloatArray(side &* side, { (k: Int32) -> Float in
                let dy: Int32 = k / side &- rr
                let dx: Int32 = (k % side) &- rr
                return kexp(i2f(0 &- (dx &* dx &+ dy &* dy)) / (2.0 * 4.0 * 4.0))
            })
            let rangeLut: FloatArray = FloatArray(LunaNight.RL, { (k: Int32) -> Float in
                let d: Float = i2f(k) / 256.0
                return kexp((-(d * d)) / (2.0 * 0.9 * 0.9))
            })
            let smooth: FloatArray = FloatArray(gw &* gh)
            IntStream.range(0, gh).parallel().forEach({ (gy: Int32) -> Void in
                for gx in Swift.stride(from: Int32(0), to: gw, by: 1) {
                    let cv: Float = grid[gy &* gw &+ gx]
                    var sum: Float = 0.0
                    var ws: Float = 0.0
                    for dy in Swift.stride(from: (0 &- rr), through: rr, by: 1) {
                        let yy: Int32 = (gy &+ dy).coerceIn(0, gh &- 1)
                        for dx in Swift.stride(from: (0 &- rr), through: rr, by: 1) {
                            let xx: Int32 = (gx &+ dx).coerceIn(0, gw &- 1)
                            let v: Float = grid[yy &* gw &+ xx]
                            let idx: Int32 = kmin(f2i(kabs(v - cv) * 256.0), LunaNight.RL &- 1)
                            let wg: Float = spat[(dy &+ rr) &* side &+ dx &+ rr] * rangeLut[idx]
                            sum += v * wg
                            ws += wg
                        }
                    }
                    smooth[gy &* gw &+ gx] = kmin(sum / ws, 0.0)
                }
            })
            progress?(55)
            let gxI: IntArray = IntArray(w)
            let gxF: FloatArray = FloatArray(w)
            for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                let f: Float = ((i2f(x) + 0.5) / 8.0 - 0.5).coerceIn(0.0, i2f(gw &- 1))
                let i0: Int32 = f.toInt()
                gxI[x] = i0
                gxF[x] = f - i2f(i0)
            }
            let simRes: Float = 32.0
            let simN: Int32 = 640
            let simLut: FloatArray = FloatArray(simN, { (k: Int32) -> Float in
                let d: Float = i2f(k) / simRes
                return kexp((-(d * d)) / (2.0 * 0.75 * 0.75)) + 0.002
            })
            let out: Bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            let band: Int32 = 64
            let bands: Int32 = (h &+ band &- 1) / band
            let done: AtomicInteger = AtomicInteger(0)
            let lnA1: Float = (a - 1.0) * LunaNight.LN2
            let lnKappa: Float = kln(LunaNight.KAPPA)
            IntStream.range(0, bands).parallel().forEach({ (bi: Int32) -> Void in
                let y0: Int32 = bi &* band
                let y1: Int32 = kmin(h, y0 &+ band)
                let bh: Int32 = y1 &- y0
                let px: IntArray = IntArray(w &* bh)
                for y in Swift.stride(from: y0, to: y1, by: 1) {
                    let gyf: Float = ((i2f(y) + 0.5) / 8.0 - 0.5).coerceIn(0.0, i2f(gh &- 1))
                    let gy0: Int32 = gyf.toInt()
                    let gy1: Int32 = kmin(gy0 &+ 1, gh &- 1)
                    let fy: Float = gyf - i2f(gy0)
                    let rowA: Int32 = gy0 &* gw
                    let rowB: Int32 = gy1 &* gw
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let i: Int32 = y &* w &+ x
                        var r: Float = kmax(0.0, ar[i] - bpR) * invR
                        var g: Float = kmax(0.0, ag[i] - bpG) * invG
                        var b: Float = kmax(0.0, ab[i] - bpB) * invB
                        let yp: Float = 0.2126 * r + 0.7152 * g + 0.0722 * b
                        let cs: Float = ((yp - LunaNight.CH0) / (LunaNight.CH1 - LunaNight.CH0)).coerceIn(0.0, 1.0)
                        let sw: Float = cs * cs * (3.0 - 2.0 * cs)
                        let gx0: Int32 = gxI[x]
                        let gx1: Int32 = kmin(gx0 &+ 1, gw &- 1)
                        let fx: Float = gxF[x]
                        let lnyp: Float = kln(kmax(yp, 1e-4))
                        let ly: Float = lnyp / LunaNight.LN2
                        let ia: Int32 = rowA &+ gx0
                        let ib: Int32 = rowA &+ gx1
                        let ic: Int32 = rowB &+ gx0
                        let id: Int32 = rowB &+ gx1
                        let q0: Float = (1.0 - fx) * (1.0 - fy) * simLut[kmin(f2i(kabs(ly - gm[ia]) * simRes), simN &- 1)]
                        let q1: Float = fx * (1.0 - fy) * simLut[kmin(f2i(kabs(ly - gm[ib]) * simRes), simN &- 1)]
                        let q2: Float = (1.0 - fx) * fy * simLut[kmin(f2i(kabs(ly - gm[ic]) * simRes), simN &- 1)]
                        let q3: Float = fx * fy * simLut[kmin(f2i(kabs(ly - gm[id]) * simRes), simN &- 1)]
                        let t16: Float = smooth[ia] * q0 + smooth[ib] * q1 + smooth[ic] * q2
                        let bb: Float = (t16 + smooth[id] * q3) / (q0 + q1 + q2 + q3)
                        var lnf: Float = lnA1 * bb
                        let cap: Float = lnKappa + (a - 1.0) * lnyp
                        if lnf > cap {
                            lnf = cap
                        }
                        if lnf < 0.0 {
                            lnf = 0.0
                        }
                        let t: Float = ((yp - LunaNight.G0) / (LunaNight.G1 - LunaNight.G0)).coerceIn(0.0, 1.0)
                        lnf *= 1.0 - t * t * (3.0 - 2.0 * t)
                        lnf *= LunaNight.sstep(0.0002, 0.002, yp)
                        if lnf > 0.0 {
                            let gn: Float = kexp(lnf)
                            r *= gn
                            g *= gn
                            b *= gn
                        }
                        r *= wR
                        g *= wG
                        b *= wB
                        var yo: Float = 0.2126 * r + 0.7152 * g + 0.0722 * b
                        if yo > LunaNight.KNEE {
                            let yc: Float = LunaNight.KNEE + (1.0 - LunaNight.KNEE) * ktanh((yo - LunaNight.KNEE) / (1.0 - LunaNight.KNEE))
                            let sc: Float = yc / yo
                            r *= sc
                            g *= sc
                            b *= sc
                            yo = yc
                        }
                        if sw < 1.0 {
                            r = yo + (r - yo) * sw
                            g = yo + (g - yo) * sw
                            b = yo + (b - yo) * sw
                        }
                        if satEff != 1.0 {
                            r = yo + (r - yo) * satEff
                            g = yo + (g - yo) * satEff
                            b = yo + (b - yo) * satEff
                        }
                        let yl: Float = 0.2126 * r + 0.7152 * g + 0.0722 * b
                        if yl > 1e-5 {
                            let v: Float = ksqrt(yl.coerceAtMost(1.0))
                            var v2: Float = v + LunaNight.GRADE_CONTRAST * (v * v * (3.0 - 2.0 * v) - v)
                            v2 = kmax(0.0, v2)
                            let sc: Float = (v2 * v2) / yl
                            r *= sc
                            g *= sc
                            b *= sc
                            let sh: Float = 1.0 - LunaNight.sstep(0.0, 0.55, v2)
                            let hl: Float = LunaNight.sstep(0.5, 1.0, v2)
                            r *= 1.0 - 0.012 * sh + 0.02 * hl
                            b *= 1.0 + 0.018 * sh - 0.03 * hl
                            let ys: Float = 0.2126 * r + 0.7152 * g + 0.0722 * b
                            let cm: Float = 0.90 + 0.05 * (1.0 - kabs(2.0 * v2 - 1.0)) - 0.18 * hl
                            r = ys + (r - ys) * cm
                            g = ys + (g - ys) * cm
                            b = ys + (b - ys) * cm
                        }
                        let ri: Int32 = f2i(r.coerceIn(0.0, 1.0) * i2f(LunaNight.ENC_N) + 0.5)
                        let gi: Int32 = f2i(g.coerceIn(0.0, 1.0) * i2f(LunaNight.ENC_N) + 0.5)
                        let bi2: Int32 = f2i(b.coerceIn(0.0, 1.0) * i2f(LunaNight.ENC_N) + 0.5)
                        px[(y &- y0) &* w &+ x] = ((0xFF &<< 24) | (LunaNight.ENC[ri] &<< 16) | (LunaNight.ENC[gi] &<< 8) | LunaNight.ENC[bi2])
                    }
                }
                proc(px, 0, px.size)
                do {
                    let m17 = Monitor(out); m17.enter(); defer { m17.leave() }
                    out.setPixels(px, 0, w, 0, y0, w, bh)
                }
                progress?(55 &+ 40 &* done.incrementAndGet() / bands)
            })
            progress?(95)
            return out
        }
    }

}

