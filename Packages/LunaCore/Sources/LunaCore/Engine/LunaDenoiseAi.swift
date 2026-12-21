// 由参考项目 LunaDenoiseAi.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

enum LunaDenoiseAi {
    static let GW: Int32 = 24
    static let GH: Int32 = 18
    static let SAMPLE_PER_TILE: Int32 = 8
    static let SW: Int32 = LunaDenoiseAi.GW &* LunaDenoiseAi.SAMPLE_PER_TILE
    static let SH: Int32 = LunaDenoiseAi.GH &* LunaDenoiseAi.SAMPLE_PER_TILE
    static let STRIP_H: Int32 = 192
    static let MAX_PIXELS: Int64 = 54000000
    static let C_SP7: FloatArray = FloatArray([0.249, 0.569, 0.882, 1.0, 0.882, 0.569, 0.249])
    static let C_RW_TIGHT: FloatArray = FloatArray(256, { (it: Int32) -> Float in
        return kexp(i2d(0 &- (it &* it)) / (2.0 * 18.0 * 18.0)).toFloat()
    })
    static let C_RW_WIDE: FloatArray = FloatArray(256, { (it: Int32) -> Float in
        return kexp(i2d(0 &- (it &* it)) / (2.0 * 26.0 * 26.0)).toFloat()
    })
    static let W1_T: FloatArray = FloatArray([-0.08996, 0.24981, -0.08229, 0.13848, 0.27060, 0.06665, -0.27324, 0.23436, 0.08282, 0.16181, -1.65778, -2.01130, 0.12355, 0.41341, 0.35518, 1.05078, 0.23447, -0.33359, 0.97967, -0.27091, -0.69234, -0.25409, 0.81701, 0.64468, -0.01664, 0.03923, 0.20717, 0.01865, -0.02311, 0.05437, 1.09271, 0.33267, 0.11430, 0.69025, 0.40617, 0.73185, 0.08589, -0.19022, 0.43358, 0.39581, 0.47767, -0.22631, -0.00848, -0.00557, -0.44422, -1.99920, 0.20389, 0.26938, -0.04570, 0.15048, -0.13554, 0.07078, 0.30969, 0.00991, 1.46979, 0.78299, -0.54076, -0.02966, -0.01643, -0.02611, -0.36163, 0.01168, -0.21759, -0.49407, 0.21801, 0.12380, -0.45554, 0.83086, -0.69729, 0.20470, -0.27621, -0.54220, 0.04607, -0.30997, -0.03193, 0.33544, 0.02067, -0.34420, -0.14727, -0.31442, -0.86007, -0.35338, -1.17115, 0.12761, -0.07521, 0.63018, -0.75680, -0.42184, -0.22071, 0.03933, -0.02023, -0.27812, -0.23256, -0.04986, -0.02743, -0.38003, -0.94583, -0.46994, 0.47255, 0.51034, 0.69717, -0.95098, -0.35108, 0.31025, -0.71100, -0.94442, 0.17160, 0.14172, -0.45551, 0.11774, 0.05878, -0.03911, -0.29652, -0.41249, 0.42222, -0.59411, -0.13816, -0.37067, 0.18250, -0.64861, -0.27754, -0.40719, 0.66075, 0.34571, 0.81202, -0.69909, 0.12375, 0.79470, 0.85052, -0.57006, 0.07537, 0.76672, 0.39117, 0.44876, -0.06398, 0.10021, 0.18349, -0.57661, -0.65962, -0.22217, 0.10799, 1.07387, -0.35639, 0.02193, -0.22282, 0.39398, 0.30000, 0.51871, 0.27964, -0.75180, -0.69374, -0.75061, 0.27084, 0.43171, 0.08478, -0.13194, 0.24525, -0.05212, -0.00451, 0.12405, 0.20204, -0.84761, -0.57665, -0.66412, -0.08446, -0.31199, 0.34178, 0.21188, -0.20831, -0.40456, -0.13411, 0.39875, -0.66219, 0.14623, -0.65489, 0.22732, -0.37574, -0.40426, -0.81466, 0.05374, -0.27045, 0.11212, -0.02494, 0.10931, -0.13009, -0.10349, 0.48591, -0.49737, 0.04706, 1.28738, -0.07534, -0.00856, 0.89710, 0.07644, 0.47276, 0.28918, 0.22617, 0.09645, -0.02752, 0.04803, -0.25160, -0.43349, 0.31007, -0.38241, 0.67989, -0.84372, 0.09873, -0.07814, 0.28349, 0.07929, 0.97584, 0.04108, -0.14284, 1.03318, 0.33316, -0.34930, 0.13738, -0.31439, 0.16010, 0.48885, -0.20220, 0.35684, -1.48899, 0.14997, 0.20093, 0.23849, 1.32212, 0.46324, 0.14974, 0.47647, -0.27866, 0.77372, -0.24903, 0.23321, -0.22969, -0.26790, 0.42657, 0.07488, -0.09626, 0.75768, 0.12848, -0.34648, -0.44989, -0.50527, 0.30835, -0.83829, -1.20754, -0.17737, 0.57330, -0.15661, -0.77911, -0.10196, -0.44905, 0.02932, -0.03108, -0.08001, 0.46411, -0.36794, 0.00236, -0.17592, 0.08490, -0.46014, -0.29057, -0.35472, -0.47614, 0.33814, -0.16908, -0.39683, -0.19432, -0.42570, -0.76438, -0.06378, 0.09699, 0.22239, -0.53642, -0.65926, -0.10847, 0.04595, -0.22546, -0.06789, 0.24384, 0.13946, 1.26055, 0.57515, 0.57123, 0.14670, -0.02395, -0.45916])
    static let B1: FloatArray = FloatArray([0.75644, 0.11941, -0.56596, -0.05306, -0.58772, 1.00911, -0.13812, -0.13418, 0.01142, 0.00000, 0.11222, 0.36482, 0.02280, 0.09836, 0.00000, -0.41524, -0.05077, -0.21296, 0.75280, 0.18316, 0.00000, -0.11673, 0.00000, -0.49210])
    static let W2_T: FloatArray = FloatArray([-0.18869, -0.32310, 0.10838, -0.16546, -0.16445, -0.06138, -0.27132, -0.17053, -0.26176, 0.51539, -0.86915, -0.00323, 0.06856, -0.66478, 0.25998, 0.19156, -0.36769, -0.20213, -0.07870, -0.34799, 0.19945, -0.49659, 0.38226, -0.35762, 0.09124, -0.06881, -0.04611, 0.02416, -0.63854, 0.77228, 0.52122, -0.03114, -0.36743, -0.01352, -0.30632, 1.65461, -0.04032, -0.66463, -0.51501, -1.70327, 0.00420, 0.23130, 1.07415, 0.93198, -0.07901, 0.09782, 0.22108, -0.46595, 1.03171, -1.43419, -0.19777, 0.23811, -0.99314, 1.48824, -0.03313, 0.01614, -0.73620, -0.01750, -0.66647, 0.84695, 0.01586, 0.05967, 0.46643, -2.11010, 0.24786, 0.35074, -0.78995, 0.24529, -0.14086, -0.62884, 0.15755, 0.16822, 0.11745, 0.69632, 0.43983, 0.30393, 0.75822, 1.41021, -0.18685, 0.13974, 0.21622, 0.26085, 1.00811, -0.80535, -0.12476, 0.02536, -0.63498, 0.41887, 0.27975, 0.32299, -0.24587, 0.11204, -0.17487, -0.03657, -0.01274, 0.10888, 0.20717, 0.29983, 0.83972, -0.11024, 1.00815, -1.55503, -0.33217, -0.17970, 1.09298, -0.47217, -0.68309, 0.22084, 0.12240, 0.65906, -0.64687, -0.07401, 0.03014, 0.32278, -0.62576, -0.21670, 0.23319, 0.00160, -0.10115, 1.07007, 1.40837, 0.20051, 0.52205, 0.35976, 1.01737, -0.88138, -0.03549, 0.58296, -0.18191, -0.29657, 0.37066, 0.02441, -0.98140, -0.13229, 0.02233, -0.43842, 0.31173, 0.65893, -0.81922, -0.19451, 0.26368, -0.19082, -0.13986, 1.38645, -0.57254, -0.04936, -0.35063, -0.06870, -0.28258, -0.27233, 0.10237, -0.55166, -0.07458, -0.17981, 0.13219, -0.60671, 0.12118, -0.37044, 0.11270, -0.06021, 0.15934, -0.59039, -0.15665, 0.02297, -0.45791, -0.14045, 0.01459, -0.00359, 1.63334, -0.87292, -0.67528, -0.04181, 0.80665, 1.29910, 0.24438, 0.33680, -0.24620, 0.32696, -0.12649, 0.29045, 0.14865, 0.10249, -0.03532, -0.80450, 0.33316, 0.41139, -1.09205, -0.00484, 0.00835, 0.31436, 0.08605, 0.51619, -0.76475, 0.28793, 1.15315, -0.46466, 1.89601, -0.51389, -0.18338, -0.24483, -0.81472, -0.04425, 0.37257, -0.92607, 0.33736, 0.04664, 0.00960, -0.25066, -0.69891, 0.10131, 0.17982, 0.21996, 0.06300, 0.41715, -0.50253, 0.99728, -1.77067, 0.11888, 0.29068, 0.24795, -1.37554, 0.02779, 0.18271, 0.27355, 0.65331, -0.11318, 0.21778, -0.17606, -0.09162, -0.54570, 0.56311, -0.93037, -0.26524, -0.02168, 0.72858, 0.60396, -0.01901, -0.12984, -0.01381, -0.60770, -0.12493, -0.06720, 0.19732, -0.15455, -1.00878, 0.70490, -0.61021, -0.01364, -0.04086, 0.39820, -0.24785, 0.44822, 0.00293, -0.58053, 0.15401, -0.57540, 0.61864, -0.01317, 0.92535, -0.10352, 0.22008, -0.34733, 0.29687, -0.25648, 0.41730, 0.37879, -0.29412, -0.79391, -0.80297, -0.26244, -0.21966, -0.52374, -0.31274, 0.08411, 0.35227, -0.04089, -0.70744, -0.05757, 0.19796, 0.76319, 0.23712, -0.31083, 0.00661, -0.05999, -0.00316, 0.11523, 0.12346, 0.28336, -2.64565, 0.43959, 0.58824, -0.96123, -0.12572, 0.02955, 0.10346, -0.25025, 0.16288, -0.35384, 0.21253, -0.08044, -0.30356, 1.18981, 0.34019, 0.44526, -0.18440, -0.25378, 0.64113, 0.47513, -0.33422, -0.09145, -0.32352, 0.38818, 0.17740, -0.02443, -1.02633, -0.67564, -0.81020, 0.66761, 0.39454, 0.02217, 2.15560, 0.54786, 0.04827, 0.09016, -0.02154, -0.07740, -0.01771, 0.87173, -0.22726, -0.80104, 0.80295, 0.18426, -0.43714, -0.10213, -0.56024, -0.38603, -0.74800, 1.09547, -0.20226, -0.35284, 1.46423, 2.45171, 0.13626, 0.14240, -0.64129, 0.00465, 0.14083, -0.20478, 0.27047, 0.18012, -0.48570, 0.30100, 0.33454, 0.05179, -0.21685, -0.11787, 0.20471, 0.18900, 0.03564, -0.77386, 0.09376, 0.33258, -0.47009, 0.41344, -0.01737, -0.01851, -0.46458, 0.62284, 0.00095, 0.12095, -0.86708, 0.08466, 0.11695, 0.29381, 0.31882, 0.09975, 0.37407, 0.35762, -0.25496, -0.61998, 0.04370, 0.22782, -0.13665, -0.28823])
    static let B2: FloatArray = FloatArray([-0.15633, 0.12831, 0.07210, 0.12400, -0.24323, -0.02787, -0.09756, 0.20187, -0.14016, 0.21326, -0.12716, -0.02755, 0.18000, 0.31241, 0.14812, -0.13271])
    static let W3_T: FloatArray = FloatArray([-0.02211, -0.03445, 0.12566, -0.47024, 0.08507, -0.06252, 0.60686, -0.14189, -0.35042, 0.02831, 0.00365, 0.42982, -0.75692, -0.56417, -0.68763, 0.04231, -0.07729, 1.03639, 0.45406, -0.20799, -1.43816, -0.13993, 0.23608, -0.18754, -0.30199, 0.20966, 0.27150, -0.77317, -0.31782, -2.02100, -0.13510, -0.26034, 0.09638, -0.10116, -0.52948, -0.09816, -0.09973, -1.16863, 0.07828, -1.00108, -1.40068, 0.67593, 0.05927, 0.68399, 0.53779, -1.12274, 0.07660, 0.31403, -0.08713, 0.08942, 0.10491, 0.12010, 0.15227, -0.03198, -0.10091, -0.05603, -0.13571, 0.00217, -0.02966, 0.03476, 0.87620, 0.05171, 0.11791, -0.30594])
    static let B3: FloatArray = FloatArray([-0.13505, -0.00231, -0.13568, 0.15273])
    static func sigmoid(_ x: Float) -> Float {
        let c: Float = x.coerceIn(-16.0, 16.0)
        return d2f(1.0 / (1.0 + kexp((-c).toDouble())))
    }

