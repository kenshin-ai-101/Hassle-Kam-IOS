// 由参考项目 Burst.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

enum Burst {
    static let T: Int32 = 64
    static let LEVELS: Int32 = 4
    final class Plane {
        let w: Int32
        let h: Int32
        let v: ByteArray
        init(w: Int32, h: Int32, v: ByteArray) {
            self.w = w
            self.h = h
            self.v = v
        }
    }

    static func merge(_ paths: KList<String>, _ region: Rect, _ proc: @escaping (IntArray, Int32, Int32) -> Void) throws -> Bitmap {
        if !(paths.size >= 2) { throw LunaError("require") }
        let w: Int32 = region.width()
        let h: Int32 = region.height()
        if w < Burst.T &* 2 || h < Burst.T &* 2 {
            throw LunaError("ảnh quá nhỏ")
        }
        let n: Int32 = paths.size
        let pxA: KArray<IntArray?> = KArray<IntArray?>(n) { _ in nil }
        let pyA: KArray<KArray<Burst.Plane>?> = KArray<KArray<Burst.Plane>?>(n) { _ in nil }
        let errs: ConcurrentLinkedQueue<Error> = ConcurrentLinkedQueue<Error>()
        IntStream.range(0, n).parallel().forEach({ (k: Int32) -> Void in
            do {
                let rgb: IntArray = try Burst.decode(paths[k], region, w, h)
                pxA[k] = rgb
                pyA[k] = Burst.pyramid(rgb, w, h)
            } catch {
                let t = error
                _ = errs.add(t)
            }
        })
        if let it = errs.peek() {
            throw it
        }
        let px: KList<IntArray> = KList<IntArray>(n)
        let pyr: KList<KArray<Burst.Plane>> = KList<KArray<Burst.Plane>>(n)
        for k in Swift.stride(from: Int32(0), to: n, by: 1) {
            _ = px.add(pxA[k]!)
            _ = pyr.add(pyA[k]!)
        }
        var ref: Int32 = 0
        var best: Int64 = -1
        for k in Swift.stride(from: Int32(0), to: n, by: 1) {
            let s: Int64 = Burst.sharpness(pyr[k][2])
            if s > best {
                best = s
                ref = k
            }
        }
        if ref != 0 {
            let a: IntArray = px[0]
            px[0] = px[ref]
            px[ref] = a
            let b: KArray<Burst.Plane> = pyr[0]
            pyr[0] = pyr[ref]
            pyr[ref] = b
        }
        let gw: Int32 = kmax(1, w / Burst.T)
        let gh: Int32 = kmax(1, h / Burst.T)
        let vx: KArray<FloatArray> = KArray<FloatArray>(n, { (_: Int32) -> FloatArray in
            return FloatArray(gw &* gh)
        })
        let vy: KArray<FloatArray> = KArray<FloatArray>(n, { (_: Int32) -> FloatArray in
            return FloatArray(gw &* gh)
        })
        for k in Swift.stride(from: Int32(1), to: n, by: 1) {
            Burst.align(pyr[0], pyr[k], gw, gh, vx[k], vy[k])
        }
        let wt: KArray<FloatArray> = KArray<FloatArray>(n, { (_: Int32) -> FloatArray in
            return FloatArray(256)
        })
        var sdSum: Float = 0.0
        for k in Swift.stride(from: Int32(1), to: n, by: 1) {
            let hist: IntArray = IntArray(256)
            var cnt: Int32 = 0
            let ref0: IntArray = px[0]
            var y: Int32 = 4
            while y < h &- 4 {
                var x: Int32 = 4
                while x < w &- 4 {
                    let ti: Int32 = kmin(y / Burst.T, gh &- 1) &* gw &+ kmin(x / Burst.T, gw &- 1)
                    let sx: Float = i2f(x) + vx[k][ti]
                    let sy: Float = i2f(y) + vy[k][ti]
                    if sx >= 0.0 && sy >= 0.0 && sx < i2f(w) - 1.01 && sy < i2f(h) - 1.01 {
                        let yk: Float = Burst.lumaAt(px[k], w, sx, sy)
                        let p: Int32 = ref0[y &* w &+ x]
                        let t1: Int32 = 77 &* ((p &>> 16) & 255) &+ 150 &* ((p &>> 8) & 255)
                        let yr: Float = i2f(t1 &+ 29 &* (p & 255)) * (1.0 / 256.0)
                        let d: Int32 = kmin(255, kabs(yk - yr).toInt())
                        hist[d] &+= 1
                        cnt &+= 1
                    }
                    x &+= 8
                }
                y &+= 8
            }
            var acc: Int32 = 0
            var med: Int32 = 0
            while med < 255 && acc &+ hist[med] <= cnt / 2 {
                acc &+= hist[med]
                med &+= 1
            }
            let sd: Float = kmax(1.4826 * (i2f(med) + 0.5), 1.0)
            sdSum += sd
            let s: Float = (2.2 * sd).coerceIn(3.0, 28.0)
            for d in Swift.stride(from: Int32(0), to: 256, by: 1) {
                wt[k][d] = kexp((-(d.toFloat() * i2f(d))) / (2.0 * s * s))
            }
        }
        let out: IntArray = px[0]
        let band: Int32 = 32
        let nb: Int32 = (h &+ band &- 1) / band
        let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, 8)
        IntStream.range(0, nb).parallel().forEach({ (bi: Int32) -> Void in
            let y0: Int32 = bi &* band
            let y1: Int32 = kmin(h, y0 &+ band)
            for y in Swift.stride(from: y0, to: y1, by: 1) {
                let ty: Int32 = kmin(y / Burst.T, gh &- 1) &* gw
                for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                    let i: Int32 = y &* w &+ x
                    let p: Int32 = out[i]
                    let rr: Int32 = ((p &>> 16) & 255)
                    let gg: Int32 = ((p &>> 8) & 255)
                    let bb: Int32 = (p & 255)
                    let yr: Float = i2f(77 &* rr &+ 150 &* gg &+ 29 &* bb) * (1.0 / 256.0)
                    var sr: Float = rr.toFloat()
                    var sg: Float = gg.toFloat()
                    var sb: Float = bb.toFloat()
                    var ws: Float = 1.0
                    let ti: Int32 = ty &+ kmin(x / Burst.T, gw &- 1)
                    for k in Swift.stride(from: Int32(1), to: n, by: 1) {
                        let fx: Float = i2f(x) + vx[k][ti]
                        let fy: Float = i2f(y) + vy[k][ti]
                        if fx < 0.0 || fy < 0.0 || fx >= i2f(w) - 1.01 || fy >= i2f(h) - 1.01 {
                            continue
                        }
                        let xi: Int32 = fx.toInt()
                        let yi: Int32 = fy.toInt()
                        let ax: Float = fx - i2f(xi)
                        let ay: Float = fy - i2f(yi)
                        let src: IntArray = px[k]
                        let o: Int32 = yi &* w &+ xi
                        let p00: Int32 = src[o]
                        let p10: Int32 = src[o &+ 1]
                        let p01: Int32 = src[o &+ w]
                        let p11: Int32 = src[o &+ w &+ 1]
                        let w00: Float = (1.0 - ax) * (1.0 - ay)
                        let w10: Float = ax * (1.0 - ay)
                        let w01: Float = (1.0 - ax) * ay
                        let w11: Float = ax * ay
                        let t2: Float = i2f((p00 &>> 16) & 255) * w00 + i2f((p10 &>> 16) & 255) * w10
                        let t3: Float = t2 + i2f((p01 &>> 16) & 255) * w01
                        let r: Float = t3 + i2f((p11 &>> 16) & 255) * w11
                        let t4: Float = i2f((p00 &>> 8) & 255) * w00 + i2f((p10 &>> 8) & 255) * w10
                        let t5: Float = t4 + i2f((p01 &>> 8) & 255) * w01
                        let g: Float = t5 + i2f((p11 &>> 8) & 255) * w11
                        let t6: Float = i2f(p00 & 255) * w00 + i2f(p10 & 255) * w10
                        let b: Float = t6 + i2f(p01 & 255) * w01 + i2f(p11 & 255) * w11
                        let yk: Float = (77.0 * r + 150.0 * g + 29.0 * b) * (1.0 / 256.0)
                        let d: Int32 = kmin(255, kabs(yk - yr).toInt())
                        let wgt: Float = wt[k][d]
                        sr += r * wgt
                        sg += g * wgt
                        sb += b * wgt
                        ws += wgt
                    }
                    let inv: Float = 1.0 / ws
                    let orr: Int32 = f2i(sr * inv + 0.5)
                    let ogg: Int32 = f2i(sg * inv + 0.5)
                    let obb: Int32 = f2i(sb * inv + 0.5)
                    let t7: Int32 = ((0xFF &<< 24) | ((orr > 255 ? 255 : orr) &<< 16))
                    out[i] = (t7 | ((ogg > 255 ? 255 : ogg) &<< 8) | (obb > 255 ? 255 : obb))
                }
            }
        })
        Burst.despeckle(out, w, h, (0.6 * sdSum / i2f(n &- 1)).coerceIn(1.5, 6.0))
        let total: Int32 = w &* h
        let chunk: Int32 = (total &+ cores &- 1) / cores
        IntStream.range(0, cores).parallel().forEach({ (c: Int32) -> Void in
            let from: Int32 = c &* chunk
            let to: Int32 = kmin(total, from &+ chunk)
            if from < to {
                proc(out, from, to)
            }
        })
        let bmp: Bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        bmp.setPixels(out, 0, w, 0, 0, w, h)
        return bmp
    }

    static func despeckle(_ a: IntArray, _ w: Int32, _ h: Int32, _ margin: Float) {
        let ly: ByteArray = ByteArray(w &* h)
        for i in Swift.stride(from: Int32(0), to: w &* h, by: 1) {
            let p: Int32 = a[i]
            let t8: Int32 = 77 &* ((p &>> 16) & 255) &+ 150 &* ((p &>> 8) & 255)
            let t9: Int32 = ((t8 &+ 29 &* (p & 255)) &>> 8)
            ly[i] = (t9).toByte()
        }
        let band: Int32 = 64
        let nb: Int32 = (h &+ band &- 1) / band
        IntStream.range(0, nb).parallel().forEach({ (bi: Int32) -> Void in
            for y in Swift.stride(from: kmax(1, bi &* band), to: kmin(h &- 1, bi &* band &+ band), by: 1) {
                let o: Int32 = y &* w
                for x in Swift.stride(from: Int32(1), to: w &- 1, by: 1) {
                    let i: Int32 = o &+ x
                    let c: Int32 = (ly[i].toInt() & 255)
                    var lo: Int32 = 255
                    var hi: Int32 = 0
                    for dy in Swift.stride(from: Int32(-1), through: 1, by: 1) {
                        let r: Int32 = i &+ dy &* w
                        for dx in Swift.stride(from: Int32(-1), through: 1, by: 1) {
                            if dx == 0 && dy == 0 {
                                continue
                            }
                            let v: Int32 = (ly[r &+ dx].toInt() & 255)
                            if v < lo {
                                lo = v
                            }
                            if v > hi {
                                hi = v
                            }
                        }
                    }
                    let d: Float
                    if i2f(c) > i2f(hi) + margin {
                        d = (i2f(hi) + margin * 0.3) - i2f(c)
                    } else if i2f(c) < i2f(lo) - margin {
                        d = (i2f(lo) - margin * 0.3) - i2f(c)
                    } else {
                        d = 0.0
                    }
                    if d != 0.0 {
                        let k: Int32 = f2i(d * 0.85)
                        let p: Int32 = a[i]
                        let r: Int32 = (((p &>> 16) & 255) &+ k).coerceIn(0, 255)
                        let g: Int32 = (((p &>> 8) & 255) &+ k).coerceIn(0, 255)
                        let b: Int32 = ((p & 255) &+ k).coerceIn(0, 255)
                        a[i] = ((0xFF &<< 24) | (r &<< 16) | (g &<< 8) | b)
                    }
                }
            }
        })
    }

    static func decode(_ path: String, _ region: Rect, _ w: Int32, _ h: Int32) throws -> IntArray {
        let dec: BitmapRegionDecoder = try BitmapRegionDecoder.newInstance(path, false)
        do {
            defer {
                dec.recycle()
            }
            do {
                let opts: BitmapFactory.Options = ({ (this_: BitmapFactory.Options) -> BitmapFactory.Options in
                    this_.inPreferredConfig = Bitmap.Config.ARGB_8888
                    return this_
                })(BitmapFactory.Options())
                guard let bm = dec.decodeRegion(region, opts) else {
                    throw LunaError("decodeRegion null")
                }
                do {
                    defer {
                        bm.recycle()
                    }
                    do {
                        if bm.width != w || bm.height != h {
                            throw LunaError("khung lệch kích thước")
                        }
                        let a: IntArray = IntArray(w &* h)
                        bm.getPixels(a, 0, w, 0, 0, w, h)
                        return a
                    }
                }
            }
        }
    }

    static func pyramid(_ rgb: IntArray, _ w: Int32, _ h: Int32) -> KArray<Burst.Plane> {
        let y0: ByteArray = ByteArray(w &* h)
        for i in Swift.stride(from: Int32(0), to: w &* h, by: 1) {
            let p: Int32 = rgb[i]
            let t10: Int32 = 77 &* ((p &>> 16) & 255) &+ 150 &* ((p &>> 8) & 255)
            let t11: Int32 = ((t10 &+ 29 &* (p & 255)) &>> 8)
            y0[i] = (t11).toByte()
        }
        let list: KList<Burst.Plane> = KList<Burst.Plane>(Burst.LEVELS)
        _ = list.add(Burst.Plane(w: w, h: h, v: y0))
        for l in Swift.stride(from: Int32(1), to: Burst.LEVELS, by: 1) {
            let s: Burst.Plane = list[l &- 1]
            let nw: Int32 = s.w / 2
            let nh: Int32 = s.h / 2
            let d: ByteArray = ByteArray(nw &* nh)
            for y in Swift.stride(from: Int32(0), to: nh, by: 1) {
                let r0: Int32 = (2 &* y) &* s.w
                let r1: Int32 = r0 &+ s.w
                for x in Swift.stride(from: Int32(0), to: nw, by: 1) {
                    let t12: Int32 = (s.v[r0 &+ 2 &* x].toInt() & 255) &+ (s.v[r0 &+ 2 &* x &+ 1].toInt() & 255)
                    let t13: Int32 = t12 &+ (s.v[r1 &+ 2 &* x].toInt() & 255)
                    let a: Int32 = t13 &+ (s.v[r1 &+ 2 &* x &+ 1].toInt() & 255)
                    d[y &* nw &+ x] = ((a &+ 2) &>> 2).toByte()
                }
            }
            _ = list.add(Burst.Plane(w: nw, h: nh, v: d))
        }
        return list.toTypedArray()
    }

    static func sharpness(_ p: Burst.Plane) -> Int64 {
        var s: Int64 = 0
        for y in Swift.stride(from: Int32(0), to: p.h &- 1, by: 1) {
            let o: Int32 = y &* p.w
            for x in Swift.stride(from: Int32(0), to: p.w &- 1, by: 1) {
                let c: Int32 = (p.v[o &+ x].toInt() & 255)
                let t14: Int32 = kabs(c &- (p.v[o &+ x &+ 1].toInt() & 255)) &+ kabs(c &- (p.v[o &+ x &+ p.w].toInt() & 255))
                s &+= i2l(t14)
            }
        }
        return s
    }

    static func lumaAt(_ src: IntArray, _ w: Int32, _ fx: Float, _ fy: Float) -> Float {
        let xi: Int32 = fx.toInt()
        let yi: Int32 = fy.toInt()
        let ax: Float = fx - i2f(xi)
        let ay: Float = fy - i2f(yi)
        let o: Int32 = yi &* w &+ xi
        func l(_ p: Int32) -> Float {
            let t15: Int32 = 77 &* ((p &>> 16) & 255) &+ 150 &* ((p &>> 8) & 255)
            return i2f(t15 &+ 29 &* (p & 255)) * (1.0 / 256.0)
        }
        let a: Float = l(src[o]) + (l(src[o &+ 1]) - l(src[o])) * ax
        let b: Float = l(src[o &+ w]) + (l(src[o &+ w &+ 1]) - l(src[o &+ w])) * ax
        return a + (b - a) * ay
    }

    static func align(_ rf: KArray<Burst.Plane>, _ fr: KArray<Burst.Plane>, _ gw: Int32, _ gh: Int32, _ outX: FloatArray, _ outY: FloatArray) {
        let nt: Int32 = gw &* gh
        var cx: IntArray = IntArray(nt)
        var cy: IntArray = IntArray(nt)
        for lev in Swift.stride(from: Burst.LEVELS &- 1, through: 0, by: -1) {
            let ts: Int32 = (Burst.T &>> lev)
            let rad: Int32 = (lev == Burst.LEVELS &- 1 ? 4 : 2)
            let R: Burst.Plane = rf[lev]
            let F: Burst.Plane = fr[lev]
            let step: Int32 = (ts >= 32 ? 2 : 1)
            let nx: IntArray = IntArray(nt)
            let ny: IntArray = IntArray(nt)
            let pcx: IntArray = cx
            let pcy: IntArray = cy
            let last: Bool = lev == 0
            IntStream.range(0, nt).parallel().forEach({ (t: Int32) -> Void in
                let ty: Int32 = t / gw
                let tx: Int32 = t % gw
                let x0: Int32 = tx &* ts
                let y0: Int32 = ty &* ts
                let bx: Int32 = (lev == Burst.LEVELS &- 1 ? 0 : pcx[t] &* 2)
                let by: Int32 = (lev == Burst.LEVELS &- 1 ? 0 : pcy[t] &* 2)
                var bestCost: Int64 = 9223372036854775807
                var bo: Int32 = 0
                var bp: Int32 = 0
                let side: Int32 = 2 &* rad &+ 1
                let raw: LongArray = LongArray(side &* side)
                var npix: Int32 = 0
                for oy in Swift.stride(from: (0 &- rad), through: rad, by: 1) {
                    for ox in Swift.stride(from: (0 &- rad), through: rad, by: 1) {
                        let fx0: Int32 = x0 &+ bx &+ ox
                        let fy0: Int32 = y0 &+ by &+ oy
                        let idx: Int32 = (oy &+ rad) &* side &+ (ox &+ rad)
                        if fx0 < 0 || fy0 < 0 || fx0 &+ ts > F.w || fy0 &+ ts > F.h || x0 &+ ts > R.w || y0 &+ ts > R.h {
                            raw[idx] = -1
                            continue
                        }
                        var s: Int64 = 0
                        var c: Int32 = 0
                        var yy: Int32 = 0
                        while yy < ts {
                            let ro: Int32 = (y0 &+ yy) &* R.w &+ x0
                            let fo: Int32 = (fy0 &+ yy) &* F.w &+ fx0
                            var xx: Int32 = 0
                            while xx < ts {
                                s &+= i2l(kabs((R.v[ro &+ xx].toInt() & 255) &- (F.v[fo &+ xx].toInt() & 255)))
                                c &+= 1
                                xx &+= step
                            }
                            yy &+= step
                        }
                        raw[idx] = s
                        npix = c
                        let cost: Int64 = s &+ (i2l((kabs(ox) &+ kabs(oy)) &* c) &* 3) / 20
                        if cost < bestCost {
                            bestCost = cost
                            bo = ox
                            bp = oy
                        }
                    }
                }
                if bestCost == 9223372036854775807 {
                    nx[t] = bx
                    ny[t] = by
                } else {
                    nx[t] = bx &+ bo
                    ny[t] = by &+ bp
                    if last {
                        var fxp: Float = i2f(bx &+ bo)
                        var fyp: Float = i2f(by &+ bp)
                        let cI: Int32 = (bp &+ rad) &* side &+ (bo &+ rad)
                        if bo &- 1 >= (0 &- rad) && bo &+ 1 <= rad {
                            let a: Int64 = raw[cI &- 1]
                            let b: Int64 = raw[cI]
                            let c2: Int64 = raw[cI &+ 1]
                            if a >= 0 && c2 >= 0 {
                                fxp += Burst.parab(a, b, c2)
                            }
                        }
                        if bp &- 1 >= (0 &- rad) && bp &+ 1 <= rad {
                            let a: Int64 = raw[cI &- side]
                            let b: Int64 = raw[cI]
                            let c2: Int64 = raw[cI &+ side]
                            if a >= 0 && c2 >= 0 {
                                fyp += Burst.parab(a, b, c2)
                            }
                        }
                        outX[t] = fxp
                        outY[t] = fyp
                    }
                }
                if last && bestCost == 9223372036854775807 {
                    outX[t] = 0.0
                    outY[t] = 0.0
                }
            })
            cx = nx
            cy = ny
        }
    }

    static func parab(_ a: Int64, _ b: Int64, _ c: Int64) -> Float {
        let d: Float = l2f(a &- 2 &* b &+ c)
        if d <= 1e-3 {
            return 0.0
        }
        return (0.5 * l2f(a &- c) / d).coerceIn(-0.5, 0.5)
    }

}

