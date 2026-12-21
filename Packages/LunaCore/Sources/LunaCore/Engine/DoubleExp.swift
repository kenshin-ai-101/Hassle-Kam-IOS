// 由参考项目 DoubleExp.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

final class DeSlot {
    var file: File?
    var rotation: Int32
    init() {
        self.file = nil
        self.rotation = 0
    }
}

enum DoubleExp {
    static let GAIN: Float = 1.3
    static let toLin: FloatArray = FloatArray(256, { (i: Int32) -> Float in
        let c: Float = i2f(i) / 255.0
        return (c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055).pow(2.4))
    })
    static let toSrgb: ByteArray = ByteArray(4096, { (i: Int32) -> Int8 in
        let l: Float = i2f(i) / 4095.0
        let c: Float = (l <= 0.0031308 ? l * 12.92 : 1.055 * l.pow(1.0 / 2.4) - 0.055)
        return f2i(c * 255.0 + 0.5).coerceIn(0, 255).toByte()
    })
    static func blend(_ a: Bitmap, _ first: File, _ firstRot: Int32, _ rot: Int32) throws -> Bitmap {
        let w: Int32 = a.width
        let h: Int32 = a.height
        guard let q1 = BitmapFactory.decodeFile(first.absolutePath, ({ (this_: BitmapFactory.Options) -> BitmapFactory.Options in
            this_.inPreferredConfig = Bitmap.Config.ARGB_8888
            return this_
        })(BitmapFactory.Options())) else {
            throw LunaError(tr("Không đọc được ảnh thứ nhất"))
        }
        var b: Bitmap = q1
        do {
            defer {
                if !b.isRecycled {
                    b.recycle()
                }
            }
            do {
                let delta: Int32 = (((rot &- firstRot) % 360) &+ 360) % 360
                if delta != 0 || b.width != w || b.height != h {
                    let fitted: Bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
                    let sw: Int32 = (delta == 90 || delta == 270 ? b.height : b.width)
                    let sh: Int32 = (delta == 90 || delta == 270 ? b.width : b.height)
                    let s: Float = kmax(w.toFloat() / i2f(sw), h.toFloat() / i2f(sh))
                    let m: Matrix = Matrix()
                    _ = m.postTranslate(i2f(0 &- b.width) / 2.0, i2f(0 &- b.height) / 2.0)
                    _ = m.postRotate(delta.toFloat())
                    _ = m.postScale(s, s)
                    _ = m.postTranslate(i2f(w) / 2.0, i2f(h) / 2.0)
                    Canvas(fitted).drawBitmap(b, m, Paint((2 | 1)))
                    b.recycle()
                    b = fitted
                }
                let out: Bitmap = (a.isMutable ? a : ({ (it: Bitmap) -> Bitmap in
                    a.recycle()
                    return it
                })(a.copy(Bitmap.Config.ARGB_8888, true)))
                let band: Int32 = 256
                let pa: IntArray = IntArray(w &* band)
                let pb: IntArray = IntArray(w &* band)
                var y0: Int32 = 0
                while y0 < h {
                    let rows: Int32 = kmin(band, h &- y0)
                    out.getPixels(pa, 0, w, 0, y0, w, rows)
                    b.getPixels(pb, 0, w, 0, y0, w, rows)
                    IntStream.range(0, rows).parallel().forEach({ (r: Int32) -> Void in
                        var i: Int32 = r &* w
                        let end: Int32 = i &+ w
                        while i < end {
                            let x: Int32 = pa[i]
                            let y: Int32 = pb[i]
                            let rr: Float = (DoubleExp.toLin[((x &>> 16) & 255)] + DoubleExp.toLin[((y &>> 16) & 255)]) * (0.5 * DoubleExp.GAIN)
                            let gg: Float = (DoubleExp.toLin[((x &>> 8) & 255)] + DoubleExp.toLin[((y &>> 8) & 255)]) * (0.5 * DoubleExp.GAIN)
                            let bb: Float = (DoubleExp.toLin[(x & 255)] + DoubleExp.toLin[(y & 255)]) * (0.5 * DoubleExp.GAIN)
                            let ri: Int32 = (DoubleExp.toSrgb[f2i(kmin(rr, 1.0) * 4095.0 + 0.5)].toInt() & 255)
                            let gi: Int32 = (DoubleExp.toSrgb[f2i(kmin(gg, 1.0) * 4095.0 + 0.5)].toInt() & 255)
                            let bi: Int32 = (DoubleExp.toSrgb[f2i(kmin(bb, 1.0) * 4095.0 + 0.5)].toInt() & 255)
                            pa[i] = ((0xFF &<< 24) | (ri &<< 16) | (gi &<< 8) | bi)
                            i &+= 1
                        }
                    })
                    out.setPixels(pa, 0, w, 0, y0, w, rows)
                    y0 &+= rows
                }
                return out
            }
        }
    }

}

