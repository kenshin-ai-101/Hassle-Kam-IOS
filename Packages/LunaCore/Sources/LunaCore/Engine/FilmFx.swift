// 由参考项目 FilmFx.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

enum FilmFx {
    final class Glow {
        let w: Int32
        let h: Int32
        let r: FloatArray
        let g: FloatArray
        let b: FloatArray
        init(w: Int32, h: Int32, r: FloatArray, g: FloatArray, b: FloatArray) {
            self.w = w
            self.h = h
            self.r = r
            self.g = g
            self.b = b
        }
    }

    static func needed(_ f: XpanFilter) -> Bool {
        return f.halo > 0.01 || f.grain > 0.01
    }

    static func apply(_ src: Bitmap, _ f: XpanFilter) -> Bitmap {
        if !FilmFx.needed(f) {
            return src
        }
        do {
            let bmp: Bitmap = (src.isMutable && src.config == Bitmap.Config.ARGB_8888 ? src : ({ (it: Bitmap) -> Bitmap in
                src.recycle()
                return it
            })(src.copy(Bitmap.Config.ARGB_8888, true)))
            let w: Int32 = bmp.width
            let h: Int32 = bmp.height
            let glow: FilmFx.Glow? = (f.halo > 0.01 ? FilmFx.buildGlow(bmp, f) : nil)
            let grainAmp: Float = f.grain * 13.0
            let gs: Float = kmax(1.4, i2f(w) / 2600.0)
            let band: Int32 = 128
            let bands: Int32 = (h &+ band &- 1) / band
            let lock: AnyObject = NSObject()
            let gx0: IntArray = IntArray(w)
            let gx1: IntArray = IntArray(w)
            let gxf: FloatArray = FloatArray(w)
            if glow != nil {
                let sx: Float = glow!.w.toFloat() / i2f(w)
                for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                    let fx: Float = ((i2f(x) + 0.5) * sx - 0.5).coerceIn(0.0, i2f(glow!.w) - 1.0)
                    let i0: Int32 = fx.toInt()
                    gx0[x] = i0
                    gx1[x] = kmin(i0 &+ 1, glow!.w &- 1)
                    gxf[x] = fx - i2f(i0)
                }
            }
            IntStream.range(0, bands).parallel().forEach({ (bi: Int32) -> Void in
                let y0: Int32 = bi &* band
                let rows: Int32 = kmin(band, h &- y0)
                let buf: IntArray = IntArray(w &* rows)
                do {
                    let m1 = Monitor(lock); m1.enter(); defer { m1.leave() }
                    bmp.getPixels(buf, 0, w, 0, y0, w, rows)
                }
                for ry in Swift.stride(from: Int32(0), to: rows, by: 1) {
                    let y: Int32 = y0 &+ ry
                    var gy0: Int32 = 0
                    var gy1: Int32 = 0
                    var gyf: Float = 0.0
                    if glow != nil {
                        let fy: Float = ((i2f(y) + 0.5) * i2f(glow!.h) / i2f(h) - 0.5).coerceIn(0.0, i2f(glow!.h) - 1.0)
                        gy0 = fy.toInt()
                        gy1 = kmin(gy0 &+ 1, glow!.h &- 1)
                        gyf = fy - i2f(gy0)
                    }
                    let gcy: Float = i2f(y) / gs
                    let iy: Int32 = gcy.toInt()
                    let fy2: Float = gcy - i2f(iy)
                    let sy: Float = fy2 * fy2 * (3.0 - 2.0 * fy2)
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let i: Int32 = ry &* w &+ x
                        let p: Int32 = buf[i]
                        var r: Int32 = ((p &>> 16) & 255)
                        var g: Int32 = ((p &>> 8) & 255)
                        var b: Int32 = (p & 255)
                        if glow != nil {
                            let a0: Int32 = gy0 &* glow!.w &+ gx0[x]
                            let a1: Int32 = gy0 &* glow!.w &+ gx1[x]
                            let b0: Int32 = gy1 &* glow!.w &+ gx0[x]
                            let b1: Int32 = gy1 &* glow!.w &+ gx1[x]
                            let fx: Float = gxf[x]
                            let gr: Float = FilmFx.bil(glow!.r, a0, a1, b0, b1, fx, gyf)
                            let gg: Float = FilmFx.bil(glow!.g, a0, a1, b0, b1, fx, gyf)
                            let gb: Float = FilmFx.bil(glow!.b, a0, a1, b0, b1, fx, gyf)
                            r &+= f2i(gr * i2f(255 &- r) / 255.0)
                            g &+= f2i(gg * i2f(255 &- g) / 255.0)
                            b &+= f2i(gb * i2f(255 &- b) / 255.0)
                        }
                        if grainAmp > 0.0 {
                            let gcx: Float = i2f(x) / gs
                            let ix: Int32 = gcx.toInt()
                            let fx2: Float = gcx - i2f(ix)
                            let sx2: Float = fx2 * fx2 * (3.0 - 2.0 * fx2)
                            let n0: Float = FilmFx.hash(ix, iy) + (FilmFx.hash(ix &+ 1, iy) - FilmFx.hash(ix, iy)) * sx2
                            let n1: Float = FilmFx.hash(ix, iy &+ 1) + (FilmFx.hash(ix &+ 1, iy &+ 1) - FilmFx.hash(ix, iy &+ 1)) * sx2
                            let nz: Float = n0 + (n1 - n0) * sy
                            let l: Int32 = ((r &* 54 &+ g &* 183 &+ b &* 19) &>> 8)
                            let t: Float = i2f(l) / 255.0
                            let wgt: Float = 0.35 + 0.65 * (1.0 - kabs(2.0 * t - 1.0))
                            let d: Int32 = f2i(nz * grainAmp * wgt)
                            r &+= d
                            g &+= d
                            b &+= d
                        }
                        r = (r < 0 ? 0 : (r > 255 ? 255 : r))
                        g = (g < 0 ? 0 : (g > 255 ? 255 : g))
                        b = (b < 0 ? 0 : (b > 255 ? 255 : b))
                        buf[i] = ((p & -16777216) | (r &<< 16) | (g &<< 8) | b)
                    }
                }
                do {
                    let m2 = Monitor(lock); m2.enter(); defer { m2.leave() }
                    bmp.setPixels(buf, 0, w, 0, y0, w, rows)
                }
            })
            return bmp
        } catch {
            return src
        }
    }

    static func bil(_ a: FloatArray, _ a0: Int32, _ a1: Int32, _ b0: Int32, _ b1: Int32, _ fx: Float, _ fy: Float) -> Float {
        let t: Float = a[a0] + (a[a1] - a[a0]) * fx
        let u: Float = a[b0] + (a[b1] - a[b0]) * fx
        return t + (u - t) * fy
    }

    static func hash(_ x: Int32, _ y: Int32) -> Float {
        var h: Int32 = x &* 374761393 &+ y &* 668265263 &+ 0x2545F491
        h = (h ^ (ushr(h, 13))) &* 1274126177
        h = (h ^ (ushr(h, 16)))
        return (i2f(h & 0xFFFF) / 32767.5) - 1.0
    }

    static func smooth(_ a: Float, _ b: Float, _ x: Float) -> Float {
        let t: Float = ((x - a) / (b - a)).coerceIn(0.0, 1.0)
        return t * t * (3.0 - 2.0 * t)
    }

    static func buildGlow(_ bmp: Bitmap, _ f: XpanFilter) -> FilmFx.Glow {
        let div: Int32 = kmax(1, kmax(bmp.width, bmp.height) / 720)
        let sw: Int32 = kmax(8, bmp.width / div)
        let sh: Int32 = kmax(8, bmp.height / div)
        let small: Bitmap = Bitmap.createScaledBitmap(bmp, sw, sh, true)
        let px: IntArray = IntArray(sw &* sh)
        small.getPixels(px, 0, sw, 0, 0, sw, sh)
        if small !== bmp {
            small.recycle()
        }
        let n: Int32 = sw &* sh
        let amp: FloatArray = FloatArray(n)
        for i in Swift.stride(from: Int32(0), to: n, by: 1) {
            let p: Int32 = px[i]
            let r: Int32 = ((p &>> 16) & 255)
            let g: Int32 = ((p &>> 8) & 255)
            let b: Int32 = (p & 255)
            let l: Float = (0.299 * i2f(r) + 0.587 * i2f(g) + 0.114 * i2f(b)) / 255.0
            let cMax: Float = i2f(kmax(r, kmax(g, b))) / 255.0
            amp[i] = FilmFx.smooth(0.86, 0.99, l) * FilmFx.smooth(0.88, 0.995, cMax) * (0.35 + 0.65 * l)
        }
        let near: FloatArray = amp.copyOf()
        let far: FloatArray = amp.copyOf()
        let r1: Int32 = kmax(2, f2i(i2f(sw) * 0.010))
        let r2: Int32 = r1 &* 3
        for _ in Swift.stride(from: Int32(0), to: 3, by: 1) {
            FilmFx.box(near, sw, sh, r1)
        }
        for _ in Swift.stride(from: Int32(0), to: 3, by: 1) {
            FilmFx.box(far, sw, sh, r2)
        }
        let k: Float = f.halo * 255.0
        let gr: FloatArray = FloatArray(n)
        let gg: FloatArray = FloatArray(n)
        let gb: FloatArray = FloatArray(n)
        for i in Swift.stride(from: Int32(0), to: n, by: 1) {
            let v: Float = (near[i] * 0.62 + far[i] * 0.55) * k
            gr[i] = (v * f.haloR).coerceAtMost(255.0)
            gg[i] = (v * f.haloG).coerceAtMost(255.0)
            gb[i] = (v * f.haloB).coerceAtMost(255.0)
        }
        return FilmFx.Glow(w: sw, h: sh, r: gr, g: gg, b: gb)
    }

    static func box(_ a: FloatArray, _ w: Int32, _ h: Int32, _ r: Int32) {
        let tmp: FloatArray = FloatArray(a.size)
        let inv: Float = 1.0 / i2f(2 &* r &+ 1)
        for y in Swift.stride(from: Int32(0), to: h, by: 1) {
            let row: Int32 = y &* w
            var s: Float = 0.0
            for k in Swift.stride(from: (0 &- r), through: r, by: 1) {
                s += a[row &+ k.coerceIn(0, w &- 1)]
            }
            for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                tmp[row &+ x] = s * inv
                let t3: Float = a[row &+ (x &+ r &+ 1).coerceIn(0, w &- 1)] - a[row &+ (x &- r).coerceIn(0, w &- 1)]
                s += t3
            }
        }
        for x in Swift.stride(from: Int32(0), to: w, by: 1) {
            var s: Float = 0.0
            for k in Swift.stride(from: (0 &- r), through: r, by: 1) {
                s += tmp[k.coerceIn(0, h &- 1) &* w &+ x]
            }
            for y in Swift.stride(from: Int32(0), to: h, by: 1) {
                a[y &* w &+ x] = s * inv
                let t4: Int32 = (y &+ r &+ 1).coerceIn(0, h &- 1) &* w &+ x
                let t5: Float = tmp[t4] - tmp[(y &- r).coerceIn(0, h &- 1) &* w &+ x]
                s += t5
            }
        }
    }

}

