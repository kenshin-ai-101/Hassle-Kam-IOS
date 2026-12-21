// 由参考项目 Palette.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

struct PaletteSel: Equatable {
    var tone: Int32
    var color: Int32
    init(tone: Int32 = 0, color: Int32 = 0) {
        self.tone = tone
        self.color = color
    }
    var isNeutral: Bool {
        return self.tone == 0 && self.color == 0
    }
    var colorCharacter: Float {
        return 1.0 + i2f(self.color) / 100.0 * 0.8
    }
    func processor() -> ((IntArray, Int32, Int32) -> Void)? {
        if self.isNeutral {
            return nil
        }
        let t: Float = i2f(self.tone) / 100.0
        let satTot: Float = i2f(self.color) / 100.0 * 0.5 + (t > 0.0 ? 0.08 * t : 0.0)
        let gamma: Float = Float(2.0).pow(-0.42 * t)
        let lut: FloatArray = FloatArray(256, { (i: Int32) -> Float in
            let x: Float = i2f(i) / 255.0
            var y: Float = x.pow(gamma)
            if t > 0.0 {
                let blk: Float = (x / 0.14).coerceIn(0.0, 1.0)
                let s: Float = blk * blk * (3.0 - 2.0 * blk)
                y = x + (y - x) * (0.22 + 0.78 * s)
            }
            return (y * 255.0).coerceIn(0.0, 255.0)
        })
        return { (buf: IntArray, from: Int32, to: Int32) -> Void in
            for i in Swift.stride(from: from, to: to, by: 1) {
                let p: Int32 = buf[i]
                var r: Float = lut[((p &>> 16) & 255)]
                var g: Float = lut[((p &>> 8) & 255)]
                var b: Float = lut[(p & 255)]
                if satTot != 0.0 {
                    let l: Float = r * 0.2113 + g * 0.7148 + b * 0.0742
                    var f: Float = 1.0 + satTot
                    if satTot > 0.0 {
                        let mx: Float = kmax(r, kmax(g, b))
                        let mn: Float = kmin(r, kmin(g, b))
                        let s: Float = (mx > 1.0 ? (mx - mn) / mx : 0.0)
                        f = 1.0 + satTot * (1.0 - 0.5 * s)
                    }
                    if f < 0.0 {
                        f = 0.0
                    }
                    r = l + (r - l) * f
                    g = l + (g - l) * f
                    b = l + (b - l) * f
                }
                let ri: Int32 = f2i(r + 0.5).coerceIn(0, 255)
                let gi: Int32 = f2i(g + 0.5).coerceIn(0, 255)
                let bi: Int32 = f2i(b + 0.5).coerceIn(0, 255)
                buf[i] = ((p & -16777216) | (ri &<< 16) | (gi &<< 8) | bi)
            }
        }
    }
    func previewMatrix() -> ColorMatrix? {
        if self.isNeutral {
            return nil
        }
        let t: Float = i2f(self.tone) / 100.0
        let cm: ColorMatrix = ColorMatrix()
        let sat: Float = (1.0 + i2f(self.color) / 100.0 * 0.5 + (t > 0.0 ? 0.08 * t : 0.0)).coerceAtLeast(0.0)
        cm.setSaturation(sat)
        let gain: Float = (1.0 + 0.20 * t).coerceIn(0.75, 1.24)
        cm.postConcat(ColorMatrix(FloatArray([gain, 0.0, 0.0, 0.0, 0.0, 0.0, gain, 0.0, 0.0, 0.0, 0.0, 0.0, gain, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0])))
        return cm
    }
}

