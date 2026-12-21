// 由参考项目 Lut.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

final class Lut3D {
    let size: Int32
    let data: FloatArray
    let dMin: Float
    let dMax: Float
    let idx: IntArray
    let idxR: IntArray
    let idxG: IntArray
    let idxB: IntArray
    let frac: FloatArray
    var fit: FloatArray?
    init(size: Int32, data: FloatArray, dMin: Float, dMax: Float) {
        self.size = size
        self.data = data
        self.dMin = dMin
        self.dMax = dMax
        self.idx = IntArray(256)
        self.idxR = IntArray(256)
        self.idxG = IntArray(256)
        self.idxB = IntArray(256)
        self.frac = FloatArray(256)
        self.fit = nil
        let n: Int32 = self.size
        let n1: Int32 = n &- 1
        let sG: Int32 = 3 &* n
        let sB: Int32 = 3 &* n &* n
        let span: Float = (self.dMax - self.dMin > 1e-6 ? self.dMax - self.dMin : 1.0)
        for v in Swift.stride(from: Int32(0), through: 255, by: 1) {
            let t: Float = (((i2f(v) / 255.0) - self.dMin) / span).coerceIn(0.0, 1.0) * i2f(n1)
            let i: Int32 = kmin(t.toInt(), kmax(n1 &- 1, 0))
            self.idx[v] = i
            self.idxR[v] = i &* 3
            self.idxG[v] = i &* sG
            self.idxB[v] = i &* sB
            self.frac[v] = (n1 == 0 ? 0.0 : t - i2f(i))
        }
    }
    func sample(_ r: Int32, _ g: Int32, _ b: Int32, _ out: FloatArray) {
        let n: Int32 = self.size
        let sR: Int32 = 3
        let sG: Int32 = 3 &* n
        let sB: Int32 = 3 &* n &* n
        let ir: Int32 = self.idx[r]
        let ig: Int32 = self.idx[g]
        let ib: Int32 = self.idx[b]
        let fr: Float = self.frac[r]
        let fg: Float = self.frac[g]
        let fb: Float = self.frac[b]
        let base: Int32 = ib &* sB &+ ig &* sG &+ ir &* sR
        let dr: Int32 = (n > 1 ? sR : 0)
        let dg: Int32 = (n > 1 ? sG : 0)
        let db: Int32 = (n > 1 ? sB : 0)
        for c in Swift.stride(from: Int32(0), through: 2, by: 1) {
            let c000: Float = self.data[base &+ c]
            let c100: Float = self.data[base &+ dr &+ c]
            let c010: Float = self.data[base &+ dg &+ c]
            let c110: Float = self.data[base &+ dr &+ dg &+ c]
            let c001: Float = self.data[base &+ db &+ c]
            let c101: Float = self.data[base &+ dr &+ db &+ c]
            let c011: Float = self.data[base &+ dg &+ db &+ c]
            let c111: Float = self.data[base &+ dr &+ dg &+ db &+ c]
            let x00: Float = c000 + (c100 - c000) * fr
            let x10: Float = c010 + (c110 - c010) * fr
            let x01: Float = c001 + (c101 - c001) * fr
            let x11: Float = c011 + (c111 - c011) * fr
            let y0: Float = x00 + (x10 - x00) * fg
            let y1: Float = x01 + (x11 - x01) * fg
            out[c] = y0 + (y1 - y0) * fb
        }
    }
    func apply(_ buf: IntArray, _ from: Int32, _ to: Int32, _ amt: Float) {
        if amt <= 0.002 {
            return
        }
        let n: Int32 = self.size
        let sG: Int32 = 3 &* n
        let sB: Int32 = 3 &* n &* n
        let d: FloatArray = self.data
        let dr: Int32 = (n > 1 ? 3 : 0)
        let dg: Int32 = (n > 1 ? sG : 0)
        let db: Int32 = (n > 1 ? sB : 0)
        let drg: Int32 = dr &+ dg
        let drb: Int32 = dr &+ db
        let dgb: Int32 = dg &+ db
        let drgb: Int32 = dr &+ dg &+ db
        let iR: IntArray = self.idxR
        let iG: IntArray = self.idxG
        let iB: IntArray = self.idxB
        let fTab: FloatArray = self.frac
        if amt >= 0.998 {
            for i in Swift.stride(from: from, to: to, by: 1) {
                let p: Int32 = buf[i]
                let r: Int32 = ((p &>> 16) & 255)
                let g: Int32 = ((p &>> 8) & 255)
                let b: Int32 = (p & 255)
                let base: Int32 = iB[b] &+ iG[g] &+ iR[r]
                let fr: Float = fTab[r]
                let fg: Float = fTab[g]
                let fb: Float = fTab[b]
                let r000: Float = d[base]
                let rx00: Float = r000 + (d[base &+ dr] - r000) * fr
                let r010: Float = d[base &+ dg]
                let rx10: Float = r010 + (d[base &+ drg] - r010) * fr
                let r001: Float = d[base &+ db]
                let rx01: Float = r001 + (d[base &+ drb] - r001) * fr
                let r011: Float = d[base &+ dgb]
                let rx11: Float = r011 + (d[base &+ drgb] - r011) * fr
                let ry0: Float = rx00 + (rx10 - rx00) * fg
                let ry1: Float = rx01 + (rx11 - rx01) * fg
                var or: Int32 = f2i((ry0 + (ry1 - ry0) * fb) * 255.0 + 0.5)
                if or < 0 {
                    or = 0
                } else if or > 255 {
                    or = 255
                }
                let b1: Int32 = base &+ 1
                let g000: Float = d[b1]
                let gx00: Float = g000 + (d[b1 &+ dr] - g000) * fr
                let g010: Float = d[b1 &+ dg]
                let gx10: Float = g010 + (d[b1 &+ drg] - g010) * fr
                let g001: Float = d[b1 &+ db]
                let gx01: Float = g001 + (d[b1 &+ drb] - g001) * fr
                let g011: Float = d[b1 &+ dgb]
                let gx11: Float = g011 + (d[b1 &+ drgb] - g011) * fr
                let gy0: Float = gx00 + (gx10 - gx00) * fg
                let gy1: Float = gx01 + (gx11 - gx01) * fg
                var og: Int32 = f2i((gy0 + (gy1 - gy0) * fb) * 255.0 + 0.5)
                if og < 0 {
                    og = 0
                } else if og > 255 {
                    og = 255
                }
                let b2: Int32 = base &+ 2
                let b000: Float = d[b2]
                let bx00: Float = b000 + (d[b2 &+ dr] - b000) * fr
                let b010: Float = d[b2 &+ dg]
                let bx10: Float = b010 + (d[b2 &+ drg] - b010) * fr
                let b001: Float = d[b2 &+ db]
                let bx01: Float = b001 + (d[b2 &+ drb] - b001) * fr
                let b011: Float = d[b2 &+ dgb]
                let bx11: Float = b011 + (d[b2 &+ drgb] - b011) * fr
                let by0: Float = bx00 + (bx10 - bx00) * fg
                let by1: Float = bx01 + (bx11 - bx01) * fg
                var ob: Int32 = f2i((by0 + (by1 - by0) * fb) * 255.0 + 0.5)
                if ob < 0 {
                    ob = 0
                } else if ob > 255 {
                    ob = 255
                }
                buf[i] = ((p & -16777216) | (or &<< 16) | (og &<< 8) | ob)
            }
        } else {
            let a256: Int32 = f2i(amt * 256.0)
            for i in Swift.stride(from: from, to: to, by: 1) {
                let p: Int32 = buf[i]
                let r: Int32 = ((p &>> 16) & 255)
                let g: Int32 = ((p &>> 8) & 255)
                let b: Int32 = (p & 255)
                let base: Int32 = iB[b] &+ iG[g] &+ iR[r]
                let fr: Float = fTab[r]
                let fg: Float = fTab[g]
                let fb: Float = fTab[b]
                let r000: Float = d[base]
                let rx00: Float = r000 + (d[base &+ dr] - r000) * fr
                let r010: Float = d[base &+ dg]
                let rx10: Float = r010 + (d[base &+ drg] - r010) * fr
                let r001: Float = d[base &+ db]
                let rx01: Float = r001 + (d[base &+ drb] - r001) * fr
                let r011: Float = d[base &+ dgb]
                let rx11: Float = r011 + (d[base &+ drgb] - r011) * fr
                let ry0: Float = rx00 + (rx10 - rx00) * fg
                let ry1: Float = rx01 + (rx11 - rx01) * fg
                var or: Int32 = f2i((ry0 + (ry1 - ry0) * fb) * 255.0 + 0.5)
                if or < 0 {
                    or = 0
                } else if or > 255 {
                    or = 255
                }
                or = r &+ (((or &- r) &* a256) &>> 8)
                let b1: Int32 = base &+ 1
                let g000: Float = d[b1]
                let gx00: Float = g000 + (d[b1 &+ dr] - g000) * fr
                let g010: Float = d[b1 &+ dg]
                let gx10: Float = g010 + (d[b1 &+ drg] - g010) * fr
                let g001: Float = d[b1 &+ db]
                let gx01: Float = g001 + (d[b1 &+ drb] - g001) * fr
                let g011: Float = d[b1 &+ dgb]
                let gx11: Float = g011 + (d[b1 &+ drgb] - g011) * fr
                let gy0: Float = gx00 + (gx10 - gx00) * fg
                let gy1: Float = gx01 + (gx11 - gx01) * fg
                var og: Int32 = f2i((gy0 + (gy1 - gy0) * fb) * 255.0 + 0.5)
                if og < 0 {
                    og = 0
                } else if og > 255 {
                    og = 255
                }
                og = g &+ (((og &- g) &* a256) &>> 8)
                let b2: Int32 = base &+ 2
                let b000: Float = d[b2]
                let bx00: Float = b000 + (d[b2 &+ dr] - b000) * fr
                let b010: Float = d[b2 &+ dg]
                let bx10: Float = b010 + (d[b2 &+ drg] - b010) * fr
                let b001: Float = d[b2 &+ db]
                let bx01: Float = b001 + (d[b2 &+ drb] - b001) * fr
                let b011: Float = d[b2 &+ dgb]
                let bx11: Float = b011 + (d[b2 &+ drgb] - b011) * fr
                let by0: Float = bx00 + (bx10 - bx00) * fg
                let by1: Float = bx01 + (bx11 - bx01) * fg
                var ob: Int32 = f2i((by0 + (by1 - by0) * fb) * 255.0 + 0.5)
                if ob < 0 {
                    ob = 0
                } else if ob > 255 {
                    ob = 255
                }
                ob = b &+ (((ob &- b) &* a256) &>> 8)
                buf[i] = ((p & -16777216) | (or &<< 16) | (og &<< 8) | ob)
            }
        }
    }
    func previewMatrix() -> FloatArray {
        if let it = self.fit {
            return it
        }
        let k: Int32 = 7
        let pts: Int32 = k &* k &* k
        let x: KArray<DoubleArray> = KArray<DoubleArray>(pts, { (_: Int32) -> DoubleArray in
            return DoubleArray(4)
        })
        let y: KArray<DoubleArray> = KArray<DoubleArray>(3, { (_: Int32) -> DoubleArray in
            return DoubleArray(pts)
        })
        let o: FloatArray = FloatArray(3)
        var n: Int32 = 0
        for bi in Swift.stride(from: Int32(0), to: k, by: 1) {
            for gi in Swift.stride(from: Int32(0), to: k, by: 1) {
                for ri in Swift.stride(from: Int32(0), to: k, by: 1) {
                    let r: Int32 = ri &* 255 / (k &- 1)
                    let g: Int32 = gi &* 255 / (k &- 1)
                    let b: Int32 = bi &* 255 / (k &- 1)
                    self.sample(r, g, b, o)
                    x[n][0] = i2d(r) / 255.0
                    x[n][1] = i2d(g) / 255.0
                    x[n][2] = i2d(b) / 255.0
                    x[n][3] = 1.0
                    for c in Swift.stride(from: Int32(0), through: 2, by: 1) {
                        y[c][n] = o[c].toDouble()
                    }
                    n &+= 1
                }
            }
        }
        let a: KArray<DoubleArray> = KArray<DoubleArray>(4, { (_: Int32) -> DoubleArray in
            return DoubleArray(4)
        })
        for i in Swift.stride(from: Int32(0), to: pts, by: 1) {
            for r in Swift.stride(from: Int32(0), through: 3, by: 1) {
                for c in Swift.stride(from: Int32(0), through: 3, by: 1) {
                    a[r][c] += x[i][r] * x[i][c]
                }
            }
        }
        let m: FloatArray = FloatArray(20)
        for c in Swift.stride(from: Int32(0), through: 2, by: 1) {
            let rhs: DoubleArray = DoubleArray(4)
            for i in Swift.stride(from: Int32(0), to: pts, by: 1) {
                for r in Swift.stride(from: Int32(0), through: 3, by: 1) {
                    rhs[r] += x[i][r] * y[c][i]
                }
            }
            let w: DoubleArray = self.solve4(a, rhs)
            m[c &* 5 &+ 0] = w[0].toFloat()
            m[c &* 5 &+ 1] = w[1].toFloat()
            m[c &* 5 &+ 2] = w[2].toFloat()
            m[c &* 5 &+ 4] = d2f(w[3] * 255.0)
        }
        m[18] = 1.0
        self.fit = m
        return m
    }
    func solve4(_ a0: KArray<DoubleArray>, _ b0: DoubleArray) -> DoubleArray {
        let a: KArray<DoubleArray> = KArray<DoubleArray>(4, { (it: Int32) -> DoubleArray in
            return a0[it].copyOf()
        })
        let b: DoubleArray = b0.copyOf()
        for i in Swift.stride(from: Int32(0), to: 4, by: 1) {
            var piv: Int32 = i
            for r in Swift.stride(from: i &+ 1, to: 4, by: 1) {
                if kabs(a[r][i]) > kabs(a[piv][i]) {
                    piv = r
                }
            }
            let t: DoubleArray = a[i]
            a[i] = a[piv]
            a[piv] = t
            let tb: Double = b[i]
            b[i] = b[piv]
            b[piv] = tb
            let d: Double = (kabs(a[i][i]) < 1e-9 ? 1e-9 : a[i][i])
            for r in Swift.stride(from: i &+ 1, to: 4, by: 1) {
                let f: Double = a[r][i] / d
                for c in Swift.stride(from: i, to: 4, by: 1) {
                    a[r][c] -= f * a[i][c]
                }
                b[r] -= f * b[i]
            }
        }
        let x: DoubleArray = DoubleArray(4)
        for i in Swift.stride(from: Int32(3), through: 0, by: -1) {
            var s: Double = b[i]
            for c in Swift.stride(from: i &+ 1, to: 4, by: 1) {
                s -= a[i][c] * x[c]
            }
            x[i] = s / (kabs(a[i][i]) < 1e-9 ? 1e-9 : a[i][i])
        }
        return x
    }
    static let MAX_SIZE: Int32 = 65
    static let MAGIC: Int32 = 0x4C555433
    static let P10: DoubleArray = ({ (it: DoubleArray) -> DoubleArray in
        var v: Double = 1.0
        for i in Swift.stride(from: Int32(0), through: 18, by: 1) {
            it[i] = v
            v *= 10.0
        }
        return it
    })(DoubleArray(19))
}

enum LutStore {
    static let table: KMap<String, Lut3D> = KMap<String, Lut3D>()
    static func put(_ id: String, _ l: Lut3D) {
        LutStore.table[id] = l
    }

    static func get(_ id: String) -> Lut3D? {
        return LutStore.table[id]
    }

    static func previewOf(_ id: String) -> FloatArray? {
        return LutStore.table[id]?.previewMatrix()
    }

}