    static func smoothstep(_ e0: Float, _ e1: Float, _ x: Float) -> Float {
        if e1 <= e0 {
            return (x >= e1 ? 1.0 : 0.0)
        }
        let t: Float = ((x - e0) / (e1 - e0)).coerceIn(0.0, 1.0)
        return t * t * (3.0 - 2.0 * t)
    }

    static func inferTile(_ inp: FloatArray, _ h1: FloatArray, _ h2: FloatArray, _ out: FloatArray, _ outOffset: Int32) {
        for j in Swift.stride(from: Int32(0), to: 24, by: 1) {
            var s: Float = LunaDenoiseAi.B1[j]
            let base: Int32 = j &* 12
            for i in Swift.stride(from: Int32(0), to: 12, by: 1) {
                s += inp[i] * LunaDenoiseAi.W1_T[base &+ i]
            }
            h1[j] = (s > 0.0 ? s : 0.0)
        }
        for j in Swift.stride(from: Int32(0), to: 16, by: 1) {
            var s: Float = LunaDenoiseAi.B2[j]
            let base: Int32 = j &* 24
            for i in Swift.stride(from: Int32(0), to: 24, by: 1) {
                s += h1[i] * LunaDenoiseAi.W2_T[base &+ i]
            }
            h2[j] = (s > 0.0 ? s : 0.0)
        }
        for j in Swift.stride(from: Int32(0), to: 4, by: 1) {
            var s: Float = LunaDenoiseAi.B3[j]
            let base: Int32 = j &* 16
            for i in Swift.stride(from: Int32(0), to: 16, by: 1) {
                s += h2[i] * LunaDenoiseAi.W3_T[base &+ i]
            }
            out[outOffset &+ j] = LunaDenoiseAi.sigmoid(s)
        }
    }

