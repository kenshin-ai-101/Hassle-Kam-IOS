// 由参考项目 MultiFrame.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

enum MultiFrame {
    static let SCALE: Int32 = 2
    static let TEX_MIN: Float = 3.0
    static var lastUsed: Int32 = 0
    static var lastAlignMs: Int64 = 0
    static var lastFuseMs: Int64 = 0
    final class SimTransform {
        let tx: Float
        let ty: Float
        let s: Float
        let r: Float
        init(tx: Float, ty: Float, s: Float = 0.0, r: Float = 0.0) {
            self.tx = tx
            self.ty = ty
            self.s = s
            self.r = r
        }
    }

    static func cr(_ t: Float, _ out: FloatArray, _ o: Int32) {
        let t2: Float = t * t
        let t3: Float = t2 * t
        out[o] = -0.5 * t3 + t2 - 0.5 * t
        out[o &+ 1] = 1.5 * t3 - 2.5 * t2 + 1.0
        out[o &+ 2] = -1.5 * t3 + 2.0 * t2 + 0.5 * t
        out[o &+ 3] = 0.5 * t3 - 0.5 * t2
    }

    static let KQ: Int32 = 32
    static let KTAB3: FloatArray = ({ (t: FloatArray) -> FloatArray in
        let two: Float = 2.0 * 0.48 * 0.48
        for q in Swift.stride(from: Int32(0), to: MultiFrame.KQ, by: 1) {
            let f: Float = q.toFloat() / i2f(MultiFrame.KQ &- 1) - 0.5
            var sum: Float = 0.0
            for j in Swift.stride(from: Int32(0), through: 2, by: 1) {
                let d: Float = i2f(j &- 1) - f
                let v: Float = kexp(f2d((-d) * d / two)).toFloat()
                t[q &* 3 &+ j] = v
                sum += v
            }
            for j in Swift.stride(from: Int32(0), through: 2, by: 1) {
                t[q &* 3 &+ j] /= sum
            }
        }
        return t
    })(FloatArray(MultiFrame.KQ &* 3))
    static let CR: Int32 = 2
    static let CSW: FloatArray = FloatArray(2 &* MultiFrame.CR &+ 1, { (it: Int32) -> Float in
        return kexp((i2d((0 &- (it &- MultiFrame.CR)) &* (it &- MultiFrame.CR)) / (2.0 * 2.5 * 2.5))).toFloat()
    })
    static let CRW: FloatArray = FloatArray(256, { (it: Int32) -> Float in
        return kexp((i2d(0 &- (it &* it)) / (2.0 * 20.0 * 20.0))).toFloat()
    })
    static let CRW_DARK: FloatArray = FloatArray(256, { (it: Int32) -> Float in
        return kexp((i2d(0 &- (it &* it)) / (2.0 * 30.0 * 30.0))).toFloat()
    })
    static func luma(_ p: Int32) -> Int32 {
        let t1: Int32 = ((p &>> 16) & 255) &* 77 &+ ((p &>> 8) & 255) &* 150
        return ((t1 &+ (p & 255) &* 29) &>> 8)
    }

    static func decode(_ path: String, _ region: Rect) throws -> IntArray {
        let dec: BitmapRegionDecoder = try BitmapRegionDecoder.newInstance(path, false)
        do {
            defer {
                dec.recycle()
            }
            do {
                let o: BitmapFactory.Options = ({ (this_: BitmapFactory.Options) -> BitmapFactory.Options in
                    this_.inPreferredConfig = Bitmap.Config.ARGB_8888
                    return this_
                })(BitmapFactory.Options())
                guard let b = dec.decodeRegion(region, o) else {
                    throw LunaError("decodeRegion null")
                }
                let w: Int32 = b.width
                let h: Int32 = b.height
                let out: IntArray = IntArray(w &* h)
                b.getPixels(out, 0, w, 0, 0, w, h)
                b.recycle()
                return out
            }
        }
    }

    static func lumaDown(px: IntArray, w: Int32, h: Int32, s: Int32, gain: Float = 1.0) -> FloatArray {
        let lw: Int32 = w / s
        let lh: Int32 = h / s
        let out: FloatArray = FloatArray(lw &* lh)
        let inv: Float = gain / i2f(s &* s)
        for y in Swift.stride(from: Int32(0), to: lh, by: 1) {
            for x in Swift.stride(from: Int32(0), to: lw, by: 1) {
                var sum: Int32 = 0
                for j in Swift.stride(from: Int32(0), to: s, by: 1) {
                    let row: Int32 = (y &* s &+ j) &* w &+ x &* s
                    for i in Swift.stride(from: Int32(0), to: s, by: 1) {
                        sum &+= MultiFrame.luma(px[row &+ i])
                    }
                }
                out[y &* lw &+ x] = i2f(sum) * inv
            }
        }
        return out
    }

    static func lumaDownY(_ yb: ByteArray, _ w: Int32, _ h: Int32, _ s: Int32) -> FloatArray {
        let lw: Int32 = w / s
        let lh: Int32 = h / s
        let out: FloatArray = FloatArray(lw &* lh)
        let inv: Float = 1.0 / i2f(s &* s)
        for y in Swift.stride(from: Int32(0), to: lh, by: 1) {
            for x in Swift.stride(from: Int32(0), to: lw, by: 1) {
                var sum: Int32 = 0
                for j in Swift.stride(from: Int32(0), to: s, by: 1) {
                    let row: Int32 = (y &* s &+ j) &* w &+ x &* s
                    for i in Swift.stride(from: Int32(0), to: s, by: 1) {
                        sum &+= (yb[row &+ i].toInt() & 255)
                    }
                }
                out[y &* lw &+ x] = i2f(sum) * inv
            }
        }
        return out
    }

    static func coarse(_ refS: FloatArray, _ curS: FloatArray, _ lw: Int32, _ lh: Int32) -> IntArray {
        let s: Int32 = 4
        let r: Int32 = 12
        let m: Int32 = r &+ 2
        var best: Float = Float.greatestFiniteMagnitude
        var bx: Int32 = 0
        var by: Int32 = 0
        for sy in Swift.stride(from: (0 &- r), through: r, by: 1) {
            for sx in Swift.stride(from: (0 &- r), through: r, by: 1) {
                var sad: Float = 0.0
                var n: Int32 = 0
                var y: Int32 = m
                while y < lh &- m {
                    var x: Int32 = m
                    while x < lw &- m {
                        sad += kabs(refS[y &* lw &+ x] - curS[(y &+ sy) &* lw &+ x &+ sx])
                        n &+= 1
                        x &+= 3
                    }
                    y &+= 3
                }
                if n > 0 {
                    sad /= i2f(n)
                    sad += i2f(kabs(sx) &+ kabs(sy)) * 0.02
                    if sad < best {
                        best = sad
                        bx = sx
                        by = sy
                    }
                }
            }
        }
        return IntArray([bx &* s, by &* s])
    }

    static func patch(px: IntArray, w: Int32, h: Int32, x0: Int32, y0: Int32, pw: Int32, ph: Int32, step: Int32, gain: Float = 1.0) -> FloatArray {
        let ow: Int32 = pw / step
        let oh: Int32 = ph / step
        let out: FloatArray = FloatArray(ow &* oh)
        let inv: Float = gain / (i2f(step &* step) * 256.0)
        for j in Swift.stride(from: Int32(0), to: oh, by: 1) {
            for i in Swift.stride(from: Int32(0), to: ow, by: 1) {
                var sum: Int32 = 0
                for b in Swift.stride(from: Int32(0), to: step, by: 1) {
                    let yy: Int32 = (y0 &+ j &* step &+ b).coerceIn(0, h &- 1)
                    for a in Swift.stride(from: Int32(0), to: step, by: 1) {
                        let xx: Int32 = (x0 &+ i &* step &+ a).coerceIn(0, w &- 1)
                        let p: Int32 = px[yy &* w &+ xx]
                        let t2: Int32 = ((p &>> 16) & 255) &* 77 &+ ((p &>> 8) & 255) &* 150
                        sum &+= t2 &+ (p & 255) &* 29
                    }
                }
                out[j &* ow &+ i] = i2f(sum) * inv
            }
        }
        return out
    }

    static func patchY(_ yb: ByteArray, _ w: Int32, _ h: Int32, _ x0: Int32, _ y0: Int32, _ pw: Int32, _ ph: Int32, _ step: Int32) -> FloatArray {
        let ow: Int32 = pw / step
        let oh: Int32 = ph / step
        let out: FloatArray = FloatArray(ow &* oh)
        let inv: Float = 1.0 / i2f(step &* step)
        for j in Swift.stride(from: Int32(0), to: oh, by: 1) {
            for i in Swift.stride(from: Int32(0), to: ow, by: 1) {
                var sum: Int32 = 0
                for b in Swift.stride(from: Int32(0), to: step, by: 1) {
                    let yy: Int32 = (y0 &+ j &* step &+ b).coerceIn(0, h &- 1) &* w
                    for a in Swift.stride(from: Int32(0), to: step, by: 1) {
                        let xx: Int32 = (x0 &+ i &* step &+ a).coerceIn(0, w &- 1)
                        sum &+= (yb[yy &+ xx].toInt() & 255)
                    }
                }
                out[j &* ow &+ i] = i2f(sum) * inv
            }
        }
        return out
    }

