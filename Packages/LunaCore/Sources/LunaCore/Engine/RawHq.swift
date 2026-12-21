// 由参考项目 RawHq.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

enum RawHq {
    static let COLOR_AT: KArray<IntArray> = KArray<IntArray>([IntArray([0, 1, 2, 3]), IntArray([1, 0, 3, 2]), IntArray([2, 3, 0, 1]), IntArray([3, 2, 1, 0])])
    final class Meta {
        let cfa: Int32
        let black: FloatArray
        let white: Int32
        let gains: FloatArray
        let ccm: FloatArray
        let shadeCols: Int32
        let shadeRows: Int32
        let shade: KArray<FloatArray>?
        init(cfa: Int32, black: FloatArray, white: Int32, gains: FloatArray, ccm: FloatArray, shadeCols: Int32, shadeRows: Int32, shade: KArray<FloatArray>?) {
            self.cfa = cfa
            self.black = black
            self.white = white
            self.gains = gains
            self.ccm = ccm
            self.shadeCols = shadeCols
            self.shadeRows = shadeRows
            self.shade = shade
        }
    }

    final class Input {
        let files: KList<File>
        let w: Int32
        let h: Int32
        let meta: RawHq.Meta
        let shastaEvDelta: Float
        init(files: KList<File>, w: Int32, h: Int32, meta: RawHq.Meta, shastaEvDelta: Float = 0.0) {
            self.files = files
            self.w = w
            self.h = h
            self.meta = meta
            self.shastaEvDelta = shastaEvDelta
        }
    }

    final class Rendered {
        let files: KList<File>
        let w: Int32
        let h: Int32
        init(files: KList<File>, w: Int32, h: Int32) {
            self.files = files
            self.w = w
            self.h = h
        }
    }

    final class RenderedCompacts {
        let frames: KList<MultiFrame.Compact>
        let w: Int32
        let h: Int32
        let hdrGain: FloatArray?
        let hdrW: Int32
        let hdrH: Int32
        init(frames: KList<MultiFrame.Compact>, w: Int32, h: Int32, hdrGain: FloatArray? = nil, hdrW: Int32 = 0, hdrH: Int32 = 0) {
            self.frames = frames
            self.w = w
            self.h = h
            self.hdrGain = hdrGain
            self.hdrW = hdrW
            self.hdrH = hdrH
        }
    }

    final class RefCalib {
        let wbR: Float
        let wbB: Float
        let lut: FloatArray
        let cbGain: Float
        let crGain: Float
        let cbBias: Float
        let crBias: Float
        let hdrGain: FloatArray?
        let hdrW: Int32
        let hdrH: Int32
        init(wbR: Float, wbB: Float, lut: FloatArray, cbGain: Float, crGain: Float, cbBias: Float, crBias: Float, hdrGain: FloatArray?, hdrW: Int32, hdrH: Int32) {
            self.wbR = wbR
            self.wbB = wbB
            self.lut = lut
            self.cbGain = cbGain
            self.crGain = crGain
            self.cbBias = cbBias
            self.crBias = crBias
            self.hdrGain = hdrGain
            self.hdrW = hdrW
            self.hdrH = hdrH
        }
    }

    static let XYZD50_TO_SRGB: FloatArray = FloatArray([3.1338561, -1.6168667, -0.4906146, -0.9787684, 1.9161415, 0.0334540, 0.0719453, -0.2289914, 1.4052427])
    static func mul3(_ a: FloatArray, _ b: FloatArray) -> FloatArray {
        let o: FloatArray = FloatArray(9)
        for r in Swift.stride(from: Int32(0), to: 3, by: 1) {
            for c in Swift.stride(from: Int32(0), to: 3, by: 1) {
                var s: Float = 0.0
                for k in Swift.stride(from: Int32(0), to: 3, by: 1) {
                    s += a[r &* 3 &+ k] * b[k &* 3 &+ c]
                }
                o[r &* 3 &+ c] = s
            }
        }
        return o
    }

    static func normalizeCcmRows(_ cc: FloatArray) -> FloatArray {
        let out: FloatArray = cc.copyOf()
        for r in Swift.stride(from: Int32(0), to: 3, by: 1) {
            let rs: Float = out[r &* 3] + out[r &* 3 &+ 1] + out[r &* 3 &+ 2]
            if rs > 0.2 && rs < 5.0 {
                let inv: Float = 1.0 / rs
                out[r &* 3] *= inv
                out[r &* 3 &+ 1] *= inv
                out[r &* 3 &+ 2] *= inv
            }
        }
        return out
    }

    static let HALO: Int32 = 4
    static let SH: Int32 = 48
    static let OETF: FloatArray = FloatArray(4096, { (it: Int32) -> Float in
        let v: Float = i2f(it) / 4095.0
        return 255.0 * (v <= 0.0031308 ? 12.92 * v : 1.055 * v.toDouble().pow(1.0 / 2.4).toFloat() - 0.055)
    })
    static let INV_OETF: FloatArray = FloatArray(256, { (it: Int32) -> Float in
        let v: Float = i2f(it) / 255.0
        return (v <= 0.04045 ? v / 12.92 : f2d((v + 0.055) / 1.055).pow(2.4).toFloat())
    })
    static func mirror(_ v: Int32, _ n: Int32) -> Int32 {
        var x: Int32 = v
        if x < 0 {
            x = (0 &- x)
        }
        if x >= n {
            x = 2 &* (n &- 1) &- x
        }
        return x.coerceIn(0, n &- 1)
    }

    static func lumaOf(_ p: Int32) -> Int32 {
        let t1: Int32 = 299 &* ((p &>> 16) & 255) &+ 587 &* ((p &>> 8) & 255)
        return (t1 &+ 114 &* (p & 255)) / 1000
    }

    static func tone(p: Int32, lut: FloatArray, cbGain: Float = 1.0, crGain: Float = 1.0, cbBias: Float = 0.0, crBias: Float = 0.0) -> Int32 {
        let r: Int32 = ((p &>> 16) & 255)
        let g: Int32 = ((p &>> 8) & 255)
        let b: Int32 = (p & 255)
        let y: Float = 0.299 * i2f(r) + 0.587 * i2f(g) + 0.114 * i2f(b)
        if y < 0.5 {
            return p
        }
        let yi: Int32 = y.toInt().coerceIn(0, 254)
        let fr: Float = y - i2f(yi)
        let yo: Float = (lut[yi] * (1.0 - fr) + lut[yi &+ 1] * fr).coerceIn(0.0, 255.0)
        let k: Float = (yo / y).coerceIn(0.45, 2.25)
        let kChr: Float = (1.0 + (k - 1.0) * 0.75).coerceIn(0.65, 1.65)
        let hiDesat: Float = 1.0 - ((yo - 234.0) / 21.0).coerceIn(0.0, 1.0) * 0.55
        let cMul: Float = kChr * hiDesat
        let biasW: Float = ((yo - 10.0) / 24.0).coerceIn(0.0, 1.0) * (1.0 - ((yo - 220.0) / 35.0).coerceIn(0.0, 1.0))
        let cb: Float = (i2f(b) - y) * cMul * cbGain + cbBias * biasW
        let cr: Float = (i2f(r) - y) * cMul * crGain + crBias * biasW
        let nr: Int32 = f2i(yo + cr + 0.5).coerceIn(0, 255)
        let ng: Int32 = f2i(yo - 0.5094 * cr - 0.1942 * cb + 0.5).coerceIn(0, 255)
        let nb: Int32 = f2i(yo + cb + 0.5).coerceIn(0, 255)
        return ((0xFF &<< 24) | (nr &<< 16) | (ng &<< 8) | nb)
    }