    static func processShadowNoise(_ bmp: Bitmap, _ iso: Int32, _ exposureNs: Int64) -> Bool {
        let w: Int32 = bmp.width
        let h: Int32 = bmp.height
        if w < 64 || h < 64 || !bmp.isMutable {
            return false
        }
        if w.toLong() &* h.toLong() > LunaDenoiseAi.MAX_PIXELS {
            return false
        }
        let yGrid: FloatArray = FloatArray(LunaDenoiseAi.SW &* LunaDenoiseAi.SH)
        let cbGrid: FloatArray = FloatArray(LunaDenoiseAi.SW &* LunaDenoiseAi.SH)
        let crGrid: FloatArray = FloatArray(LunaDenoiseAi.SW &* LunaDenoiseAi.SH)
        let hist: IntArray = IntArray(256)
        let rowBuf: IntArray = IntArray(w)
        var darkCount: Int32 = 0
        for sy in Swift.stride(from: Int32(0), to: LunaDenoiseAi.SH, by: 1) {
            let py: Int32 = l2i((sy.toLong() &* i2l(h &- 1)) / i2l(LunaDenoiseAi.SH &- 1))
            bmp.getPixels(rowBuf, 0, w, 0, py, w, 1)
            let rowOff: Int32 = sy &* LunaDenoiseAi.SW
            for sx in Swift.stride(from: Int32(0), to: LunaDenoiseAi.SW, by: 1) {
                let px: Int32 = l2i((sx.toLong() &* i2l(w &- 1)) / i2l(LunaDenoiseAi.SW &- 1))
                let c: Int32 = rowBuf[px]
                let r: Float = i2f((ushr(c, 16)) & 0xFF)
                let g: Float = i2f((ushr(c, 8)) & 0xFF)
                let b: Float = i2f(c & 0xFF)
                let yf: Float = 0.299 * r + 0.587 * g + 0.114 * b
                let y: Float = yf * (1.0 / 255.0)
                let idx: Int32 = rowOff &+ sx
                yGrid[idx] = y
                cbGrid[idx] = (b - yf) * (1.0 / 255.0)
                crGrid[idx] = (r - yf) * (1.0 / 255.0)
                let bin: Int32 = f2i(y * 255.0 + 0.5).coerceIn(0, 255)
                hist[bin] &+= 1
                if y < 0.24 {
                    darkCount &+= 1
                }
            }
        }
        let totalSamples: Int32 = LunaDenoiseAi.SW &* LunaDenoiseAi.SH
        let darkFrac: Float = darkCount.toFloat() / totalSamples.toFloat()
        var p10: Float = 0.0
        var p50: Float = 0.5
        var p90: Float = 0.9
        var acc: Int32 = 0
        let t10: Int32 = 2764
        let t50: Int32 = 13824
        let t90: Int32 = 24883
        var got10: Bool = false
        var got50: Bool = false
        var got90: Bool = false
        for b in Swift.stride(from: Int32(0), to: 256, by: 1) {
            acc &+= hist[b]
            if !got10 && acc >= t10 {
                p10 = i2f(b) / 255.0
                got10 = true
            }
            if !got50 && acc >= t50 {
                p50 = i2f(b) / 255.0
                got50 = true
            }
            if !got90 && acc >= t90 {
                p90 = i2f(b) / 255.0
                got90 = true
                break
            }
        }
        let safeIso: Double = kmax(iso, 50).toDouble()
        let isoNorm: Float = d2f((kln(safeIso / 50.0) / kln(Double(2.0))) / 6.0).coerceIn(0.0, 1.0)
        let expMs: Double = (exposureNs > 0 ? (l2d(exposureNs) / 1000000.0).coerceAtLeast(0.5) : 16.0)
        let expNorm: Float = d2f((kln(expMs / 0.5) / kln(Double(2.0))) / 9.0).coerceIn(0.0, 1.0)
        let rawOut: FloatArray = FloatArray(LunaDenoiseAi.GW &* LunaDenoiseAi.GH &* 4)
        let inp: FloatArray = FloatArray(12)
        let h1: FloatArray = FloatArray(24)
        let h2: FloatArray = FloatArray(16)
        let p90Safe: Float = kmax(p90, 0.28)
        for ty in Swift.stride(from: Int32(0), to: LunaDenoiseAi.GH, by: 1) {
            let y0: Int32 = ty &* LunaDenoiseAi.SAMPLE_PER_TILE
            let y1: Int32 = y0 &+ LunaDenoiseAi.SAMPLE_PER_TILE
            for tx in Swift.stride(from: Int32(0), to: LunaDenoiseAi.GW, by: 1) {
                let x0: Int32 = tx &* LunaDenoiseAi.SAMPLE_PER_TILE
                let x1: Int32 = x0 &+ LunaDenoiseAi.SAMPLE_PER_TILE
                var sumY: Float = 0.0
                var sumNoiseY: Float = 0.0
                var sumNoiseC: Float = 0.0
                var sumTex: Float = 0.0
                var jxx: Float = 0.0
                var jyy: Float = 0.0
                var jxy: Float = 0.0
                var cnt: Int32 = 0
                var intCnt: Int32 = 0
                for sy in Swift.stride(from: y0, to: y1, by: 1) {
                    let row: Int32 = sy &* LunaDenoiseAi.SW
                    let interiorY: Bool = sy > 0 && sy < LunaDenoiseAi.SH &- 1
                    for sx in Swift.stride(from: x0, to: x1, by: 1) {
                        let idx: Int32 = row &+ sx
                        let yc: Float = yGrid[idx]
                        sumY += yc
                        cnt &+= 1
                        if interiorY && sx > 0 && sx < LunaDenoiseAi.SW &- 1 {
                            let yl: Float = yGrid[idx &- 1]
                            let yr: Float = yGrid[idx &+ 1]
                            let yu: Float = yGrid[idx &- LunaDenoiseAi.SW]
                            let yd: Float = yGrid[idx &+ LunaDenoiseAi.SW]
                            let gx: Float = yr - yl
                            let gy: Float = yd - yu
                            let agx: Float = kabs(gx)
                            let agy: Float = kabs(gy)
                            let lapY: Float = kabs(yc - 0.25 * (yl + yr + yu + yd))
                            let nY: Float = kmax(0.0, lapY - 0.34 * (agx + agy))
                            sumNoiseY += nY
                            sumTex += (agx + agy)
                            jxx += gx * gx
                            jyy += gy * gy
                            jxy += gx * gy
                            let cbc: Float = cbGrid[idx]
                            let crc: Float = crGrid[idx]
                            let t1: Float = cbGrid[idx &- 1] + cbGrid[idx &+ 1] + cbGrid[idx &- LunaDenoiseAi.SW]
                            let t2: Float = cbc - 0.25 * (t1 + cbGrid[idx &+ LunaDenoiseAi.SW])
                            let lapCb: Float = kabs(t2)
                            let t3: Float = crGrid[idx &- 1] + crGrid[idx &+ 1] + crGrid[idx &- LunaDenoiseAi.SW]
                            let t4: Float = crc - 0.25 * (t3 + crGrid[idx &+ LunaDenoiseAi.SW])
                            let lapCr: Float = kabs(t4)
                            let t5: Float = kabs(cbGrid[idx &+ 1] - cbGrid[idx &- 1]) + kabs(cbGrid[idx &+ LunaDenoiseAi.SW] - cbGrid[idx &- LunaDenoiseAi.SW])
                            let t6: Float = t5 + kabs(crGrid[idx &+ 1] - crGrid[idx &- 1])
                            let t7: Float = t6 + kabs(crGrid[idx &+ LunaDenoiseAi.SW] - crGrid[idx &- LunaDenoiseAi.SW])
                            let cEdge: Float = 0.28 * (t7)
                            sumNoiseC += kmax(0.0, (lapCb + lapCr) - cEdge)
                            intCnt &+= 1
                        }
                    }
                }
                let localLuma: Float = (cnt > 0 ? sumY / i2f(cnt) : 0.0)
                let relLuma: Float = (localLuma / p90Safe).coerceIn(0.0, 1.0)
                let invInt: Float = (intCnt > 0 ? 1.0 / i2f(intCnt) : 0.0)
                let localNoiseMad: Float = (sumNoiseY * invInt * 14.5).coerceIn(0.0, 1.0)
                let localChromaNoise: Float = (sumNoiseC * invInt * 13.0).coerceIn(0.0, 1.0)
                let localTex: Float = (sumTex * invInt * 3.4).coerceIn(0.0, 1.0)
                let jTrace: Float = jxx + jyy
                let coh: Float
                if jTrace > 1e-6 {
                    let diff: Float = jxx - jyy
                    coh = (ksqrt(f2d(diff * diff + 4.0 * jxy * jxy)).toFloat() / jTrace).coerceIn(0.0, 1.0)
                } else {
                    coh = 0.0
                }
                inp[0] = isoNorm
                inp[1] = expNorm
                inp[2] = p10
                inp[3] = p50
                inp[4] = p90
                inp[5] = darkFrac
                inp[6] = localLuma
                inp[7] = relLuma
                inp[8] = localNoiseMad
                inp[9] = localChromaNoise
                inp[10] = coh
                inp[11] = localTex
                LunaDenoiseAi.inferTile(inp, h1, h2, rawOut, (ty &* LunaDenoiseAi.GW &+ tx) &* 4)
            }
        }
        let lumaMap: FloatArray = FloatArray(LunaDenoiseAi.GW &* LunaDenoiseAi.GH)
        let chromaMap: FloatArray = FloatArray(LunaDenoiseAi.GW &* LunaDenoiseAi.GH)
        let detailMap: FloatArray = FloatArray(LunaDenoiseAi.GW &* LunaDenoiseAi.GH)
        let edgeMap: FloatArray = FloatArray(LunaDenoiseAi.GW &* LunaDenoiseAi.GH)
        var maxLuma: Float = 0.0
        var maxChroma: Float = 0.0
        var maxDetail: Float = 0.0
        for ty in Swift.stride(from: Int32(0), to: LunaDenoiseAi.GH, by: 1) {
            for tx in Swift.stride(from: Int32(0), to: LunaDenoiseAi.GW, by: 1) {
                var wSum: Float = 0.0
                var sL: Float = 0.0
                var sC: Float = 0.0
                var sD: Float = 0.0
                var sE: Float = 0.0
                for dy in Swift.stride(from: Int32(-1), through: 1, by: 1) {
                    let ny: Int32 = (ty &+ dy).coerceIn(0, LunaDenoiseAi.GH &- 1)
                    let wy: Float = (dy == 0 ? 2.0 : 1.0)
                    for dx in Swift.stride(from: Int32(-1), through: 1, by: 1) {
                        let nx: Int32 = (tx &+ dx).coerceIn(0, LunaDenoiseAi.GW &- 1)
                        let wt: Float = wy * (dx == 0 ? 2.0 : 1.0)
                        let off: Int32 = (ny &* LunaDenoiseAi.GW &+ nx) &* 4
                        sL += rawOut[off] * wt
                        sC += rawOut[off &+ 1] * wt
                        sD += rawOut[off &+ 2] * wt
                        sE += rawOut[off &+ 3] * wt
                        wSum += wt
                    }
                }
                let invW: Float = 1.0 / wSum
                let idx: Int32 = ty &* LunaDenoiseAi.GW &+ tx
                let lv: Float = sL * invW
                let cv: Float = sC * invW
                let dv: Float = sD * invW
                lumaMap[idx] = lv
                chromaMap[idx] = cv
                detailMap[idx] = dv
                edgeMap[idx] = sE * invW
                if lv > maxLuma {
                    maxLuma = lv
                }
                if cv > maxChroma {
                    maxChroma = cv
                }
                if dv > maxDetail {
                    maxDetail = dv
                }
            }
        }
        if maxLuma < 0.04 && maxChroma < 0.08 && maxDetail < 0.08 {
            return false
        }
        let lumaCeil: Float = kmin(0.42, kmax(0.24, p90 * 0.62))
        let lumaFloor: Float = lumaCeil * 0.50
        let chromaCeil: Float = kmin(0.68, kmax(0.40, p90 * 0.85))
        let chromaFloor: Float = chromaCeil * 0.54
        let useWideChroma: Bool = iso >= 500
        let rwTab: FloatArray = (useWideChroma ? LunaDenoiseAi.C_RW_WIDE : LunaDenoiseAi.C_RW_TIGHT)
        let gxScale: Float = i2f(LunaDenoiseAi.GW &- 1) / kmax(1, w &- 1).toFloat()
        let gyScale: Float = i2f(LunaDenoiseAi.GH &- 1) / kmax(1, h &- 1).toFloat()
        var anyProcessed: Bool = false
        var stripY: Int32 = 0
        var srcBuf: IntArray = IntArray(0)
        var dstBuf: IntArray = IntArray(0)
        var yPlane: FloatArray = FloatArray(0)
        var yiPlane: IntArray = IntArray(0)
        var cbPlane: FloatArray = FloatArray(0)
        var crPlane: FloatArray = FloatArray(0)
        var tCbPlane: FloatArray = FloatArray(0)
        var tCrPlane: FloatArray = FloatArray(0)
        while stripY < h {
            let stripH: Int32 = kmin(LunaDenoiseAi.STRIP_H, h &- stripY)
            let tyStart: Int32 = (f2i(i2f(stripY) * gyScale) &- 1).coerceIn(0, LunaDenoiseAi.GH &- 1)
            let tyEnd: Int32 = (f2i(i2f(stripY &+ stripH &- 1) * gyScale) &+ 1).coerceIn(0, LunaDenoiseAi.GH &- 1)
            var stripActive: Bool = false
            outer: for ty in Swift.stride(from: tyStart, through: tyEnd, by: 1) {
                let rowOff: Int32 = ty &* LunaDenoiseAi.GW
                for tx in Swift.stride(from: Int32(0), to: LunaDenoiseAi.GW, by: 1) {
                    if lumaMap[rowOff &+ tx] >= 0.02 || chromaMap[rowOff &+ tx] >= 0.06 || detailMap[rowOff &+ tx] >= 0.08 {
                        stripActive = true
                        break outer
                    }
                }
            }
            if !stripActive {
                stripY &+= stripH
                continue
            }
            anyProcessed = true
            let readTop: Int32 = kmax(0, stripY &- 3)
            let readBot: Int32 = kmin(h &- 1, stripY &+ stripH &+ 2)
            let readH: Int32 = readBot &- readTop &+ 1
            let needSrc: Int32 = w &* readH
            if srcBuf.size < needSrc {
                srcBuf = IntArray(needSrc)
                yPlane = FloatArray(needSrc)
                yiPlane = IntArray(needSrc)
                cbPlane = FloatArray(needSrc)
                crPlane = FloatArray(needSrc)
                tCbPlane = FloatArray(needSrc)
                tCrPlane = FloatArray(needSrc)
            }
            let needDst: Int32 = w &* stripH
            if dstBuf.size < needDst {
                dstBuf = IntArray(needDst)
            }
            bmp.getPixels(srcBuf, 0, w, 0, readTop, w, readH)
            let curStripY: Int32 = stripY
            let curReadTop: Int32 = readTop
            let curReadH: Int32 = readH
            let src: IntArray = srcBuf
            let dst: IntArray = dstBuf
            let yP: FloatArray = yPlane
            let yiP: IntArray = yiPlane
            let cbP: FloatArray = cbPlane
            let crP: FloatArray = crPlane
            let tCb: FloatArray = tCbPlane
            let tCr: FloatArray = tCrPlane
            DspPool.parallelRange(count: curReadH, body: { (r0: Int32, r1: Int32, _: Int32) -> Void in
                for r in Swift.stride(from: r0, to: r1, by: 1) {
                    let ro: Int32 = r &* w
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let c: Int32 = src[ro &+ x]
                        let rv: Float = i2f((ushr(c, 16)) & 0xFF)
                        let gv: Float = i2f((ushr(c, 8)) & 0xFF)
                        let bv: Float = i2f(c & 0xFF)
                        let yv: Float = 0.299 * rv + 0.587 * gv + 0.114 * bv
                        yP[ro &+ x] = yv
                        yiP[ro &+ x] = f2i(yv + 0.5).coerceIn(0, 255)
                        cbP[ro &+ x] = bv - yv
                        crP[ro &+ x] = rv - yv
                    }
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let gc: Int32 = yiP[ro &+ x]
                        if gc >= f2i(chromaCeil * 255.0 + 2.0) {
                            tCb[ro &+ x] = cbP[ro &+ x]
                            tCr[ro &+ x] = crP[ro &+ x]
                            continue
                        }
                        var sb: Float = 0.0
                        var sr: Float = 0.0
                        var sw: Float = 0.0
                        for d in Swift.stride(from: Int32(-3), through: 3, by: 1) {
                            let xx: Int32 = (x &+ d).coerceIn(0, w &- 1)
                            let wg: Float = LunaDenoiseAi.C_SP7[d &+ 3] * rwTab[kabs(yiP[ro &+ xx] &- gc)]
                            sb += cbP[ro &+ xx] * wg
                            sr += crP[ro &+ xx] * wg
                            sw += wg
                        }
                        let inv: Float = 1.0 / sw
                        tCb[ro &+ x] = sb * inv
                        tCr[ro &+ x] = sr * inv
                    }
                }
            })
            DspPool.parallelRange(count: stripH, body: { (ly0: Int32, ly1: Int32, _: Int32) -> Void in
                for localY in Swift.stride(from: ly0, to: ly1, by: 1) {
                    let imgY: Int32 = curStripY &+ localY
                    let sy: Int32 = imgY &- curReadTop
                    let syPrev: Int32 = (sy > 0 ? sy &- 1 : 0)
                    let syNext: Int32 = (sy &+ 1 < curReadH ? sy &+ 1 : curReadH &- 1)
                    let rowCur: Int32 = sy &* w
                    let rowUp: Int32 = syPrev &* w
                    let rowDn: Int32 = syNext &* w
                    let dstRow: Int32 = localY &* w
                    let fy: Float = i2f(imgY) * gyScale
                    let ty0: Int32 = fy.toInt().coerceIn(0, LunaDenoiseAi.GH &- 1)
                    let ty1: Int32 = kmin(ty0 &+ 1, LunaDenoiseAi.GH &- 1)
                    let wy1: Float = fy - i2f(ty0)
                    let wy0: Float = 1.0 - wy1
                    let tRow0: Int32 = ty0 &* LunaDenoiseAi.GW
                    let tRow1: Int32 = ty1 &* LunaDenoiseAi.GW
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let c0: Int32 = src[rowCur &+ x]
                        let y0: Float = yP[rowCur &+ x]
                        let y0Norm: Float = y0 * (1.0 / 255.0)
                        if y0Norm >= chromaCeil {
                            dst[dstRow &+ x] = c0
                            continue
                        }
                        let cGate: Float = 1.0 - LunaDenoiseAi.smoothstep(chromaFloor, chromaCeil, y0Norm)
                        let lGate: Float = 1.0 - LunaDenoiseAi.smoothstep(lumaFloor, lumaCeil, y0Norm)
                        if cGate <= 0.02 && lGate <= 0.02 {
                            dst[dstRow &+ x] = c0
                            continue
                        }
                        let fx: Float = i2f(x) * gxScale
                        let tx0: Int32 = fx.toInt().coerceIn(0, LunaDenoiseAi.GW &- 1)
                        let tx1: Int32 = kmin(tx0 &+ 1, LunaDenoiseAi.GW &- 1)
                        let wx1: Float = fx - i2f(tx0)
                        let wx0: Float = 1.0 - wx1
                        let i00: Int32 = tRow0 &+ tx0
                        let i10: Int32 = tRow0 &+ tx1
                        let i01: Int32 = tRow1 &+ tx0
                        let i11: Int32 = tRow1 &+ tx1
                        let w00: Float = wx0 * wy0
                        let w10: Float = wx1 * wy0
                        let w01: Float = wx0 * wy1
                        let w11: Float = wx1 * wy1
                        let t8: Float = lumaMap[i00] * w00 + lumaMap[i10] * w10 + lumaMap[i01] * w01
                        let lStr: Float = (t8 + lumaMap[i11] * w11) * lGate
                        let t9: Float = chromaMap[i00] * w00 + chromaMap[i10] * w10 + chromaMap[i01] * w01
                        let cStr: Float = (t9 + chromaMap[i11] * w11) * cGate
                        let t10: Float = detailMap[i00] * w00 + detailMap[i10] * w10 + detailMap[i01] * w01
                        let dStr: Float = (t10 + detailMap[i11] * w11) * lGate
                        if lStr < 0.01 && cStr < 0.03 && dStr < 0.04 {
                            dst[dstRow &+ x] = c0
                            continue
                        }
                        let eTight: Float = edgeMap[i00] * w00 + edgeMap[i10] * w10 + edgeMap[i01] * w01 + edgeMap[i11] * w11
                        let xm: Int32 = (x > 0 ? x &- 1 : 0)
                        let xp: Int32 = (x &+ 1 < w ? x &+ 1 : w &- 1)
                        let cb0: Float = cbP[rowCur &+ x]
                        let cr0: Float = crP[rowCur &+ x]
                        let cbFinal: Float
                        let crFinal: Float
                        if cStr > 0.03 {
                            let gc: Int32 = yiP[rowCur &+ x]
                            var sb: Float = 0.0
                            var sr: Float = 0.0
                            var sw: Float = 0.0
                            for d in Swift.stride(from: Int32(-3), through: 3, by: 1) {
                                let rr: Int32 = (sy &+ d).coerceIn(0, curReadH &- 1)
                                let idx: Int32 = rr &* w &+ x
                                let wg: Float = LunaDenoiseAi.C_SP7[d &+ 3] * rwTab[kabs(yiP[idx] &- gc)]
                                sb += tCb[idx] * wg
                                sr += tCr[idx] * wg
                                sw += wg
                            }
                            let cBlend: Float = (cStr * 0.99).coerceIn(0.0, 0.99)
                            cbFinal = cb0 + (sb / sw - cb0) * cBlend
                            crFinal = cr0 + (sr / sw - cr0) * cBlend
                        } else {
                            cbFinal = cb0
                            crFinal = cr0
                        }
                        var yFinal: Float = y0
                        if lStr >= 0.01 || dStr >= 0.04 {
                            let yUL: Float = yP[rowUp &+ xm]
                            let yUC: Float = yP[rowUp &+ x]
                            let yUR: Float = yP[rowUp &+ xp]
                            let yML: Float = yP[rowCur &+ xm]
                            let yMR: Float = yP[rowCur &+ xp]
                            let yDL: Float = yP[rowDn &+ xm]
                            let yDC: Float = yP[rowDn &+ x]
                            let yDR: Float = yP[rowDn &+ xp]
                            var minY: Float = kmin(kmin(yUL, yUC), kmin(yUR, yML))
                            minY = kmin(minY, kmin(kmin(yMR, yDL), kmin(yDC, yDR)))
                            var maxY: Float = kmax(kmax(yUL, yUC), kmax(yUR, yML))
                            maxY = kmax(maxY, kmax(kmax(yMR, yDL), kmax(yDC, yDR)))
                            var yBase: Float = y0
                            let spikeThr: Float = 9.5 + 0.07 * y0
                            if y0 > maxY + spikeThr {
                                yBase = maxY + 1.5
                            } else if y0 < minY - spikeThr - 2.0 {
                                yBase = minY - 1.5
                            }
                            let sigmaY: Float = (2.2 + 3.8 * lStr) * (1.05 - 0.50 * eTight)
                            let inv2SigY2: Float = 1.0 / (2.0 * sigmaY * sigmaY + 1e-4)
                            var sumWY: Float = 3.2
                            var accY: Float = yBase * 3.2
                            func addNb(_ ny: Float, _ sw: Float) {
                                let dy: Float = ny - yBase
                                let wy: Float = sw / (1.0 + dy * dy * inv2SigY2)
                                sumWY += wy
                                accY += ny * wy
                            }
                            addNb(yUL, 0.707)
                            addNb(yUC, 1.0)
                            addNb(yUR, 0.707)
                            addNb(yML, 1.0)
                            addNb(yMR, 1.0)
                            addNb(yDL, 0.707)
                            addNb(yDC, 1.0)
                            addNb(yDR, 0.707)
                            let yDen: Float = accY / sumWY
                            yFinal = yBase + (yDen - yBase) * (lStr * 0.28)
                            if dStr >= 0.04 {
                                let gx: Float = (yUR + 2.0 * yMR + yDR) - (yUL + 2.0 * yML + yDL)
                                let gy: Float = (yDL + 2.0 * yDC + yDR) - (yUL + 2.0 * yUC + yUR)
                                let gMag: Float = ksqrt(f2d(gx * gx + gy * gy)).toFloat() * 0.25
                                let lap: Float = yBase - 0.25 * (yML + yMR + yUC + yDC)
                                let coh: Float = (gMag / (gMag + kabs(lap) * 1.8 + 2.4)) * LunaDenoiseAi.smoothstep(2.0, 10.5, gMag)
                                let detail: Float = (yBase - yDen) * (0.72 * dStr * coh)
                                let loClamp: Float = kmin(minY, yBase) - 1.8
                                let hiClamp: Float = kmax(maxY, yBase) + 1.8
                                yFinal = (yFinal + detail).coerceIn(loClamp, hiClamp)
                            }
                        }
                        yFinal = yFinal.coerceIn(0.0, 255.0)
                        let outR: Int32 = f2i(yFinal + crFinal + 0.5).coerceIn(0, 255)
                        let outB: Int32 = f2i(yFinal + cbFinal + 0.5).coerceIn(0, 255)
                        let outG: Int32 = f2i(yFinal - 0.5093 * crFinal - 0.1942 * cbFinal + 0.5).coerceIn(0, 255)
                        dst[dstRow &+ x] = ((c0 & -0x1000000) | (outR &<< 16) | (outG &<< 8) | outB)
                    }
                }
            })
            bmp.setPixels(dstBuf, 0, w, 0, stripY, w, stripH)
            stripY &+= stripH
        }
        return anyProcessed
    }

}

