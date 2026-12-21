// 由参考项目 Filters.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

struct XpanFilter: Equatable {
    var name: String
    var contrast: Float
    var lift: Float
    var sat: Float
    var r: Float
    var g: Float
    var b: Float
    var mono: Bool
    var temp: Float
    var tint: Float
    var sharp: Float
    var shR: Float
    var shG: Float
    var shB: Float
    var hiR: Float
    var hiG: Float
    var hiB: Float
    var palette: PaletteSel?
    var halo: Float
    var haloR: Float
    var haloG: Float
    var haloB: Float
    var grain: Float
    var lutId: String?
    var lutAmt: Float
    var aiMode: Int32
    var aiAmt: Float
    init(name: String, contrast: Float = 1.0, lift: Float = 0.0, sat: Float = 1.0, r: Float = 1.0, g: Float = 1.0, b: Float = 1.0, mono: Bool = false, temp: Float = 0.0, tint: Float = 0.0, sharp: Float = 0.0, shR: Float = 0.0, shG: Float = 0.0, shB: Float = 0.0, hiR: Float = 0.0, hiG: Float = 0.0, hiB: Float = 0.0, palette: PaletteSel? = nil, halo: Float = 0.0, haloR: Float = 1.0, haloG: Float = 0.30, haloB: Float = 0.12, grain: Float = 0.0, lutId: String? = nil, lutAmt: Float = 1.0, aiMode: Int32 = 0, aiAmt: Float = 1.0) {
        self.name = name
        self.contrast = contrast
        self.lift = lift
        self.sat = sat
        self.r = r
        self.g = g
        self.b = b
        self.mono = mono
        self.temp = temp
        self.tint = tint
        self.sharp = sharp
        self.shR = shR
        self.shG = shG
        self.shB = shB
        self.hiR = hiR
        self.hiG = hiG
        self.hiB = hiB
        self.palette = palette
        self.halo = halo
        self.haloR = haloR
        self.haloG = haloG
        self.haloB = haloB
        self.grain = grain
        self.lutId = lutId
        self.lutAmt = lutAmt
        self.aiMode = aiMode
        self.aiAmt = aiAmt
    }
    func copy(name: String? = nil, contrast: Float? = nil, lift: Float? = nil, sat: Float? = nil, r: Float? = nil, g: Float? = nil, b: Float? = nil, mono: Bool? = nil, temp: Float? = nil, tint: Float? = nil, sharp: Float? = nil, shR: Float? = nil, shG: Float? = nil, shB: Float? = nil, hiR: Float? = nil, hiG: Float? = nil, hiB: Float? = nil, palette: PaletteSel?? = nil, halo: Float? = nil, haloR: Float? = nil, haloG: Float? = nil, haloB: Float? = nil, grain: Float? = nil, lutId: String?? = nil, lutAmt: Float? = nil, aiMode: Int32? = nil, aiAmt: Float? = nil) -> XpanFilter {
        XpanFilter(name: name ?? self.name, contrast: contrast ?? self.contrast, lift: lift ?? self.lift, sat: sat ?? self.sat, r: r ?? self.r, g: g ?? self.g, b: b ?? self.b, mono: mono ?? self.mono, temp: temp ?? self.temp, tint: tint ?? self.tint, sharp: sharp ?? self.sharp, shR: shR ?? self.shR, shG: shG ?? self.shG, shB: shB ?? self.shB, hiR: hiR ?? self.hiR, hiG: hiG ?? self.hiG, hiB: hiB ?? self.hiB, palette: palette ?? self.palette, halo: halo ?? self.halo, haloR: haloR ?? self.haloR, haloG: haloG ?? self.haloG, haloB: haloB ?? self.haloB, grain: grain ?? self.grain, lutId: lutId ?? self.lutId, lutAmt: lutAmt ?? self.lutAmt, aiMode: aiMode ?? self.aiMode, aiAmt: aiAmt ?? self.aiAmt)
    }
    var er: Float {
        return self.r * (1.0 + 0.14 * self.temp) * (1.0 + 0.05 * self.tint)
    }
    var eg: Float {
        return self.g * (1.0 - 0.10 * self.tint)
    }
    var eb: Float {
        return self.b * (1.0 - 0.14 * self.temp) * (1.0 + 0.05 * self.tint)
    }
    var sCurveA: Float {
        return ((self.contrast - 1.0) * 2.5).coerceIn(-1.0, 1.0)
    }
    var isIdentity: Bool {
        return self.baseIdentity && (self.palette?.isNeutral ?? true) && self.lutId == nil && self.aiMode == 0
    }
    var isPureAi: Bool {
        return self.aiMode != 0 && self.baseIdentity && (self.palette?.isNeutral ?? true)
    }
    var baseNeutral: Bool {
        return self.contrast == 1.0 && self.lift == 0.0 && self.sat == 1.0 && self.r == 1.0 && self.g == 1.0 && self.b == 1.0 && !self.mono && self.temp == 0.0 && self.tint == 0.0 && !self.hasSplit
    }
    var baseIdentity: Bool {
        return self.lutId == nil && self.baseNeutral
    }
    var hasSplit: Bool {
        return self.shR != 0.0 || self.shG != 0.0 || self.shB != 0.0 || self.hiR != 0.0 || self.hiG != 0.0 || self.hiB != 0.0
    }
    func adjusted(_ a: Adjust) -> XpanFilter {
        if a.isZero {
            return self
        } else {
            return self.copy(contrast: (self.contrast * (1.0 + i2f(a.contrast) / 100.0 * 0.35)).coerceIn(0.6, 1.5), sat: (self.sat * (1.0 + i2f(a.sat) / 100.0 * 0.6)).coerceIn(0.0, 2.0), temp: (self.temp + i2f(a.temp) / 100.0).coerceIn(-1.5, 1.5), tint: (self.tint + i2f(a.tint) / 100.0).coerceIn(-1.5, 1.5), sharp: (self.sharp + i2f(a.sharp) / 100.0).coerceIn(0.0, 1.0))
        }
    }
    func scaled(_ k: Float) -> XpanFilter {
        if k > 0.999 && k < 1.001 {
            return self
        }
        let t: Float = k.coerceIn(0.0, 2.0)
        if self.lutId != nil {
            return self.copy(lutAmt: t.coerceIn(0.0, 1.0))
        }
        if self.aiMode != 0 {
            return self.copy(aiAmt: t.coerceIn(0.0, 1.5))
        }
        func mix(_ v: Float) -> Float {
            return 1.0 + (v - 1.0) * t
        }
        let keepMono: Bool = self.mono && t >= 0.999
        return self.copy(contrast: mix(self.contrast).coerceIn(0.6, 1.6), lift: (self.lift * t).coerceIn(0.0, 0.09), sat: (self.mono ? (keepMono ? 1.0 : 1.0 - t) : mix(self.sat).coerceIn(0.0, 2.0)), r: mix(self.r).coerceIn(0.7, 1.3), g: mix(self.g).coerceIn(0.7, 1.3), b: mix(self.b).coerceIn(0.7, 1.3), mono: keepMono, temp: (self.temp * t).coerceIn(-1.5, 1.5), tint: (self.tint * t).coerceIn(-1.5, 1.5), sharp: (self.sharp * t).coerceIn(0.0, 1.0), shR: (self.shR * t).coerceIn(-40.0, 40.0), shG: (self.shG * t).coerceIn(-40.0, 40.0), shB: (self.shB * t).coerceIn(-40.0, 40.0), hiR: (self.hiR * t).coerceIn(-40.0, 40.0), hiG: (self.hiG * t).coerceIn(-40.0, 40.0), hiB: (self.hiB * t).coerceIn(-40.0, 40.0))
    }
    func withPalette(_ p: PaletteSel) -> XpanFilter {
        return (p.isNeutral ? self : self.copy(palette: p))
    }
    func lut(_ gain: Float) -> IntArray {
        let a: Float = self.sCurveA
        return IntArray(256, { (i: Int32) -> Int32 in
            var x: Float = (i2f(i) / 255.0 * gain).coerceIn(0.0, 1.0)
            let s: Float = x * x * (3.0 - 2.0 * x)
            let hiKeep: Float
            if a > 0.0 && x > 0.72 {
                let u: Float = ((x - 0.72) / 0.28).coerceIn(0.0, 1.0)
                hiKeep = 1.0 - 0.55 * u * u
            } else {
                hiKeep = 1.0
            }
            x = x + (s - x) * (a * hiKeep)
            x = self.lift + x * (1.0 - self.lift)
            return f2i(x * 255.0 + 0.5).coerceIn(0, 255)
        })
    }
    func processor() -> (IntArray, Int32, Int32) -> Void {
        let pal: ((IntArray, Int32, Int32) -> Void)? = self.palette?.processor()
        let lut: Lut3D? = self.lutId.flatMap({ (it: String) -> Lut3D? in
            return LutStore.get(it)
        })
        if self.lutId != nil {
            let amt: Float = self.lutAmt.coerceIn(0.0, 1.0)
            if lut == nil {
                return (pal ?? { (_: IntArray, _: Int32, _: Int32) -> Void in
                })
            }
            let adj: ((IntArray, Int32, Int32) -> Void)? = (self.baseNeutral ? nil : self.baseProcessor())
            let fn: (IntArray, Int32, Int32) -> Void = { (buf: IntArray, from: Int32, to: Int32) -> Void in
                lut!.apply(buf, from, to, amt)
                if adj != nil {
                    adj!(buf, from, to)
                }
                if pal != nil {
                    pal!(buf, from, to)
                }
            }
            return fn
        }
        if self.baseIdentity {
            return (pal ?? { (_: IntArray, _: Int32, _: Int32) -> Void in
            })
        }
        let base: (IntArray, Int32, Int32) -> Void = self.baseProcessor()
        if pal == nil {
            return base
        }
        return { (buf: IntArray, from: Int32, to: Int32) -> Void in
            base(buf, from, to)
            pal!(buf, from, to)
        }
    }
    func baseProcessor() -> (IntArray, Int32, Int32) -> Void {
        let lr: IntArray = self.lut(self.er)
        let lg: IntArray = self.lut(self.eg)
        let lb: IntArray = self.lut(self.eb)
        let satQ: Int32 = f2i(self.sat * 256.0)
        let mono: Bool = self.mono
        let split: Bool = self.hasSplit
        let sr: Int32 = mathRound(self.shR)
        let sg: Int32 = mathRound(self.shG)
        let sb: Int32 = mathRound(self.shB)
        let hr: Int32 = mathRound(self.hiR)
        let hg: Int32 = mathRound(self.hiG)
        let hb: Int32 = mathRound(self.hiB)
        if !mono && !split && satQ == 256 {
            return { (buf: IntArray, from: Int32, to: Int32) -> Void in
                for i in Swift.stride(from: from, to: to, by: 1) {
                    let p: Int32 = buf[i]
                    let rr: Int32 = lr[((p &>> 16) & 255)]
                    let gg: Int32 = lg[((p &>> 8) & 255)]
                    let bb: Int32 = lb[(p & 255)]
                    buf[i] = ((p & -16777216) | (rr &<< 16) | (gg &<< 8) | bb)
                }
            }
        }
        if !mono && !split {
            return { (buf: IntArray, from: Int32, to: Int32) -> Void in
                for i in Swift.stride(from: from, to: to, by: 1) {
                    let p: Int32 = buf[i]
                    var rr: Int32 = lr[((p &>> 16) & 255)]
                    var gg: Int32 = lg[((p &>> 8) & 255)]
                    var bb: Int32 = lb[(p & 255)]
                    let l: Int32 = ((rr &* 54 &+ gg &* 183 &+ bb &* 19) &>> 8)
                    rr = (l &+ (((rr &- l) &* satQ) &>> 8)).coerceIn(0, 255)
                    gg = (l &+ (((gg &- l) &* satQ) &>> 8)).coerceIn(0, 255)
                    bb = (l &+ (((bb &- l) &* satQ) &>> 8)).coerceIn(0, 255)
                    buf[i] = ((p & -16777216) | (rr &<< 16) | (gg &<< 8) | bb)
                }
            }
        }
        return { (buf: IntArray, from: Int32, to: Int32) -> Void in
            for i in Swift.stride(from: from, to: to, by: 1) {
                let p: Int32 = buf[i]
                var rr: Int32 = lr[((p &>> 16) & 255)]
                var gg: Int32 = lg[((p &>> 8) & 255)]
                var bb: Int32 = lb[(p & 255)]
                let l: Int32 = ((rr &* 54 &+ gg &* 183 &+ bb &* 19) &>> 8)
                if mono {
                    rr = l
                    gg = l
                    bb = l
                } else if satQ != 256 {
                    rr = (l &+ (((rr &- l) &* satQ) &>> 8)).coerceIn(0, 255)
                    gg = (l &+ (((gg &- l) &* satQ) &>> 8)).coerceIn(0, 255)
                    bb = (l &+ (((bb &- l) &* satQ) &>> 8)).coerceIn(0, 255)
                }
                if split {
                    let ws: Int32 = (((255 &- l) &* (255 &- l)) &>> 8)
                    let wh: Int32 = ((l &* l) &>> 8)
                    rr = (rr &+ ((ws &* sr &+ wh &* hr) &>> 8)).coerceIn(0, 255)
                    gg = (gg &+ ((ws &* sg &+ wh &* hg) &>> 8)).coerceIn(0, 255)
                    bb = (bb &+ ((ws &* sb &+ wh &* hb) &>> 8)).coerceIn(0, 255)
                }
                buf[i] = ((p & -16777216) | (rr &<< 16) | (gg &<< 8) | bb)
            }
        }
    }
    func finalOverlayProcessor(evStops: Float = 0.0, paletteFallback: PaletteSel? = nil, isRaw: Bool = false) -> ((IntArray, Int32, Int32) -> Void)? {
        let pal: PaletteSel? = ((self.palette.flatMap({ (it: PaletteSel) -> PaletteSel? in !it.isNeutral ? it : nil })) ?? paletteFallback.flatMap({ (it: PaletteSel) -> PaletteSel? in !it.isNeutral ? it : nil }))
        let evC: Float = evStops.coerceIn(-3.0, 3.0)
        let rawEvGamma: Float = (isRaw && kabs(evC) >= 0.12 ? Float(2.0).pow(-0.18 * evC.coerceIn(-2.0, 2.0)) : 1.0)
        if self.lutId == nil && self.baseNeutral && pal == nil && rawEvGamma == 1.0 {
            return nil
        }
        let palTone: Float = i2f(pal?.tone ?? 0) / 100.0
        let palColor: Float = i2f(pal?.color ?? 0) / 100.0
        let hiPressure: Float = 0.0
        let shPressure: Float = 0.0
        let hasLut: Bool = self.lutId != nil
        let preLut: IntArray? = nil
        let satSyncTrim: Float = 0.0
        let palGamma: Float = Float(2.0).pow(-0.42 * palTone)
        let hasPalCurve: Bool = palTone != 0.0 || hiPressure > 0.06 || shPressure > 0.06 || (isRaw && rawEvGamma != 1.0)
        let palLut: IntArray = IntArray(256, { (i: Int32) -> Int32 in
            let x: Float = i2f(i) / 255.0
            var y: Float = (rawEvGamma != 1.0 && x > 0.0 ? x.pow(rawEvGamma) : x)
            if palTone != 0.0 && y > 0.0 {
                var gy: Float = y.pow(palGamma)
                if palTone > 0.0 {
                    let blk: Float = (y / 0.14).coerceIn(0.0, 1.0)
                    let s: Float = blk * blk * (3.0 - 2.0 * blk)
                    gy = y + (gy - y) * (0.22 + 0.78 * s)
                }
                y = gy
            }
            if hiPressure > 0.06 && y > 0.86 {
                let u: Float = (y - 0.86) / 0.14
                let comp: Float = u / (1.0 + hiPressure * 0.28 * u * u)
                let norm: Float = 1.0 / (1.0 + hiPressure * 0.28)
                let soft: Float = 0.86 + 0.14 * (comp / norm)
                y = y * (1.0 - 0.45 * hiPressure) + soft * (0.45 * hiPressure)
            }
            if shPressure > 0.06 && x > 0.004 && y < 0.16 {
                let u: Float = (y / 0.16).coerceIn(0.0, 1.0)
                let liftToe: Float = u + (1.0 - u) * u * (0.22 * shPressure)
                y = (liftToe * 0.16).coerceAtLeast(y)
            }
            return f2i(y * 255.0 + 0.5).coerceIn(0, 255)
        })
        let palSatF: Float = palColor * 0.5 + (palTone > 0.0 ? 0.08 * palTone : 0.0) - satSyncTrim
        let palSatQ: Int32 = mathRound(palSatF * 256.0)
        func buildFusedPost() -> ((IntArray, Int32, Int32) -> Void)? {
            let useBase: Bool = !self.baseNeutral
            let foldPre: Bool = !hasLut && preLut != nil
            if !useBase && !hasPalCurve && palSatQ == 0 && !foldPre {
                return nil
            }
            let baseR: IntArray = (useBase ? self.lut(self.er) : XpanFilter.IDENTITY_LUT)
            let baseG: IntArray = (useBase ? self.lut(self.eg) : XpanFilter.IDENTITY_LUT)
            let baseB: IntArray = (useBase ? self.lut(self.eb) : XpanFilter.IDENTITY_LUT)
            let lr: IntArray = (foldPre ? IntArray(256, { (i: Int32) -> Int32 in
                return baseR[preLut![i]]
            }) : baseR)
            let lg: IntArray = (foldPre ? IntArray(256, { (i: Int32) -> Int32 in
                return baseG[preLut![i]]
            }) : baseG)
            let lb: IntArray = (foldPre ? IntArray(256, { (i: Int32) -> Int32 in
                return baseB[preLut![i]]
            }) : baseB)
            let satQ: Int32 = (useBase ? f2i(self.sat * 256.0) : 256)
            let isMono: Bool = useBase && self.mono
            let isSplit: Bool = useBase && self.hasSplit
            let sr: Int32 = mathRound(self.shR)
            let sg: Int32 = mathRound(self.shG)
            let sb: Int32 = mathRound(self.shB)
            let hr: Int32 = mathRound(self.hiR)
            let hg: Int32 = mathRound(self.hiG)
            let hb: Int32 = mathRound(self.hiB)
            let inv: IntArray = XpanFilter.INV256_Q8
            if !isMono && !isSplit && satQ == 256 && palSatQ == 0 {
                let fr: IntArray = IntArray(256, { (i: Int32) -> Int32 in
                    return palLut[lr[i]]
                })
                let fg: IntArray = IntArray(256, { (i: Int32) -> Int32 in
                    return palLut[lg[i]]
                })
                let fb: IntArray = IntArray(256, { (i: Int32) -> Int32 in
                    return palLut[lb[i]]
                })
                return { (buf: IntArray, from: Int32, to: Int32) -> Void in
                    for i in Swift.stride(from: from, to: to, by: 1) {
                        let p: Int32 = buf[i]
                        let rr: Int32 = fr[((ushr(p, 16)) & 255)]
                        let gg: Int32 = fg[((ushr(p, 8)) & 255)]
                        let bb: Int32 = fb[(p & 255)]
                        buf[i] = ((p & -16777216) | (rr &<< 16) | (gg &<< 8) | bb)
                    }
                }
            }
            if !isMono && !isSplit && satQ == 256 {
                let fr: IntArray = IntArray(256, { (i: Int32) -> Int32 in
                    return palLut[lr[i]]
                })
                let fg: IntArray = IntArray(256, { (i: Int32) -> Int32 in
                    return palLut[lg[i]]
                })
                let fb: IntArray = IntArray(256, { (i: Int32) -> Int32 in
                    return palLut[lb[i]]
                })
                if palSatQ > 0 {
                    return { (buf: IntArray, from: Int32, to: Int32) -> Void in
                        for i in Swift.stride(from: from, to: to, by: 1) {
                            let p: Int32 = buf[i]
                            var rr: Int32 = fr[((ushr(p, 16)) & 255)]
                            var gg: Int32 = fg[((ushr(p, 8)) & 255)]
                            var bb: Int32 = fb[(p & 255)]
                            let l: Int32 = ((rr &* 54 &+ gg &* 183 &+ bb &* 19) &>> 8)
                            let mx: Int32 = (rr >= gg ? (rr >= bb ? rr : bb) : (gg >= bb ? gg : bb))
                            let mn: Int32 = (rr <= gg ? (rr <= bb ? rr : bb) : (gg <= bb ? gg : bb))
                            let sQ: Int32 = (mx > 1 ? (((mx &- mn) &* inv[mx]) &>> 8) : 0)
                            let fQ: Int32 = 256 &+ ((palSatQ &* (256 &- (sQ &>> 1))) &>> 8)
                            rr = (l &+ (((rr &- l) &* fQ) &>> 8)).coerceIn(0, 255)
                            gg = (l &+ (((gg &- l) &* fQ) &>> 8)).coerceIn(0, 255)
                            bb = (l &+ (((bb &- l) &* fQ) &>> 8)).coerceIn(0, 255)
                            buf[i] = ((p & -16777216) | (rr &<< 16) | (gg &<< 8) | bb)
                        }
                    }
                } else {
                    let fQ: Int32 = (256 &+ palSatQ).coerceAtLeast(0)
                    return { (buf: IntArray, from: Int32, to: Int32) -> Void in
                        for i in Swift.stride(from: from, to: to, by: 1) {
                            let p: Int32 = buf[i]
                            var rr: Int32 = fr[((ushr(p, 16)) & 255)]
                            var gg: Int32 = fg[((ushr(p, 8)) & 255)]
                            var bb: Int32 = fb[(p & 255)]
                            let l: Int32 = ((rr &* 54 &+ gg &* 183 &+ bb &* 19) &>> 8)
                            rr = (l &+ (((rr &- l) &* fQ) &>> 8)).coerceIn(0, 255)
                            gg = (l &+ (((gg &- l) &* fQ) &>> 8)).coerceIn(0, 255)
                            bb = (l &+ (((bb &- l) &* fQ) &>> 8)).coerceIn(0, 255)
                            buf[i] = ((p & -16777216) | (rr &<< 16) | (gg &<< 8) | bb)
                        }
                    }
                }
            }
            return { (buf: IntArray, from: Int32, to: Int32) -> Void in
                for i in Swift.stride(from: from, to: to, by: 1) {
                    let p: Int32 = buf[i]
                    var rr: Int32 = lr[((ushr(p, 16)) & 255)]
                    var gg: Int32 = lg[((ushr(p, 8)) & 255)]
                    var bb: Int32 = lb[(p & 255)]
                    if isMono || satQ != 256 || isSplit {
                        let l: Int32 = ((rr &* 54 &+ gg &* 183 &+ bb &* 19) &>> 8)
                        if isMono {
                            rr = l
                            gg = l
                            bb = l
                        } else if satQ != 256 {
                            rr = (l &+ (((rr &- l) &* satQ) &>> 8)).coerceIn(0, 255)
                            gg = (l &+ (((gg &- l) &* satQ) &>> 8)).coerceIn(0, 255)
                            bb = (l &+ (((bb &- l) &* satQ) &>> 8)).coerceIn(0, 255)
                        }
                        if isSplit {
                            let ws: Int32 = (((255 &- l) &* (255 &- l)) &>> 8)
                            let wh: Int32 = ((l &* l) &>> 8)
                            rr = (rr &+ ((ws &* sr &+ wh &* hr) &>> 8)).coerceIn(0, 255)
                            gg = (gg &+ ((ws &* sg &+ wh &* hg) &>> 8)).coerceIn(0, 255)
                            bb = (bb &+ ((ws &* sb &+ wh &* hb) &>> 8)).coerceIn(0, 255)
                        }
                    }
                    if hasPalCurve {
                        rr = palLut[rr]
                        gg = palLut[gg]
                        bb = palLut[bb]
                    }
                    if palSatQ != 0 {
                        let l2: Int32 = ((rr &* 54 &+ gg &* 183 &+ bb &* 19) &>> 8)
                        let fQ: Int32
                        if palSatQ > 0 {
                            let mx: Int32 = (rr >= gg ? (rr >= bb ? rr : bb) : (gg >= bb ? gg : bb))
                            let mn: Int32 = (rr <= gg ? (rr <= bb ? rr : bb) : (gg <= bb ? gg : bb))
                            let sQ: Int32 = (mx > 1 ? (((mx &- mn) &* inv[mx]) &>> 8) : 0)
                            fQ = 256 &+ ((palSatQ &* (256 &- (sQ &>> 1))) &>> 8)
                        } else {
                            fQ = (256 &+ palSatQ).coerceAtLeast(0)
                        }
                        rr = (l2 &+ (((rr &- l2) &* fQ) &>> 8)).coerceIn(0, 255)
                        gg = (l2 &+ (((gg &- l2) &* fQ) &>> 8)).coerceIn(0, 255)
                        bb = (l2 &+ (((bb &- l2) &* fQ) &>> 8)).coerceIn(0, 255)
                    }
                    buf[i] = ((p & -16777216) | (rr &<< 16) | (gg &<< 8) | bb)
                }
            }
        }
        let post: ((IntArray, Int32, Int32) -> Void)? = buildFusedPost()
        let id: String? = self.lutId
        if id != nil {
            let lut3d: Lut3D? = LutStore.get(id!)
            let amt: Float = self.lutAmt.coerceIn(0.0, 1.0)
            if lut3d == nil {
                return post
            }
            let pre: IntArray? = preLut
            if post == nil {
                return { (buf: IntArray, from: Int32, to: Int32) -> Void in
                    if pre != nil {
                        for i in Swift.stride(from: from, to: to, by: 1) {
                            let p: Int32 = buf[i]
                            let t1: Int32 = ((p & -16777216) | (pre![((ushr(p, 16)) & 255)] &<< 16))
                            let t2: Int32 = (t1 | (pre![((ushr(p, 8)) & 255)] &<< 8))
                            buf[i] = (t2 | pre![(p & 255)])
                        }
                    }
                    lut3d!.apply(buf, from, to, amt)
                }
            }
            return { (buf: IntArray, from: Int32, to: Int32) -> Void in
                if pre != nil {
                    for i in Swift.stride(from: from, to: to, by: 1) {
                        let p: Int32 = buf[i]
                        let t3: Int32 = ((p & -16777216) | (pre![((ushr(p, 16)) & 255)] &<< 16))
                        let t4: Int32 = (t3 | (pre![((ushr(p, 8)) & 255)] &<< 8))
                        buf[i] = (t4 | pre![(p & 255)])
                    }
                }
                lut3d!.apply(buf, from, to, amt)
                post!(buf, from, to)
            }
        }
        return post
    }
    func palettePreviewArray() -> FloatArray? {
        if self.lutId == nil || self.baseNeutral {
            return self.palette?.previewMatrix()?.array
        }
        let cm: ColorMatrix = self.baseMatrix()
        if let it = self.palette?.previewMatrix() {
            cm.postConcat(it)
        }
        return cm.array
    }
    func previewMatrix() -> ColorMatrix {
        let cm: ColorMatrix = ColorMatrix()
        if self.lutId != nil {
            let pv: FloatArray? = LutStore.previewOf(self.lutId!)
            if pv != nil {
                let m: FloatArray = pv!.copyOf()
                let a: Float = self.lutAmt.coerceIn(0.0, 1.0)
                if a < 0.999 {
                    for i in Swift.stride(from: Int32(0), to: 20, by: 1) {
                        let idn: Float = (i % 6 == 0 ? 1.0 : 0.0)
                        m[i] = idn + (m[i] - idn) * a
                    }
                }
                cm.set(m)
            }
            if !self.baseNeutral {
                cm.postConcat(self.baseMatrix())
            }
            if let it = self.palette?.previewMatrix() {
                cm.postConcat(it)
            }
            return cm
        }
        if self.aiMode != 0 {
            let a: Float = self.aiAmt.coerceIn(0.0, 1.4)
            let aiPreview: XpanFilter
            if self.aiMode == 1 {
                aiPreview = XpanFilter(name: "_aiC", contrast: 1.0 + 0.16 * a, lift: 0.008 * a, sat: 1.0 - 0.14 * a, r: 1.0 + 0.01 * a, g: 1.0, b: 1.0 + 0.01 * a, shR: -4.0 * a, shG: 1.0 * a, shB: 6.0 * a, hiR: 5.0 * a, hiG: 3.0 * a, hiB: -3.0 * a)
            } else if self.aiMode == 2 {
                aiPreview = XpanFilter(name: "_aiV", contrast: 1.0 + 0.20 * a, lift: 0.0, sat: 1.0 + 0.54 * a, r: 1.0 + 0.025 * a, g: 1.0 + 0.018 * a, b: 1.0 + 0.032 * a)
            } else {
                aiPreview = XpanFilter(name: "_aiR", contrast: 1.0 + 0.04 * a, sat: 1.0 + 0.05 * a)
            }
            cm.postConcat(aiPreview.baseMatrix())
            if !self.baseNeutral {
                cm.postConcat(self.baseMatrix())
            }
        } else {
            cm.postConcat(self.baseMatrix())
        }
        if let it = self.palette?.previewMatrix() {
            cm.postConcat(it)
        }
        return cm
    }
    func baseMatrix() -> ColorMatrix {
        let scale: Float = (1.0 - self.lift) * self.contrast
        let off: Float = 255.0 * (self.lift + (1.0 - self.lift) * 0.5 * (1.0 - self.contrast))
        let cm: ColorMatrix = ColorMatrix(FloatArray([scale * self.er, 0.0, 0.0, 0.0, off, 0.0, scale * self.eg, 0.0, 0.0, off, 0.0, 0.0, scale * self.eb, 0.0, off, 0.0, 0.0, 0.0, 1.0, 0.0] as [Float]))
        if self.mono || self.sat != 1.0 {
            let sm: ColorMatrix = ColorMatrix()
            sm.setSaturation((self.mono ? 0.0 : self.sat))
            cm.postConcat(sm)
        }
        if self.hasSplit {
            let lr: Float = 0.2113
            let lg: Float = 0.7148
            let lb: Float = 0.0742
            let dr: Float = 0.5 * (self.hiR - self.shR) / 255.0
            let dg: Float = 0.5 * (self.hiG - self.shG) / 255.0
            let db: Float = 0.5 * (self.hiB - self.shB) / 255.0
            cm.postConcat(ColorMatrix(FloatArray([1.0 + dr * lr, dr * lg, dr * lb, 0.0, 0.5 * self.shR, dg * lr, 1.0 + dg * lg, dg * lb, 0.0, 0.5 * self.shG, db * lr, db * lg, 1.0 + db * lb, 0.0, 0.5 * self.shB, 0.0, 0.0, 0.0, 1.0, 0.0] as [Float])))
        }
        return cm
    }
    static let IDENTITY_LUT: IntArray = IntArray(256, { (it: Int32) -> Int32 in
        return it
    })
    static let INV256_Q8: IntArray = IntArray(256, { (it: Int32) -> Int32 in
        return (it <= 1 ? 0 : 65536 / it)
    })
    static let all: KList<XpanFilter> = KList<XpanFilter>([XpanFilter(name: "Original"), XpanFilter(name: "Hassle Cinema", aiMode: 1), XpanFilter(name: "Vibrant", aiMode: 2), XpanFilter(name: "Real Color", aiMode: 3), XpanFilter(name: "Natural", contrast: 1.08, lift: 0.005, sat: 0.94, r: 1.01, b: 0.985), XpanFilter(name: "Portrait", contrast: 1.03, lift: 0.004, sat: 0.92, r: 1.05, g: 1.0, b: 0.96, shR: 2.0, shG: 0.0, shB: -1.0, hiR: 5.0, hiG: 2.0, hiB: 0.0), XpanFilter(name: "Landscape", contrast: 1.18, lift: 0.002, sat: 1.34, r: 0.985, g: 1.04, b: 1.06), XpanFilter(name: "XPan Chrome", contrast: 1.24, lift: 0.005, sat: 0.70, r: 0.98, g: 1.0, b: 1.05, shR: -4.0, shG: 2.0, shB: 7.0, hiR: 4.0, hiG: 3.0, hiB: -3.0), XpanFilter(name: "Golden Hour", contrast: 1.08, lift: 0.003, sat: 1.14, r: 1.10, g: 1.02, b: 0.81, shR: 5.0, shG: 1.0, shB: -5.0, hiR: 11.0, hiG: 5.0, hiB: -10.0), XpanFilter(name: "Mono", contrast: 1.26, lift: 0.004, mono: true), XpanFilter(name: "Fuji Film", contrast: 1.12, lift: 0.004, sat: 1.14, r: 0.96, g: 1.06, b: 1.01, sharp: 0.10, shR: -3.0, shG: 4.0, shB: 4.0, hiR: 4.0, hiG: 3.0, hiB: -3.0), XpanFilter(name: "Leica M9", contrast: 1.28, lift: 0.0, sat: 1.36, r: 1.06, g: 1.0, b: 0.91, sharp: 0.25, shR: 4.0, shG: 0.0, shB: -4.0), XpanFilter(name: "Vivo Zeiss", contrast: 1.09, lift: 0.003, sat: 1.14, r: 0.94, g: 1.01, b: 1.10, sharp: 0.15, shR: -2.0, shG: 1.0, shB: 4.0, hiR: -2.0, hiG: 1.0, hiB: 6.0), XpanFilter(name: "Portra 400", contrast: 1.04, lift: 0.005, sat: 0.96, r: 1.04, g: 1.01, b: 0.96, shR: 0.0, shG: 2.0, shB: 1.0, hiR: 5.0, hiG: 2.0, hiB: -2.0, halo: 0.22, grain: 0.28), XpanFilter(name: "Ektar 100", contrast: 1.20, lift: 0.002, sat: 1.38, r: 1.05, g: 1.0, b: 0.97, shR: 2.0, shG: 0.0, shB: 3.0, hiR: 3.0, hiG: 2.0, hiB: -3.0, halo: 0.12, grain: 0.12), XpanFilter(name: "Velvia 50", contrast: 1.30, lift: 0.0, sat: 1.55, r: 1.02, g: 1.04, b: 1.04, shR: -3.0, shG: 2.0, shB: 6.0, hiR: 3.0, hiG: 2.0, hiB: -3.0, halo: 0.08, grain: 0.10), XpanFilter(name: "Tri-X 400", contrast: 1.34, lift: 0.003, mono: true, halo: 0.10, haloR: 1.0, haloG: 0.85, haloB: 0.7, grain: 0.62), XpanFilter(name: "CineStill 800T", contrast: 1.11, lift: 0.004, sat: 1.05, r: 0.96, g: 1.0, b: 1.08, temp: -0.25, shR: -3.0, shG: 3.0, shB: 7.0, hiR: 2.0, hiG: 0.0, hiB: 2.0, halo: 0.85, haloR: 1.0, haloG: 0.18, haloB: 0.08, grain: 0.38), XpanFilter(name: "Vivo FILM", contrast: 1.15, lift: 0.008, sat: 1.16, r: 1.005, g: 1.035, b: 0.945, sharp: 0.10, shR: -6.0, shG: 5.0, shB: 3.0, hiR: 5.0, hiG: 4.0, hiB: -6.0, halo: 0.12, haloR: 1.0, haloG: 0.42, haloB: 0.16, grain: 0.14)])
    static func invertMatrix() -> ColorMatrix {
        return ColorMatrix(FloatArray([-1.0, 0.0, 0.0, 0.0, 255.0, 0.0, -1.0, 0.0, 0.0, 255.0, 0.0, 0.0, -1.0, 0.0, 255.0, 0.0, 0.0, 0.0, 1.0, 0.0]))
    }

}