    static func blur5(_ a: FloatArray, _ w: Int32, _ h: Int32) -> FloatArray {
        let k0: Float = 1.0 / 16.0
        let k1: Float = 4.0 / 16.0
        let k2: Float = 6.0 / 16.0
        let tmp: FloatArray = FloatArray(w &* h)
        for y in Swift.stride(from: Int32(0), to: h, by: 1) {
            let ro: Int32 = y &* w
            for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                let xm2: Int32 = (x &- 2).coerceAtLeast(0)
                let xm1: Int32 = (x &- 1).coerceAtLeast(0)
                let xp1: Int32 = (x &+ 1).coerceAtMost(w &- 1)
                let xp2: Int32 = (x &+ 2).coerceAtMost(w &- 1)
                let t3: Float = k0 * a[ro &+ xm2] + k1 * a[ro &+ xm1]
                let t4: Float = t3 + k2 * a[ro &+ x] + k1 * a[ro &+ xp1]
                tmp[ro &+ x] = t4 + k0 * a[ro &+ xp2]
            }
        }
        let out: FloatArray = FloatArray(w &* h)
        for y in Swift.stride(from: Int32(0), to: h, by: 1) {
            let rm2: Int32 = (y &- 2).coerceAtLeast(0) &* w
            let rm1: Int32 = (y &- 1).coerceAtLeast(0) &* w
            let r0: Int32 = y &* w
            let rp1: Int32 = (y &+ 1).coerceAtMost(h &- 1) &* w
            let rp2: Int32 = (y &+ 2).coerceAtMost(h &- 1) &* w
            for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                let t5: Float = k0 * tmp[rm2 &+ x] + k1 * tmp[rm1 &+ x]
                let t6: Float = t5 + k2 * tmp[r0 &+ x] + k1 * tmp[rp1 &+ x]
                out[r0 &+ x] = t6 + k0 * tmp[rp2 &+ x]
            }
        }
        return out
    }

    static func texture(_ p: FloatArray, _ pw: Int32, _ ph: Int32) -> Float {
        var a: Double = 0.0
        var b: Double = 0.0
        var c: Double = 0.0
        for y in Swift.stride(from: Int32(1), to: ph &- 1, by: 1) {
            let r: Int32 = y &* pw
            for x in Swift.stride(from: Int32(1), to: pw &- 1, by: 1) {
                let gx: Float = (p[r &+ x &+ 1] - p[r &+ x &- 1]) * 0.5
                let gy: Float = (p[r &+ pw &+ x] - p[r &- pw &+ x]) * 0.5
                a += f2d(gx * gx)
                b += f2d(gx * gy)
                c += f2d(gy * gy)
            }
        }
        let n: Double = i2d(pw &* ph)
        a /= n
        b /= n
        c /= n
        let tr: Double = a + c
        let det: Double = a * c - b * b
        let disc: Double = kmax(tr * tr / 4.0 - det, 0.0)
        return d2f(tr / 2.0 - ksqrt(disc))
    }

    static func lk(_ p: FloatArray, _ pw: Int32, _ ph: Int32, _ q: FloatArray, _ m: Int32, _ o0x: Float, _ o0y: Float) -> FloatArray? {
        let qw: Int32 = pw &+ 2 &* m
        let qh: Int32 = ph &+ 2 &* m
        let gxs: FloatArray = FloatArray(pw &* ph)
        let gys: FloatArray = FloatArray(pw &* ph)
        var hxx: Double = 0.0
        var hxy: Double = 0.0
        var hyy: Double = 0.0
        for y in Swift.stride(from: Int32(1), to: ph &- 1, by: 1) {
            let r: Int32 = y &* pw
            for x in Swift.stride(from: Int32(1), to: pw &- 1, by: 1) {
                let gx: Float = (p[r &+ x &+ 1] - p[r &+ x &- 1]) * 0.5
                let gy: Float = (p[r &+ pw &+ x] - p[r &- pw &+ x]) * 0.5
                gxs[r &+ x] = gx
                gys[r &+ x] = gy
                hxx += f2d(gx * gx)
                hxy += f2d(gx * gy)
                hyy += f2d(gy * gy)
            }
        }
        let det: Double = hxx * hyy - hxy * hxy
        if det < 1.0 {
            return nil
        }
        var ox: Float = o0x
        var oy: Float = o0y
        let maxX: Float = i2f(qw) - 1.001
        let maxY: Float = i2f(qh) - 1.001
        for _ in Swift.stride(from: Int32(0), to: 10, by: 1) {
            var bx: Double = 0.0
            var by: Double = 0.0
            for y in Swift.stride(from: Int32(1), to: ph &- 1, by: 1) {
                let yy: Float = (i2f(y &+ m) + oy).coerceIn(0.0, maxY)
                let y0: Int32 = yy.toInt()
                let fy: Float = yy - i2f(y0)
                let r: Int32 = y &* pw
                for x in Swift.stride(from: Int32(1), to: pw &- 1, by: 1) {
                    let xx: Float = (i2f(x &+ m) + ox).coerceIn(0.0, maxX)
                    let x0: Int32 = xx.toInt()
                    let fx: Float = xx - i2f(x0)
                    let i: Int32 = y0 &* qw &+ x0
                    let t7: Float = q[i] * (1.0 - fx) + q[i &+ 1] * fx
                    let t8: Float = q[i &+ qw] * (1.0 - fx) + q[i &+ qw &+ 1] * fx
                    let v: Float = (t7) * (1.0 - fy) + (t8) * fy
                    let e: Float = v - p[r &+ x]
                    bx += f2d(gxs[r &+ x] * e)
                    by += f2d(gys[r &+ x] * e)
                }
            }
            let dx: Float = d2f((hyy * bx - hxy * by) / det).coerceIn(-1.0, 1.0)
            let dy: Float = d2f(((-hxy) * bx + hxx * by) / det).coerceIn(-1.0, 1.0)
            ox -= dx
            oy -= dy
            if kabs(dx) < 0.005 && kabs(dy) < 0.005 {
                break
            }
        }
        return FloatArray([ox, oy])
    }

    static func refine(base: IntArray, cur: IntArray, w: Int32, h: Int32, `init`: IntArray, gain: Float = 1.0) -> FloatArray {
        let fallback: FloatArray = FloatArray([`init`[0].toFloat(), `init`[1].toFloat()])
        let pw: Int32 = (kmin(512, w / 3) / 4) &* 4
        let ph: Int32 = (kmin(384, h &* 2 / 3) / 4) &* 4
        if pw < 64 || ph < 64 {
            return fallback
        }
        let y0: Int32 = (h &- ph) / 2
        var bestX: Int32 = -1
        var bestS: Float = -1.0
        var bestP2: FloatArray? = nil
        for c in Swift.stride(from: Int32(1), through: 3, by: 1) {
            let x0: Int32 = (w / 4 &* c &- pw / 2).coerceIn(0, w &- pw)
            let p2: FloatArray = MultiFrame.patch(px: base, w: w, h: h, x0: x0, y0: y0, pw: pw, ph: ph, step: 2, gain: gain)
            let s: Float = MultiFrame.texture(p2, pw / 2, ph / 2)
            if s > bestS {
                bestS = s
                bestX = x0
                bestP2 = p2
            }
        }
        let p2: FloatArray? = bestP2
        if p2 == nil || bestS < MultiFrame.TEX_MIN * gain * gain {
            return fallback
        }
        let x0: Int32 = bestX
        let m2: Int32 = 6
        let ix2: Int32 = `init`[0]
        let iy2: Int32 = `init`[1]
        let q2: FloatArray = MultiFrame.patch(px: cur, w: w, h: h, x0: x0 &+ ix2 &- 2 &* m2, y0: y0 &+ iy2 &- 2 &* m2, pw: pw &+ 4 &* m2, ph: ph &+ 4 &* m2, step: 2, gain: gain)
        guard let r2 = MultiFrame.lk(p2!, pw / 2, ph / 2, q2, m2, 0.0, 0.0) else {
            return fallback
        }
        if kabs(r2[0]) > 5.0 || kabs(r2[1]) > 5.0 {
            return fallback
        }
        let sx: Float = i2f(ix2) + 2.0 * r2[0]
        let sy: Float = i2f(iy2) + 2.0 * r2[1]
        let m1: Int32 = 8
        let ix1: Int32 = mathRound(sx)
        let iy1: Int32 = mathRound(sy)
        let p1: FloatArray = MultiFrame.blur5(MultiFrame.patch(px: base, w: w, h: h, x0: x0, y0: y0, pw: pw, ph: ph, step: 1, gain: gain), pw, ph)
        let q1: FloatArray = MultiFrame.blur5(MultiFrame.patch(px: cur, w: w, h: h, x0: x0 &+ ix1 &- m1, y0: y0 &+ iy1 &- m1, pw: pw &+ 2 &* m1, ph: ph &+ 2 &* m1, step: 1, gain: gain), pw &+ 2 &* m1, ph &+ 2 &* m1)
        guard let r1 = MultiFrame.lk(p1, pw, ph, q1, m1, sx - i2f(ix1), sy - i2f(iy1)) else {
            return FloatArray([sx, sy])
        }
        if kabs(r1[0] - (sx - i2f(ix1))) > 1.5 || kabs(r1[1] - (sy - i2f(iy1))) > 1.5 {
            return FloatArray([sx, sy])
        }
        return FloatArray([i2f(ix1) + r1[0], i2f(iy1) + r1[1]] as [Float])
    }

    static func refineSimilarityY(_ baseY: ByteArray, _ curY: ByteArray, _ w: Int32, _ h: Int32, _ `init`: IntArray) -> MultiFrame.SimTransform {
        let fallback: MultiFrame.SimTransform = MultiFrame.SimTransform(tx: `init`[0].toFloat(), ty: `init`[1].toFloat())
        let pw: Int32 = (kmin(320, w / 4) / 4) &* 4
        let ph: Int32 = (kmin(256, h / 3) / 4) &* 4
        if pw < 64 || ph < 64 {
            return fallback
        }
        let useTwoRows: Bool = ph &* 2 &+ 32 <= h
        let xs: IntArray = IntArray([(w / 6 &- pw / 2).coerceIn(0, w &- pw), (w / 2 &- pw / 2).coerceIn(0, w &- pw), (w &* 5 / 6 &- pw / 2).coerceIn(0, w &- pw)])
        let ys: IntArray
        if useTwoRows {
            ys = IntArray([(h / 4 &- ph / 2).coerceIn(0, h &- ph), (h &* 3 / 4 &- ph / 2).coerceIn(0, h &- ph)])
        } else {
            ys = IntArray([((h &- ph) / 2).coerceIn(0, h &- ph)])
        }
        let cx: Float = i2f(w) * 0.5
        let cy: Float = i2f(h) * 0.5
        let maxObs: Int32 = xs.size &* ys.size
        let obsU: FloatArray = FloatArray(maxObs)
        let obsV: FloatArray = FloatArray(maxObs)
        let obsDx: FloatArray = FloatArray(maxObs)
        let obsDy: FloatArray = FloatArray(maxObs)
        let obsW: FloatArray = FloatArray(maxObs)
        var cnt: Int32 = 0
        let ix0: Int32 = `init`[0]
        let iy0: Int32 = `init`[1]
        let m2: Int32 = 6
        let m1: Int32 = 6
        for y0 in ys {
            for x0 in xs {
                let p2: FloatArray = MultiFrame.patchY(baseY, w, h, x0, y0, pw, ph, 2)
                let tex: Float = MultiFrame.texture(p2, pw / 2, ph / 2)
                if tex < MultiFrame.TEX_MIN {
                    continue
                }
                let q2: FloatArray = MultiFrame.patchY(curY, w, h, x0 &+ ix0 &- 2 &* m2, y0 &+ iy0 &- 2 &* m2, pw &+ 4 &* m2, ph &+ 4 &* m2, 2)
                guard let r2 = MultiFrame.lk(p2, pw / 2, ph / 2, q2, m2, 0.0, 0.0) else {
                    continue
                }
                if kabs(r2[0]) > 5.5 || kabs(r2[1]) > 5.5 {
                    continue
                }
                let sx: Float = i2f(ix0) + 2.0 * r2[0]
                let sy: Float = i2f(iy0) + 2.0 * r2[1]
                let ix1: Int32 = mathRound(sx)
                let iy1: Int32 = mathRound(sy)
                let p1: FloatArray = MultiFrame.blur5(MultiFrame.patchY(baseY, w, h, x0, y0, pw, ph, 1), pw, ph)
                let q1: FloatArray = MultiFrame.blur5(MultiFrame.patchY(curY, w, h, x0 &+ ix1 &- m1, y0 &+ iy1 &- m1, pw &+ 2 &* m1, ph &+ 2 &* m1, 1), pw &+ 2 &* m1, ph &+ 2 &* m1)
                let r1: FloatArray? = MultiFrame.lk(p1, pw, ph, q1, m1, sx - i2f(ix1), sy - i2f(iy1))
                let fdx: Float
                let fdy: Float
                if r1 != nil && kabs(r1![0] - (sx - i2f(ix1))) <= 1.5 && kabs(r1![1] - (sy - i2f(iy1))) <= 1.5 {
                    fdx = i2f(ix1) + r1![0]
                    fdy = i2f(iy1) + r1![1]
                } else {
                    fdx = sx
                    fdy = sy
                }
                obsU[cnt] = (i2f(x0) + i2f(pw) * 0.5) - cx
                obsV[cnt] = (i2f(y0) + i2f(ph) * 0.5) - cy
                obsDx[cnt] = fdx
                obsDy[cnt] = fdy
                obsW[cnt] = kmin(tex, 400.0)
                cnt &+= 1
            }
        }
        if cnt == 0 {
            return fallback
        }
        if cnt == 1 {
            return MultiFrame.SimTransform(tx: obsDx[0], ty: obsDy[0])
        }
        let curW: FloatArray = obsW.copyOf(cnt)
        var tx: Float = 0.0
        var ty: Float = 0.0
        var s: Float = 0.0
        var r: Float = 0.0
        for round in Swift.stride(from: Int32(0), to: 3, by: 1) {
            var sw: Double = 0.0
            var su: Double = 0.0
            var sv: Double = 0.0
            var sdx: Double = 0.0
            var sdy: Double = 0.0
            for i in Swift.stride(from: Int32(0), to: cnt, by: 1) {
                let wi: Double = curW[i].toDouble()
                sw += wi
                su += wi * f2d(obsU[i])
                sv += wi * f2d(obsV[i])
                sdx += wi * f2d(obsDx[i])
                sdy += wi * f2d(obsDy[i])
            }
            if sw < 1e-6 {
                return fallback
            }
            let uc: Double = su / sw
            let vc: Double = sv / sw
            let dxc: Double = sdx / sw
            let dyc: Double = sdy / sw
            var denom: Double = 0.0
            var numS: Double = 0.0
            var numR: Double = 0.0
            for i in Swift.stride(from: Int32(0), to: cnt, by: 1) {
                let wi: Double = curW[i].toDouble()
                let du: Double = f2d(obsU[i]) - uc
                let dv: Double = f2d(obsV[i]) - vc
                let ddx: Double = f2d(obsDx[i]) - dxc
                let ddy: Double = f2d(obsDy[i]) - dyc
                denom += wi * (du * du + dv * dv)
                numS += wi * (du * ddx + dv * ddy)
                numR += wi * (du * ddy - dv * ddx)
            }
            if denom < 1000.0 {
                tx = dxc.toFloat()
                ty = dyc.toFloat()
                s = 0.0
                r = 0.0
            } else {
                s = d2f(numS / denom)
                r = d2f(numR / denom)
                tx = d2f(dxc - (f2d(s) * uc - f2d(r) * vc))
                ty = d2f(dyc - (f2d(r) * uc + f2d(s) * vc))
            }
            if round < 2 {
                for i in Swift.stride(from: Int32(0), to: cnt, by: 1) {
                    let px: Float = tx + s * obsU[i] - r * obsV[i]
                    let py: Float = ty + r * obsU[i] + s * obsV[i]
                    let err: Float = khypot(obsDx[i] - px, obsDy[i] - py)
                    let mult: Float = 1.0 / (1.0 + (err / 0.35) * (err / 0.35))
                    curW[i] = obsW[i] * mult
                }
            }
        }
        if kabs(s) > 0.015 || kabs(r) > 0.035 || s.isNaN() || r.isNaN() || tx.isNaN() || ty.isNaN() {
            var sw: Float = 0.0
            var sx: Float = 0.0
            var sy: Float = 0.0
            for i in Swift.stride(from: Int32(0), to: cnt, by: 1) {
                sw += curW[i]
                sx += curW[i] * obsDx[i]
                sy += curW[i] * obsDy[i]
            }
            return (sw > 0.0 ? MultiFrame.SimTransform(tx: sx / sw, ty: sy / sw) : fallback)
        }
        return MultiFrame.SimTransform(tx: tx, ty: ty, s: s, r: r)
    }

    static func maxCornerShift(_ tr: MultiFrame.SimTransform, _ w: Int32, _ h: Int32) -> Float {
        let hx: Float = i2f(w) * 0.5
        let hy: Float = i2f(h) * 0.5
        var mx: Float = 0.0
        for su in IntArray([-1, 1]) {
            for sv in IntArray([-1, 1]) {
                let u: Float = i2f(su) * hx
                let v: Float = i2f(sv) * hy
                let dx: Float = kabs(tr.tx + tr.s * u - tr.r * v)
                let dy: Float = kabs(tr.ty + tr.r * u + tr.s * v)
                mx = kmax(mx, kmax(dx, dy))
            }
        }
        return mx
    }

    static var coreCap: Int32 = 4
    final class Compact {
        let y: ByteArray
        let cb: ByteArray
        let cr: ByteArray
        let cw: Int32
        init(y: ByteArray, cb: ByteArray, cr: ByteArray, cw: Int32) {
            self.y = y
            self.cb = cb
            self.cr = cr
            self.cw = cw
        }
    }

    static func compactFromPixels(_ px: IntArray, _ w: Int32, _ h: Int32) -> MultiFrame.Compact {
        let cw: Int32 = (w &+ 1) / 2
        let chh: Int32 = (h &+ 1) / 2
        let yb: ByteArray = ByteArray(w &* h)
        let cbp: ByteArray = ByteArray(cw &* chh)
        let crp: ByteArray = ByteArray(cw &* chh)
        for i in Swift.stride(from: Int32(0), to: w &* h, by: 1) {
            let p: Int32 = px[i]
            let t9: Float = 0.299 * i2f((p &>> 16) & 255) + 0.587 * i2f((p &>> 8) & 255)
            let v: Float = t9 + 0.114 * i2f(p & 255)
            yb[i] = f2i(v + 0.5).coerceIn(0, 255).toByte()
        }
        for cy in Swift.stride(from: Int32(0), to: chh, by: 1) {
            for cx in Swift.stride(from: Int32(0), to: cw, by: 1) {
                var sb: Float = 0.0
                var sr: Float = 0.0
                var cnt: Int32 = 0
                for dy in Swift.stride(from: Int32(0), through: 1, by: 1) {
                    let yy: Int32 = cy &* 2 &+ dy
                    if yy >= h {
                        continue
                    }
                    for dx in Swift.stride(from: Int32(0), through: 1, by: 1) {
                        let xx: Int32 = cx &* 2 &+ dx
                        if xx >= w {
                            continue
                        }
                        let p: Int32 = px[yy &* w &+ xx]
                        let r: Float = i2f((p &>> 16) & 255)
                        let g: Float = i2f((p &>> 8) & 255)
                        let b: Float = i2f(p & 255)
                        let v: Float = 0.299 * r + 0.587 * g + 0.114 * b
                        sb += b - v
                        sr += r - v
                        cnt &+= 1
                    }
                }
                cbp[cy &* cw &+ cx] = f2i(sb / i2f(cnt) / 2.0 + 128.5).coerceIn(0, 255).toByte()
                crp[cy &* cw &+ cx] = f2i(sr / i2f(cnt) / 2.0 + 128.5).coerceIn(0, 255).toByte()
            }
        }
        return MultiFrame.Compact(y: yb, cb: cbp, cr: crp, cw: cw)
    }

    static func compactFromBitmap(_ bmp: Bitmap) -> MultiFrame.Compact {
        let w: Int32 = bmp.width
        let h: Int32 = bmp.height
        let cw: Int32 = (w &+ 1) / 2
        let chh: Int32 = (h &+ 1) / 2
        let yb: ByteArray = ByteArray(w &* h)
        let cbp: ByteArray = ByteArray(cw &* chh)
        let crp: ByteArray = ByteArray(cw &* chh)
        let band: Int32 = 64
        let bands: Int32 = (h &+ band &- 1) / band
        let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, MultiFrame.coreCap)
        let nextBand: AtomicInteger = AtomicInteger(0)
        IntStream.range(0, cores).parallel().forEach({ (_: Int32) -> Void in
            let buf: IntArray = IntArray(w &* band)
            while true {
                let bi: Int32 = nextBand.getAndIncrement()
                if bi >= bands {
                    break
                }
                let y0: Int32 = bi &* band
                let y1: Int32 = kmin(h, y0 &+ band)
                let rows: Int32 = y1 &- y0
                bmp.getPixels(buf, 0, w, 0, y0, w, rows)
                for r in Swift.stride(from: Int32(0), to: rows, by: 1) {
                    let dstO: Int32 = (y0 &+ r) &* w
                    let srcO: Int32 = r &* w
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let p: Int32 = buf[srcO &+ x]
                        let t10: Float = 0.299 * i2f((p &>> 16) & 255) + 0.587 * i2f((p &>> 8) & 255)
                        let v: Float = t10 + 0.114 * i2f(p & 255)
                        yb[dstO &+ x] = f2i(v + 0.5).coerceIn(0, 255).toByte()
                    }
                }
                let cy0: Int32 = y0 / 2
                let cy1: Int32 = (y1 &+ 1) / 2
                for cy in Swift.stride(from: cy0, to: cy1, by: 1) {
                    let r0: Int32 = cy &* 2 &- y0
                    let r1: Int32 = r0 &+ 1
                    let hasR1: Bool = (cy &* 2 &+ 1) < y1
                    for cx in Swift.stride(from: Int32(0), to: cw, by: 1) {
                        var sb: Float = 0.0
                        var sr: Float = 0.0
                        var cnt: Int32 = 0
                        for dx in Swift.stride(from: Int32(0), through: 1, by: 1) {
                            let xx: Int32 = cx &* 2 &+ dx
                            if xx >= w {
                                continue
                            }
                            let p0: Int32 = buf[r0 &* w &+ xx]
                            let rr0: Float = i2f((p0 &>> 16) & 255)
                            let gg0: Float = i2f((p0 &>> 8) & 255)
                            let bb0: Float = i2f(p0 & 255)
                            let v0: Float = 0.299 * rr0 + 0.587 * gg0 + 0.114 * bb0
                            sb += bb0 - v0
                            sr += rr0 - v0
                            cnt &+= 1
                            if hasR1 {
                                let p1: Int32 = buf[r1 &* w &+ xx]
                                let rr1: Float = i2f((p1 &>> 16) & 255)
                                let gg1: Float = i2f((p1 &>> 8) & 255)
                                let bb1: Float = i2f(p1 & 255)
                                let v1: Float = 0.299 * rr1 + 0.587 * gg1 + 0.114 * bb1
                                sb += bb1 - v1
                                sr += rr1 - v1
                                cnt &+= 1
                            }
                        }
                        cbp[cy &* cw &+ cx] = f2i(sb / i2f(cnt) / 2.0 + 128.5).coerceIn(0, 255).toByte()
                        crp[cy &* cw &+ cx] = f2i(sr / i2f(cnt) / 2.0 + 128.5).coerceIn(0, 255).toByte()
                    }
                }
            }
        })
        return MultiFrame.Compact(y: yb, cb: cbp, cr: crp, cw: cw)
    }

    static func merge(paths: KList<String>, region: Rect, progress: ((Int32) -> Void)? = nil, iso: Int32 = 100, proc: @escaping (IntArray, Int32, Int32) -> Void) throws -> Bitmap {
        let t0: Int64 = SystemClock.elapsedRealtime()
        let w: Int32 = region.width()
        let h: Int32 = region.height()
        let baseC: MultiFrame.Compact = try MultiFrame.compactFromPixels(MultiFrame.decode(paths[0], region), w, h)
        let baseS: FloatArray = MultiFrame.lumaDownY(baseC.y, w, h, 4)
        let n: Int32 = paths.size &- 1
        let decoded: KArray<MultiFrame.Compact?> = KArray<MultiFrame.Compact?>(n) { _ in nil }
        let trArr: KArray<MultiFrame.SimTransform?> = KArray<MultiFrame.SimTransform?>(n) { _ in nil }
        let doneFrames: AtomicInteger = AtomicInteger(0)
        if n > 0 {
            let bigFrame: Bool = w.toLong() &* i2l(h) > 8000000 && Runtime.getRuntime().maxMemory() < 700 &* 1024 &* 1024
            let threads: Int32 = (bigFrame ? 1 : (w.toLong() &* i2l(h) > 8000000 && Runtime.getRuntime().maxMemory() >= 900 &* 1024 &* 1024 ? 3 : 2))
            let pool: ExecutorService = Executors.newFixedThreadPool(kmin(threads, n))
            do {
                defer {
                    pool.shutdown()
                }
                do {
                    let futs: KList<Future<Void>> = KList<Future<Void>>()
                    for i in Swift.stride(from: Int32(1), through: n, by: 1) {
                        _ = futs.add(pool.submit(Runnable({ () -> Void in
                            do {
                                let fc: MultiFrame.Compact = try MultiFrame.compactFromPixels(MultiFrame.decode(paths[i], region), w, h)
                                let c: IntArray = MultiFrame.coarse(baseS, MultiFrame.lumaDownY(fc.y, w, h, 4), w / 4, h / 4)
                                let tr: MultiFrame.SimTransform = MultiFrame.refineSimilarityY(baseC.y, fc.y, w, h, c)
                                if MultiFrame.maxCornerShift(tr, w, h) <= 28.0 {
                                    decoded[i &- 1] = fc
                                    trArr[i &- 1] = tr
                                }
                            } catch {
                            }
                            progress?(15 &* doneFrames.incrementAndGet() / paths.size)
                        })))
                    }
                    for f in futs {
                        _ = f.get()
                    }
                }
            }
        }
        let tAligned: Int64 = SystemClock.elapsedRealtime()
        let all: KList<MultiFrame.Compact> = KList<MultiFrame.Compact>(paths.size)
        let trs: KList<MultiFrame.SimTransform> = KList<MultiFrame.SimTransform>(paths.size)
        _ = all.add(baseC)
        _ = trs.add(MultiFrame.SimTransform(tx: 0.0, ty: 0.0, s: 0.0, r: 0.0))
        for k in Swift.stride(from: Int32(0), to: n, by: 1) {
            guard let f = decoded[k] else {
                continue
            }
            guard let t = trArr[k] else {
                continue
            }
            _ = all.add(f)
            _ = trs.add(t)
        }
        MultiFrame.lastUsed = all.size
        MultiFrame.lastAlignMs = tAligned &- t0
        let out: Bitmap = MultiFrame.fuseCore(all: all, trs: trs, w: w, h: h, iso: iso, progress: progress, proc: proc)
        MultiFrame.lastFuseMs = SystemClock.elapsedRealtime() &- tAligned
        return out
    }

    static func mergeCompacts(frames: KList<MultiFrame.Compact>, w: Int32, h: Int32, iso: Int32 = 100, progress: ((Int32) -> Void)? = nil, rawMode: Bool = false, hdrGain: FloatArray? = nil, hdrW: Int32 = 0, hdrH: Int32 = 0, proc: @escaping (IntArray, Int32, Int32) -> Void) throws -> Bitmap {
        if !(frames.isNotEmpty()) { throw LunaError("require") }
        let t0: Int64 = SystemClock.elapsedRealtime()
        let baseC: MultiFrame.Compact = frames[0]
        let baseS: FloatArray = MultiFrame.lumaDownY(baseC.y, w, h, 4)
        let n: Int32 = frames.size &- 1
        let trArr: KArray<MultiFrame.SimTransform?> = KArray<MultiFrame.SimTransform?>(n) { _ in nil }
        let doneFrames: AtomicInteger = AtomicInteger(0)
        if n > 0 {
            let threads: Int32 = kmin(n, Runtime.getRuntime().availableProcessors().coerceIn(1, 4))
            let pool: ExecutorService = Executors.newFixedThreadPool(threads)
            do {
                defer {
                    pool.shutdown()
                }
                do {
                    let futs: KList<Future<Void>> = KList<Future<Void>>()
                    for i in Swift.stride(from: Int32(1), through: n, by: 1) {
                        _ = futs.add(pool.submit(Runnable({ () -> Void in
                            do {
                                let fc: MultiFrame.Compact = frames[i]
                                let c: IntArray = MultiFrame.coarse(baseS, MultiFrame.lumaDownY(fc.y, w, h, 4), w / 4, h / 4)
                                let tr: MultiFrame.SimTransform = MultiFrame.refineSimilarityY(baseC.y, fc.y, w, h, c)
                                if MultiFrame.maxCornerShift(tr, w, h) <= 28.0 {
                                    trArr[i &- 1] = tr
                                }
                            } catch {
                            }
                            progress?(15 &* doneFrames.incrementAndGet() / frames.size)
                        })))
                    }
                    for f in futs {
                        _ = f.get()
                    }
                }
            }
        }
        let tAligned: Int64 = SystemClock.elapsedRealtime()
        let all: KList<MultiFrame.Compact> = KList<MultiFrame.Compact>(frames.size)
        let trs: KList<MultiFrame.SimTransform> = KList<MultiFrame.SimTransform>(frames.size)
        _ = all.add(baseC)
        _ = trs.add(MultiFrame.SimTransform(tx: 0.0, ty: 0.0, s: 0.0, r: 0.0))
        for k in Swift.stride(from: Int32(0), to: n, by: 1) {
            guard let t = trArr[k] else {
                continue
            }
            _ = all.add(frames[k &+ 1])
            _ = trs.add(t)
        }
        MultiFrame.lastUsed = all.size
        MultiFrame.lastAlignMs = tAligned &- t0
        let out: Bitmap = MultiFrame.fuseCore(all: all, trs: trs, w: w, h: h, iso: iso, progress: progress, rawMode: rawMode, hdrGain: hdrGain, hdrW: hdrW, hdrH: hdrH, proc: proc)
        MultiFrame.lastFuseMs = SystemClock.elapsedRealtime() &- tAligned
        return out
    }

    static let EXP_LUT_SIZE: Int32 = 512
    static let EXP_LUT_MAX: Float = 6.0
    static let EXP_LUT_SCALE: Float = i2f(MultiFrame.EXP_LUT_SIZE &- 1) / MultiFrame.EXP_LUT_MAX
    static let EXP_LUT: FloatArray = FloatArray(MultiFrame.EXP_LUT_SIZE, { (i: Int32) -> Float in
        return kexp((-(i2f(i) / MultiFrame.EXP_LUT_SCALE)).toDouble()).toFloat()
    })
    static func fastExpNeg(_ u: Float) -> Float {
        if u <= 0.0 {
            return 1.0
        }
        if u >= MultiFrame.EXP_LUT_MAX {
            return 0.0
        }
        return MultiFrame.EXP_LUT[f2i(u * MultiFrame.EXP_LUT_SCALE)]
    }

    static func mergeBurst1x(paths: KList<String>, region: Rect, iso: Int32 = 100, progress: ((Int32) -> Void)? = nil, proc: @escaping (IntArray, Int32, Int32) -> Void) throws -> Bitmap {
        let w: Int32 = region.width()
        let h: Int32 = region.height()
        let total: Int32 = paths.size
        let decoded: KArray<MultiFrame.Compact?> = KArray<MultiFrame.Compact?>(total) { _ in nil }
        DspPool.parallelRange(count: total, maxThreads: kmin(total, 6), body: { (from: Int32, to: Int32, _: Int32) -> Void in
            for i in Swift.stride(from: from, to: to, by: 1) {
                do {
                    decoded[i] = try MultiFrame.compactFromPixels(MultiFrame.decode(paths[i], region), w, h)
                } catch {
                }
            }
        })
        let validList: KList<MultiFrame.Compact> = KList<MultiFrame.Compact>(total)
        for i in Swift.stride(from: Int32(0), to: total, by: 1) {
            let c: MultiFrame.Compact? = decoded[i]
            if c != nil {
                _ = validList.add(c!)
            }
        }
        if validList.isEmpty() {
            throw LunaError("không giải mã được khung chuẩn")
        }
        var bestIdx: Int32 = 0
        if validList.size >= 2 {
            var bestScore: Int64 = -1
            let checkN: Int32 = kmin(validList.size, 3)
            let x0: Int32 = w / 4
            let x1: Int32 = (w &* 3) / 4
            let y0: Int32 = h / 4
            let y1: Int32 = (h &* 3) / 4
            for k in Swift.stride(from: Int32(0), to: checkN, by: 1) {
                let yb: ByteArray = validList[k].y
                var sc: Int64 = 0
                var y: Int32 = y0
                while y < y1 &- 2 {
                    let ro: Int32 = y &* w
                    let rd: Int32 = (y &+ 2) &* w
                    var x: Int32 = x0
                    while x < x1 &- 2 {
                        let c0: Int32 = (yb[ro &+ x].toInt() & 255)
                        let cr: Int32 = (yb[ro &+ x &+ 2].toInt() & 255)
                        let cd: Int32 = (yb[rd &+ x].toInt() & 255)
                        sc &+= i2l(kabs(cr &- c0) &+ kabs(cd &- c0))
                        x &+= 4
                    }
                    y &+= 4
                }
                if sc > bestScore {
                    bestScore = sc
                    bestIdx = k
                }
            }
        }
        let frames: KList<MultiFrame.Compact> = KList<MultiFrame.Compact>(validList.size)
        _ = frames.add(validList[bestIdx])
        for i in validList.indices {
            if i != bestIdx {
                _ = frames.add(validList[i])
            }
        }
        return try MultiFrame.mergeCompacts1x(frames: frames, w: w, h: h, iso: iso, rawMode: false, progress: progress, proc: proc)
    }

    static func sampleYCrFast(_ y: ByteArray, _ w: Int32, _ h: Int32, _ fxPos: Float, _ fyPos: Float) -> Float {
        let ix: Int32 = fxPos.toInt()
        let iy: Int32 = fyPos.toInt()
        let fx: Float = fxPos - i2f(ix)
        let fy: Float = fyPos - i2f(iy)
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
        if ix >= 1 && ix &+ 2 < w && iy >= 1 && iy &+ 2 < h {
            let r0: Int32 = (iy &- 1) &* w &+ (ix &- 1)
            let r1: Int32 = r0 &+ w
            let r2: Int32 = r1 &+ w
            let r3: Int32 = r2 &+ w
            let t11: Float = i2f(y[r0].toInt() & 255) * wx0 + i2f(y[r0 &+ 1].toInt() & 255) * wx1
            let t12: Float = t11 + i2f(y[r0 &+ 2].toInt() & 255) * wx2
            let v0: Float = t12 + i2f(y[r0 &+ 3].toInt() & 255) * wx3
            let t13: Float = i2f(y[r1].toInt() & 255) * wx0 + i2f(y[r1 &+ 1].toInt() & 255) * wx1
            let t14: Float = t13 + i2f(y[r1 &+ 2].toInt() & 255) * wx2
            let v1: Float = t14 + i2f(y[r1 &+ 3].toInt() & 255) * wx3
            let t15: Float = i2f(y[r2].toInt() & 255) * wx0 + i2f(y[r2 &+ 1].toInt() & 255) * wx1
            let t16: Float = t15 + i2f(y[r2 &+ 2].toInt() & 255) * wx2
            let v2: Float = t16 + i2f(y[r2 &+ 3].toInt() & 255) * wx3
            let t17: Float = i2f(y[r3].toInt() & 255) * wx0 + i2f(y[r3 &+ 1].toInt() & 255) * wx1
            let t18: Float = t17 + i2f(y[r3 &+ 2].toInt() & 255) * wx2
            let v3: Float = t18 + i2f(y[r3 &+ 3].toInt() & 255) * wx3
            let acc: Float = v0 * wy0 + v1 * wy1 + v2 * wy2 + v3 * wy3
            let a: Int32 = (y[r1 &+ 1].toInt() & 255)
            let b: Int32 = (y[r1 &+ 2].toInt() & 255)
            let c: Int32 = (y[r2 &+ 1].toInt() & 255)
            let d: Int32 = (y[r2 &+ 2].toInt() & 255)
            let lo: Float = kmin(kmin(a, b), kmin(c, d)).toFloat()
            let hi: Float = kmax(kmax(a, b), kmax(c, d)).toFloat()
            return (acc < lo ? lo : (acc > hi ? hi : acc))
        }
        let x0: Int32 = ix.coerceIn(0, w &- 1)
        let x1: Int32 = (ix &+ 1).coerceIn(0, w &- 1)
        let y0: Int32 = iy.coerceIn(0, h &- 1)
        let y1: Int32 = (iy &+ 1).coerceIn(0, h &- 1)
        let a: Float = i2f(y[y0 &* w &+ x0].toInt() & 255)
        let b: Float = i2f(y[y0 &* w &+ x1].toInt() & 255)
        let c: Float = i2f(y[y1 &* w &+ x0].toInt() & 255)
        let d: Float = i2f(y[y1 &* w &+ x1].toInt() & 255)
        let t19: Float = (a + (b - a) * fx) * (1.0 - fy)
        return t19 + (c + (d - c) * fx) * fy
    }

    static func sampleChromaBilin(_ ch: ByteArray, _ cw: Int32, _ chh: Int32, _ fxPos: Float, _ fyPos: Float) -> Float {
        let cx: Float = (fxPos * 0.5 - 0.25).coerceIn(0.0, i2f(cw &- 1))
        let cy: Float = (fyPos * 0.5 - 0.25).coerceIn(0.0, i2f(chh &- 1))
        let x0: Int32 = cx.toInt()
        let y0: Int32 = cy.toInt()
        let x1: Int32 = kmin(cw &- 1, x0 &+ 1)
        let y1: Int32 = kmin(chh &- 1, y0 &+ 1)
        let fx: Float = cx - i2f(x0)
        let fy: Float = cy - i2f(y0)
        let o0: Int32 = y0 &* cw
        let o1: Int32 = y1 &* cw
        let v00: Float = i2f((ch[o0 &+ x0].toInt() & 255) &- 128) * 2.0
        let v10: Float = i2f((ch[o0 &+ x1].toInt() & 255) &- 128) * 2.0
        let v01: Float = i2f((ch[o1 &+ x0].toInt() & 255) &- 128) * 2.0
        let v11: Float = i2f((ch[o1 &+ x1].toInt() & 255) &- 128) * 2.0
        let top: Float = v00 + (v10 - v00) * fx
        let bot: Float = v01 + (v11 - v01) * fx
        return top + (bot - top) * fy
    }

    static func mergeCompacts1x(frames: KList<MultiFrame.Compact>, w: Int32, h: Int32, iso: Int32 = 100, rawMode: Bool = false, hdrGain: FloatArray? = nil, hdrW: Int32 = 0, hdrH: Int32 = 0, progress: ((Int32) -> Void)? = nil, proc: @escaping (IntArray, Int32, Int32) -> Void) throws -> Bitmap {
        if !(frames.isNotEmpty()) { throw LunaError("require") }
        let t0: Int64 = SystemClock.elapsedRealtime()
        let baseC: MultiFrame.Compact = frames[0]
        let baseY: ByteArray = baseC.y
        let baseS: FloatArray = MultiFrame.lumaDownY(baseY, w, h, 4)
        let n: Int32 = frames.size &- 1
        let trArr: KArray<MultiFrame.SimTransform?> = KArray<MultiFrame.SimTransform?>(n) { _ in nil }
        let doneFrames: AtomicInteger = AtomicInteger(0)
        if n > 0 {
            DspPool.parallelRange(count: n, maxThreads: kmin(n, 6), body: { (from: Int32, to: Int32, _: Int32) -> Void in
                for k in Swift.stride(from: from, to: to, by: 1) {
                    let i: Int32 = k &+ 1
                    do {
                        let fc: MultiFrame.Compact = frames[i]
                        let c: IntArray = MultiFrame.coarse(baseS, MultiFrame.lumaDownY(fc.y, w, h, 4), w / 4, h / 4)
                        let tr: MultiFrame.SimTransform = MultiFrame.refineSimilarityY(baseY, fc.y, w, h, c)
                        if MultiFrame.maxCornerShift(tr, w, h) <= 28.0 {
                            trArr[k] = tr
                        }
                    } catch {
                    }
                    progress?(15 &* doneFrames.incrementAndGet() / frames.size)
                }
            })
        }
        let tAligned: Int64 = SystemClock.elapsedRealtime()
        let all: KList<MultiFrame.Compact> = KList<MultiFrame.Compact>(frames.size)
        let trs: KList<MultiFrame.SimTransform> = KList<MultiFrame.SimTransform>(frames.size)
        _ = all.add(baseC)
        _ = trs.add(MultiFrame.SimTransform(tx: 0.0, ty: 0.0, s: 0.0, r: 0.0))
        for k in Swift.stride(from: Int32(0), to: n, by: 1) {
            guard let t = trArr[k] else {
                continue
            }
            _ = all.add(frames[k &+ 1])
            _ = trs.add(t)
        }
        let nf: Int32 = all.size
        MultiFrame.lastUsed = nf
        MultiFrame.lastAlignMs = tAligned &- t0
        let cx: Float = i2f(w) * 0.5
        let cy: Float = i2f(h) * 0.5
        let fwdA: FloatArray = FloatArray(nf, { (it: Int32) -> Float in
            return 1.0 + trs[it].s
        })
        let fwdR: FloatArray = FloatArray(nf, { (it: Int32) -> Float in
            return trs[it].r
        })
        let fwdTx: FloatArray = FloatArray(nf, { (it: Int32) -> Float in
            return trs[it].tx
        })
        let fwdTy: FloatArray = FloatArray(nf, { (it: Int32) -> Float in
            return trs[it].ty
        })
        var sdSh: Float = (rawMode ? 14.0 : 9.0)
        var sdHi: Float = (rawMode ? 8.0 : 5.5)
        if nf >= 2 {
            let histSh: IntArray = IntArray(256)
            let histHi: IntArray = IntArray(256)
            var cntSh: Int64 = 0
            var cntHi: Int64 = 0
            let f1y: ByteArray = all[1].y
            let a1: Float = fwdA[1]
            let r1: Float = fwdR[1]
            let tx1: Float = fwdTx[1]
            let ty1: Float = fwdTy[1]
            let yStep: Int32 = kmax(6, h / 64)
            let xStep: Int32 = kmax(6, w / 96)
            var y: Int32 = 6
            while y < h &- 6 {
                let dy: Float = i2f(y) - cy
                var x: Int32 = 6
                while x < w &- 6 {
                    let dx: Float = i2f(x) - cx
                    let sx: Float = cx + tx1 + a1 * dx - r1 * dy
                    let sy: Float = cy + ty1 + r1 * dx + a1 * dy
                    if sx >= 2.0 && sx < i2f(w) - 3.0 && sy >= 2.0 && sy < i2f(h) - 3.0 {
                        let v0: Float = i2f(baseY[y &* w &+ x].toInt() & 255)
                        let v1: Float = MultiFrame.sampleYCrFast(f1y, w, h, sx, sy)
                        let d: Int32 = kabs(v1 - v0).toInt().coerceIn(0, 255)
                        if v0 < 75.0 {
                            histSh[d] &+= 1
                            cntSh &+= 1
                        } else {
                            histHi[d] &+= 1
                            cntHi &+= 1
                        }
                    }
                    x &+= xStep
                }
                y &+= yStep
            }
            func madOf(_ hist: IntArray, _ cnt: Int64, _ def: Float) -> Float {
                if cnt < 64 {
                    return def
                }
                let half: Int64 = cnt / 2
                var acc: Int64 = 0
                for i in Swift.stride(from: Int32(0), to: 256, by: 1) {
                    acc &+= i2l(hist[i])
                    if acc >= half {
                        return (i2f(i) + 0.5) * 1.4826
                    }
                }
                return def
            }
            sdSh = madOf(histSh, cntSh, sdSh).coerceIn(3.5, 30.0)
            sdHi = madOf(histHi, cntHi, sdHi).coerceIn(2.2, 20.0)
        }
        let isoBoost: Float = ((i2f(iso) - 100.0) / 900.0).coerceIn(0.0, 1.0)
        let thrSh: Float = (sdSh * (rawMode ? 2.85 : 2.60) + 5.0 * isoBoost).coerceIn(11.0, 70.0)
        let thrHi: Float = (sdHi * (rawMode ? 2.55 : 2.35) + 2.5 * isoBoost).coerceIn(7.0, 42.0)
        let crwTable: FloatArray = (rawMode || iso >= 200 ? MultiFrame.CRW_DARK : MultiFrame.CRW)
        let cw: Int32 = baseC.cw
        let chh: Int32 = (h &+ 1) / 2
        let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, MultiFrame.coreCap)
        let yHalf: ByteArray = ByteArray(cw &* chh)
        let cCb: FloatArray = FloatArray(cw &* chh)
        let cCr: FloatArray = FloatArray(cw &* chh)
        let tCbH: FloatArray = FloatArray(cw &* chh)
        let tCrH: FloatArray = FloatArray(cw &* chh)
        let dCbH: FloatArray = FloatArray(cw &* chh)
        let dCrH: FloatArray = FloatArray(cw &* chh)
        let inv2ChThr2: Float = 0.5 / (thrSh * thrSh)
        let chCut: Float = 2.6 * thrSh
        do {
            let cbBand: Int32 = 32
            let nCb: Int32 = (chh &+ cbBand &- 1) / cbBand
            DspPool.parallelRange(count: nCb, maxThreads: cores, body: { (bFrom: Int32, bTo: Int32, _: Int32) -> Void in
                for bi in Swift.stride(from: bFrom, to: bTo, by: 1) {
                    let cy0: Int32 = bi &* cbBand
                    let cy1: Int32 = kmin(chh, cy0 &+ cbBand)
                    for cyi in Swift.stride(from: cy0, to: cy1, by: 1) {
                        let fy: Int32 = kmin(h &- 1, cyi &* 2)
                        let fy1: Int32 = kmin(h &- 1, fy &+ 1)
                        let dy: Float = (i2f(cyi &* 2) + 0.5) - cy
                        let cRo: Int32 = cyi &* cw
                        let yRo0: Int32 = fy &* w
                        let yRo1: Int32 = fy1 &* w
                        for cxi in Swift.stride(from: Int32(0), to: cw, by: 1) {
                            let fx: Int32 = kmin(w &- 1, cxi &* 2)
                            let fx1: Int32 = kmin(w &- 1, fx &+ 1)
                            let t20: Int32 = (baseY[yRo0 &+ fx].toInt() & 255) &+ (baseY[yRo0 &+ fx1].toInt() & 255)
                            let t21: Int32 = t20 &+ (baseY[yRo1 &+ fx].toInt() & 255) &+ (baseY[yRo1 &+ fx1].toInt() & 255)
                            let y0: Int32 = ((t21 &+ 2) &>> 2)
                            yHalf[cRo &+ cxi] = y0.toByte()
                            var accCb: Float = i2f((baseC.cb[cRo &+ cxi].toInt() & 255) &- 128) * 2.0
                            var accCr: Float = i2f((baseC.cr[cRo &+ cxi].toInt() & 255) &- 128) * 2.0
                            var accW: Float = 1.0
                            if nf > 1 {
                                let dx: Float = (i2f(cxi &* 2) + 0.5) - cx
                                for k in Swift.stride(from: Int32(1), to: nf, by: 1) {
                                    let sx: Float = cx + fwdTx[k] + fwdA[k] * dx - fwdR[k] * dy
                                    let sy: Float = cy + fwdTy[k] + fwdR[k] * dx + fwdA[k] * dy
                                    if sx < 1.0 || sx > i2f(w) - 2.0 || sy < 1.0 || sy > i2f(h) - 2.0 {
                                        continue
                                    }
                                    let fc: MultiFrame.Compact = all[k]
                                    let yk: Int32 = (fc.y[sy.toInt() &* w &+ sx.toInt()].toInt() & 255)
                                    let d: Float = kabs(yk &- y0).toFloat()
                                    if d >= chCut {
                                        continue
                                    }
                                    let wt: Float = MultiFrame.fastExpNeg(d * d * inv2ChThr2)
                                    accCb += MultiFrame.sampleChromaBilin(fc.cb, fc.cw, chh, sx, sy) * wt
                                    accCr += MultiFrame.sampleChromaBilin(fc.cr, fc.cw, chh, sx, sy) * wt
                                    accW += wt
                                }
                            }
                            let invW: Float = 1.0 / accW
                            cCb[cRo &+ cxi] = accCb * invW
                            cCr[cRo &+ cxi] = accCr * invW
                        }
                    }
                }
            })
            let hrC: Int32 = 3
            let cswM: FloatArray = FloatArray(2 &* hrC &+ 1, { (it: Int32) -> Float in
                return kexp((i2d((0 &- (it &- hrC)) &* (it &- hrC)) / (2.0 * 2.2 * 2.2))).toFloat()
            })
            let crwM: FloatArray = FloatArray(256, { (it: Int32) -> Float in
                return kexp((i2d(0 &- (it &* it)) / (2.0 * 36.0 * 36.0))).toFloat()
            })
            DspPool.parallelRange(count: nCb, maxThreads: cores, body: { (bFrom: Int32, bTo: Int32, _: Int32) -> Void in
                for bi in Swift.stride(from: bFrom, to: bTo, by: 1) {
                    let cy0: Int32 = bi &* cbBand
                    let cy1: Int32 = kmin(chh, cy0 &+ cbBand)
                    for cyi in Swift.stride(from: cy0, to: cy1, by: 1) {
                        let ro: Int32 = cyi &* cw
                        for cxi in Swift.stride(from: Int32(0), to: cw, by: 1) {
                            let gc: Int32 = (yHalf[ro &+ cxi].toInt() & 255)
                            var sb: Float = 0.0
                            var sr: Float = 0.0
                            var sw: Float = 0.0
                            for d in Swift.stride(from: (0 &- hrC), through: hrC, by: 1) {
                                let xx: Int32 = (cxi &+ d).coerceIn(0, cw &- 1)
                                let wg: Float = cswM[d &+ hrC] * crwM[kabs((yHalf[ro &+ xx].toInt() & 255) &- gc)]
                                sb += cCb[ro &+ xx] * wg
                                sr += cCr[ro &+ xx] * wg
                                sw += wg
                            }
                            tCbH[ro &+ cxi] = sb / sw
                            tCrH[ro &+ cxi] = sr / sw
                        }
                    }
                }
            })
            DspPool.parallelRange(count: nCb, maxThreads: cores, body: { (bFrom: Int32, bTo: Int32, _: Int32) -> Void in
                for bi in Swift.stride(from: bFrom, to: bTo, by: 1) {
                    let cy0: Int32 = bi &* cbBand
                    let cy1: Int32 = kmin(chh, cy0 &+ cbBand)
                    for cyi in Swift.stride(from: cy0, to: cy1, by: 1) {
                        let ro: Int32 = cyi &* cw
                        for cxi in Swift.stride(from: Int32(0), to: cw, by: 1) {
                            let gc: Int32 = (yHalf[ro &+ cxi].toInt() & 255)
                            var sb: Float = 0.0
                            var sr: Float = 0.0
                            var sw: Float = 0.0
                            for d in Swift.stride(from: (0 &- hrC), through: hrC, by: 1) {
                                let yy: Int32 = (cyi &+ d).coerceIn(0, chh &- 1)
                                let idx: Int32 = yy &* cw &+ cxi
                                let wg: Float = cswM[d &+ hrC] * crwM[kabs((yHalf[idx].toInt() & 255) &- gc)]
                                sb += tCbH[idx] * wg
                                sr += tCrH[idx] * wg
                                sw += wg
                            }
                            dCbH[ro &+ cxi] = sb / sw
                            dCrH[ro &+ cxi] = sr / sw
                        }
                    }
                }
            })
        }
        let useHdr: Bool = hdrGain != nil && hdrW >= 2 && hdrH >= 2
        let hxi0: IntArray? = (useHdr ? IntArray(w) : nil)
        let hxi1: IntArray? = (useHdr ? IntArray(w) : nil)
        let hxw: FloatArray? = (useHdr ? FloatArray(w) : nil)
        if useHdr && hxi0 != nil && hxi1 != nil && hxw != nil {
            for i in Swift.stride(from: Int32(0), to: w, by: 1) {
                let fx: Float = ((i2f(i) + 0.5) / i2f(w) * i2f(hdrW) - 0.5).coerceIn(0.0, i2f(hdrW &- 1))
                let ix: Int32 = fx.toInt()
                hxi0![i] = ix
                hxi1![i] = kmin(hdrW &- 1, ix &+ 1)
                hxw![i] = fx - i2f(ix)
            }
        }
        let inv2T2Tab: FloatArray = FloatArray(256)
        let cutTab: FloatArray = FloatArray(256)
        for b in Swift.stride(from: Int32(0), to: 256, by: 1) {
            let tSh: Float
            if b < 90 {
                let u: Float = 1.0 - i2f(b) / 90.0
                tSh = thrHi + (thrSh - thrHi) * (u * u * (3.0 - 2.0 * u))
            } else {
                tSh = thrHi
            }
            inv2T2Tab[b] = 0.5 / (tSh * tSh)
            cutTab[b] = 2.5 * tSh
        }
        let out: Bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        let band: Int32 = 64
        let bands: Int32 = (h &+ band &- 1) / band
        let outLock: AnyObject = NSObject()
        let done: AtomicInteger = AtomicInteger(0)
        let nextBand: AtomicInteger = AtomicInteger(0)
        DspPool.parallelWorkers(cores, { (_: Int32) -> Void in
            let px: IntArray = IntArray(w &* band)
            while true {
                let bi: Int32 = nextBand.getAndIncrement()
                if bi >= bands {
                    break
                }
                let y0: Int32 = bi &* band
                let y1: Int32 = kmin(h, y0 &+ band)
                let bh: Int32 = y1 &- y0
                for j in Swift.stride(from: Int32(0), to: bh, by: 1) {
                    let y: Int32 = y0 &+ j
                    let dy: Float = i2f(y) - cy
                    let o: Int32 = j &* w
                    let baseRow: Int32 = y &* w
                    let yUp: Int32 = kmax(0, y &- 1) &* w
                    let yDn: Int32 = kmin(h &- 1, y &+ 1) &* w
                    let fyc: Float = (i2f(y) * 0.5 - 0.25).coerceIn(0.0, i2f(chh &- 1))
                    let cy0: Int32 = fyc.toInt()
                    let cy1: Int32 = kmin(chh &- 1, cy0 &+ 1)
                    let wyc: Float = fyc - i2f(cy0)
                    let cRow0: Int32 = cy0 &* cw
                    let cRow1: Int32 = cy1 &* cw
                    var hy0: Int32 = 0
                    var hy1: Int32 = 0
                    var hyw: Float = 0.0
                    if useHdr {
                        let fyh: Float = ((i2f(y) + 0.5) / i2f(h) * i2f(hdrH) - 0.5).coerceIn(0.0, i2f(hdrH &- 1))
                        let iyh: Int32 = fyh.toInt()
                        hy0 = iyh &* hdrW
                        hy1 = kmin(hdrH &- 1, iyh &+ 1) &* hdrW
                        hyw = fyh - i2f(iyh)
                    }
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        var b0i: Int32 = (baseY[baseRow &+ x].toInt() & 255)
                        let xm: Int32 = (x > 0 ? x &- 1 : 0)
                        let xp: Int32 = (x &+ 1 < w ? x &+ 1 : w &- 1)
                        let vL: Int32 = (baseY[baseRow &+ xm].toInt() & 255)
                        let vR: Int32 = (baseY[baseRow &+ xp].toInt() & 255)
                        let vU: Int32 = (baseY[yUp &+ x].toInt() & 255)
                        let vD: Int32 = (baseY[yDn &+ x].toInt() & 255)
                        let max4: Int32 = kmax(kmax(vL, vR), kmax(vU, vD))
                        let min4: Int32 = kmin(kmin(vL, vR), kmin(vU, vD))
                        if b0i < 120 && b0i > max4 &+ 12 {
                            b0i = max4 &+ 1
                        }
                        var accY: Float = b0i.toFloat()
                        var accW: Float = 1.0
                        if nf > 1 {
                            let locSpan: Int32 = kmax(b0i, max4) &- kmin(b0i, min4)
                            let inv2T2: Float = inv2T2Tab[b0i]
                            let cut: Float = cutTab[b0i]
                            let dx: Float = i2f(x) - cx
                            for k in Swift.stride(from: Int32(1), to: nf, by: 1) {
                                let sx: Float = cx + fwdTx[k] + fwdA[k] * dx - fwdR[k] * dy
                                let sy: Float = cy + fwdTy[k] + fwdR[k] * dx + fwdA[k] * dy
                                if sx < 1.0 || sx > i2f(w) - 2.0 || sy < 1.0 || sy > i2f(h) - 2.0 {
                                    continue
                                }
                                let yk: Float = MultiFrame.sampleYCrFast(all[k].y, w, h, sx, sy)
                                let dEff: Float = kabs(yk - i2f(b0i)) - 0.12 * i2f(locSpan)
                                if dEff >= cut {
                                    continue
                                }
                                let wt: Float = (dEff <= 0.0 ? 1.0 : MultiFrame.fastExpNeg(dEff * dEff * inv2T2))
                                accY += yk * wt
                                accW += wt
                            }
                        }
                        var yv: Float = accY / accW
                        let fxc: Float = (i2f(x) * 0.5 - 0.25).coerceIn(0.0, i2f(cw &- 1))
                        let cx0: Int32 = fxc.toInt()
                        let cx1: Int32 = kmin(cw &- 1, cx0 &+ 1)
                        let wxc: Float = fxc - i2f(cx0)
                        let cbTop: Float = dCbH[cRow0 &+ cx0] + (dCbH[cRow0 &+ cx1] - dCbH[cRow0 &+ cx0]) * wxc
                        let cbBot: Float = dCbH[cRow1 &+ cx0] + (dCbH[cRow1 &+ cx1] - dCbH[cRow1 &+ cx0]) * wxc
                        var cbv: Float = cbTop + (cbBot - cbTop) * wyc
                        let crTop: Float = dCrH[cRow0 &+ cx0] + (dCrH[cRow0 &+ cx1] - dCrH[cRow0 &+ cx0]) * wxc
                        let crBot: Float = dCrH[cRow1 &+ cx0] + (dCrH[cRow1 &+ cx1] - dCrH[cRow1 &+ cx0]) * wxc
                        var crv: Float = crTop + (crBot - crTop) * wyc
                        if useHdr && hdrGain != nil && hxi0 != nil && hxi1 != nil && hxw != nil {
                            let xa: Int32 = hxi0![x]
                            let xb: Int32 = hxi1![x]
                            let wxH: Float = hxw![x]
                            let topG: Float = hdrGain![hy0 &+ xa] + (hdrGain![hy0 &+ xb] - hdrGain![hy0 &+ xa]) * wxH
                            let botG: Float = hdrGain![hy1 &+ xa] + (hdrGain![hy1 &+ xb] - hdrGain![hy1 &+ xa]) * wxH
                            let gHdr: Float = topG + (botG - topG) * hyw
                            let yRaw: Float = yv * gHdr
                            let yNew: Float
                            if yRaw > 224.0 {
                                let over: Float = yRaw - 224.0
                                yNew = 224.0 + 31.0 * (over / (over + 31.0))
                            } else {
                                yNew = yRaw.coerceIn(0.0, 255.0)
                            }
                            let kChr: Float = (1.0 + (gHdr - 1.0) * 0.72).coerceIn(0.70, 1.50) * (1.0 - ((yNew - 234.0) / 21.0).coerceIn(0.0, 1.0) * 0.50)
                            yv = yNew
                            cbv *= kChr
                            crv *= kChr
                        }
                        let r: Int32 = f2i(yv + crv + 0.5).coerceIn(0, 255)
                        let g: Int32 = f2i(yv - 0.5094 * crv - 0.1942 * cbv + 0.5).coerceIn(0, 255)
                        let b: Int32 = f2i(yv + cbv + 0.5).coerceIn(0, 255)
                        px[o &+ x] = ((0xFF &<< 24) | (r &<< 16) | (g &<< 8) | b)
                    }
                }
                proc(px, 0, w &* bh)
                do {
                    let m22 = Monitor(outLock); m22.enter(); defer { m22.leave() }
                    out.setPixels(px, 0, w, 0, y0, w, bh)
                }
                progress?(15 &+ 85 &* done.incrementAndGet() / bands)
            }
        })
        MultiFrame.lastFuseMs = SystemClock.elapsedRealtime() &- tAligned
        return out
    }

    static func fuseCore(all: KList<MultiFrame.Compact>, trs: KList<MultiFrame.SimTransform>, w: Int32, h: Int32, iso: Int32, progress: ((Int32) -> Void)?, rawMode: Bool = false, hdrGain: FloatArray? = nil, hdrW: Int32 = 0, hdrH: Int32 = 0, proc: @escaping (IntArray, Int32, Int32) -> Void) -> Bitmap {
        let baseC: MultiFrame.Compact = all[0]
        let baseY: ByteArray = baseC.y
        let nf: Int32 = all.size
        let cx: Float = i2f(w) * 0.5
        let cy: Float = i2f(h) * 0.5
        let invA: FloatArray = FloatArray(nf)
        let invB: FloatArray = FloatArray(nf)
        let txArr: FloatArray = FloatArray(nf)
        let tyArr: FloatArray = FloatArray(nf)
        let yExtra: IntArray = IntArray(nf)
        for k in Swift.stride(from: Int32(0), to: nf, by: 1) {
            let t: MultiFrame.SimTransform = trs[k]
            let a: Float = 1.0 + t.s
            let det: Float = a * a + t.r * t.r
            invA[k] = a / det
            invB[k] = (-t.r) / det
            txArr[k] = t.tx
            tyArr[k] = t.ty
            yExtra[k] = f2i(kabs(invB[k] / invA[k]) * (i2f(w) * 0.5)) &+ 4
        }
        let isoLift: Float = ((i2f(iso) - 100.0) / 800.0).coerceIn(0.0, 1.5)
        let baseThr: Float = (rawMode ? 32.0 + 22.0 * isoLift : 20.0 + 18.0 * isoLift)
        let shadowCut: Float = (rawMode ? 90.0 : 70.0)
        let shadowBoost: Float = (rawMode ? 0.55 : 0.35)
        let crwTable: FloatArray = (rawMode || iso >= 400 ? MultiFrame.CRW_DARK : MultiFrame.CRW)
        let useHdr: Bool = hdrGain != nil && hdrW >= 2 && hdrH >= 2
        let ow: Int32 = w &* MultiFrame.SCALE
        let oh: Int32 = h &* MultiFrame.SCALE
        let out: Bitmap = Bitmap.createBitmap(ow, oh, Bitmap.Config.ARGB_8888)
        let band: Int32 = 96
        let bands: Int32 = (oh &+ band &- 1) / band
        let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, MultiFrame.coreCap)
        let outLock: AnyObject = NSObject()
        let lambda: Float = 0.14
        let done: AtomicInteger = AtomicInteger(0)
        let nextBand: AtomicInteger = AtomicInteger(0)
        let bxi: IntArray = IntArray(ow)
        let bxw: FloatArray = FloatArray(ow &* 4)
        let cxf: FloatArray = FloatArray(ow)
        for i in Swift.stride(from: Int32(0), to: ow, by: 1) {
            let rx: Float = ((i2f(i) - 0.5) / i2f(MultiFrame.SCALE)).coerceIn(0.0, i2f(w &- 1))
            let ix: Int32 = rx.toInt()
            bxi[i] = ix
            cxf[i] = rx - i2f(ix)
            MultiFrame.cr(rx - i2f(ix), bxw, i &* 4)
        }
        let hxi0: IntArray? = (useHdr ? IntArray(ow) : nil)
        let hxi1: IntArray? = (useHdr ? IntArray(ow) : nil)
        let hxw: FloatArray? = (useHdr ? FloatArray(ow) : nil)
        if useHdr && hxi0 != nil && hxi1 != nil && hxw != nil {
            for i in Swift.stride(from: Int32(0), to: ow, by: 1) {
                let fx: Float = ((i2f(i) + 0.5) / i2f(ow) * i2f(hdrW) - 0.5).coerceIn(0.0, i2f(hdrW &- 1))
                let ix: Int32 = fx.toInt()
                hxi0![i] = ix
                hxi1![i] = kmin(hdrW &- 1, ix &+ 1)
                hxw![i] = fx - i2f(ix)
            }
        }
        let crRows: Int32 = band / MultiFrame.SCALE &+ 8 &+ 2 &* MultiFrame.CR
        let wLimit: Float = i2f(w) - 1.001
        let hLimit: Float = i2f(h) - 1.001
        IntStream.range(0, cores).parallel().forEach({ (_: Int32) -> Void in
            let accY: FloatArray = FloatArray(ow &* band)
            let accW: FloatArray = FloatArray(ow &* band)
            let accCb: FloatArray = FloatArray(w &* crRows)
            let accCr: FloatArray = FloatArray(w &* crRows)
            let accCw: FloatArray = FloatArray(w &* crRows)
            let tCb: FloatArray = FloatArray(w &* crRows)
            let tCr: FloatArray = FloatArray(w &* crRows)
            let dCb: FloatArray = FloatArray(w &* crRows)
            let dCr: FloatArray = FloatArray(w &* crRows)
            let px: IntArray = IntArray(ow &* band)
            let rowY: KArray<FloatArray> = KArray<FloatArray>(crRows, { (_: Int32) -> FloatArray in
                return FloatArray(ow)
            })
            let rowCb: KArray<FloatArray> = KArray<FloatArray>(crRows, { (_: Int32) -> FloatArray in
                return FloatArray(ow)
            })
            let rowCr: KArray<FloatArray> = KArray<FloatArray>(crRows, { (_: Int32) -> FloatArray in
                return FloatArray(ow)
            })
            let yline: FloatArray = FloatArray(w)
            let wy: FloatArray = FloatArray(4)
            while true {
                let bi: Int32 = nextBand.getAndIncrement()
                if bi >= bands {
                    break
                }
                let y0: Int32 = bi &* band
                let y1: Int32 = kmin(oh, y0 &+ band)
                let bh: Int32 = y1 &- y0
                let rb: Int32 = kmax(0, f2i((i2f(y0) - 0.5) / i2f(MultiFrame.SCALE)) &- 1)
                let re: Int32 = kmin(h &- 1, f2i((i2f(y1 &- 1) - 0.5) / i2f(MultiFrame.SCALE)) &+ 2)
                let rbA: Int32 = kmax(0, rb &- MultiFrame.CR)
                let reA: Int32 = kmin(h &- 1, re &+ MultiFrame.CR)
                let nrA: Int32 = reA &- rbA &+ 1
                Arrays.fill(accY, 0, ow &* bh, 0.0)
                Arrays.fill(accW, 0, ow &* bh, 0.0)
                Arrays.fill(accCb, 0, w &* nrA, 0.0)
                Arrays.fill(accCr, 0, w &* nrA, 0.0)
                Arrays.fill(accCw, 0, w &* nrA, 0.0)
                let minNeedRy: Float = kmin((i2f(y0 &- 3) - 0.5) / i2f(MultiFrame.SCALE), rbA.toFloat())
                let maxNeedRy: Float = kmax((i2f(y1 &+ 2) - 0.5) / i2f(MultiFrame.SCALE), reA.toFloat())
                for k in Swift.stride(from: Int32(0), to: nf, by: 1) {
                    let fc: MultiFrame.Compact = all[k]
                    let fyb: ByteArray = fc.y
                    let fcb: ByteArray = fc.cb
                    let fcr: ByteArray = fc.cr
                    let fcw: Int32 = fc.cw
                    let ia: Float = invA[k]
                    let ib: Float = invB[k]
                    let ttx: Float = txArr[k]
                    let tty: Float = tyArr[k]
                    let yLo: Int32 = kmax(0, f2i(cy + tty + (minNeedRy - cy) / ia) &- yExtra[k])
                    let yHi: Int32 = kmin(h &- 1, f2i(cy + tty + (maxNeedRy - cy) / ia) &+ yExtra[k])
                    let ux0: Float = (-cx) - ttx
                    for y in Swift.stride(from: yLo, through: yHi, by: 1) {
                        let uy: Float = (i2f(y) - cy) - tty
                        var rx: Float = cx + ia * ux0 - ib * uy
                        var ry: Float = cy + ib * ux0 + ia * uy
                        let yRow: Int32 = y &* w
                        let cRow: Int32 = (y &>> 1) &* fcw
                        for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                            let oyf: Float = i2f(MultiFrame.SCALE) * ry + 0.5
                            let oy: Int32 = (oyf >= 0.0 ? oyf.toInt() : oyf.toInt() &- 1)
                            let lumaIn: Bool = (oy &+ 2 >= y0 && oy &- 2 < y1)
                            let byp: Int32 = mathRound(ry)
                            let bxp: Int32 = mathRound(rx)
                            let chromaIn: Bool = ((byp >= rbA && byp <= reA) && (bxp >= 0 && bxp < w))
                            if lumaIn || chromaIn {
                                let yv: Float = i2f(fyb[yRow &+ x].toInt() & 255)
                                var wt: Float = 1.0
                                if k > 0 {
                                    if rx >= 0.0 && rx < wLimit && ry >= 0.0 && ry < hLimit {
                                        let rxi: Int32 = rx.toInt()
                                        let ryi: Int32 = ry.toInt()
                                        let frx: Float = rx - i2f(rxi)
                                        let fry: Float = ry - i2f(ryi)
                                        let bo: Int32 = ryi &* w &+ rxi
                                        let b00: Int32 = (baseY[bo].toInt() & 255)
                                        let b10: Int32 = (baseY[bo &+ 1].toInt() & 255)
                                        let b01: Int32 = (baseY[bo &+ w].toInt() & 255)
                                        let b11: Int32 = (baseY[bo &+ w &+ 1].toInt() & 255)
                                        let top: Float = i2f(b00) + i2f(b10 &- b00) * frx
                                        let bot: Float = i2f(b01) + i2f(b11 &- b01) * frx
                                        let refY: Float = top + (bot - top) * fry
                                        let locMin: Int32 = kmin(kmin(b00, b10), kmin(b01, b11))
                                        let locMax: Int32 = kmax(kmax(b00, b10), kmax(b01, b11))
                                        let dEff: Float = kmax(0.0, kabs(yv - refY) - 0.14 * i2f(locMax &- locMin))
                                        let thr: Float = (refY < shadowCut ? baseThr * (1.0 + shadowBoost * (1.0 - refY / shadowCut)) : baseThr)
                                        let r2: Float = (dEff * dEff) / (thr * thr)
                                        wt = 1.0 / (1.0 + r2)
                                        if r2 > 2.25 {
                                            wt *= wt
                                        }
                                    } else {
                                        wt = 0.35
                                    }
                                }
                                if lumaIn {
                                    let cyIdx: Int32 = mathRound(oyf)
                                    let fy: Float = (oyf - i2f(cyIdx) + 0.5).coerceIn(0.0, 1.0)
                                    let qy: Int32 = f2i(fy * i2f(MultiFrame.KQ &- 1) + 0.5).coerceIn(0, MultiFrame.KQ &- 1)
                                    let oxf: Float = i2f(MultiFrame.SCALE) * rx + 0.5
                                    let cxIdx: Int32 = mathRound(oxf)
                                    let fx: Float = (oxf - i2f(cxIdx) + 0.5).coerceIn(0.0, 1.0)
                                    let qx: Int32 = f2i(fx * i2f(MultiFrame.KQ &- 1) + 0.5).coerceIn(0, MultiFrame.KQ &- 1)
                                    let qyo: Int32 = qy &* 3
                                    let qxo: Int32 = qx &* 3
                                    let wx0: Float = MultiFrame.KTAB3[qxo]
                                    let wx1: Float = MultiFrame.KTAB3[qxo &+ 1]
                                    let wx2: Float = MultiFrame.KTAB3[qxo &+ 2]
                                    for jy in Swift.stride(from: Int32(0), through: 2, by: 1) {
                                        let yy: Int32 = cyIdx &- 1 &+ jy
                                        if yy < y0 || yy >= y1 {
                                            continue
                                        }
                                        let wy: Float = wt * MultiFrame.KTAB3[qyo &+ jy]
                                        let rowI: Int32 = (yy &- y0) &* ow
                                        let xm1: Int32 = cxIdx &- 1
                                        if xm1 >= 0 && xm1 &+ 2 < ow {
                                            let i0: Int32 = rowI &+ xm1
                                            let w0: Float = wy * wx0
                                            let w1: Float = wy * wx1
                                            let w2: Float = wy * wx2
                                            accY[i0] += yv * w0
                                            accW[i0] += w0
                                            accY[i0 &+ 1] += yv * w1
                                            accW[i0 &+ 1] += w1
                                            accY[i0 &+ 2] += yv * w2
                                            accW[i0 &+ 2] += w2
                                        } else {
                                            for jx in Swift.stride(from: Int32(0), through: 2, by: 1) {
                                                let xx: Int32 = xm1 &+ jx
                                                if xx < 0 || xx >= ow {
                                                    continue
                                                }
                                                let ww: Float = wy * MultiFrame.KTAB3[qxo &+ jx]
                                                let idx: Int32 = rowI &+ xx
                                                accY[idx] += yv * ww
                                                accW[idx] += ww
                                            }
                                        }
                                    }
                                }
                                if chromaIn {
                                    let cbv0: Float = i2f(((fcb[cRow &+ (x &>> 1)].toInt() & 255) &- 128) &* 2)
                                    let crv0: Float = i2f(((fcr[cRow &+ (x &>> 1)].toInt() & 255) &- 128) &* 2)
                                    let ci: Int32 = (byp &- rbA) &* w &+ bxp
                                    accCb[ci] += cbv0 * wt
                                    accCr[ci] += crv0 * wt
                                    accCw[ci] += wt
                                }
                            }
                            rx += ia
                            ry += ib
                        }
                    }
                }
                for i in Swift.stride(from: Int32(0), to: w &* nrA, by: 1) {
                    let cw: Float = accCw[i]
                    if cw > 1e-4 {
                        accCb[i] /= cw
                        accCr[i] /= cw
                    }
                }
                for r in Swift.stride(from: Int32(0), to: nrA, by: 1) {
                    let ro: Int32 = r &* w
                    let gro: Int32 = (rbA &+ r) &* w
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let gc: Int32 = (baseY[gro &+ x].toInt() & 255)
                        var sb: Float = 0.0
                        var sr: Float = 0.0
                        var sw: Float = 0.0
                        for d in Swift.stride(from: (0 &- MultiFrame.CR), through: MultiFrame.CR, by: 1) {
                            let xx: Int32 = (x &+ d).coerceIn(0, w &- 1)
                            let gv: Int32 = (baseY[gro &+ xx].toInt() & 255)
                            let wg: Float = MultiFrame.CSW[d &+ MultiFrame.CR] * crwTable[kabs(gv &- gc)]
                            sb += accCb[ro &+ xx] * wg
                            sr += accCr[ro &+ xx] * wg
                            sw += wg
                        }
                        tCb[ro &+ x] = sb / sw
                        tCr[ro &+ x] = sr / sw
                    }
                }
                for srow in Swift.stride(from: rb, through: re, by: 1) {
                    let r0: Int32 = srow &- rbA
                    let o: Int32 = (srow &- rb) &* w
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let gc: Int32 = (baseY[srow &* w &+ x].toInt() & 255)
                        var sb: Float = 0.0
                        var sr: Float = 0.0
                        var sw: Float = 0.0
                        for d in Swift.stride(from: (0 &- MultiFrame.CR), through: MultiFrame.CR, by: 1) {
                            let rr: Int32 = (r0 &+ d).coerceIn(0, nrA &- 1)
                            let gv: Int32 = (baseY[(rbA &+ rr) &* w &+ x].toInt() & 255)
                            let wg: Float = MultiFrame.CSW[d &+ MultiFrame.CR] * crwTable[kabs(gv &- gc)]
                            sb += tCb[rr &* w &+ x] * wg
                            sr += tCr[rr &* w &+ x] * wg
                            sw += wg
                        }
                        dCb[o &+ x] = sb / sw
                        dCr[o &+ x] = sr / sw
                    }
                }
                let nrB: Int32 = re &- rb &+ 1
                for r in Swift.stride(from: Int32(0), to: nrB, by: 1) {
                    let srow: Int32 = rb &+ r
                    let o: Int32 = r &* w
                    let rUp: Int32 = (r > 0 ? r &- 1 : 0) &* w
                    let rDn: Int32 = (r &+ 1 < nrB ? r &+ 1 : nrB &- 1) &* w
                    let yUp: Int32 = (srow > 0 ? srow &- 1 : 0) &* w
                    let yCur: Int32 = srow &* w
                    let yDn: Int32 = (srow &+ 1 < h ? srow &+ 1 : h &- 1) &* w
                    for x in Swift.stride(from: Int32(1), to: w &- 1, by: 1) {
                        let yc: Int32 = (baseY[yCur &+ x].toInt() & 255)
                        let yl: Int32 = (baseY[yCur &+ x &- 1].toInt() & 255)
                        let yr: Int32 = (baseY[yCur &+ x &+ 1].toInt() & 255)
                        let yu: Int32 = (baseY[yUp &+ x].toInt() & 255)
                        let yd: Int32 = (baseY[yDn &+ x].toInt() & 255)
                        let yMin: Int32 = kmin(yc, kmin(kmin(yl, yr), kmin(yu, yd)))
                        let yMax: Int32 = kmax(yc, kmax(kmax(yl, yr), kmax(yu, yd)))
                        let contrast: Int32 = yMax &- yMin
                        if contrast > 45 {
                            let c0b: Float = dCb[o &+ x]
                            let c0r: Float = dCr[o &+ x]
                            let c1b: Float = dCb[o &+ x &- 1]
                            let c1r: Float = dCr[o &+ x &- 1]
                            let c2b: Float = dCb[o &+ x &+ 1]
                            let c2r: Float = dCr[o &+ x &+ 1]
                            let c3b: Float = dCb[rUp &+ x]
                            let c3r: Float = dCr[rUp &+ x]
                            let c4b: Float = dCb[rDn &+ x]
                            let c4r: Float = dCr[rDn &+ x]
                            var bestB: Float = c0b
                            var bestR: Float = c0r
                            var bestMag: Float = kabs(c0b) + kabs(c0r)
                            let m1: Float = kabs(c1b) + kabs(c1r)
                            if m1 < bestMag {
                                bestMag = m1
                                bestB = c1b
                                bestR = c1r
                            }
                            let m2: Float = kabs(c2b) + kabs(c2r)
                            if m2 < bestMag {
                                bestMag = m2
                                bestB = c2b
                                bestR = c2r
                            }
                            let m3: Float = kabs(c3b) + kabs(c3r)
                            if m3 < bestMag {
                                bestMag = m3
                                bestB = c3b
                                bestR = c3r
                            }
                            let m4: Float = kabs(c4b) + kabs(c4r)
                            if m4 < bestMag {
                                bestMag = m4
                                bestB = c4b
                                bestR = c4r
                            }
                            let t: Float = ((i2f(contrast) - 45.0) / 75.0).coerceIn(0.0, 1.0)
                            let blend: Float = t * 0.78
                            dCb[o &+ x] = c0b + (bestB - c0b) * blend
                            dCr[o &+ x] = c0r + (bestR - c0r) * blend
                        }
                    }
                }
                for srow in Swift.stride(from: rb, through: re, by: 1) {
                    let ro: Int32 = srow &* w
                    let co: Int32 = (srow &- rb) &* w
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        yline[x] = i2f(baseY[ro &+ x].toInt() & 255)
                    }
                    let ry: FloatArray = rowY[srow &- rb]
                    let rcb: FloatArray = rowCb[srow &- rb]
                    let rcr: FloatArray = rowCr[srow &- rb]
                    for i in Swift.stride(from: Int32(0), to: ow, by: 1) {
                        let ia: Int32 = bxi[i]
                        let ib: Int32 = (ia &+ 1 < w ? ia &+ 1 : ia)
                        let c0: Int32 = ia &- 1
                        var yy: Float = 0.0
                        for k in Swift.stride(from: Int32(0), through: 3, by: 1) {
                            let col: Int32 = (c0 &+ k).coerceIn(0, w &- 1)
                            yy += yline[col] * bxw[i &* 4 &+ k]
                        }
                        let lo: Float = kmin(yline[ia], yline[ib])
                        let hi: Float = kmax(yline[ia], yline[ib])
                        ry[i] = yy.coerceIn(lo - 2.0, hi + 2.0)
                        let f: Float = cxf[i]
                        rcb[i] = dCb[co &+ ia] * (1.0 - f) + dCb[co &+ ib] * f
                        rcr[i] = dCr[co &+ ia] * (1.0 - f) + dCr[co &+ ib] * f
                    }
                }
                for j in Swift.stride(from: Int32(0), to: bh, by: 1) {
                    let oy: Int32 = y0 &+ j
                    let rYv: Float = ((i2f(oy) - 0.5) / i2f(MultiFrame.SCALE)).coerceIn(0.0, i2f(h &- 1))
                    let iy: Int32 = rYv.toInt()
                    let fyv: Float = rYv - i2f(iy)
                    MultiFrame.cr(fyv, wy, 0)
                    let i0: Int32 = (iy &- 1).coerceIn(0, h &- 1) &- rb
                    let i1: Int32 = iy.coerceIn(0, h &- 1) &- rb
                    let i2: Int32 = (iy &+ 1).coerceIn(0, h &- 1) &- rb
                    let i3: Int32 = (iy &+ 2).coerceIn(0, h &- 1) &- rb
                    let y0r: FloatArray = rowY[i0]
                    let y1r: FloatArray = rowY[i1]
                    let y2r: FloatArray = rowY[i2]
                    let y3r: FloatArray = rowY[i3]
                    let cb1: FloatArray = rowCb[i1]
                    let cb2: FloatArray = rowCb[i2]
                    let cr1: FloatArray = rowCr[i1]
                    let cr2: FloatArray = rowCr[i2]
                    var hy0: Int32 = 0
                    var hy1: Int32 = 0
                    var hyw: Float = 0.0
                    if useHdr {
                        let fyh: Float = ((i2f(oy) + 0.5) / i2f(oh) * i2f(hdrH) - 0.5).coerceIn(0.0, i2f(hdrH &- 1))
                        let iyh: Int32 = fyh.toInt()
                        hy0 = iyh &* hdrW
                        hy1 = kmin(hdrH &- 1, iyh &+ 1) &* hdrW
                        hyw = fyh - i2f(iyh)
                    }
                    for i in Swift.stride(from: Int32(0), to: ow, by: 1) {
                        let y1v: Float = y1r[i]
                        let y2v: Float = y2r[i]
                        let t23: Float = y0r[i] * wy[0] + y1v * wy[1] + y2v * wy[2]
                        let yb: Float = (t23 + y3r[i] * wy[3]).coerceIn(kmin(y1v, y2v) - 2.0, kmax(y1v, y2v) + 2.0).coerceIn(0.0, 255.0)
                        let idx: Int32 = j &* ow &+ i
                        var yv: Float = (accY[idx] + lambda * yb) / (accW[idx] + lambda)
                        var cbv: Float = cb1[i] * (1.0 - fyv) + cb2[i] * fyv
                        var crv: Float = cr1[i] * (1.0 - fyv) + cr2[i] * fyv
                        if useHdr && hdrGain != nil && hxi0 != nil && hxi1 != nil && hxw != nil {
                            let xa: Int32 = hxi0![i]
                            let xb: Int32 = hxi1![i]
                            let wx: Float = hxw![i]
                            let topG: Float = hdrGain![hy0 &+ xa] + (hdrGain![hy0 &+ xb] - hdrGain![hy0 &+ xa]) * wx
                            let botG: Float = hdrGain![hy1 &+ xa] + (hdrGain![hy1 &+ xb] - hdrGain![hy1 &+ xa]) * wx
                            let gHdr: Float = topG + (botG - topG) * hyw
                            let yRaw: Float = yv * gHdr
                            let yNew: Float
                            if yRaw > 220.0 {
                                let over: Float = yRaw - 220.0
                                yNew = 220.0 + 35.0 * (over / (over + 35.0))
                            } else {
                                yNew = yRaw.coerceIn(0.0, 255.0)
                            }
                            let kChr: Float = (1.0 + (gHdr - 1.0) * 0.30).coerceIn(0.65, 1.18) * (1.0 - ((yNew - 220.0) / 35.0).coerceIn(0.0, 1.0) * 0.65)
                            yv = yNew
                            cbv *= kChr
                            crv *= kChr
                        }
                        let r: Int32 = f2i(yv + crv + 0.5).coerceIn(0, 255)
                        let g: Int32 = f2i(yv - 0.5094 * crv - 0.1942 * cbv + 0.5).coerceIn(0, 255)
                        let b: Int32 = f2i(yv + cbv + 0.5).coerceIn(0, 255)
                        px[idx] = ((0xFF &<< 24) | (r &<< 16) | (g &<< 8) | b)
                    }
                }
                proc(px, 0, ow &* bh)
                do {
                    let m24 = Monitor(outLock); m24.enter(); defer { m24.leave() }
                    out.setPixels(px, 0, ow, 0, y0, ow, bh)
                }
                progress?(15 &+ 85 &* done.incrementAndGet() / bands)
            }
        })
        return out
    }

    static let K7: FloatArray = FloatArray([1.0 / 64.0, 6.0 / 64.0, 15.0 / 64.0, 20.0 / 64.0, 15.0 / 64.0, 6.0 / 64.0, 1.0 / 64.0] as [Float])
    static let K_FINE: FloatArray = FloatArray([0.0002, 0.0220, 0.2282, 0.4992, 0.2282, 0.0220, 0.0002])
    static func denoiseChroma(bmp: Bitmap, strength: Float = 1.0) {
        let w: Int32 = bmp.width
        let h: Int32 = bmp.height
        if w < 8 || h < 8 || strength <= 0.01 {
            return
        }
        let blend: Float = strength.coerceIn(0.0, 1.0)
        let hr: Int32 = 3
        let cswH: FloatArray = FloatArray(2 &* hr &+ 1, { (it: Int32) -> Float in
            return kexp((i2d((0 &- (it &- hr)) &* (it &- hr)) / (2.0 * 2.2 * 2.2))).toFloat()
        })
        let sigmaR: Double = (strength >= 0.95 ? 36.0 : 28.0)
        let crwH: FloatArray = FloatArray(256, { (it: Int32) -> Float in
            return kexp((i2d(0 &- (it &* it)) / (2.0 * sigmaR * sigmaR))).toFloat()
        })
        let sh: Int32 = 64
        let halo: Int32 = 8
        let strips: Int32 = (h &+ sh &- 1) / sh
        let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, MultiFrame.coreCap)
        let nextStrip: AtomicInteger = AtomicInteger(0)
        let maxA: Int32 = sh &+ 2 &* halo
        let hw: Int32 = (w &+ 1) / 2
        let maxHa: Int32 = (maxA &+ 1) / 2
        IntStream.range(0, cores).parallel().forEach({ (_: Int32) -> Void in
            let pix: IntArray = IntArray(w &* maxA)
            let yH: IntArray = IntArray(hw &* maxHa)
            let cbH: FloatArray = FloatArray(hw &* maxHa)
            let crH: FloatArray = FloatArray(hw &* maxHa)
            let tCb: FloatArray = FloatArray(hw &* maxHa)
            let tCr: FloatArray = FloatArray(hw &* maxHa)
            let out: IntArray = IntArray(w &* sh)
            while true {
                let si: Int32 = nextStrip.getAndIncrement()
                if si >= strips {
                    break
                }
                let y0: Int32 = si &* sh
                let y1: Int32 = kmin(h, y0 &+ sh)
                let ya: Int32 = kmax(0, y0 &- halo)
                let yb: Int32 = kmin(h, y1 &+ halo)
                let nrA: Int32 = yb &- ya
                do {
                    let m25 = Monitor(bmp); m25.enter(); defer { m25.leave() }
                    bmp.getPixels(pix, 0, w, 0, ya, w, nrA)
                }
                let ha: Int32 = (nrA &+ 1) / 2
                for hy in Swift.stride(from: Int32(0), to: ha, by: 1) {
                    let r0: Int32 = hy &* 2
                    let r1: Int32 = kmin(r0 &+ 1, nrA &- 1)
                    let o0: Int32 = r0 &* w
                    let o1: Int32 = r1 &* w
                    let ho: Int32 = hy &* hw
                    for hx in Swift.stride(from: Int32(0), to: hw, by: 1) {
                        let c0: Int32 = hx &* 2
                        let c1: Int32 = kmin(c0 &+ 1, w &- 1)
                        let p00: Int32 = pix[o0 &+ c0]
                        let p01: Int32 = pix[o0 &+ c1]
                        let p10: Int32 = pix[o1 &+ c0]
                        let p11: Int32 = pix[o1 &+ c1]
                        let t26: Int32 = ((p00 &>> 16) & 255) &+ ((p01 &>> 16) & 255)
                        let rs: Int32 = t26 &+ ((p10 &>> 16) & 255) &+ ((p11 &>> 16) & 255)
                        let t27: Int32 = ((p00 &>> 8) & 255) &+ ((p01 &>> 8) & 255)
                        let gs: Int32 = t27 &+ ((p10 &>> 8) & 255) &+ ((p11 &>> 8) & 255)
                        let bs: Int32 = (p00 & 255) &+ (p01 & 255) &+ (p10 & 255) &+ (p11 & 255)
                        let ym: Float = i2f(299 &* rs &+ 587 &* gs &+ 114 &* bs) * 0.00025
                        yH[ho &+ hx] = ym.toInt().coerceIn(0, 255)
                        cbH[ho &+ hx] = i2f(bs) * 0.25 - ym
                        crH[ho &+ hx] = i2f(rs) * 0.25 - ym
                    }
                }
                for hy in Swift.stride(from: Int32(0), to: ha, by: 1) {
                    let ho: Int32 = hy &* hw
                    for hx in Swift.stride(from: Int32(0), to: hw, by: 1) {
                        let gc: Int32 = yH[ho &+ hx]
                        var sb: Float = 0.0
                        var sr: Float = 0.0
                        var sw: Float = 0.0
                        for d in Swift.stride(from: (0 &- hr), through: hr, by: 1) {
                            let xx: Int32 = (hx &+ d).coerceIn(0, hw &- 1)
                            let wg: Float = cswH[d &+ hr] * crwH[kabs(yH[ho &+ xx] &- gc)]
                            sb += cbH[ho &+ xx] * wg
                            sr += crH[ho &+ xx] * wg
                            sw += wg
                        }
                        tCb[ho &+ hx] = sb / sw
                        tCr[ho &+ hx] = sr / sw
                    }
                }
                for hy in Swift.stride(from: Int32(0), to: ha, by: 1) {
                    let ho: Int32 = hy &* hw
                    for hx in Swift.stride(from: Int32(0), to: hw, by: 1) {
                        let gc: Int32 = yH[ho &+ hx]
                        var sb: Float = 0.0
                        var sr: Float = 0.0
                        var sw: Float = 0.0
                        for d in Swift.stride(from: (0 &- hr), through: hr, by: 1) {
                            let yy: Int32 = (hy &+ d).coerceIn(0, ha &- 1)
                            let idx: Int32 = yy &* hw &+ hx
                            let wg: Float = cswH[d &+ hr] * crwH[kabs(yH[idx] &- gc)]
                            sb += tCb[idx] * wg
                            sr += tCr[idx] * wg
                            sw += wg
                        }
                        cbH[ho &+ hx] = sb / sw
                        crH[ho &+ hx] = sr / sw
                    }
                }
                for row in Swift.stride(from: y0, to: y1, by: 1) {
                    let r0: Int32 = row &- ya
                    let fy: Float = i2f(r0) * 0.5 - 0.25
                    let hy0: Int32 = fy.toInt().coerceIn(0, ha &- 1)
                    let hy1: Int32 = kmin(hy0 &+ 1, ha &- 1)
                    let wy: Float = (fy - i2f(hy0)).coerceIn(0.0, 1.0)
                    let oFull: Int32 = r0 &* w
                    let oOut: Int32 = (row &- y0) &* w
                    let ho0: Int32 = hy0 &* hw
                    let ho1: Int32 = hy1 &* hw
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let p0: Int32 = pix[oFull &+ x]
                        let rOrig: Int32 = ((p0 &>> 16) & 255)
                        let gOrig: Int32 = ((p0 &>> 8) & 255)
                        let bOrig: Int32 = (p0 & 255)
                        let yFull: Float = i2f(299 &* rOrig &+ 587 &* gOrig &+ 114 &* bOrig) * 0.001
                        let fx: Float = i2f(x) * 0.5 - 0.25
                        let hx0: Int32 = fx.toInt().coerceIn(0, hw &- 1)
                        let hx1: Int32 = kmin(hx0 &+ 1, hw &- 1)
                        let wx: Float = (fx - i2f(hx0)).coerceIn(0.0, 1.0)
                        let cb0: Float = cbH[ho0 &+ hx0] + (cbH[ho0 &+ hx1] - cbH[ho0 &+ hx0]) * wx
                        let cb1: Float = cbH[ho1 &+ hx0] + (cbH[ho1 &+ hx1] - cbH[ho1 &+ hx0]) * wx
                        let cr0: Float = crH[ho0 &+ hx0] + (crH[ho0 &+ hx1] - crH[ho0 &+ hx0]) * wx
                        let cr1: Float = crH[ho1 &+ hx0] + (crH[ho1 &+ hx1] - crH[ho1 &+ hx0]) * wx
                        var cbDn: Float = cb0 + (cb1 - cb0) * wy
                        var crDn: Float = cr0 + (cr1 - cr0) * wy
                        if blend < 0.999 {
                            cbDn = (i2f(bOrig) - yFull) + (cbDn - (i2f(bOrig) - yFull)) * blend
                            crDn = (i2f(rOrig) - yFull) + (crDn - (i2f(rOrig) - yFull)) * blend
                        }
                        let nr: Int32 = f2i(yFull + crDn + 0.5).coerceIn(0, 255)
                        let nb: Int32 = f2i(yFull + cbDn + 0.5).coerceIn(0, 255)
                        let ng: Int32 = f2i((yFull * 1000.0 - 299.0 * i2f(nr) - 114.0 * i2f(nb)) / 587.0 + 0.5).coerceIn(0, 255)
                        out[oOut &+ x] = ((p0 & (0xFF &<< 24)) | (nr &<< 16) | (ng &<< 8) | nb)
                    }
                }
                do {
                    let m28 = Monitor(bmp); m28.enter(); defer { m28.leave() }
                    bmp.setPixels(out, 0, w, 0, y0, w, y1 &- y0)
                }
            }
        })
    }

    static func denoiseChromaMultiScale(_ bmp: Bitmap, _ iso: Int32) {
        let w: Int32 = bmp.width
        let h: Int32 = bmp.height
        if w < 16 || h < 16 || !bmp.isMutable {
            return
        }
        let pxCount: Int64 = w.toLong() &* h.toLong()
        if pxCount > 20000000 {
            MultiFrame.denoiseChroma(bmp: bmp, strength: 1.0)
            if iso >= 300 {
                MultiFrame.denoiseChroma(bmp: bmp, strength: 0.90)
            }
            return
        }
        let hw: Int32 = ushr((w &+ 1), 1)
        let hh: Int32 = ushr((h &+ 1), 1)
        let qw: Int32 = ushr((hw &+ 1), 1)
        let qh: Int32 = ushr((hh &+ 1), 1)
        if qw < 4 || qh < 4 {
            MultiFrame.denoiseChroma(bmp: bmp, strength: 1.0)
            return
        }
        let px: IntArray = IntArray(w &* h)
        bmp.getPixels(px, 0, w, 0, 0, w, h)
        let y2: FloatArray = FloatArray(hw &* hh)
        let cb2: FloatArray = FloatArray(hw &* hh)
        let cr2: FloatArray = FloatArray(hw &* hh)
        DspPool.parallelRange(count: hh, body: { (hy0: Int32, hy1: Int32, _: Int32) -> Void in
            for hy in Swift.stride(from: hy0, to: hy1, by: 1) {
                let r0: Int32 = (hy &<< 1) &* w
                let r1: Int32 = kmin((hy &<< 1) &+ 1, h &- 1) &* w
                let ho: Int32 = hy &* hw
                for hx in Swift.stride(from: Int32(0), to: hw, by: 1) {
                    let c0: Int32 = (hx &<< 1)
                    let c1: Int32 = kmin(c0 &+ 1, w &- 1)
                    let p00: Int32 = px[r0 &+ c0]
                    let p01: Int32 = px[r0 &+ c1]
                    let p10: Int32 = px[r1 &+ c0]
                    let p11: Int32 = px[r1 &+ c1]
                    let t29: Int32 = ((ushr(p00, 16)) & 255) &+ ((ushr(p01, 16)) & 255)
                    let rs: Int32 = t29 &+ ((ushr(p10, 16)) & 255) &+ ((ushr(p11, 16)) & 255)
                    let t30: Int32 = ((ushr(p00, 8)) & 255) &+ ((ushr(p01, 8)) & 255)
                    let gs: Int32 = t30 &+ ((ushr(p10, 8)) & 255) &+ ((ushr(p11, 8)) & 255)
                    let bs: Int32 = (p00 & 255) &+ (p01 & 255) &+ (p10 & 255) &+ (p11 & 255)
                    let ym: Float = i2f(299 &* rs &+ 587 &* gs &+ 114 &* bs) * 0.00025
                    y2[ho &+ hx] = ym
                    cb2[ho &+ hx] = i2f(bs) * 0.25 - ym
                    cr2[ho &+ hx] = i2f(rs) * 0.25 - ym
                }
            }
        })
        let y4: FloatArray = FloatArray(qw &* qh)
        let cb4: FloatArray = FloatArray(qw &* qh)
        let cr4: FloatArray = FloatArray(qw &* qh)
        DspPool.parallelRange(count: qh, body: { (qy0: Int32, qy1: Int32, _: Int32) -> Void in
            for qy in Swift.stride(from: qy0, to: qy1, by: 1) {
                let r0: Int32 = (qy &<< 1) &* hw
                let r1: Int32 = kmin((qy &<< 1) &+ 1, hh &- 1) &* hw
                let qo: Int32 = qy &* qw
                for qx in Swift.stride(from: Int32(0), to: qw, by: 1) {
                    let c0: Int32 = (qx &<< 1)
                    let c1: Int32 = kmin(c0 &+ 1, hw &- 1)
                    let i00: Int32 = r0 &+ c0
                    let i01: Int32 = r0 &+ c1
                    let i10: Int32 = r1 &+ c0
                    let i11: Int32 = r1 &+ c1
                    y4[qo &+ qx] = (y2[i00] + y2[i01] + y2[i10] + y2[i11]) * 0.25
                    cb4[qo &+ qx] = (cb2[i00] + cb2[i01] + cb2[i10] + cb2[i11]) * 0.25
                    cr4[qo &+ qx] = (cr2[i00] + cr2[i01] + cr2[i10] + cr2[i11]) * 0.25
                }
            }
        })
        let sp7: FloatArray = FloatArray([0.249, 0.569, 0.882, 1.0, 0.882, 0.569, 0.249])
        let isoT: Float = ((i2f(iso) - 200.0) / 1000.0).coerceIn(0.0, 1.0)
        let sigC: Float = 26.0 + 12.0 * isoT
        func jointBilat7Pass(_ cbSrc: FloatArray, _ crSrc: FloatArray, _ gSrc: FloatArray, _ gw: Int32, _ gh: Int32, _ sigR: Float, _ sigCh: Float, _ tCb: FloatArray, _ tCr: FloatArray, _ cbDst: FloatArray, _ crDst: FloatArray) {
            let inv2r2: Float = 1.0 / (2.0 * sigR * sigR)
            let inv2c2: Float = 1.0 / (2.0 * sigCh * sigCh)
            DspPool.parallelRange(count: gh, body: { (r0: Int32, r1: Int32, _: Int32) -> Void in
                for r in Swift.stride(from: r0, to: r1, by: 1) {
                    let ro: Int32 = r &* gw
                    for x in Swift.stride(from: Int32(0), to: gw, by: 1) {
                        let gc: Float = gSrc[ro &+ x]
                        let cbc: Float = cbSrc[ro &+ x]
                        let crc: Float = crSrc[ro &+ x]
                        var sb: Float = 0.0
                        var sr: Float = 0.0
                        var sw: Float = 0.0
                        for d in Swift.stride(from: Int32(-3), through: 3, by: 1) {
                            let xx: Int32 = (x &+ d).coerceIn(0, gw &- 1)
                            let idx: Int32 = ro &+ xx
                            let dg: Float = gSrc[idx] - gc
                            let dcb: Float = cbSrc[idx] - cbc
                            let dcr: Float = crSrc[idx] - crc
                            let t31: Float = (dcb * dcb + dcr * dcr) * (0.5 * inv2c2)
                            let dist: Float = dg * dg * inv2r2 + t31
                            let wt: Float = sp7[d &+ 3] / (1.0 + dist + 0.5 * dist * dist)
                            sb += cbSrc[idx] * wt
                            sr += crSrc[idx] * wt
                            sw += wt
                        }
                        let inv: Float = 1.0 / sw
                        tCb[ro &+ x] = sb * inv
                        tCr[ro &+ x] = sr * inv
                    }
                }
            })
            DspPool.parallelRange(count: gh, body: { (r0: Int32, r1: Int32, _: Int32) -> Void in
                for r in Swift.stride(from: r0, to: r1, by: 1) {
                    let ro: Int32 = r &* gw
                    for x in Swift.stride(from: Int32(0), to: gw, by: 1) {
                        let gc: Float = gSrc[ro &+ x]
                        let cbc: Float = tCb[ro &+ x]
                        let crc: Float = tCr[ro &+ x]
                        var sb: Float = 0.0
                        var sr: Float = 0.0
                        var sw: Float = 0.0
                        for d in Swift.stride(from: Int32(-3), through: 3, by: 1) {
                            let yy: Int32 = (r &+ d).coerceIn(0, gh &- 1)
                            let idx: Int32 = yy &* gw &+ x
                            let dg: Float = gSrc[idx] - gc
                            let dcb: Float = tCb[idx] - cbc
                            let dcr: Float = tCr[idx] - crc
                            let t32: Float = (dcb * dcb + dcr * dcr) * (0.5 * inv2c2)
                            let dist: Float = dg * dg * inv2r2 + t32
                            let wt: Float = sp7[d &+ 3] / (1.0 + dist + 0.5 * dist * dist)
                            sb += tCb[idx] * wt
                            sr += tCr[idx] * wt
                            sw += wt
                        }
                        let inv: Float = 1.0 / sw
                        cbDst[ro &+ x] = sb * inv
                        crDst[ro &+ x] = sr * inv
                    }
                }
            })
        }
        let tCb4: FloatArray = FloatArray(qw &* qh)
        let tCr4: FloatArray = FloatArray(qw &* qh)
        let cb4Out: FloatArray = FloatArray(qw &* qh)
        let cr4Out: FloatArray = FloatArray(qw &* qh)
        jointBilat7Pass(cb4, cr4, y4, qw, qh, 20.0, sigC, tCb4, tCr4, cb4Out, cr4Out)
        jointBilat7Pass(cb4Out, cr4Out, y4, qw, qh, 18.0, sigC * 0.9, tCb4, tCr4, cb4, cr4)
        let qScaleX: Float = i2f(qw &- 1) / i2f(kmax(1, hw &- 1))
        let qScaleY: Float = i2f(qh &- 1) / i2f(kmax(1, hh &- 1))
        DspPool.parallelRange(count: hh, body: { (hy0: Int32, hy1: Int32, _: Int32) -> Void in
            for hy in Swift.stride(from: hy0, to: hy1, by: 1) {
                let fy: Float = i2f(hy) * qScaleY
                let qy0: Int32 = fy.toInt().coerceIn(0, qh &- 1)
                let qy1: Int32 = kmin(qh &- 1, qy0 &+ 1)
                let wy: Float = fy - i2f(qy0)
                let qRo0: Int32 = qy0 &* qw
                let qRo1: Int32 = qy1 &* qw
                let ho: Int32 = hy &* hw
                for hx in Swift.stride(from: Int32(0), to: hw, by: 1) {
                    let fx: Float = i2f(hx) * qScaleX
                    let qx0: Int32 = fx.toInt().coerceIn(0, qw &- 1)
                    let qx1: Int32 = kmin(qw &- 1, qx0 &+ 1)
                    let wx: Float = fx - i2f(qx0)
                    let bTop: Float = cb4[qRo0 &+ qx0] + (cb4[qRo0 &+ qx1] - cb4[qRo0 &+ qx0]) * wx
                    let bBot: Float = cb4[qRo1 &+ qx0] + (cb4[qRo1 &+ qx1] - cb4[qRo1 &+ qx0]) * wx
                    let rTop: Float = cr4[qRo0 &+ qx0] + (cr4[qRo0 &+ qx1] - cr4[qRo0 &+ qx0]) * wx
                    let rBot: Float = cr4[qRo1 &+ qx0] + (cr4[qRo1 &+ qx1] - cr4[qRo1 &+ qx0]) * wx
                    let cbUp: Float = bTop + (bBot - bTop) * wy
                    let crUp: Float = rTop + (rBot - rTop) * wy
                    let idx: Int32 = ho &+ hx
                    let wC: Float = (1.0 - ((y2[idx] - 115.0) / 85.0).coerceIn(0.0, 1.0)).coerceIn(0.15, 0.95)
                    cb2[idx] += (cbUp - cb2[idx]) * wC
                    cr2[idx] += (crUp - cr2[idx]) * wC
                }
            }
        })
        let tCb2: FloatArray = FloatArray(hw &* hh)
        let tCr2: FloatArray = FloatArray(hw &* hh)
        let cb2Clean: FloatArray = FloatArray(hw &* hh)
        let cr2Clean: FloatArray = FloatArray(hw &* hh)
        jointBilat7Pass(cb2, cr2, y2, hw, hh, 22.0, sigC * 1.1, tCb2, tCr2, cb2Clean, cr2Clean)
        let inv2u2: Float = 1.0 / (2.0 * 20.0 * 20.0)
        DspPool.parallelRange(count: h, body: { (y0: Int32, y1: Int32, _: Int32) -> Void in
            for y in Swift.stride(from: y0, to: y1, by: 1) {
                let fy: Float = i2f(y) * 0.5 - 0.25
                let hy0: Int32 = fy.toInt().coerceIn(0, hh &- 1)
                let hy1: Int32 = kmin(hh &- 1, hy0 &+ 1)
                let wy: Float = (fy - i2f(hy0)).coerceIn(0.0, 1.0)
                let w0y: Float = 1.0 - wy
                let hRo0: Int32 = hy0 &* hw
                let hRo1: Int32 = hy1 &* hw
                let ro: Int32 = y &* w
                for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                    let p0: Int32 = px[ro &+ x]
                    let rOrig: Int32 = ((ushr(p0, 16)) & 255)
                    let gOrig: Int32 = ((ushr(p0, 8)) & 255)
                    let bOrig: Int32 = (p0 & 255)
                    let yFull: Float = i2f(299 &* rOrig &+ 587 &* gOrig &+ 114 &* bOrig) * 0.001
                    let fx: Float = i2f(x) * 0.5 - 0.25
                    let hx0: Int32 = fx.toInt().coerceIn(0, hw &- 1)
                    let hx1: Int32 = kmin(hw &- 1, hx0 &+ 1)
                    let wx: Float = (fx - i2f(hx0)).coerceIn(0.0, 1.0)
                    let w0x: Float = 1.0 - wx
                    let i00: Int32 = hRo0 &+ hx0
                    let i01: Int32 = hRo0 &+ hx1
                    let i10: Int32 = hRo1 &+ hx0
                    let i11: Int32 = hRo1 &+ hx1
                    let d00: Float = y2[i00] - yFull
                    let d01: Float = y2[i01] - yFull
                    let d10: Float = y2[i10] - yFull
                    let d11: Float = y2[i11] - yFull
                    let wt00: Float = (w0x * w0y) / (1.0 + d00 * d00 * inv2u2)
                    let wt01: Float = (wx * w0y) / (1.0 + d01 * d01 * inv2u2)
                    let wt10: Float = (w0x * wy) / (1.0 + d10 * d10 * inv2u2)
                    let wt11: Float = (wx * wy) / (1.0 + d11 * d11 * inv2u2)
                    let wSum: Float = wt00 + wt01 + wt10 + wt11 + 1e-6
                    let t33: Float = cb2Clean[i00] * wt00 + cb2Clean[i01] * wt01 + cb2Clean[i10] * wt10
                    let cbUp: Float = (t33 + cb2Clean[i11] * wt11) / wSum
                    let t34: Float = cr2Clean[i00] * wt00 + cr2Clean[i01] * wt01 + cr2Clean[i10] * wt10
                    let crUp: Float = (t34 + cr2Clean[i11] * wt11) / wSum
                    let wFull: Float = (1.0 - ((yFull - 175.0) / 65.0).coerceIn(0.0, 1.0) * 0.45).coerceIn(0.55, 1.0)
                    let cbOrig: Float = i2f(bOrig) - yFull
                    let crOrig: Float = i2f(rOrig) - yFull
                    let cbF: Float = cbOrig + (cbUp - cbOrig) * wFull
                    let crF: Float = crOrig + (crUp - crOrig) * wFull
                    let nr: Int32 = f2i(yFull + crF + 0.5).coerceIn(0, 255)
                    let nb: Int32 = f2i(yFull + cbF + 0.5).coerceIn(0, 255)
                    let t35: Float = yFull * 1000.0 - 299.0 * i2f(nr) - 114.0 * i2f(nb)
                    let ng: Int32 = f2i((t35) * (1.0 / 587.0) + 0.5).coerceIn(0, 255)
                    px[ro &+ x] = ((p0 & -0x1000000) | (nr &<< 16) | (ng &<< 8) | nb)
                }
            }
        })
        bmp.setPixels(px, 0, w, 0, 0, w, h)
    }

    static func dehaze(bmp: Bitmap, omega: Float = 0.18) {
        let w: Int32 = bmp.width
        let h: Int32 = bmp.height
        let cell: Int32 = kmax(8, w / 300)
        let gw: Int32 = (w &+ cell &- 1) / cell
        let gh: Int32 = (h &+ cell &- 1) / cell
        let dark: FloatArray = FloatArray(gw &* gh, { (_: Int32) -> Float in
            return 255.0
        })
        let hist: IntArray = IntArray(256)
        var samples: Int64 = 0
        let band: Int32 = cell &* 8
        let px: IntArray = IntArray(w &* band)
        var y0: Int32 = 0
        while y0 < h {
            let n: Int32 = kmin(band, h &- y0)
            bmp.getPixels(px, 0, w, 0, y0, w, n)
            for yy in Swift.stride(from: Int32(0), to: n, by: 1) {
                let gy: Int32 = (y0 &+ yy) / cell
                let ro: Int32 = yy &* w
                let sampleRow: Bool = (yy & 3) == 0
                for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                    let p: Int32 = px[ro &+ x]
                    let r: Int32 = ((p &>> 16) & 255)
                    let g: Int32 = ((p &>> 8) & 255)
                    let b: Int32 = (p & 255)
                    let mn: Int32 = kmin(r, kmin(g, b))
                    let ci: Int32 = gy &* gw &+ x / cell
                    if i2f(mn) < dark[ci] {
                        dark[ci] = mn.toFloat()
                    }
                    if sampleRow && (x & 3) == 0 {
                        hist[(299 &* r &+ 587 &* g &+ 114 &* b) / 1000] &+= 1
                        samples &+= 1
                    }
                }
            }
            y0 &+= n
        }
        var acc: Int64 = 0
        var aLevel: Int32 = 255
        let target: Int64 = d2l(l2d(samples) * 0.005)
        for v in Swift.stride(from: Int32(255), through: 0, by: -1) {
            acc &+= i2l(hist[v])
            if acc >= target {
                aLevel = v
                break
            }
        }
        let atm: Float = aLevel.toFloat().coerceIn(190.0, 255.0)
        func filt(_ src: FloatArray, _ useMin: Bool) -> FloatArray {
            let dst: FloatArray = FloatArray(src.size)
            for gy in Swift.stride(from: Int32(0), to: gh, by: 1) {
                for gx in Swift.stride(from: Int32(0), to: gw, by: 1) {
                    var s: Float = (useMin ? 1e9 : 0.0)
                    var c: Int32 = 0
                    for dy in Swift.stride(from: Int32(-1), through: 1, by: 1) {
                        for dx in Swift.stride(from: Int32(-1), through: 1, by: 1) {
                            let yy: Int32 = (gy &+ dy).coerceIn(0, gh &- 1)
                            let xx: Int32 = (gx &+ dx).coerceIn(0, gw &- 1)
                            let v: Float = src[yy &* gw &+ xx]
                            if useMin {
                                if v < s {
                                    s = v
                                }
                            } else {
                                s += v
                                c &+= 1
                            }
                        }
                    }
                    dst[gy &* gw &+ gx] = (useMin ? s : s / i2f(c))
                }
            }
            return dst
        }
        let veil: FloatArray = filt(filt(filt(dark, true), false), false)
        let sh: Int32 = 48
        let strips: Int32 = (h &+ sh &- 1) / sh
        let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, MultiFrame.coreCap)
        let nextStrip: AtomicInteger = AtomicInteger(0)
        IntStream.range(0, cores).parallel().forEach({ (_: Int32) -> Void in
            let buf: IntArray = IntArray(w &* sh)
            while true {
                let si: Int32 = nextStrip.getAndIncrement()
                if si >= strips {
                    break
                }
                let ys: Int32 = si &* sh
                let n: Int32 = kmin(sh, h &- ys)
                do {
                    let m36 = Monitor(bmp); m36.enter(); defer { m36.leave() }
                    bmp.getPixels(buf, 0, w, 0, ys, w, n)
                }
                for yy in Swift.stride(from: Int32(0), to: n, by: 1) {
                    let fy: Float = (i2f(ys &+ yy) + 0.5) / i2f(cell) - 0.5
                    let y1: Int32 = kfloor(fy.toDouble()).toInt()
                    let ty: Float = fy - i2f(y1)
                    let ya: Int32 = y1.coerceIn(0, gh &- 1)
                    let yb: Int32 = (y1 &+ 1).coerceIn(0, gh &- 1)
                    let ro: Int32 = yy &* w
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let fx: Float = (i2f(x) + 0.5) / i2f(cell) - 0.5
                        let x1: Int32 = kfloor(fx.toDouble()).toInt()
                        let tx: Float = fx - i2f(x1)
                        let xa: Int32 = x1.coerceIn(0, gw &- 1)
                        let xb: Int32 = (x1 &+ 1).coerceIn(0, gw &- 1)
                        let v0: Float = veil[ya &* gw &+ xa] * (1.0 - tx) + veil[ya &* gw &+ xb] * tx
                        let v1: Float = veil[yb &* gw &+ xa] * (1.0 - tx) + veil[yb &* gw &+ xb] * tx
                        let v: Float = v0 * (1.0 - ty) + v1 * ty
                        let p: Int32 = buf[ro &+ x]
                        let r: Int32 = ((p &>> 16) & 255)
                        let g: Int32 = ((p &>> 8) & 255)
                        let b: Int32 = (p & 255)
                        let l: Int32 = (299 &* r &+ 587 &* g &+ 114 &* b) / 1000
                        let hp: Float
                        if l <= 190 {
                            hp = 1.0
                        } else if l >= 245 {
                            hp = 0.0
                        } else {
                            let u: Float = i2f(245 &- l) / 55.0
                            hp = u * u * (3.0 - 2.0 * u)
                        }
                        let t: Float = (1.0 - omega * hp * (v / atm)).coerceAtLeast(0.8)
                        let nr: Int32 = f2i((i2f(r) - atm) / t + atm).coerceIn(0, 255)
                        let ng: Int32 = f2i((i2f(g) - atm) / t + atm).coerceIn(0, 255)
                        let nb: Int32 = f2i((i2f(b) - atm) / t + atm).coerceIn(0, 255)
                        buf[ro &+ x] = ((p & (0xFF &<< 24)) | (nr &<< 16) | (ng &<< 8) | nb)
                    }
                }
                do {
                    let m37 = Monitor(bmp); m37.enter(); defer { m37.leave() }
                    bmp.setPixels(buf, 0, w, 0, ys, w, n)
                }
            }
        })
    }

    static func alignAll(_ paths: KList<String>, _ region: Rect, _ progress: ((Int32) -> Void)?) throws -> KTriple<FloatArray, FloatArray, BooleanArray> {
        let w: Int32 = region.width()
        let h: Int32 = region.height()
        let n: Int32 = paths.size
        let sx: FloatArray = FloatArray(n)
        let sy: FloatArray = FloatArray(n)
        let ok: BooleanArray = BooleanArray(n)
        ok[0] = true
        let base: IntArray = try MultiFrame.decode(paths[0], region)
        let baseS: FloatArray = MultiFrame.lumaDown(px: base, w: w, h: h, s: 4)
        for i in Swift.stride(from: Int32(1), to: n, by: 1) {
            do {
                let f: IntArray = try MultiFrame.decode(paths[i], region)
                let c: IntArray = MultiFrame.coarse(baseS, MultiFrame.lumaDown(px: f, w: w, h: h, s: 4), w / 4, h / 4)
                let sh: FloatArray = MultiFrame.refine(base: base, cur: f, w: w, h: h, init: c)
                if kabs(sh[0]) <= 24.0 && kabs(sh[1]) <= 24.0 {
                    sx[i] = sh[0]
                    sy[i] = sh[1]
                    ok[i] = true
                }
            } catch {
            }
            progress?(25 &* i / n)
        }
        return KTriple<FloatArray, FloatArray, BooleanArray>(sx, sy, ok)
    }

    static func trail(paths: KList<String>, region: Rect, progress: ((Int32) -> Void)? = nil, proc: @escaping (IntArray, Int32, Int32) -> Void) throws -> Bitmap {
        let t0: Int64 = SystemClock.elapsedRealtime()
        let w: Int32 = region.width()
        let h: Int32 = region.height()
        let d38: KTriple<FloatArray, FloatArray, BooleanArray> = try MultiFrame.alignAll(paths, region, progress)
        let sx: FloatArray = d38.first
        let sy: FloatArray = d38.second
        let ok: BooleanArray = d38.third
        let idx: KList<Int32> = KList<Int32>()
        for i in paths.indices {
            if ok[i] {
                _ = idx.add(i)
            }
        }
        if idx.size < 3 {
            throw LunaError(tr("Không đủ khung căn chỉnh được cho vệt sáng"))
        }
        MultiFrame.lastUsed = idx.size
        MultiFrame.lastAlignMs = SystemClock.elapsedRealtime() &- t0
        let nf: Int32 = idx.size
        let out: Bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        let M: Int32 = 28
        let bandRows: Int32 = ((h &+ 5) / 6).coerceAtLeast(64)
        var y0: Int32 = 0
        var bandsDone: Int32 = 0
        let bands: Int32 = (h &+ bandRows &- 1) / bandRows
        while y0 < h {
            let y1: Int32 = kmin(h, y0 &+ bandRows)
            let bh: Int32 = y1 &- y0
            let ya: Int32 = kmax(0, y0 &- M)
            let yb: Int32 = kmin(h, y1 &+ M)
            let sumR: IntArray = IntArray(w &* bh)
            let sumG: IntArray = IntArray(w &* bh)
            let sumB: IntArray = IntArray(w &* bh)
            let maxP: IntArray = IntArray(w &* bh)
            let maxL: IntArray = IntArray(w &* bh, { (_: Int32) -> Int32 in
                return -1
            })
            for k in idx {
                let f: IntArray = try MultiFrame.decode(paths[k], Rect(region.left, region.top &+ ya, region.right, region.top &+ yb))
                let rows: Int32 = yb &- ya
                let ox: Int32 = kfloor(sx[k].toDouble()).toInt()
                let oy: Int32 = kfloor(sy[k].toDouble()).toInt()
                let fx: Float = sx[k] - i2f(ox)
                let fy: Float = sy[k] - i2f(oy)
                let w00: Float = (1.0 - fx) * (1.0 - fy)
                let w01: Float = fx * (1.0 - fy)
                let w10: Float = (1.0 - fx) * fy
                let w11: Float = fx * fy
                IntStream.range(0, bh).parallel().forEach({ (r: Int32) -> Void in
                    let gy: Int32 = y0 &+ r
                    let ra: Int32 = (gy &+ oy &- ya).coerceIn(0, rows &- 1)
                    let rb: Int32 = (gy &+ oy &+ 1 &- ya).coerceIn(0, rows &- 1)
                    let o: Int32 = r &* w
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let xa: Int32 = (x &+ ox).coerceIn(0, w &- 1)
                        let xb: Int32 = (x &+ ox &+ 1).coerceIn(0, w &- 1)
                        let p00: Int32 = f[ra &* w &+ xa]
                        let p01: Int32 = f[ra &* w &+ xb]
                        let p10: Int32 = f[rb &* w &+ xa]
                        let p11: Int32 = f[rb &* w &+ xb]
                        let t39: Float = i2f((p00 &>> 16) & 255) * w00 + i2f((p01 &>> 16) & 255) * w01
                        let t40: Float = t39 + i2f((p10 &>> 16) & 255) * w10
                        let t41: Float = t40 + i2f((p11 &>> 16) & 255) * w11
                        let r8: Int32 = f2i(t41 + 0.5)
                        let t42: Float = i2f((p00 &>> 8) & 255) * w00 + i2f((p01 &>> 8) & 255) * w01
                        let t43: Float = t42 + i2f((p10 &>> 8) & 255) * w10
                        let t44: Float = t43 + i2f((p11 &>> 8) & 255) * w11
                        let g8: Int32 = f2i(t44 + 0.5)
                        let t45: Float = i2f(p00 & 255) * w00 + i2f(p01 & 255) * w01
                        let t46: Float = t45 + i2f(p10 & 255) * w10 + i2f(p11 & 255) * w11
                        let b8: Int32 = f2i(t46 + 0.5)
                        let i: Int32 = o &+ x
                        sumR[i] &+= r8
                        sumG[i] &+= g8
                        sumB[i] &+= b8
                        let l: Int32 = ((77 &* r8 &+ 150 &* g8 &+ 29 &* b8) &>> 8)
                        if l > maxL[i] {
                            maxL[i] = l
                            maxP[i] = ((r8 &<< 16) | (g8 &<< 8) | b8)
                        }
                    }
                })
            }
            let band: IntArray = IntArray(w &* bh)
            let inv: Float = 1.0 / i2f(nf)
            IntStream.range(0, bh).parallel().forEach({ (r: Int32) -> Void in
                let o: Int32 = r &* w
                for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                    let i: Int32 = o &+ x
                    let mr: Float = i2f(sumR[i]) * inv
                    let mg: Float = i2f(sumG[i]) * inv
                    let mb: Float = i2f(sumB[i]) * inv
                    let meanL: Float = (77.0 * mr + 150.0 * mg + 29.0 * mb) / 256.0
                    let d: Float = i2f(maxL[i]) - meanL
                    let u: Float = ((d - 40.0) / 70.0).coerceIn(0.0, 1.0)
                    let wgt: Float = u * u * (3.0 - 2.0 * u) * 0.92
                    let mp: Int32 = maxP[i]
                    let nr: Int32 = f2i(mr * (1.0 - wgt) + i2f((mp &>> 16) & 255) * wgt + 0.5).coerceIn(0, 255)
                    let ng: Int32 = f2i(mg * (1.0 - wgt) + i2f((mp &>> 8) & 255) * wgt + 0.5).coerceIn(0, 255)
                    let nb: Int32 = f2i(mb * (1.0 - wgt) + i2f(mp & 255) * wgt + 0.5).coerceIn(0, 255)
                    band[i] = ((0xFF &<< 24) | (nr &<< 16) | (ng &<< 8) | nb)
                }
            })
            proc(band, 0, band.size)
            out.setPixels(band, 0, w, 0, y0, w, bh)
            y0 = y1
            bandsDone &+= 1
            progress?(25 &+ 74 &* bandsDone / bands)
        }
        MultiFrame.lastFuseMs = SystemClock.elapsedRealtime() &- t0 &- MultiFrame.lastAlignMs
        return out
    }

    static func estimateNoise(_ bmp: Bitmap) -> Float {
        let w: Int32 = bmp.width
        let h: Int32 = bmp.height
        let bh: Int32 = 24
        if w < 8 || h < bh &+ 2 {
            return 3.0
        }
        let bands: Int32 = 6
        let px: IntArray = IntArray(w &* bh)
        let lum: IntArray = IntArray(w &* bh)
        var sum: Double = 0.0
        var cnt: Int64 = 0
        for k in Swift.stride(from: Int32(0), to: bands, by: 1) {
            let y0: Int32 = f2i((i2f(h &- bh) * (i2f(k) + 0.5)) / i2f(bands)).coerceIn(0, h &- bh)
            bmp.getPixels(px, 0, w, 0, y0, w, bh)
            for i in px.indices {
                let p: Int32 = px[i]
                let t47: Int32 = 299 &* ((p &>> 16) & 255) &+ 587 &* ((p &>> 8) & 255)
                lum[i] = (t47 &+ 114 &* (p & 255)) / 1000
            }
            for y in Swift.stride(from: Int32(1), to: bh &- 1, by: 1) {
                var x: Int32 = 1
                while x < w &- 1 {
                    let i: Int32 = y &* w &+ x
                    let t48: Int32 = lum[i &- w &- 1] &- 2 &* lum[i &- w]
                    let t49: Int32 = t48 &+ lum[i &- w &+ 1] &- 2 &* lum[i &- 1]
                    let t50: Int32 = t49 &+ 4 &* lum[i] &- 2 &* lum[i &+ 1]
                    let t51: Int32 = t50 &+ lum[i &+ w &- 1] &- 2 &* lum[i &+ w]
                    let v: Int32 = t51 &+ lum[i &+ w &+ 1]
                    let a: Int32 = kabs(v)
                    if a < 90 {
                        sum += i2d(a)
                        cnt &+= 1
                    }
                    x &+= 2
                }
            }
        }
        if cnt == 0 {
            return 3.0
        }
        return d2f(ksqrt(Double.pi / 2.0) * sum / (6.0 * l2d(cnt))).coerceIn(1.5, 9.0)
    }

    static func denoiseLuma(bmp: Bitmap, strength: Float = 1.0, shadowOnly: Bool = false) {
        let w: Int32 = bmp.width
        let h: Int32 = bmp.height
        let sg: Float = (MultiFrame.estimateNoise(bmp) * strength).coerceAtMost(12.0)
        let R: Int32 = 3
        let sp: FloatArray = FloatArray(2 &* R &+ 1, { (it: Int32) -> Float in
            return kexp((i2d(0 &- ((it &- R) &* (it &- R))) / (2.0 * 1.6 * 1.6))).toFloat()
        })
        let sr: Float = (sg * 2.6).coerceIn(8.0, 28.0)
        let rw: FloatArray = FloatArray(256, { (it: Int32) -> Float in
            return kexp((i2d(0 &- (it &* it)) / (2.0 * f2d(sr) * f2d(sr)))).toFloat()
        })
        let t1: Float = sg * 0.8
        let t2: Float = sg * 3.2
        let floorK: Float = 0.08
        let sh: Int32 = 48
        let strips: Int32 = (h &+ sh &- 1) / sh
        let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, MultiFrame.coreCap)
        let nextStrip: AtomicInteger = AtomicInteger(0)
        let maxA: Int32 = sh &+ 2 &* R
        IntStream.range(0, cores).parallel().forEach({ (_: Int32) -> Void in
            let pix: IntArray = IntArray(w &* maxA)
            let yy: IntArray = IntArray(w &* maxA)
            let tY: FloatArray = FloatArray(w &* maxA)
            let out: IntArray = IntArray(w &* sh)
            while true {
                let si: Int32 = nextStrip.getAndIncrement()
                if si >= strips {
                    break
                }
                let y0: Int32 = si &* sh
                let y1: Int32 = kmin(h, y0 &+ sh)
                let ya: Int32 = kmax(0, y0 &- R)
                let yb: Int32 = kmin(h, y1 &+ R)
                let nrA: Int32 = yb &- ya
                do {
                    let m52 = Monitor(bmp); m52.enter(); defer { m52.leave() }
                    bmp.getPixels(pix, 0, w, 0, ya, w, nrA)
                }
                let nPix: Int32 = w &* nrA
                for i in Swift.stride(from: Int32(0), to: nPix, by: 1) {
                    let p: Int32 = pix[i]
                    let t53: Int32 = 299 &* ((p &>> 16) & 255) &+ 587 &* ((p &>> 8) & 255)
                    yy[i] = (t53 &+ 114 &* (p & 255)) / 1000
                }
                for r in Swift.stride(from: Int32(0), to: nrA, by: 1) {
                    let ro: Int32 = r &* w
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let gc: Int32 = yy[ro &+ x]
                        var s: Float = 0.0
                        var sw: Float = 0.0
                        for d in Swift.stride(from: (0 &- R), through: R, by: 1) {
                            let xx: Int32 = (x &+ d).coerceIn(0, w &- 1)
                            let v: Int32 = yy[ro &+ xx]
                            let wg: Float = sp[d &+ R] * rw[kabs(v &- gc)]
                            s += i2f(v) * wg
                            sw += wg
                        }
                        tY[ro &+ x] = s / sw
                    }
                }
                for row in Swift.stride(from: y0, to: y1, by: 1) {
                    let r0: Int32 = row &- ya
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let gc: Int32 = yy[r0 &* w &+ x]
                        let p: Int32 = pix[r0 &* w &+ x]
                        if shadowOnly && gc >= 150 {
                            out[(row &- y0) &* w &+ x] = p
                            continue
                        }
                        var s: Float = 0.0
                        var sw: Float = 0.0
                        for d in Swift.stride(from: (0 &- R), through: R, by: 1) {
                            let rr: Int32 = (r0 &+ d).coerceIn(0, nrA &- 1)
                            let wg: Float = sp[d &+ R] * rw[kabs(yy[rr &* w &+ x] &- gc)]
                            s += tY[rr &* w &+ x] * wg
                            sw += wg
                        }
                        let den: Float = s / sw
                        let res: Float = i2f(gc) - den
                        let a: Float = kabs(res)
                        let k: Float
                        if a <= t1 {
                            k = floorK
                        } else if a >= t2 {
                            k = 1.0
                        } else {
                            let u: Float = (a - t1) / (t2 - t1)
                            k = floorK + (1.0 - floorK) * u * u * (3.0 - 2.0 * u)
                        }
                        let shWeight: Float
                        if !shadowOnly || gc <= 75 {
                            shWeight = 1.0
                        } else {
                            let t: Float = i2f(150 &- gc) / 75.0
                            shWeight = t * t * (3.0 - 2.0 * t)
                        }
                        let delta: Int32 = mathRound((den + res * k - i2f(gc)) * shWeight)
                        let nr: Int32 = (((p &>> 16) & 255) &+ delta).coerceIn(0, 255)
                        let ng: Int32 = (((p &>> 8) & 255) &+ delta).coerceIn(0, 255)
                        let nb: Int32 = ((p & 255) &+ delta).coerceIn(0, 255)
                        out[(row &- y0) &* w &+ x] = ((p & (0xFF &<< 24)) | (nr &<< 16) | (ng &<< 8) | nb)
                    }
                }
                do {
                    let m54 = Monitor(bmp); m54.enter(); defer { m54.leave() }
                    bmp.setPixels(out, 0, w, 0, y0, w, y1 &- y0)
                }
            }
        })
    }

    static func lanczos3(_ x: Float) -> Float {
        let ax: Float = (x < 0.0 ? (-x) : x)
        if ax < 1e-4 {
            return 1.0
        }
        if ax >= 3.0 {
            return 0.0
        }
        let px: Float = Double.pi.toFloat() * ax
        return d2f(3.0 * ksin(px.toDouble()) * ksin(f2d(px / 3.0)) / f2d(px * px))
    }

    static func upscaleFast100mp(src: Bitmap, outW: Int32, outH: Int32, deblock: Bool = false) -> Bitmap {
        let w: Int32 = src.width
        let h: Int32 = src.height
        let out: Bitmap
        do {
            out = Bitmap.createBitmap(outW, outH, Bitmap.Config.ARGB_8888)
        } catch {
            return src
        }
        let sxr: Float = w.toFloat() / i2f(outW)
        let syr: Float = h.toFloat() / i2f(outH)
        let xi: IntArray = IntArray(outW)
        let xw: IntArray = IntArray(outW &* 4)
        let xq: IntArray = IntArray(outW)
        for i in Swift.stride(from: Int32(0), to: outW, by: 1) {
            let c: Float = (i2f(i) + 0.5) * sxr - 0.5
            let f: Int32 = kfloor(c.toDouble()).toInt()
            let t: Float = (c - i2f(f)).coerceIn(0.0, 1.0)
            let t2: Float = t * t
            let t3: Float = t2 * t
            let w0: Float = (-0.5 * t + t2 - 0.5 * t3)
            let w1: Float = (1.0 - 2.5 * t2 + 1.5 * t3)
            let w2: Float = (0.5 * t + 2.0 * t2 - 1.5 * t3)
            let w3: Float = (-0.5 * t2 + 0.5 * t3)
            let q0: Int32 = (w0 * 1024.0).roundToInt()
            let q1: Int32 = (w1 * 1024.0).roundToInt()
            let q2: Int32 = (w2 * 1024.0).roundToInt()
            let q3: Int32 = 1024 &- q0 &- q1 &- q2
            xi[i] = f &- 1
            xq[i] = (t * 256.0).roundToInt().coerceIn(0, 256)
            let o: Int32 = i &* 4
            xw[o] = q0
            xw[o &+ 1] = q1
            xw[o &+ 2] = q2
            xw[o &+ 3] = q3
        }
        let yi: IntArray = IntArray(outH)
        let yw: IntArray = IntArray(outH &* 4)
        let yq: IntArray = IntArray(outH)
        for j in Swift.stride(from: Int32(0), to: outH, by: 1) {
            let c: Float = (i2f(j) + 0.5) * syr - 0.5
            let f: Int32 = kfloor(c.toDouble()).toInt()
            let t: Float = (c - i2f(f)).coerceIn(0.0, 1.0)
            let t2: Float = t * t
            let t3: Float = t2 * t
            let q0: Int32 = ((-0.5 * t + t2 - 0.5 * t3) * 1024.0).roundToInt()
            let q1: Int32 = ((1.0 - 2.5 * t2 + 1.5 * t3) * 1024.0).roundToInt()
            let q2: Int32 = ((0.5 * t + 2.0 * t2 - 1.5 * t3) * 1024.0).roundToInt()
            let q3: Int32 = 1024 &- q0 &- q1 &- q2
            yi[j] = f &- 1
            yq[j] = (t * 256.0).roundToInt().coerceIn(0, 256)
            let o: Int32 = j &* 4
            yw[o] = q0
            yw[o &+ 1] = q1
            yw[o &+ 2] = q2
            yw[o &+ 3] = q3
        }
        let band: Int32 = 64
        let bands: Int32 = (outH &+ band &- 1) / band
        let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, MultiFrame.coreCap)
        let nextBand: AtomicInteger = AtomicInteger(0)
        let lock: AnyObject = NSObject()
        let maxRows: Int32 = f2i(i2f(band) * syr) &+ 8
        let wm1: Int32 = w &- 1
        let hm1: Int32 = h &- 1
        IntStream.range(0, cores).parallel().forEach({ (_: Int32) -> Void in
            let inp: IntArray = IntArray(w &* maxRows)
            let hbuf: IntArray = IntArray(outW &* maxRows)
            let res: IntArray = IntArray(outW &* band)
            while true {
                let bi: Int32 = nextBand.getAndIncrement()
                if bi >= bands {
                    break
                }
                let y0: Int32 = bi &* band
                let y1: Int32 = kmin(outH, y0 &+ band)
                let sy0: Int32 = kmax(0, yi[y0])
                let sy1: Int32 = kmin(hm1, yi[y1 &- 1] &+ 3)
                let nrows: Int32 = sy1 &- sy0 &+ 1
                src.getPixels(inp, 0, w, 0, sy0, w, nrows)
                if deblock && w >= 16 {
                    for r in Swift.stride(from: Int32(0), to: nrows, by: 1) {
                        let rowOff: Int32 = r &* w
                        var bx: Int32 = 8
                        while bx < wm1 {
                            let pL: Int32 = inp[rowOff &+ bx &- 1]
                            let pR: Int32 = inp[rowOff &+ bx]
                            let dr: Int32 = ((pR &>> 16) & 255) &- ((pL &>> 16) & 255)
                            let dg: Int32 = ((pR &>> 8) & 255) &- ((pL &>> 8) & 255)
                            let db: Int32 = (pR & 255) &- (pL & 255)
                            let ad: Int32 = (dr < 0 ? (0 &- dr) : dr) &+ (dg < 0 ? (0 &- dg) : dg) &+ (db < 0 ? (0 &- db) : db)
                            if (ad >= 3 && ad <= 26) {
                                let rL: Int32 = ((pL &>> 16) & 255) &+ (dr &>> 2)
                                let gL: Int32 = ((pL &>> 8) & 255) &+ (dg &>> 2)
                                let bL: Int32 = (pL & 255) &+ (db &>> 2)
                                let rR: Int32 = ((pR &>> 16) & 255) &- (dr &>> 2)
                                let gR: Int32 = ((pR &>> 8) & 255) &- (dg &>> 2)
                                let bR: Int32 = (pR & 255) &- (db &>> 2)
                                inp[rowOff &+ bx &- 1] = ((0xFF &<< 24) | (rL &<< 16) | (gL &<< 8) | bL)
                                inp[rowOff &+ bx] = ((0xFF &<< 24) | (rR &<< 16) | (gR &<< 8) | bR)
                            }
                            bx &+= 8
                        }
                    }
                }
                for r in Swift.stride(from: Int32(0), to: nrows, by: 1) {
                    let sOff: Int32 = r &* w
                    let dOff: Int32 = r &* outW
                    for i in Swift.stride(from: Int32(0), to: outW, by: 1) {
                        let b0: Int32 = xi[i]
                        let wo: Int32 = i &* 4
                        let w0: Int32 = xw[wo]
                        let w1: Int32 = xw[wo &+ 1]
                        let w2: Int32 = xw[wo &+ 2]
                        let w3: Int32 = xw[wo &+ 3]
                        let c0: Int32
                        let c1: Int32
                        let c2: Int32
                        let c3: Int32
                        if b0 >= 0 && b0 &+ 3 <= wm1 {
                            let idx: Int32 = sOff &+ b0
                            c0 = inp[idx]
                            c1 = inp[idx &+ 1]
                            c2 = inp[idx &+ 2]
                            c3 = inp[idx &+ 3]
                        } else {
                            c0 = inp[sOff &+ b0.coerceIn(0, wm1)]
                            c1 = inp[sOff &+ (b0 &+ 1).coerceIn(0, wm1)]
                            c2 = inp[sOff &+ (b0 &+ 2).coerceIn(0, wm1)]
                            c3 = inp[sOff &+ (b0 &+ 3).coerceIn(0, wm1)]
                        }
                        let r1: Int32 = ((c1 &>> 16) & 255)
                        let r2: Int32 = ((c2 &>> 16) & 255)
                        let g1: Int32 = ((c1 &>> 8) & 255)
                        let g2: Int32 = ((c2 &>> 8) & 255)
                        let b1: Int32 = (c1 & 255)
                        let b2: Int32 = (c2 & 255)
                        let t55: Int32 = w0 &* ((c0 &>> 16) & 255) &+ w1 &* r1
                        let t56: Int32 = t55 &+ w2 &* r2 &+ w3 &* ((c3 &>> 16) & 255)
                        var rr: Int32 = ((t56 &+ 512) &>> 10)
                        let t57: Int32 = w0 &* ((c0 &>> 8) & 255) &+ w1 &* g1
                        let t58: Int32 = t57 &+ w2 &* g2 &+ w3 &* ((c3 &>> 8) & 255)
                        var gg: Int32 = ((t58 &+ 512) &>> 10)
                        let t59: Int32 = w0 &* (c0 & 255) &+ w1 &* b1 &+ w2 &* b2
                        let t60: Int32 = t59 &+ w3 &* (c3 & 255) &+ 512
                        var bb: Int32 = ((t60) &>> 10)
                        let rLo: Int32 = (r1 < r2 ? r1 : r2)
                        let rHi: Int32 = (r1 > r2 ? r1 : r2)
                        let gLo: Int32 = (g1 < g2 ? g1 : g2)
                        let gHi: Int32 = (g1 > g2 ? g1 : g2)
                        let bLo: Int32 = (b1 < b2 ? b1 : b2)
                        let bHi: Int32 = (b1 > b2 ? b1 : b2)
                        if rr < rLo {
                            rr = rLo
                        } else if rr > rHi {
                            rr = rHi
                        }
                        if gg < gLo {
                            gg = gLo
                        } else if gg > gHi {
                            gg = gHi
                        }
                        if bb < bLo {
                            bb = bLo
                        } else if bb > bHi {
                            bb = bHi
                        }
                        hbuf[dOff &+ i] = ((rr &<< 16) | (gg &<< 8) | bb)
                    }
                }
                for j in Swift.stride(from: Int32(0), to: (y1 &- y0), by: 1) {
                    let oy: Int32 = y0 &+ j
                    let by: Int32 = yi[oy]
                    let ty: Int32 = yq[oy]
                    let wo: Int32 = oy &* 4
                    let w0: Int32 = yw[wo]
                    let w1: Int32 = yw[wo &+ 1]
                    let w2: Int32 = yw[wo &+ 2]
                    let w3: Int32 = yw[wo &+ 3]
                    let ry0: Int32 = (by.coerceIn(0, hm1) &- sy0).coerceIn(0, nrows &- 1)
                    let ry1: Int32 = ((by &+ 1).coerceIn(0, hm1) &- sy0).coerceIn(0, nrows &- 1)
                    let ry2: Int32 = ((by &+ 2).coerceIn(0, hm1) &- sy0).coerceIn(0, nrows &- 1)
                    let ry3: Int32 = ((by &+ 3).coerceIn(0, hm1) &- sy0).coerceIn(0, nrows &- 1)
                    let r0Off: Int32 = ry0 &* outW
                    let r1Off: Int32 = ry1 &* outW
                    let r2Off: Int32 = ry2 &* outW
                    let r3Off: Int32 = ry3 &* outW
                    let sRow1: Int32 = ry1 &* w
                    let sRow2: Int32 = ry2 &* w
                    let oo: Int32 = j &* outW
                    for i in Swift.stride(from: Int32(0), to: outW, by: 1) {
                        let c0: Int32 = hbuf[r0Off &+ i]
                        let c1: Int32 = hbuf[r1Off &+ i]
                        let c2: Int32 = hbuf[r2Off &+ i]
                        let c3: Int32 = hbuf[r3Off &+ i]
                        let r1: Int32 = ((c1 &>> 16) & 255)
                        let r2: Int32 = ((c2 &>> 16) & 255)
                        let g1: Int32 = ((c1 &>> 8) & 255)
                        let g2: Int32 = ((c2 &>> 8) & 255)
                        let b1: Int32 = (c1 & 255)
                        let b2: Int32 = (c2 & 255)
                        let t61: Int32 = w0 &* ((c0 &>> 16) & 255) &+ w1 &* r1
                        let t62: Int32 = t61 &+ w2 &* r2 &+ w3 &* ((c3 &>> 16) & 255)
                        var rr: Int32 = ((t62 &+ 512) &>> 10)
                        let t63: Int32 = w0 &* ((c0 &>> 8) & 255) &+ w1 &* g1
                        let t64: Int32 = t63 &+ w2 &* g2 &+ w3 &* ((c3 &>> 8) & 255)
                        var gg: Int32 = ((t64 &+ 512) &>> 10)
                        let t65: Int32 = w0 &* (c0 & 255) &+ w1 &* b1 &+ w2 &* b2
                        let t66: Int32 = t65 &+ w3 &* (c3 & 255) &+ 512
                        var bb: Int32 = ((t66) &>> 10)
                        let rLo: Int32 = (r1 < r2 ? r1 : r2)
                        let rHi: Int32 = (r1 > r2 ? r1 : r2)
                        let gLo: Int32 = (g1 < g2 ? g1 : g2)
                        let gHi: Int32 = (g1 > g2 ? g1 : g2)
                        let bLo: Int32 = (b1 < b2 ? b1 : b2)
                        let bHi: Int32 = (b1 > b2 ? b1 : b2)
                        if rr < rLo {
                            rr = rLo
                        } else if rr > rHi {
                            rr = rHi
                        }
                        if gg < gLo {
                            gg = gLo
                        } else if gg > gHi {
                            gg = gHi
                        }
                        if bb < bLo {
                            bb = bLo
                        } else if bb > bHi {
                            bb = bHi
                        }
                        let sx1: Int32 = xi[i] &+ 1
                        if sx1 >= 0 && sx1 < wm1 {
                            let p00: Int32 = inp[sRow1 &+ sx1]
                            let p10: Int32 = inp[sRow1 &+ sx1 &+ 1]
                            let p01: Int32 = inp[sRow2 &+ sx1]
                            let p11: Int32 = inp[sRow2 &+ sx1 &+ 1]
                            let t67: Int32 = ((p00 &>> 16) & 255) &+ (((p00 &>> 8) & 255) &<< 1)
                            let y00: Int32 = ((t67 &+ (p00 & 255)) &>> 2)
                            let t68: Int32 = ((p10 &>> 16) & 255) &+ (((p10 &>> 8) & 255) &<< 1)
                            let y10: Int32 = ((t68 &+ (p10 & 255)) &>> 2)
                            let t69: Int32 = ((p01 &>> 16) & 255) &+ (((p01 &>> 8) & 255) &<< 1)
                            let y01: Int32 = ((t69 &+ (p01 & 255)) &>> 2)
                            let t70: Int32 = ((p11 &>> 16) & 255) &+ (((p11 &>> 8) & 255) &<< 1)
                            let y11: Int32 = ((t70 &+ (p11 & 255)) &>> 2)
                            let dMain: Int32 = (y00 > y11 ? y00 &- y11 : y11 &- y00)
                            let dAnti: Int32 = (y10 > y01 ? y10 &- y01 : y01 &- y10)
                            let diff: Int32 = (dMain > dAnti ? dMain &- dAnti : dAnti &- dMain)
                            if diff > 14 {
                                let tx: Int32 = xq[i]
                                let edgeW: Int32 = ((diff &- 14) &* 5).coerceAtMost(144)
                                let invW: Int32 = 256 &- edgeW
                                if dMain < dAnti {
                                    let u: Int32 = ((tx &+ ty) &>> 1)
                                    let iu: Int32 = 256 &- u
                                    let t71: Int32 = ((p00 &>> 16) & 255) &* iu &+ ((p11 &>> 16) & 255) &* u
                                    let dr: Int32 = ((t71 &+ 128) &>> 8)
                                    let t72: Int32 = ((p00 &>> 8) & 255) &* iu &+ ((p11 &>> 8) & 255) &* u
                                    let dg: Int32 = ((t72 &+ 128) &>> 8)
                                    let db: Int32 = (((p00 & 255) &* iu &+ (p11 & 255) &* u &+ 128) &>> 8)
                                    rr = ((rr &* invW &+ dr &* edgeW &+ 128) &>> 8)
                                    gg = ((gg &* invW &+ dg &* edgeW &+ 128) &>> 8)
                                    bb = ((bb &* invW &+ db &* edgeW &+ 128) &>> 8)
                                } else {
                                    let u: Int32 = ((ty &+ (256 &- tx)) &>> 1)
                                    let iu: Int32 = 256 &- u
                                    let t73: Int32 = ((p10 &>> 16) & 255) &* iu &+ ((p01 &>> 16) & 255) &* u
                                    let dr: Int32 = ((t73 &+ 128) &>> 8)
                                    let t74: Int32 = ((p10 &>> 8) & 255) &* iu &+ ((p01 &>> 8) & 255) &* u
                                    let dg: Int32 = ((t74 &+ 128) &>> 8)
                                    let db: Int32 = (((p10 & 255) &* iu &+ (p01 & 255) &* u &+ 128) &>> 8)
                                    rr = ((rr &* invW &+ dr &* edgeW &+ 128) &>> 8)
                                    gg = ((gg &* invW &+ dg &* edgeW &+ 128) &>> 8)
                                    bb = ((bb &* invW &+ db &* edgeW &+ 128) &>> 8)
                                }
                            }
                        }
                        res[oo &+ i] = ((0xFF &<< 24) | (rr &<< 16) | (gg &<< 8) | bb)
                    }
                }
                do {
                    let m75 = Monitor(lock); m75.enter(); defer { m75.leave() }
                    out.setPixels(res, 0, outW, 0, y0, outW, y1 &- y0)
                }
            }
        })
        return out
    }

    static func upscale(src: Bitmap, outW: Int32, outH: Int32, deblock: Bool = false) -> Bitmap {
        let w: Int32 = src.width
        let h: Int32 = src.height
        if outW <= w && outH <= h {
            return src
        }
        if outW.toLong() &* i2l(outH) > 60000000 {
            return MultiFrame.upscaleFast100mp(src: src, outW: outW, outH: outH, deblock: deblock)
        }
        let out: Bitmap
        do {
            out = Bitmap.createBitmap(outW, outH, Bitmap.Config.ARGB_8888)
        } catch {
            return src
        }
        let sxr: Float = w.toFloat() / i2f(outW)
        let syr: Float = h.toFloat() / i2f(outH)
        let xi: IntArray = IntArray(outW)
        let xw: FloatArray = FloatArray(outW &* 6)
        for i in Swift.stride(from: Int32(0), to: outW, by: 1) {
            let c: Float = (i2f(i) + 0.5) * sxr - 0.5
            let f: Int32 = kfloor(c.toDouble()).toInt()
            xi[i] = f &- 2
            var sum: Float = 0.0
            for k in Swift.stride(from: Int32(0), through: 5, by: 1) {
                let v: Float = MultiFrame.lanczos3(c - i2f(f &- 2 &+ k))
                xw[i &* 6 &+ k] = v
                sum += v
            }
            for k in Swift.stride(from: Int32(0), through: 5, by: 1) {
                xw[i &* 6 &+ k] /= sum
            }
        }
        let band: Int32 = 48
        let bands: Int32 = (outH &+ band &- 1) / band
        let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, MultiFrame.coreCap)
        let nextBand: AtomicInteger = AtomicInteger(0)
        let lock: AnyObject = NSObject()
        let maxRows: Int32 = f2i(i2f(band) * syr) &+ 9
        IntStream.range(0, cores).parallel().forEach({ (_: Int32) -> Void in
            let inp: IntArray = IntArray(w)
            let hr: FloatArray = FloatArray(outW &* maxRows)
            let hg: FloatArray = FloatArray(outW &* maxRows)
            let hb: FloatArray = FloatArray(outW &* maxRows)
            let res: IntArray = IntArray(outW &* band)
            while true {
                let bi: Int32 = nextBand.getAndIncrement()
                if bi >= bands {
                    break
                }
                let y0: Int32 = bi &* band
                let y1: Int32 = kmin(outH, y0 &+ band)
                let sy0: Int32 = kmax(0, kfloor(f2d((i2f(y0) + 0.5) * syr - 0.5)).toInt() &- 2)
                let sy1: Int32 = kmin(h &- 1, kfloor(f2d((i2f(y1 &- 1) + 0.5) * syr - 0.5)).toInt() &+ 3)
                let nrows: Int32 = sy1 &- sy0 &+ 1
                for r in Swift.stride(from: Int32(0), to: nrows, by: 1) {
                    src.getPixels(inp, 0, w, 0, sy0 &+ r, w, 1)
                    let ro: Int32 = r &* outW
                    for i in Swift.stride(from: Int32(0), to: outW, by: 1) {
                        var ar: Float = 0.0
                        var ag: Float = 0.0
                        var ab: Float = 0.0
                        let b0: Int32 = xi[i]
                        let wo: Int32 = i &* 6
                        for k in Swift.stride(from: Int32(0), through: 5, by: 1) {
                            let sx: Int32 = (b0 &+ k).coerceIn(0, w &- 1)
                            let c: Int32 = inp[sx]
                            let wt: Float = xw[wo &+ k]
                            ar += wt * i2f((c &>> 16) & 255)
                            ag += wt * i2f((c &>> 8) & 255)
                            ab += wt * i2f(c & 255)
                        }
                        let s2: Int32 = inp[(b0 &+ 2).coerceIn(0, w &- 1)]
                        let s3: Int32 = inp[(b0 &+ 3).coerceIn(0, w &- 1)]
                        let r2: Int32 = ((s2 &>> 16) & 255)
                        let r3: Int32 = ((s3 &>> 16) & 255)
                        let g2: Int32 = ((s2 &>> 8) & 255)
                        let g3: Int32 = ((s3 &>> 8) & 255)
                        let b2: Int32 = (s2 & 255)
                        let b3: Int32 = (s3 & 255)
                        hr[ro &+ i] = ar.coerceIn(kmin(r2, r3).toFloat(), kmax(r2, r3).toFloat())
                        hg[ro &+ i] = ag.coerceIn(kmin(g2, g3).toFloat(), kmax(g2, g3).toFloat())
                        hb[ro &+ i] = ab.coerceIn(kmin(b2, b3).toFloat(), kmax(b2, b3).toFloat())
                    }
                }
                let wy: FloatArray = FloatArray(6)
                for j in Swift.stride(from: Int32(0), to: (y1 &- y0), by: 1) {
                    let c: Float = (i2f(y0 &+ j) + 0.5) * syr - 0.5
                    let f: Int32 = kfloor(c.toDouble()).toInt()
                    var sum: Float = 0.0
                    for k in Swift.stride(from: Int32(0), through: 5, by: 1) {
                        let v: Float = MultiFrame.lanczos3(c - i2f(f &- 2 &+ k))
                        wy[k] = v
                        sum += v
                    }
                    for k in Swift.stride(from: Int32(0), through: 5, by: 1) {
                        wy[k] /= sum
                    }
                    let rowIdx: IntArray = IntArray(6, { (it: Int32) -> Int32 in
                        return ((f &- 2 &+ it).coerceIn(0, h &- 1) &- sy0).coerceIn(0, nrows &- 1) &* outW
                    })
                    let oo: Int32 = j &* outW
                    for i in Swift.stride(from: Int32(0), to: outW, by: 1) {
                        var ar: Float = 0.0
                        var ag: Float = 0.0
                        var ab: Float = 0.0
                        for k in Swift.stride(from: Int32(0), through: 5, by: 1) {
                            let o: Int32 = rowIdx[k] &+ i
                            let wt: Float = wy[k]
                            ar += wt * hr[o]
                            ag += wt * hg[o]
                            ab += wt * hb[o]
                        }
                        let q2: Int32 = rowIdx[2] &+ i
                        let q3: Int32 = rowIdx[3] &+ i
                        ar = ar.coerceIn(kmin(hr[q2], hr[q3]), kmax(hr[q2], hr[q3]))
                        ag = ag.coerceIn(kmin(hg[q2], hg[q3]), kmax(hg[q2], hg[q3]))
                        ab = ab.coerceIn(kmin(hb[q2], hb[q3]), kmax(hb[q2], hb[q3]))
                        let r: Int32 = f2i(ar + 0.5).coerceIn(0, 255)
                        let g: Int32 = f2i(ag + 0.5).coerceIn(0, 255)
                        let b: Int32 = f2i(ab + 0.5).coerceIn(0, 255)
                        res[oo &+ i] = ((0xFF &<< 24) | (r &<< 16) | (g &<< 8) | b)
                    }
                }
                do {
                    let m76 = Monitor(lock); m76.enter(); defer { m76.leave() }
                    out.setPixels(res, 0, outW, 0, y0, outW, y1 &- y0)
                }
            }
        })
        return out
    }

    static func refine(src: Bitmap, amount: Float = 1.0, thr: Float = 8.0, kern: FloatArray = MultiFrame.K7) -> Bitmap {
        let w: Int32 = src.width
        let h: Int32 = src.height
        let out: Bitmap
        do {
            out = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        } catch {
            return src
        }
        let strip: Int32 = 96
        let strips: Int32 = (h &+ strip &- 1) / strip
        let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, MultiFrame.coreCap)
        let lock: AnyObject = NSObject()
        let nextStrip: AtomicInteger = AtomicInteger(0)
        let k0: Float = kern[0]
        let k1: Float = kern[1]
        let k2: Float = kern[2]
        let k3: Float = kern[3]
        IntStream.range(0, cores).parallel().forEach({ (_: Int32) -> Void in
            let inp: IntArray = IntArray(w &* (strip &+ 6))
            let hb: FloatArray = FloatArray(w &* (strip &+ 6))
            let lum: IntArray = IntArray(w &* (strip &+ 6))
            let hmn: IntArray = IntArray(w &* (strip &+ 6))
            let hmx: IntArray = IntArray(w &* (strip &+ 6))
            let res: IntArray = IntArray(w &* strip)
            while true {
                let si: Int32 = nextStrip.getAndIncrement()
                if si >= strips {
                    break
                }
                let y0: Int32 = si &* strip
                let y1: Int32 = kmin(h, y0 &+ strip)
                let bh: Int32 = y1 &- y0
                let r0: Int32 = kmax(0, y0 &- 3)
                let r1: Int32 = kmin(h, y1 &+ 3)
                let nr: Int32 = r1 &- r0
                src.getPixels(inp, 0, w, 0, r0, w, nr)
                for i in Swift.stride(from: Int32(0), to: nr &* w, by: 1) {
                    lum[i] = MultiFrame.luma(inp[i])
                }
                for r in Swift.stride(from: Int32(0), to: nr, by: 1) {
                    let ro: Int32 = r &* w
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        var mn: Int32 = 255
                        var mx: Int32 = 0
                        for d in Swift.stride(from: Int32(-2), through: 2, by: 1) {
                            let v: Int32 = lum[ro &+ (x &+ d).coerceIn(0, w &- 1)]
                            if v < mn {
                                mn = v
                            }
                            if v > mx {
                                mx = v
                            }
                        }
                        hmn[ro &+ x] = mn
                        hmx[ro &+ x] = mx
                    }
                }
                for r in Swift.stride(from: Int32(0), to: nr, by: 1) {
                    let ro: Int32 = r &* w
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        if x >= 3 && x < w &- 3 {
                            let o: Int32 = ro &+ x
                            let t77: Float = k0 * i2f(lum[o &- 3] &+ lum[o &+ 3]) + k1 * i2f(lum[o &- 2] &+ lum[o &+ 2])
                            let t78: Float = t77 + k2 * i2f(lum[o &- 1] &+ lum[o &+ 1])
                            hb[o] = t78 + k3 * i2f(lum[o])
                        } else {
                            var acc: Float = 0.0
                            for k in Swift.stride(from: Int32(0), through: 6, by: 1) {
                                acc += kern[k] * i2f(lum[ro &+ (x &+ k &- 3).coerceIn(0, w &- 1)])
                            }
                            hb[ro &+ x] = acc
                        }
                    }
                }
                for j in Swift.stride(from: Int32(0), to: bh, by: 1) {
                    let ry: Int32 = y0 &+ j &- r0
                    let a0: Int32 = (ry &- 3).coerceIn(0, nr &- 1) &* w
                    let a1: Int32 = (ry &- 2).coerceIn(0, nr &- 1) &* w
                    let a2: Int32 = (ry &- 1).coerceIn(0, nr &- 1) &* w
                    let a3: Int32 = ry &* w
                    let a4: Int32 = (ry &+ 1).coerceIn(0, nr &- 1) &* w
                    let a5: Int32 = (ry &+ 2).coerceIn(0, nr &- 1) &* w
                    let a6: Int32 = (ry &+ 3).coerceIn(0, nr &- 1) &* w
                    let m0: Int32 = (ry &- 2).coerceIn(0, nr &- 1) &* w
                    let m1: Int32 = (ry &- 1).coerceIn(0, nr &- 1) &* w
                    let m3: Int32 = (ry &+ 1).coerceIn(0, nr &- 1) &* w
                    let m4: Int32 = (ry &+ 2).coerceIn(0, nr &- 1) &* w
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let t79: Float = k0 * (hb[a0 &+ x] + hb[a6 &+ x]) + k1 * (hb[a1 &+ x] + hb[a5 &+ x])
                        let t80: Float = t79 + k2 * (hb[a2 &+ x] + hb[a4 &+ x])
                        let bl: Float = t80 + k3 * hb[a3 &+ x]
                        let c: Int32 = inp[a3 &+ x]
                        let cur: Int32 = lum[a3 &+ x]
                        let dl: Float = i2f(cur) - bl
                        let ad: Float = (dl < 0.0 ? (-dl) : dl)
                        let shScale: Float = (cur >= 52 ? 1.0 : 0.30 + 0.70 * (i2f(cur) / 52.0))
                        var add: Float = amount * shScale * dl * (ad / (ad + thr))
                        let lmn: Int32 = kmin(kmin(kmin(hmn[m0 &+ x], hmn[m1 &+ x]), kmin(hmn[a3 &+ x], hmn[m3 &+ x])), hmn[m4 &+ x])
                        let lmx: Int32 = kmax(kmax(kmax(hmx[m0 &+ x], hmx[m1 &+ x]), kmax(hmx[a3 &+ x], hmx[m3 &+ x])), hmx[m4 &+ x])
                        let tgt: Float = i2f(cur) + add
                        if tgt > i2f(lmx) + 2.0 {
                            add = i2f(lmx) + 2.0 - i2f(cur)
                        } else if tgt < i2f(lmn) - 2.0 {
                            add = i2f(lmn) - 2.0 - i2f(cur)
                        }
                        let r: Int32 = f2i(i2f((c &>> 16) & 255) + add).coerceIn(0, 255)
                        let g: Int32 = f2i(i2f((c &>> 8) & 255) + add).coerceIn(0, 255)
                        let bch: Int32 = f2i(i2f(c & 255) + add).coerceIn(0, 255)
                        res[j &* w &+ x] = ((0xFF &<< 24) | (r &<< 16) | (g &<< 8) | bch)
                    }
                }
                do {
                    let m81 = Monitor(lock); m81.enter(); defer { m81.leave() }
                    out.setPixels(res, 0, w, 0, y0, w, bh)
                }
            }
        })
        return out
    }

}

