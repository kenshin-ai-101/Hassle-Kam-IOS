// 由参考项目 LongExp.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

enum LongExp {
    static let MAX_PX: Int64 = 9000000
    static let MAX_INFLIGHT: Int32 = 4
    static let MAX_USED: Int32 = 400
    static let T0: Float = 24.0
    static let T1: Float = 80.0
    static func sstep(_ a: Float, _ b: Float, _ x: Float) -> Float {
        let t: Float = ((x - a) / (b - a)).coerceIn(0.0, 1.0)
        return t * t * (3.0 - 2.0 * t)
    }

    final class Session {
        let zoom: Float
        let rotation: Int32
        let pool: ExecutorService
        let inFlight: AtomicInteger
        let accepted: AtomicInteger
        let finished: AtomicInteger
        let pendingFiles: ConcurrentLinkedQueue<File>
        var aborted: Bool
        var failure: Error?
        var used: Int32
        var dropped: Int32
        var region: Rect?
        var sample: Int32
        var w: Int32
        var h: Int32
        var sr: IntArray?
        var sg: IntArray?
        var sb: IntArray?
        var mr: ByteArray?
        var mg: ByteArray?
        var mb: ByteArray?
        init(zoom: Float, rotation: Int32) {
            self.zoom = zoom
            self.rotation = rotation
            self.pool = Executors.newSingleThreadExecutor()
            self.inFlight = AtomicInteger(0)
            self.accepted = AtomicInteger(0)
            self.finished = AtomicInteger(0)
            self.pendingFiles = ConcurrentLinkedQueue<File>()
            self.aborted = false
            self.failure = nil
            self.used = 0
            self.dropped = 0
            self.region = nil
            self.sample = 1
            self.w = 0
            self.h = 0
            self.sr = nil
            self.sg = nil
            self.sb = nil
            self.mr = nil
            self.mg = nil
            self.mb = nil
        }
        func add(_ f: File) {
            if self.aborted {
                _ = f.delete()
                return
            }
            let n: Int32 = self.accepted.get()
            if n > 0 && (self.inFlight.get() >= LongExp.MAX_INFLIGHT || n >= LongExp.MAX_USED) {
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
                                try self.accumulate(f)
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
            self.sr = nil
            self.sg = nil
            self.sb = nil
            self.mr = nil
            self.mg = nil
            self.mb = nil
        }
        func decode(_ path: String, _ rg: Rect) throws -> KPair<IntArray, IntArray>? {
            let dec: BitmapRegionDecoder = try BitmapRegionDecoder.newInstance(path, false)
            do {
                defer {
                    dec.recycle()
                }
                do {
                    let o: BitmapFactory.Options = ({ (this_: BitmapFactory.Options) -> BitmapFactory.Options in
                        this_.inPreferredConfig = Bitmap.Config.ARGB_8888
                        this_.inSampleSize = self.sample
                        return this_
                    })(BitmapFactory.Options())
                    guard let b = dec.decodeRegion(rg, o) else {
                        return nil
                    }
                    let bw: Int32 = b.width
                    let bh: Int32 = b.height
                    let px: IntArray = IntArray(bw &* bh)
                    b.getPixels(px, 0, bw, 0, 0, bw, bh)
                    b.recycle()
                    return KPair<IntArray, IntArray>(IntArray([bw, bh]), px)
                }
            }
        }
        func setup(_ f: File) throws {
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
            self.sample = (rawPx <= LongExp.MAX_PX ? 1 : (rawPx / 4 <= LongExp.MAX_PX ? 2 : 4))
            let al: Int32 = 8 &* self.sample
            let cwi: Int32 = (cw.toInt() / al) &* al
            let chi: Int32 = (ch.toInt() / al) &* al
            let left: Int32 = ((bw &- cwi) / 2) / 2 &* 2
            let top: Int32 = ((bh &- chi) / 2) / 2 &* 2
            let rg: Rect = Rect(left, top, left &+ cwi, top &+ chi)
            guard let d = try self.decode(f.absolutePath, rg) else {
                throw LunaError(tr("decodeRegion trả về null"))
            }
            self.w = d.first[0]
            self.h = d.first[1]
            self.region = rg
            let n: Int32 = self.w &* self.h
            let ar: IntArray = IntArray(n)
            let ag: IntArray = IntArray(n)
            let ab: IntArray = IntArray(n)
            let br: ByteArray = ByteArray(n)
            let bg: ByteArray = ByteArray(n)
            let bb: ByteArray = ByteArray(n)
            let px: IntArray = d.second
            for i in Swift.stride(from: Int32(0), to: n, by: 1) {
                let p: Int32 = px[i]
                let r: Int32 = ((p &>> 16) & 255)
                let g: Int32 = ((p &>> 8) & 255)
                let b: Int32 = (p & 255)
                ar[i] = r
                ag[i] = g
                ab[i] = b
                br[i] = r.toByte()
                bg[i] = g.toByte()
                bb[i] = b.toByte()
            }
            self.sr = ar
            self.sg = ag
            self.sb = ab
            self.mr = br
            self.mg = bg
            self.mb = bb
            self.used = 1
        }
        func accumulate(_ f: File) throws {
            if self.aborted {
                return
            }
            guard let rg = self.region else {
                return
            }
            guard let ar = self.sr else {
                return
            }
            guard let ag = self.sg else {
                return
            }
            guard let ab = self.sb else {
                return
            }
            guard let br = self.mr else {
                return
            }
            guard let bg = self.mg else {
                return
            }
            guard let bb = self.mb else {
                return
            }
            guard let d = try self.decode(f.absolutePath, rg) else {
                return
            }
            if d.first[0] != self.w || d.first[1] != self.h {
                return
            }
            let px: IntArray = d.second
            let n: Int32 = self.w &* self.h
            for i in Swift.stride(from: Int32(0), to: n, by: 1) {
                let p: Int32 = px[i]
                let r: Int32 = ((p &>> 16) & 255)
                let g: Int32 = ((p &>> 8) & 255)
                let b: Int32 = (p & 255)
                ar[i] &+= r
                ag[i] &+= g
                ab[i] &+= b
                if r > (br[i].toInt() & 255) {
                    br[i] = r.toByte()
                }
                if g > (bg[i].toInt() & 255) {
                    bg[i] = g.toByte()
                }
                if b > (bb[i].toInt() & 255) {
                    bb[i] = b.toByte()
                }
            }
            self.used &+= 1
        }
        func blend(_ i: Int32, _ cnt: Int32, _ ar: IntArray, _ ag: IntArray, _ ab: IntArray, _ br: ByteArray, _ bg: ByteArray, _ bb: ByteArray) -> Int32 {
            let inv: Float = 1.0 / i2f(cnt)
            let r0: Float = i2f(ar[i]) * inv
            let g0: Float = i2f(ag[i]) * inv
            let b0: Float = i2f(ab[i]) * inv
            let r1: Float = i2f(br[i].toInt() & 255)
            let g1: Float = i2f(bg[i].toInt() & 255)
            let b1: Float = i2f(bb[i].toInt() & 255)
            let l0: Float = 0.299 * r0 + 0.587 * g0 + 0.114 * b0
            let l1: Float = 0.299 * r1 + 0.587 * g1 + 0.114 * b1
            let k: Float = LongExp.sstep(LongExp.T0, LongExp.T1, l1 - l0)
            let r: Int32 = f2i(r0 + k * (r1 - r0) + 0.5).coerceIn(0, 255)
            let g: Int32 = f2i(g0 + k * (g1 - g0) + 0.5).coerceIn(0, 255)
            let b: Int32 = f2i(b0 + k * (b1 - b0) + 0.5).coerceIn(0, 255)
            return (-0x1000000 | (r &<< 16) | (g &<< 8) | b)
        }
        func preview(_ maxEdge: Int32) -> Bitmap? {
            guard let ar = self.sr else {
                return nil
            }
            guard let ag = self.sg else {
                return nil
            }
            guard let ab = self.sb else {
                return nil
            }
            guard let br = self.mr else {
                return nil
            }
            guard let bg = self.mg else {
                return nil
            }
            guard let bb = self.mb else {
                return nil
            }
            let cnt: Int32 = kmax(self.used, 1)
            let ww: Int32 = self.w
            let hh: Int32 = self.h
            if ww <= 0 || hh <= 0 {
                return nil
            }
            let step: Int32 = kmax(1, kmax(ww, hh) / maxEdge)
            let pw: Int32 = ww / step
            let ph: Int32 = hh / step
            let out: IntArray = IntArray(pw &* ph)
            for y in Swift.stride(from: Int32(0), to: ph, by: 1) {
                let row: Int32 = y &* step &* ww
                for x in Swift.stride(from: Int32(0), to: pw, by: 1) {
                    out[y &* pw &+ x] = self.blend(row &+ x &* step, cnt, ar, ag, ab, br, bg, bb)
                }
            }
            let bmp: Bitmap = Bitmap.createBitmap(pw, ph, Bitmap.Config.ARGB_8888)
            bmp.setPixels(out, 0, pw, 0, 0, pw, ph)
            if self.rotation == 0 {
                return bmp
            }
            let m: Matrix = Matrix()
            _ = m.postRotate(self.rotation.toFloat())
            let r: Bitmap = Bitmap.createBitmap(bmp, 0, 0, pw, ph, m, true)
            if r !== bmp {
                bmp.recycle()
            }
            return r
        }
        func finish(_ progress: ((Int32) -> Void)?, _ proc: @escaping (IntArray, Int32, Int32) -> Void) throws -> Bitmap {
            self.pool.shutdown()
            while !self.pool.awaitTermination(120, TimeUnit.MILLISECONDS) {
                progress?(60 &* self.finished.get() / kmax(self.accepted.get(), 1))
            }
            progress?(60)
            let fl: Error? = self.failure
            if fl != nil {
                throw fl!
            }
            let ar: IntArray? = self.sr
            let ag: IntArray? = self.sg
            let ab: IntArray? = self.sb
            let br: ByteArray? = self.mr
            let bg: ByteArray? = self.mg
            let bb: ByteArray? = self.mb
            if self.aborted || self.used < 1 || ar == nil || ag == nil || ab == nil || br == nil || bg == nil || bb == nil {
                throw LunaError(tr("Không có khung nào để ghép"))
            }
            let n: Int32 = self.w &* self.h
            let cnt: Int32 = self.used
            let out: IntArray = IntArray(n)
            let rows: Int32 = self.h
            IntStream.range(0, rows).parallel().forEach({ (y: Int32) -> Void in
                let row: Int32 = y &* self.w
                for x in Swift.stride(from: Int32(0), to: self.w, by: 1) {
                    out[row &+ x] = self.blend(row &+ x, cnt, ar!, ag!, ab!, br!, bg!, bb!)
                }
            })
            progress?(85)
            let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, MultiFrame.coreCap)
            let chunk: Int32 = (n &+ cores &- 1) / cores
            IntStream.range(0, cores).parallel().forEach({ (t: Int32) -> Void in
                let from: Int32 = t &* chunk
                let to: Int32 = kmin(n, from &+ chunk)
                if from < to {
                    proc(out, from, to)
                }
            })
            let bmp: Bitmap = Bitmap.createBitmap(self.w, self.h, Bitmap.Config.ARGB_8888)
            bmp.setPixels(out, 0, self.w, 0, 0, self.w, self.h)
            self.sr = nil
            self.sg = nil
            self.sb = nil
            self.mr = nil
            self.mg = nil
            self.mb = nil
            progress?(95)
            return bmp
        }
    }

}