    static func wbTable(_ g: Float) -> IntArray {
        return IntArray(256, { (i: Int32) -> Int32 in
            let lin: Float = (RawHq.INV_OETF[i] * g).coerceIn(0.0, 1.0)
            return f2i(RawHq.OETF[f2i(lin * 4095.0)] + 0.5).coerceIn(0, 255)
        })
    }

    static func applyWbAndLut(_ bmp: Bitmap, _ c: RawHq.RefCalib) {
        let w: Int32 = bmp.width
        let h: Int32 = bmp.height
        let sh: Int32 = 64
        let strips: Int32 = (h &+ sh &- 1) / sh
        let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, MultiFrame.coreCap)
        let nextStrip: AtomicInteger = AtomicInteger(0)
        let hasWb: Bool = kabs(c.wbR - 1.0) > 0.005 || kabs(c.wbB - 1.0) > 0.005
        let rTab: IntArray? = (hasWb ? RawHq.wbTable(c.wbR) : nil)
        let bTab: IntArray? = (hasWb ? RawHq.wbTable(c.wbB) : nil)
        IntStream.range(0, cores).parallel().forEach({ (_: Int32) -> Void in
            let buf: IntArray = IntArray(w &* sh)
            while true {
                let si: Int32 = nextStrip.getAndIncrement()
                if si >= strips {
                    break
                }
                let y0: Int32 = si &* sh
                let n: Int32 = kmin(sh, h &- y0)
                do {
                    let m2 = Monitor(bmp); m2.enter(); defer { m2.leave() }
                    bmp.getPixels(buf, 0, w, 0, y0, w, n)
                }
                let total: Int32 = w &* n
                if rTab != nil && bTab != nil {
                    for i in Swift.stride(from: Int32(0), to: total, by: 1) {
                        let p: Int32 = buf[i]
                        let r: Int32 = rTab![((p &>> 16) & 255)]
                        let g: Int32 = ((p &>> 8) & 255)
                        let b: Int32 = bTab![(p & 255)]
                        buf[i] = RawHq.tone(p: ((0xFF &<< 24) | (r &<< 16) | (g &<< 8) | b), lut: c.lut, cbGain: c.cbGain, crGain: c.crGain, cbBias: c.cbBias, crBias: c.crBias)
                    }
                } else {
                    for i in Swift.stride(from: Int32(0), to: total, by: 1) {
                        buf[i] = RawHq.tone(p: buf[i], lut: c.lut, cbGain: c.cbGain, crGain: c.crGain, cbBias: c.cbBias, crBias: c.crBias)
                    }
                }
                do {
                    let m3 = Monitor(bmp); m3.enter(); defer { m3.leave() }
                    bmp.setPixels(buf, 0, w, 0, y0, w, n)
                }
            }
        })
    }

    static func matchLut(_ src: IntArray, _ ref: IntArray) -> FloatArray {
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
            let y: Float = rawLut[i]
            if i == 0 {
                return 0.0
            } else {
                let hiT: Float = ((x - 188.0) / 67.0).coerceIn(0.0, 1.0)
                let maxGain: Float = 2.15 - 1.15 * hiT * hiT
                let minGain: Float = 0.58 + 0.37 * hiT
                let clamped: Float = y.coerceIn(x * minGain, kmin(255.0, x * maxGain))
                return (0.90 * clamped + 0.10 * x).coerceIn(0.0, 255.0)
            }
        })
        let sm: FloatArray = FloatArray(256, { (i: Int32) -> Float in
            var s: Float = 0.0
            var n: Int32 = 0
            for d in Swift.stride(from: Int32(-3), through: 3, by: 1) {
                s += capped[(i &+ d).coerceIn(0, 255)]
                n &+= 1
            }
            return s / i2f(n)
        })
        sm[0] = 0.0
        for i in Swift.stride(from: Int32(1), to: 256, by: 1) {
            if sm[i] < sm[i &- 1] {
                sm[i] = sm[i &- 1]
            }
        }
        sm[255] = 255.0
        return sm
    }

    static func bilateralGuided(_ src: FloatArray, _ guide: FloatArray, _ w: Int32, _ h: Int32, _ sr: Float) -> FloatArray {
        let R: Int32 = 3
        let sp: FloatArray = FloatArray(2 &* R &+ 1, { (it: Int32) -> Float in
            return kexp(i2d((0 &- (it &- R)) &* (it &- R)) / (2.0 * 2.2 * 2.2)).toFloat()
        })
        let inv2Sr2: Float = 1.0 / (2.0 * sr * sr)
        let tmp: FloatArray = FloatArray(w &* h)
        let dst: FloatArray = FloatArray(w &* h)
        for y in Swift.stride(from: Int32(0), to: h, by: 1) {
            let ro: Int32 = y &* w
            for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                let gc: Float = guide[ro &+ x]
                var s: Float = 0.0
                var ws: Float = 0.0
                for d in Swift.stride(from: (0 &- R), through: R, by: 1) {
                    let xx: Int32 = (x &+ d).coerceIn(0, w &- 1)
                    let df: Float = guide[ro &+ xx] - gc
                    let wt: Float = sp[d &+ R] * kexp(f2d((-df) * df * inv2Sr2)).toFloat()
                    s += src[ro &+ xx] * wt
                    ws += wt
                }
                tmp[ro &+ x] = (ws > 1e-5 ? s / ws : src[ro &+ x])
            }
        }
        for y in Swift.stride(from: Int32(0), to: h, by: 1) {
            let ro: Int32 = y &* w
            for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                let gc: Float = guide[ro &+ x]
                var s: Float = 0.0
                var ws: Float = 0.0
                for d in Swift.stride(from: (0 &- R), through: R, by: 1) {
                    let yy: Int32 = (y &+ d).coerceIn(0, h &- 1)
                    let df: Float = guide[yy &* w &+ x] - gc
                    let wt: Float = sp[d &+ R] * kexp(f2d((-df) * df * inv2Sr2)).toFloat()
                    s += tmp[yy &* w &+ x] * wt
                    ws += wt
                }
                dst[ro &+ x] = (ws > 1e-5 ? s / ws : tmp[ro &+ x])
            }
        }
        return dst
    }

    static func calibrateFromRaw0(_ f: File, _ input: RawHq.Input, _ x0: Int32, _ y0: Int32, _ cw: Int32, _ ch: Int32, _ refBmp: Bitmap) throws -> RawHq.RefCalib {
        let m: RawHq.Meta = input.meta
        let rw: Int32 = input.w
        let rh: Int32 = input.h
        let sw: Int32 = refBmp.width
        let sh: Int32 = refBmp.height
        let rawPx: IntArray = IntArray(sw &* sh)
        let colorAt: IntArray = RawHq.COLOR_AT[m.cfa]
        let inv: FloatArray = FloatArray(4, { (i: Int32) -> Float in
            return 1.0 / kmax(1.0, i2f(m.white) - m.black[i])
        })
        let maxGain: Float = kmax(kmax(m.gains[0], m.gains[1]), kmax(m.gains[2], m.gains[3])).coerceAtLeast(1.0)
        let shade: KArray<FloatArray>? = m.shade
        let cols: Int32 = m.shadeCols
        let rows: Int32 = m.shadeRows
        let cc: FloatArray = m.ccm
        let raf: RandomAccessFile = try RandomAccessFile(f, "r")
        do {
            defer {
                do {
                    raf.close()
                } catch {
                }
            }
            do {
                let bb: RandomAccessFile = raf
                let sb: ShortBuffer = raf.shorts()
                let row0: ShortArray = ShortArray(rw)
                let row1: ShortArray = ShortArray(rw)
                var lastBy: Int32 = -1
                for oy in Swift.stride(from: Int32(0), to: sh, by: 1) {
                    let by: Int32 = ((y0 &+ l2i((oy.toLong() &* i2l(ch)) / i2l(sh))).coerceIn(0, rh &- 2) & -2)
                    if by != lastBy {
                        _ = sb.position(by &* rw)
                        _ = sb.get(row0, 0, rw)
                        _ = sb.position((by &+ 1) &* rw)
                        _ = sb.get(row1, 0, rw)
                        lastBy = by
                    }
                    var ry0: Int32 = 0
                    var fy: Float = 0.0
                    if shade != nil {
                        let gyf: Float = (i2f(by) + 0.5) / i2f(rh) * i2f(rows &- 1)
                        ry0 = gyf.toInt().coerceIn(0, rows &- 2)
                        fy = (gyf - i2f(ry0)).coerceIn(0.0, 1.0)
                    }
                    let outRo: Int32 = oy &* sw
                    for ox in Swift.stride(from: Int32(0), to: sw, by: 1) {
                        let bx: Int32 = ((x0 &+ l2i((ox.toLong() &* i2l(cw)) / i2l(sw))).coerceIn(0, rw &- 2) & -2)
                        var r: Float = 0.0
                        var g: Float = 0.0
                        var b: Float = 0.0
                        var cx0: Int32 = 0
                        var fx: Float = 0.0
                        if shade != nil {
                            let gxf: Float = (i2f(bx) + 0.5) / i2f(rw) * i2f(cols &- 1)
                            cx0 = gxf.toInt().coerceIn(0, cols &- 2)
                            fx = (gxf - i2f(cx0)).coerceIn(0.0, 1.0)
                        }
                        for pos in Swift.stride(from: Int32(0), to: 4, by: 1) {
                            let col: Int32 = colorAt[pos]
                            let rawV: Int16 = (pos < 2 ? row0[bx &+ (pos & 1)] : row1[bx &+ (pos & 1)])
                            let v: Float = i2f(rawV.toInt() & 0xFFFF) - m.black[pos]
                            var gain: Float = m.gains[col]
                            if shade != nil {
                                let shArr: FloatArray = shade![col]
                                let i0: Int32 = ry0 &* cols &+ cx0
                                let a: Float = shArr[i0] * (1.0 - fx) + shArr[i0 &+ 1] * fx
                                let bb2: Float = shArr[i0 &+ cols] * (1.0 - fx) + shArr[i0 &+ cols &+ 1] * fx
                                gain *= a * (1.0 - fy) + bb2 * fy
                            }
                            let lin: Float = (v > 0.0 ? v * inv[pos] * gain : 0.0).coerceAtMost(maxGain)
                            if col == 0 {
                                r = lin
                            } else if col == 3 {
                                b = lin
                            } else {
                                g += lin * 0.5
                            }
                        }
                        let mx: Float = kmax(r, kmax(g, b))
                        if mx > 0.82 {
                            let over: Float = mx - 0.82
                            let tgt: Float = 0.82 + 0.18 * (over / (over + 0.18))
                            let sc: Float = tgt / mx
                            r *= sc
                            g *= sc
                            b *= sc
                            if mx > 0.95 {
                                let t: Float = ((mx - 0.95) / 0.55).coerceIn(0.0, 1.0)
                                let desat: Float = t * t * (3.0 - 2.0 * t)
                                r += (tgt - r) * desat
                                g += (tgt - g) * desat
                                b += (tgt - b) * desat
                            }
                        }
                        let lr: Float = cc[0] * r + cc[1] * g + cc[2] * b
                        let lg: Float = cc[3] * r + cc[4] * g + cc[5] * b
                        let lb: Float = cc[6] * r + cc[7] * g + cc[8] * b
                        let r8: Int32 = f2i(RawHq.OETF[f2i((lr < 0.0 ? 0.0 : (lr > 1.0 ? 1.0 : lr)) * 4095.0)] + 0.5)
                        let g8: Int32 = f2i(RawHq.OETF[f2i((lg < 0.0 ? 0.0 : (lg > 1.0 ? 1.0 : lg)) * 4095.0)] + 0.5)
                        let b8: Int32 = f2i(RawHq.OETF[f2i((lb < 0.0 ? 0.0 : (lb > 1.0 ? 1.0 : lb)) * 4095.0)] + 0.5)
                        rawPx[outRo &+ ox] = ((0xFF &<< 24) | (r8.coerceIn(0, 255) &<< 16) | (g8.coerceIn(0, 255) &<< 8) | b8.coerceIn(0, 255))
                    }
                }
            }
        }
        return RawHq.calibratePixelsToRef(rawPx, sw, sh, refBmp)
    }

    static func calibrateToRef(_ rawBmp0: Bitmap, _ refBmp: Bitmap) -> RawHq.RefCalib {
        let rw: Int32 = refBmp.width
        let rh: Int32 = refBmp.height
        let small: Bitmap = Bitmap.createScaledBitmap(rawBmp0, rw, rh, true)
        do {
            defer {
                small.recycle()
            }
            do {
                let rawPx: IntArray = IntArray(rw &* rh)
                small.getPixels(rawPx, 0, rw, 0, 0, rw, rh)
                return RawHq.calibratePixelsToRef(rawPx, rw, rh, refBmp)
            }
        }
    }

    static func calibratePixelsToRef(_ rawPx: IntArray, _ rw: Int32, _ rh: Int32, _ refBmp: Bitmap) -> RawHq.RefCalib {
        let n: Int32 = rw &* rh
        let refPx: IntArray = IntArray(n)
        refBmp.getPixels(refPx, 0, rw, 0, 0, rw, rh)
        var sRawR: Double = 0.0
        var sRawG: Double = 0.0
        var sRawB: Double = 0.0
        var sRefR: Double = 0.0
        var sRefG: Double = 0.0
        var sRefB: Double = 0.0
        var wbCnt: Int32 = 0
        var y: Int32 = 0
        while y < rh {
            let ro: Int32 = y &* rw
            var x: Int32 = 0
            while x < rw {
                let p0: Int32 = rawPx[ro &+ x]
                let p1: Int32 = refPx[ro &+ x]
                let r0: Int32 = ((p0 &>> 16) & 255)
                let g0: Int32 = ((p0 &>> 8) & 255)
                let b0: Int32 = (p0 & 255)
                let r1: Int32 = ((p1 &>> 16) & 255)
                let g1: Int32 = ((p1 &>> 8) & 255)
                let b1: Int32 = (p1 & 255)
                let mn0: Int32 = kmin(r0, kmin(g0, b0))
                let mx0: Int32 = kmax(r0, kmax(g0, b0))
                let mn1: Int32 = kmin(r1, kmin(g1, b1))
                let mx1: Int32 = kmax(r1, kmax(g1, b1))
                if mn0 >= 8 && mx0 <= 242 && mn1 >= 8 && mx1 <= 242 {
                    let y0: Int32 = (299 &* r0 &+ 587 &* g0 &+ 114 &* b0) / 1000
                    let y1: Int32 = (299 &* r1 &+ 587 &* g1 &+ 114 &* b1) / 1000
                    if (y0 >= 24 && y0 <= 225) && (y1 >= 24 && y1 <= 225) {
                        sRawR += f2d(RawHq.INV_OETF[r0])
                        sRawG += f2d(RawHq.INV_OETF[g0])
                        sRawB += f2d(RawHq.INV_OETF[b0])
                        sRefR += f2d(RawHq.INV_OETF[r1])
                        sRefG += f2d(RawHq.INV_OETF[g1])
                        sRefB += f2d(RawHq.INV_OETF[b1])
                        wbCnt &+= 1
                    }
                }
                x &+= 2
            }
            y &+= 2
        }
        var wbR: Float = 1.0
        var wbB: Float = 1.0
        if wbCnt >= 80 && sRawG > 1.0 && sRefG > 1.0 && sRawR > 0.3 && sRawB > 0.3 {
            wbR = d2f((sRefR / sRefG) / (sRawR / sRawG)).coerceIn(0.45, 2.25)
            wbB = d2f((sRefB / sRefG) / (sRawB / sRawG)).coerceIn(0.45, 2.25)
        }
        let rTab: IntArray = RawHq.wbTable(wbR)
        let bTab: IntArray = RawHq.wbTable(wbB)
        let srcHist: IntArray = IntArray(256)
        let refHist: IntArray = IntArray(256)
        for i in Swift.stride(from: Int32(0), to: n, by: 1) {
            let p0: Int32 = rawPx[i]
            let r0: Int32 = rTab[((p0 &>> 16) & 255)]
            let g0: Int32 = ((p0 &>> 8) & 255)
            let b0: Int32 = bTab[(p0 & 255)]
            let y0: Int32 = (299 &* r0 &+ 587 &* g0 &+ 114 &* b0) / 1000
            srcHist[y0.coerceIn(0, 255)] &+= 1
            refHist[RawHq.lumaOf(refPx[i]).coerceIn(0, 255)] &+= 1
        }
        let lut: FloatArray = RawHq.matchLut(srcHist, refHist)
        var sumCb0: Double = 0.0
        var sumCb1: Double = 0.0
        var sumCr0: Double = 0.0
        var sumCr1: Double = 0.0
        var sumCb0Sq: Double = 0.0
        var sumCb1Sq: Double = 0.0
        var sumCr0Sq: Double = 0.0
        var sumCr1Sq: Double = 0.0
        var chCnt: Int32 = 0
        var cy2: Int32 = 0
        while cy2 < rh {
            let ro: Int32 = cy2 &* rw
            var cx2: Int32 = 0
            while cx2 < rw {
                let p0: Int32 = rawPx[ro &+ cx2]
                let r0: Int32 = rTab[((p0 &>> 16) & 255)]
                let g0: Int32 = ((p0 &>> 8) & 255)
                let b0: Int32 = bTab[(p0 & 255)]
                let pt: Int32 = RawHq.tone(p: ((0xFF &<< 24) | (r0 &<< 16) | (g0 &<< 8) | b0), lut: lut)
                let rt: Int32 = ((pt &>> 16) & 255)
                let gt: Int32 = ((pt &>> 8) & 255)
                let bt: Int32 = (pt & 255)
                let yt: Float = 0.299 * i2f(rt) + 0.587 * i2f(gt) + 0.114 * i2f(bt)
                let p1: Int32 = refPx[ro &+ cx2]
                let r1: Int32 = ((p1 &>> 16) & 255)
                let g1: Int32 = ((p1 &>> 8) & 255)
                let b1: Int32 = (p1 & 255)
                let y1: Float = 0.299 * i2f(r1) + 0.587 * i2f(g1) + 0.114 * i2f(b1)
                if (yt >= 24.0 && yt <= 225.0) && (y1 >= 24.0 && y1 <= 225.0) {
                    let cb0: Double = f2d(i2f(bt) - yt)
                    let cr0: Double = f2d(i2f(rt) - yt)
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
                cx2 &+= 2
            }
            cy2 &+= 2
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
                let g: Float = d2f(stdCb1 / stdCb0).coerceIn(0.82, 1.45)
                cbGain = 1.0 + (g - 1.0) * 0.90
            }
            if stdCr0 > 2.0 {
                let g: Float = d2f(stdCr1 / stdCr0).coerceIn(0.82, 1.45)
                crGain = 1.0 + (g - 1.0) * 0.90
            }
            cbBias = d2f(mCb1 - mCb0 * f2d(cbGain)).coerceIn(-16.0, 16.0)
            crBias = d2f(mCr1 - mCr0 * f2d(crGain)).coerceIn(-16.0, 16.0)
        }
        let ds: Int32 = 4
        let hw: Int32 = kmax(4, rw / ds)
        let hh: Int32 = kmax(4, rh / ds)
        let rawLo: FloatArray = FloatArray(hw &* hh)
        let refLo: FloatArray = FloatArray(hw &* hh)
        let invA: Float = 1.0 / i2f(ds &* ds)
        for hy in Swift.stride(from: Int32(0), to: hh, by: 1) {
            for hx in Swift.stride(from: Int32(0), to: hw, by: 1) {
                var s0: Float = 0.0
                var s1: Float = 0.0
                for dy in Swift.stride(from: Int32(0), to: ds, by: 1) {
                    let ro: Int32 = (hy &* ds &+ dy) &* rw &+ hx &* ds
                    for dx in Swift.stride(from: Int32(0), to: ds, by: 1) {
                        let p0: Int32 = rawPx[ro &+ dx]
                        let r0: Int32 = rTab[((p0 &>> 16) & 255)]
                        let g0: Int32 = ((p0 &>> 8) & 255)
                        let b0: Int32 = bTab[(p0 & 255)]
                        let y0: Float = i2f(299 &* r0 &+ 587 &* g0 &+ 114 &* b0) * 0.001
                        let yi: Int32 = y0.toInt().coerceIn(0, 254)
                        let fr: Float = y0 - i2f(yi)
                        s0 += lut[yi] * (1.0 - fr) + lut[yi &+ 1] * fr
                        s1 += RawHq.lumaOf(refPx[ro &+ dx]).toFloat()
                    }
                }
                rawLo[hy &* hw &+ hx] = s0 * invA
                refLo[hy &* hw &+ hx] = s1 * invA
            }
        }
        let rawIll: FloatArray = RawHq.bilateralGuided(RawHq.bilateralGuided(rawLo, rawLo, hw, hh, 34.0), rawLo, hw, hh, 34.0)
        let refIll: FloatArray = RawHq.bilateralGuided(RawHq.bilateralGuided(refLo, rawLo, hw, hh, 34.0), rawLo, hw, hh, 34.0)
        let rawGain: FloatArray = FloatArray(hw &* hh, { (i: Int32) -> Float in
            let ratio: Float = ((refIll[i] + 12.0) / (rawIll[i] + 12.0)).coerceIn(0.66, 1.42)
            let shAnchor: Float = ((rawIll[i] - 12.0) / 22.0).coerceIn(0.0, 1.0)
            let hiExcess: Float = ((rawIll[i] - 185.0) / 70.0).coerceIn(0.0, 1.0)
            let spotPull: Float = 1.0 - 0.14 * hiExcess * hiExcess
            return (1.0 + (ratio - 1.0) * 0.72 * shAnchor) * spotPull
        })
        let hdrGain: FloatArray = RawHq.bilateralGuided(rawGain, rawIll, hw, hh, 30.0)
        return RawHq.RefCalib(wbR: wbR, wbB: wbB, lut: lut, cbGain: cbGain, crGain: crGain, cbBias: cbBias, crBias: crBias, hdrGain: hdrGain, hdrW: hw, hdrH: hh)
    }

    static func renderFrameToCompact(_ f: File, _ input: RawHq.Input, _ x0: Int32, _ y0: Int32, _ cw: Int32, _ ch: Int32, _ calib: RawHq.RefCalib) throws -> MultiFrame.Compact {
        let m: RawHq.Meta = input.meta
        let rw: Int32 = input.w
        let rh: Int32 = input.h
        let ccw: Int32 = (cw &+ 1) / 2
        let cch: Int32 = (ch &+ 1) / 2
        let yb: ByteArray = ByteArray(cw &* ch)
        let cbp: ByteArray = ByteArray(ccw &* cch)
        let crp: ByteArray = ByteArray(ccw &* cch)
        let raf: RandomAccessFile = try RandomAccessFile(f, "r")
        do {
            defer {
                do {
                    raf.close()
                } catch {
                }
            }
            do {
                let bb: RandomAccessFile = raf
                let sbMaster: ShortBuffer = raf.shorts()
                let colorAt: IntArray = RawHq.COLOR_AT[m.cfa]
                let inv: FloatArray = FloatArray(4, { (i: Int32) -> Float in
                    return 1.0 / kmax(1.0, i2f(m.white) - m.black[i])
                })
                let maxGain: Float = kmax(kmax(m.gains[0], m.gains[1]), kmax(m.gains[2], m.gains[3])).coerceAtLeast(1.0)
                let shade: KArray<FloatArray>? = m.shade
                let cols: Int32 = m.shadeCols
                let rows: Int32 = m.shadeRows
                let cx0: IntArray = IntArray((shade != nil ? rw : 0))
                let cfx: FloatArray = FloatArray((shade != nil ? rw : 0))
                if shade != nil {
                    for x in Swift.stride(from: Int32(0), to: rw, by: 1) {
                        let gx: Float = (i2f(x) + 0.5) / i2f(rw) * i2f(cols &- 1)
                        let c0: Int32 = gx.toInt().coerceIn(0, cols &- 2)
                        cx0[x] = c0
                        cfx[x] = (gx - i2f(c0)).coerceIn(0.0, 1.0)
                    }
                }
                let W: Int32 = cw &+ 2 &* RawHq.HALO
                let maxH: Int32 = RawHq.SH &+ 2 &* RawHq.HALO
                let strips: Int32 = (ch &+ RawHq.SH &- 1) / RawHq.SH
                let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, MultiFrame.coreCap)
                let nextStrip: AtomicInteger = AtomicInteger(0)
                let cc: FloatArray = m.ccm
                let lut: FloatArray = calib.lut
                let wbR: Float = calib.wbR
                let wbB: Float = calib.wbB
                let cbGain: Float = calib.cbGain
                let crGain: Float = calib.crGain
                let cbBias: Float = calib.cbBias
                let crBias: Float = calib.crBias
                let xMin: Int32 = (x0 &- RawHq.HALO).coerceAtLeast(0)
                let xMax: Int32 = (x0 &+ W &- RawHq.HALO).coerceAtMost(rw)
                let spanW: Int32 = kmax(1, xMax &- xMin)
                let gxMap: IntArray = IntArray(W, { (xl: Int32) -> Int32 in
                    return RawHq.mirror(x0 &+ xl &- RawHq.HALO, rw) &- xMin
                })
                let gxAbs: IntArray = IntArray(W, { (xl: Int32) -> Int32 in
                    return RawHq.mirror(x0 &+ xl &- RawHq.HALO, rw)
                })
                IntStream.range(0, cores).parallel().forEach({ (_: Int32) -> Void in
                    let sb: ShortBuffer = sbMaster.duplicate()
                    let rawRow: ShortArray = ShortArray(spanW)
                    let s: FloatArray = FloatArray(W &* maxH)
                    let gP: FloatArray = FloatArray(W &* maxH)
                    let rP: FloatArray = FloatArray(W &* maxH)
                    let bP: FloatArray = FloatArray(W &* maxH)
                    let cbRow0: FloatArray = FloatArray(cw)
                    let crRow0: FloatArray = FloatArray(cw)
                    while true {
                        let si: Int32 = nextStrip.getAndIncrement()
                        if si >= strips {
                            break
                        }
                        let ys: Int32 = si &* RawHq.SH
                        let nrows: Int32 = kmin(RawHq.SH, ch &- ys)
                        let H: Int32 = nrows &+ 2 &* RawHq.HALO
                        for yl in Swift.stride(from: Int32(0), to: H, by: 1) {
                            let gy: Int32 = RawHq.mirror(y0 &+ ys &+ yl &- RawHq.HALO, rh)
                            _ = sb.position(gy &* rw &+ xMin)
                            _ = sb.get(rawRow, 0, spanW)
                            var ry0: Int32 = 0
                            var fy: Float = 0.0
                            if shade != nil {
                                let gyf: Float = (i2f(gy) + 0.5) / i2f(rh) * i2f(rows &- 1)
                                ry0 = gyf.toInt().coerceIn(0, rows &- 2)
                                fy = (gyf - i2f(ry0)).coerceIn(0.0, 1.0)
                            }
                            let rowOff: Int32 = yl &* W
                            let yPar: Int32 = ((yl & 1) &<< 1)
                            for xl in Swift.stride(from: Int32(0), to: W, by: 1) {
                                let pos: Int32 = (yPar | (xl & 1))
                                let col: Int32 = colorAt[pos]
                                let v: Float = i2f(rawRow[gxMap[xl]].toInt() & 0xFFFF) - m.black[pos]
                                var gain: Float = m.gains[col]
                                if shade != nil {
                                    let gx: Int32 = gxAbs[xl]
                                    let shArr: FloatArray = shade![col]
                                    let i0: Int32 = ry0 &* cols &+ cx0[gx]
                                    let a: Float = shArr[i0] * (1.0 - cfx[gx]) + shArr[i0 &+ 1] * cfx[gx]
                                    let b: Float = shArr[i0 &+ cols] * (1.0 - cfx[gx]) + shArr[i0 &+ cols &+ 1] * cfx[gx]
                                    gain *= a * (1.0 - fy) + b * fy
                                }
                                let lin: Float = (v > 0.0 ? v * inv[pos] * gain : 0.0)
                                s[rowOff &+ xl] = (lin > maxGain ? maxGain : lin)
                            }
                        }
                        for y in Swift.stride(from: Int32(2), to: H &- 2, by: 1) {
                            let ro: Int32 = y &* W
                            let yPar: Int32 = ((y & 1) &<< 1)
                            for x in Swift.stride(from: Int32(2), to: W &- 2, by: 1) {
                                let i: Int32 = ro &+ x
                                let col: Int32 = colorAt[(yPar | (x & 1))]
                                if col == 1 || col == 2 {
                                    gP[i] = s[i]
                                    continue
                                }
                                let c0: Float = s[i]
                                let l1: Float = s[i &- 1]
                                let r1: Float = s[i &+ 1]
                                let u1: Float = s[i &- W]
                                let d1: Float = s[i &+ W]
                                let t4: Float = 2.0 * c0 - s[i &- 2] - s[i &+ 2]
                                let gh: Float = (l1 + r1) * 0.5 + (t4) * 0.25
                                let t5: Float = 2.0 * c0 - s[i &- 2 &* W] - s[i &+ 2 &* W]
                                let gv: Float = (u1 + d1) * 0.5 + (t5) * 0.25
                                let dh: Float = kabs(l1 - r1) + kabs(2.0 * c0 - s[i &- 2] - s[i &+ 2])
                                let t6: Float = 2.0 * c0 - s[i &- 2 &* W] - s[i &+ 2 &* W]
                                let dv: Float = kabs(u1 - d1) + kabs(t6)
                                let g: Float = (dh < dv ? gh : (dh > dv ? gv : (gh + gv) * 0.5))
                                gP[i] = (g < 0.0 ? 0.0 : (g > maxGain ? maxGain : g))
                            }
                        }
                        for y in Swift.stride(from: Int32(3), to: H &- 3, by: 1) {
                            let ro: Int32 = y &* W
                            let yPar: Int32 = ((y & 1) &<< 1)
                            for x in Swift.stride(from: Int32(3), to: W &- 3, by: 1) {
                                let i: Int32 = ro &+ x
                                let col: Int32 = colorAt[(yPar | (x & 1))]
                                let g: Float = gP[i]
                                if col == 0 || col == 3 {
                                    let t7: Float = s[i &- W &- 1] - gP[i &- W &- 1]
                                    let t8: Float = s[i &- W &+ 1] - gP[i &- W &+ 1]
                                    let t9: Float = s[i &+ W &- 1] - gP[i &+ W &- 1]
                                    let t10: Float = s[i &+ W &+ 1] - gP[i &+ W &+ 1]
                                    let d: Float = ((t7) + (t8) + (t9) + (t10)) * 0.25
                                    if col == 0 {
                                        rP[i] = s[i]
                                        bP[i] = g + d
                                    } else {
                                        bP[i] = s[i]
                                        rP[i] = g + d
                                    }
                                } else if col == 1 {
                                    let t11: Float = (s[i &- 1] - gP[i &- 1]) + (s[i &+ 1] - gP[i &+ 1])
                                    rP[i] = g + (t11) * 0.5
                                    let t12: Float = (s[i &- W] - gP[i &- W]) + (s[i &+ W] - gP[i &+ W])
                                    bP[i] = g + (t12) * 0.5
                                } else {
                                    let t13: Float = (s[i &- 1] - gP[i &- 1]) + (s[i &+ 1] - gP[i &+ 1])
                                    bP[i] = g + (t13) * 0.5
                                    let t14: Float = (s[i &- W] - gP[i &- W]) + (s[i &+ W] - gP[i &+ W])
                                    rP[i] = g + (t14) * 0.5
                                }
                            }
                        }
                        for rowIdx in Swift.stride(from: Int32(0), to: nrows, by: 1) {
                            let y: Int32 = RawHq.HALO &+ rowIdx
                            let ro: Int32 = y &* W
                            let outYRow: Int32 = (ys &+ rowIdx) &* cw
                            let isOddRow: Bool = (rowIdx & 1) == 1
                            let cyOut: Int32 = ((ys &+ rowIdx) &>> 1)
                            let cRowOff: Int32 = cyOut &* ccw
                            for ox in Swift.stride(from: Int32(0), to: cw, by: 1) {
                                let i: Int32 = ro &+ RawHq.HALO &+ ox
                                var r: Float = rP[i]
                                var g: Float = gP[i]
                                var b: Float = bP[i]
                                if r < 0.0 {
                                    r = 0.0
                                }
                                if g < 0.0 {
                                    g = 0.0
                                }
                                if b < 0.0 {
                                    b = 0.0
                                }
                                let mx: Float = kmax(r, kmax(g, b))
                                if mx > 0.82 {
                                    let over: Float = mx - 0.82
                                    let tgt: Float = 0.82 + 0.18 * (over / (over + 0.18))
                                    let sc: Float = tgt / mx
                                    r *= sc
                                    g *= sc
                                    b *= sc
                                    if mx > 0.95 {
                                        let t: Float = ((mx - 0.95) / 0.55).coerceIn(0.0, 1.0)
                                        let desat: Float = t * t * (3.0 - 2.0 * t)
                                        r += (tgt - r) * desat
                                        g += (tgt - g) * desat
                                        b += (tgt - b) * desat
                                    }
                                }
                                let lr: Float = (cc[0] * r + cc[1] * g + cc[2] * b) * wbR
                                let lg: Float = cc[3] * r + cc[4] * g + cc[5] * b
                                let lb: Float = (cc[6] * r + cc[7] * g + cc[8] * b) * wbB
                                let r8: Float = RawHq.OETF[f2i((lr < 0.0 ? 0.0 : (lr > 1.0 ? 1.0 : lr)) * 4095.0)]
                                let g8: Float = RawHq.OETF[f2i((lg < 0.0 ? 0.0 : (lg > 1.0 ? 1.0 : lg)) * 4095.0)]
                                let b8: Float = RawHq.OETF[f2i((lb < 0.0 ? 0.0 : (lb > 1.0 ? 1.0 : lb)) * 4095.0)]
                                let yv: Float = 0.299 * r8 + 0.587 * g8 + 0.114 * b8
                                let yo: Float
                                let cb: Float
                                let cr: Float
                                if yv < 0.5 {
                                    yo = yv
                                    cb = b8 - yv
                                    cr = r8 - yv
                                } else {
                                    let yi: Int32 = yv.toInt().coerceIn(0, 254)
                                    let fr: Float = yv - i2f(yi)
                                    yo = (lut[yi] * (1.0 - fr) + lut[yi &+ 1] * fr).coerceIn(0.0, 255.0)
                                    let k: Float = (yo / yv).coerceIn(0.45, 2.25)
                                    let kChr: Float = (1.0 + (k - 1.0) * 0.75).coerceIn(0.65, 1.65)
                                    let hiDesat: Float = 1.0 - ((yo - 234.0) / 21.0).coerceIn(0.0, 1.0) * 0.55
                                    let cMul: Float = kChr * hiDesat
                                    let biasW: Float = ((yo - 10.0) / 24.0).coerceIn(0.0, 1.0) * (1.0 - ((yo - 220.0) / 35.0).coerceIn(0.0, 1.0))
                                    cb = (b8 - yv) * cMul * cbGain + cbBias * biasW
                                    cr = (r8 - yv) * cMul * crGain + crBias * biasW
                                }
                                yb[outYRow &+ ox] = f2i(yo + 0.5).coerceIn(0, 255).toByte()
                                if !isOddRow {
                                    cbRow0[ox] = cb
                                    crRow0[ox] = cr
                                } else {
                                    let cxIdx: Int32 = (ox &>> 1)
                                    if (ox & 1) == 0 {
                                        cbRow0[ox] = cbRow0[ox] + cb
                                        crRow0[ox] = crRow0[ox] + cr
                                        if ox == cw &- 1 {
                                            cbp[cRowOff &+ cxIdx] = f2i(cbRow0[ox] * 0.25 + 128.5).coerceIn(0, 255).toByte()
                                            crp[cRowOff &+ cxIdx] = f2i(crRow0[ox] * 0.25 + 128.5).coerceIn(0, 255).toByte()
                                        }
                                    } else {
                                        let sb2: Float = cbRow0[ox &- 1] + cbRow0[ox] + cb
                                        let sr2: Float = crRow0[ox &- 1] + crRow0[ox] + cr
                                        cbp[cRowOff &+ cxIdx] = f2i(sb2 * 0.125 + 128.5).coerceIn(0, 255).toByte()
                                        crp[cRowOff &+ cxIdx] = f2i(sr2 * 0.125 + 128.5).coerceIn(0, 255).toByte()
                                    }
                                }
                            }
                            if !isOddRow && rowIdx == nrows &- 1 && (ys &+ rowIdx) == ch &- 1 {
                                for cxIdx in Swift.stride(from: Int32(0), to: ccw, by: 1) {
                                    let x2: Int32 = (cxIdx &<< 1)
                                    let sb2: Float = (x2 &+ 1 < cw ? (cbRow0[x2] + cbRow0[x2 &+ 1]) * 0.5 : cbRow0[x2])
                                    let sr2: Float = (x2 &+ 1 < cw ? (crRow0[x2] + crRow0[x2 &+ 1]) * 0.5 : crRow0[x2])
                                    cbp[cRowOff &+ cxIdx] = f2i(sb2 * 0.5 + 128.5).coerceIn(0, 255).toByte()
                                    crp[cRowOff &+ cxIdx] = f2i(sr2 * 0.5 + 128.5).coerceIn(0, 255).toByte()
                                }
                            }
                        }
                    }
                })
            }
        }
        return MultiFrame.Compact(y: yb, cb: cbp, cr: crp, cw: ccw)
    }

    static func renderFrame(_ f: File, _ input: RawHq.Input, _ x0: Int32, _ y0: Int32, _ cw: Int32, _ ch: Int32, _ calib: RawHq.RefCalib?) throws -> Bitmap {
        let m: RawHq.Meta = input.meta
        let rw: Int32 = input.w
        let rh: Int32 = input.h
        let raf: RandomAccessFile = try RandomAccessFile(f, "r")
        let out: Bitmap = Bitmap.createBitmap(cw, ch, Bitmap.Config.ARGB_8888)
        do {
            defer {
                do {
                    raf.close()
                } catch {
                }
            }
            do {
                let bb: RandomAccessFile = raf
                let sbMaster: ShortBuffer = raf.shorts()
                let colorAt: IntArray = RawHq.COLOR_AT[m.cfa]
                let inv: FloatArray = FloatArray(4, { (i: Int32) -> Float in
                    return 1.0 / kmax(1.0, i2f(m.white) - m.black[i])
                })
                let maxGain: Float = kmax(kmax(m.gains[0], m.gains[1]), kmax(m.gains[2], m.gains[3])).coerceAtLeast(1.0)
                let shade: KArray<FloatArray>? = m.shade
                let cols: Int32 = m.shadeCols
                let rows: Int32 = m.shadeRows
                let cx0: IntArray = IntArray((shade != nil ? rw : 0))
                let cfx: FloatArray = FloatArray((shade != nil ? rw : 0))
                if shade != nil {
                    for x in Swift.stride(from: Int32(0), to: rw, by: 1) {
                        let gx: Float = (i2f(x) + 0.5) / i2f(rw) * i2f(cols &- 1)
                        let c0: Int32 = gx.toInt().coerceIn(0, cols &- 2)
                        cx0[x] = c0
                        cfx[x] = (gx - i2f(c0)).coerceIn(0.0, 1.0)
                    }
                }
                let W: Int32 = cw &+ 2 &* RawHq.HALO
                let maxH: Int32 = RawHq.SH &+ 2 &* RawHq.HALO
                let strips: Int32 = (ch &+ RawHq.SH &- 1) / RawHq.SH
                let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, MultiFrame.coreCap)
                let nextStrip: AtomicInteger = AtomicInteger(0)
                let cc: FloatArray = m.ccm
                let wbR: Float = (calib?.wbR ?? 1.0)
                let wbB: Float = (calib?.wbB ?? 1.0)
                let xMin: Int32 = (x0 &- RawHq.HALO).coerceAtLeast(0)
                let xMax: Int32 = (x0 &+ W &- RawHq.HALO).coerceAtMost(rw)
                let spanW: Int32 = kmax(1, xMax &- xMin)
                let gxMap: IntArray = IntArray(W, { (xl: Int32) -> Int32 in
                    return RawHq.mirror(x0 &+ xl &- RawHq.HALO, rw) &- xMin
                })
                let gxAbs: IntArray = IntArray(W, { (xl: Int32) -> Int32 in
                    return RawHq.mirror(x0 &+ xl &- RawHq.HALO, rw)
                })
                IntStream.range(0, cores).parallel().forEach({ (_: Int32) -> Void in
                    let sb: ShortBuffer = sbMaster.duplicate()
                    let rawRow: ShortArray = ShortArray(spanW)
                    let s: FloatArray = FloatArray(W &* maxH)
                    let gP: FloatArray = FloatArray(W &* maxH)
                    let rP: FloatArray = FloatArray(W &* maxH)
                    let bP: FloatArray = FloatArray(W &* maxH)
                    let px: IntArray = IntArray(cw &* RawHq.SH)
                    while true {
                        let si: Int32 = nextStrip.getAndIncrement()
                        if si >= strips {
                            break
                        }
                        let ys: Int32 = si &* RawHq.SH
                        let nrows: Int32 = kmin(RawHq.SH, ch &- ys)
                        let H: Int32 = nrows &+ 2 &* RawHq.HALO
                        for yl in Swift.stride(from: Int32(0), to: H, by: 1) {
                            let gy: Int32 = RawHq.mirror(y0 &+ ys &+ yl &- RawHq.HALO, rh)
                            _ = sb.position(gy &* rw &+ xMin)
                            _ = sb.get(rawRow, 0, spanW)
                            var ry0: Int32 = 0
                            var fy: Float = 0.0
                            if shade != nil {
                                let gyf: Float = (i2f(gy) + 0.5) / i2f(rh) * i2f(rows &- 1)
                                ry0 = gyf.toInt().coerceIn(0, rows &- 2)
                                fy = (gyf - i2f(ry0)).coerceIn(0.0, 1.0)
                            }
                            let rowOff: Int32 = yl &* W
                            let yPar: Int32 = ((yl & 1) &<< 1)
                            for xl in Swift.stride(from: Int32(0), to: W, by: 1) {
                                let pos: Int32 = (yPar | (xl & 1))
                                let col: Int32 = colorAt[pos]
                                let v: Float = i2f(rawRow[gxMap[xl]].toInt() & 0xFFFF) - m.black[pos]
                                var gain: Float = m.gains[col]
                                if shade != nil {
                                    let gx: Int32 = gxAbs[xl]
                                    let shArr: FloatArray = shade![col]
                                    let i0: Int32 = ry0 &* cols &+ cx0[gx]
                                    let a: Float = shArr[i0] * (1.0 - cfx[gx]) + shArr[i0 &+ 1] * cfx[gx]
                                    let b: Float = shArr[i0 &+ cols] * (1.0 - cfx[gx]) + shArr[i0 &+ cols &+ 1] * cfx[gx]
                                    gain *= a * (1.0 - fy) + b * fy
                                }
                                let lin: Float = (v > 0.0 ? v * inv[pos] * gain : 0.0)
                                s[rowOff &+ xl] = (lin > maxGain ? maxGain : lin)
                            }
                        }
                        for y in Swift.stride(from: Int32(2), to: H &- 2, by: 1) {
                            for x in Swift.stride(from: Int32(2), to: W &- 2, by: 1) {
                                let i: Int32 = y &* W &+ x
                                let col: Int32 = colorAt[(((y & 1) &<< 1) | (x & 1))]
                                if col == 1 || col == 2 {
                                    gP[i] = s[i]
                                    continue
                                }
                                let c0: Float = s[i]
                                let l1: Float = s[i &- 1]
                                let r1: Float = s[i &+ 1]
                                let u1: Float = s[i &- W]
                                let d1: Float = s[i &+ W]
                                let t15: Float = 2.0 * c0 - s[i &- 2] - s[i &+ 2]
                                let gh: Float = (l1 + r1) * 0.5 + (t15) * 0.25
                                let t16: Float = 2.0 * c0 - s[i &- 2 &* W] - s[i &+ 2 &* W]
                                let gv: Float = (u1 + d1) * 0.5 + (t16) * 0.25
                                let dh: Float = kabs(l1 - r1) + kabs(2.0 * c0 - s[i &- 2] - s[i &+ 2])
                                let t17: Float = 2.0 * c0 - s[i &- 2 &* W] - s[i &+ 2 &* W]
                                let dv: Float = kabs(u1 - d1) + kabs(t17)
                                let g: Float = (dh < dv ? gh : (dh > dv ? gv : (gh + gv) * 0.5))
                                gP[i] = (g < 0.0 ? 0.0 : (g > maxGain ? maxGain : g))
                            }
                        }
                        for y in Swift.stride(from: Int32(3), to: H &- 3, by: 1) {
                            for x in Swift.stride(from: Int32(3), to: W &- 3, by: 1) {
                                let i: Int32 = y &* W &+ x
                                let col: Int32 = colorAt[(((y & 1) &<< 1) | (x & 1))]
                                let g: Float = gP[i]
                                if col == 0 || col == 3 {
                                    let t18: Float = s[i &- W &- 1] - gP[i &- W &- 1]
                                    let t19: Float = s[i &- W &+ 1] - gP[i &- W &+ 1]
                                    let t20: Float = s[i &+ W &- 1] - gP[i &+ W &- 1]
                                    let t21: Float = s[i &+ W &+ 1] - gP[i &+ W &+ 1]
                                    let d: Float = ((t18) + (t19) + (t20) + (t21)) * 0.25
                                    if col == 0 {
                                        rP[i] = s[i]
                                        bP[i] = g + d
                                    } else {
                                        bP[i] = s[i]
                                        rP[i] = g + d
                                    }
                                } else if col == 1 {
                                    let t22: Float = (s[i &- 1] - gP[i &- 1]) + (s[i &+ 1] - gP[i &+ 1])
                                    rP[i] = g + (t22) * 0.5
                                    let t23: Float = (s[i &- W] - gP[i &- W]) + (s[i &+ W] - gP[i &+ W])
                                    bP[i] = g + (t23) * 0.5
                                } else {
                                    let t24: Float = (s[i &- 1] - gP[i &- 1]) + (s[i &+ 1] - gP[i &+ 1])
                                    bP[i] = g + (t24) * 0.5
                                    let t25: Float = (s[i &- W] - gP[i &- W]) + (s[i &+ W] - gP[i &+ W])
                                    rP[i] = g + (t25) * 0.5
                                }
                            }
                        }
                        for y in Swift.stride(from: RawHq.HALO, to: H &- RawHq.HALO, by: 1) {
                            for x in Swift.stride(from: RawHq.HALO, to: W &- RawHq.HALO, by: 1) {
                                let i: Int32 = y &* W &+ x
                                var r: Float = rP[i]
                                var g: Float = gP[i]
                                var b: Float = bP[i]
                                if r < 0.0 {
                                    r = 0.0
                                }
                                if g < 0.0 {
                                    g = 0.0
                                }
                                if b < 0.0 {
                                    b = 0.0
                                }
                                let mx: Float = kmax(r, kmax(g, b))
                                if mx > 0.82 {
                                    let over: Float = mx - 0.82
                                    let tgt: Float = 0.82 + 0.18 * (over / (over + 0.18))
                                    let sc: Float = tgt / mx
                                    r *= sc
                                    g *= sc
                                    b *= sc
                                    if mx > 0.95 {
                                        let t: Float = ((mx - 0.95) / 0.55).coerceIn(0.0, 1.0)
                                        let desat: Float = t * t * (3.0 - 2.0 * t)
                                        r += (tgt - r) * desat
                                        g += (tgt - g) * desat
                                        b += (tgt - b) * desat
                                    }
                                }
                                let lr: Float = (cc[0] * r + cc[1] * g + cc[2] * b) * wbR
                                let lg: Float = cc[3] * r + cc[4] * g + cc[5] * b
                                let lb: Float = (cc[6] * r + cc[7] * g + cc[8] * b) * wbB
                                let r8: Int32 = f2i(RawHq.OETF[f2i((lr < 0.0 ? 0.0 : (lr > 1.0 ? 1.0 : lr)) * 4095.0)] + 0.5)
                                let g8: Int32 = f2i(RawHq.OETF[f2i((lg < 0.0 ? 0.0 : (lg > 1.0 ? 1.0 : lg)) * 4095.0)] + 0.5)
                                let b8: Int32 = f2i(RawHq.OETF[f2i((lb < 0.0 ? 0.0 : (lb > 1.0 ? 1.0 : lb)) * 4095.0)] + 0.5)
                                var p: Int32 = ((0xFF &<< 24) | (r8.coerceIn(0, 255) &<< 16) | (g8.coerceIn(0, 255) &<< 8) | b8.coerceIn(0, 255))
                                if calib != nil {
                                    p = RawHq.tone(p: p, lut: calib!.lut, cbGain: calib!.cbGain, crGain: calib!.crGain, cbBias: calib!.cbBias, crBias: calib!.crBias)
                                }
                                px[(y &- RawHq.HALO) &* cw &+ (x &- RawHq.HALO)] = p
                            }
                        }
                        do {
                            let m26 = Monitor(out); m26.enter(); defer { m26.leave() }
                            out.setPixels(px, 0, cw, 0, ys, cw, nrows)
                        }
                    }
                })
            }
        }
        return out
    }

    static func cropAndRefBmp(_ input: RawHq.Input, _ jpeg: File, _ bw: Int32, _ bh: Int32, _ region: Rect) throws -> KPair<IntArray, Bitmap> {
        let sx: Float = input.w.toFloat() / i2f(bw)
        let sy: Float = input.h.toFloat() / i2f(bh)
        if kabs(sx - sy) > 0.03 * sx {
            throw LunaError(tr("khung RAW lệch tỉ lệ so với JPEG"))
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
            throw LunaError(tr("vùng cắt RAW quá nhỏ"))
        }
        let dec: BitmapRegionDecoder = try BitmapRegionDecoder.newInstance(jpeg.absolutePath, false)
        let o: BitmapFactory.Options = ({ (this_: BitmapFactory.Options) -> BitmapFactory.Options in
            this_.inSampleSize = 4
            this_.inPreferredConfig = Bitmap.Config.ARGB_8888
            return this_
        })(BitmapFactory.Options())
        guard let refBmp = dec.decodeRegion(region, o) else {
            throw LunaError(tr("không giải mã được JPEG chuẩn"))
        }
        dec.recycle()
        return KPair(IntArray([x0, y0, cw, ch]), refBmp)
    }

    static func renderCompacts(_ input: RawHq.Input, _ jpeg: File, _ bw: Int32, _ bh: Int32, _ region: Rect, _ progress: ((Int32) -> Void)?) throws -> RawHq.RenderedCompacts {
        let d27: KPair<IntArray, Bitmap> = try RawHq.cropAndRefBmp(input, jpeg, bw, bh, region)
        let box: IntArray = d27.first
        let refBmp: Bitmap = d27.second
        let x0: Int32 = box[0]
        let y0: Int32 = box[1]
        let cw: Int32 = box[2]
        let ch: Int32 = box[3]
        let frames: KList<MultiFrame.Compact> = KList<MultiFrame.Compact>(input.files.size)
        let n: Int32 = input.files.size
        let calib: RawHq.RefCalib
        do {
            defer {
                refBmp.recycle()
            }
            do {
                calib = try RawHq.calibrateFromRaw0(input.files[0], input, x0, y0, cw, ch, refBmp)
                for d_ in input.files.withIndex() {
                    let k = d_.first
                    let f = d_.second
                    _ = try frames.add(RawHq.renderFrameToCompact(f, input, x0, y0, cw, ch, calib))
                    progress?(100 &* (k &+ 1) / n)
                }
            }
        }
        return RawHq.RenderedCompacts(frames: frames, w: cw, h: ch, hdrGain: calib.hdrGain, hdrW: calib.hdrW, hdrH: calib.hdrH)
    }

    static let MID_JPEG_Q: Int32 = 96
}

