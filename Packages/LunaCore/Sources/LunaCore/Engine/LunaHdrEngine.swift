// 由参考项目 LunaHdrEngine.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

enum LunaHdrEngine {
    static let ALGO_STANDARD: Int32 = 0
    static let ALGO_LIGHT: Int32 = 1
    static let ALGO_ADVANCED: Int32 = 2
    static let ALGO_AUTO: Int32 = 3
    static let PROFILE_NO_HDR: Int32 = 0
    static let PROFILE_HIGHLIGHT_PROTECT: Int32 = 1
    static let PROFILE_LAMP_BULB: Int32 = 2
    static let PROFILE_WINDOW_PORTAL: Int32 = 3
    static let PROFILE_BACKLIT_OUTDOOR: Int32 = 4
    static let PROFILE_NIGHT_NEON: Int32 = 5
    struct HdrAutoDecision {
        var profile: Int32
        var needHdrProb: Float
        var optKnee: Float
        var optCeil: Float
        var optLogK: Float
        var optShadowLift: Float
        var optShortEv: Float
        init(profile: Int32, needHdrProb: Float, optKnee: Float, optCeil: Float, optLogK: Float, optShadowLift: Float, optShortEv: Float) {
            self.profile = profile
            self.needHdrProb = needHdrProb
            self.optKnee = optKnee
            self.optCeil = optCeil
            self.optLogK = optLogK
            self.optShadowLift = optShadowLift
            self.optShortEv = optShortEv
        }
        func copy(profile: Int32? = nil, needHdrProb: Float? = nil, optKnee: Float? = nil, optCeil: Float? = nil, optLogK: Float? = nil, optShadowLift: Float? = nil, optShortEv: Float? = nil) -> HdrAutoDecision {
            HdrAutoDecision(profile: profile ?? self.profile, needHdrProb: needHdrProb ?? self.needHdrProb, optKnee: optKnee ?? self.optKnee, optCeil: optCeil ?? self.optCeil, optLogK: optLogK ?? self.optLogK, optShadowLift: optShadowLift ?? self.optShadowLift, optShortEv: optShortEv ?? self.optShortEv)
        }
    }

    static let SCENE_BALANCED: Int32 = 0
    static let SCENE_LAMP_BULB: Int32 = 1
    static let SCENE_WINDOW_PORTAL: Int32 = 2
    static let SCENE_OUTDOOR_HARSH: Int32 = 3
    static let SCENE_OUTDOOR_BACKLIT: Int32 = 4
    static let SCENE_SUNSET_GOLDEN: Int32 = 5
    static let SCENE_NIGHT_NEON: Int32 = 6
    static let SCENE_SOFT_OVERCAST: Int32 = 7
    struct HdrPlan {
        var needHdr: Bool
        var prob: Float
        var shortEv: Float
        var midEv: Float
        var liftEv: Float
        var toneStrength: Float
        var sceneType: Int32
        init(needHdr: Bool, prob: Float, shortEv: Float, midEv: Float, liftEv: Float, toneStrength: Float, sceneType: Int32 = LunaHdrEngine.SCENE_BALANCED) {
            self.needHdr = needHdr
            self.prob = prob
            self.shortEv = shortEv
            self.midEv = midEv
            self.liftEv = liftEv
            self.toneStrength = toneStrength
            self.sceneType = sceneType
        }
        func copy(needHdr: Bool? = nil, prob: Float? = nil, shortEv: Float? = nil, midEv: Float? = nil, liftEv: Float? = nil, toneStrength: Float? = nil, sceneType: Int32? = nil) -> HdrPlan {
            HdrPlan(needHdr: needHdr ?? self.needHdr, prob: prob ?? self.prob, shortEv: shortEv ?? self.shortEv, midEv: midEv ?? self.midEv, liftEv: liftEv ?? self.liftEv, toneStrength: toneStrength ?? self.toneStrength, sceneType: sceneType ?? self.sceneType)
        }
        static let OFF: LunaHdrEngine.HdrPlan = LunaHdrEngine.HdrPlan(needHdr: false, prob: 0.0, shortEv: -2.0, midEv: -1.0, liftEv: 0.0, toneStrength: 0.5, sceneType: LunaHdrEngine.SCENE_BALANCED)
        static let MANUAL_DEFAULT: LunaHdrEngine.HdrPlan = LunaHdrEngine.HdrPlan(needHdr: true, prob: 1.00, shortEv: -4.2, midEv: -2.0, liftEv: 0.0, toneStrength: 0.82, sceneType: LunaHdrEngine.SCENE_BALANCED)
    }

    static let SRGB_TO_LIN: FloatArray = FloatArray(256, { (i: Int32) -> Float in
        return (i2d(i) / 255.0).pow(2.2).toFloat()
    })
    static let LIN_TO_SRGB: IntArray = IntArray(4097, { (i: Int32) -> Int32 in
        return d2i((i2d(i) / 4096.0).pow(1.0 / 2.2) * 255.0 + 0.5).coerceIn(0, 255)
    })
    static func linToSrgb(_ v: Float) -> Int32 {
        let idx: Int32 = f2i(v.coerceIn(0.0, 1.0) * 4096.0 + 0.5).coerceIn(0, 4096)
        return LunaHdrEngine.LIN_TO_SRGB[idx]
    }

    static func ss(_ e0: Float, _ e1: Float, _ x: Float) -> Float {
        var t: Float = (x - e0) / (e1 - e0)
        if t < 0.0 {
            t = 0.0
        } else if t > 1.0 {
            t = 1.0
        }
        return t * t * (3.0 - 2.0 * t)
    }

    static func runHdrAutoNet200(_ feat: FloatArray) -> LunaHdrEngine.HdrAutoDecision {
        let h1: FloatArray = FloatArray(48)
        let w1: FloatArray = LunaHdrNetWeights.W1
        let b1: FloatArray = LunaHdrNetWeights.B1
        for j in Swift.stride(from: Int32(0), to: 48, by: 1) {
            var s: Float = b1[j]
            for i in Swift.stride(from: Int32(0), to: 18, by: 1) {
                s += feat[i] * w1[i &* 48 &+ j]
            }
            h1[j] = (s > 0.0 ? s : 0.0)
        }
        let h2: FloatArray = FloatArray(32)
        let w2: FloatArray = LunaHdrNetWeights.W2
        let b2: FloatArray = LunaHdrNetWeights.B2
        for j in Swift.stride(from: Int32(0), to: 32, by: 1) {
            var s: Float = b2[j]
            for i in Swift.stride(from: Int32(0), to: 48, by: 1) {
                s += h1[i] * w2[i &* 32 &+ j]
            }
            h2[j] = (s > 0.0 ? s : 0.0)
        }
        let out: FloatArray = FloatArray(12)
        let w3: FloatArray = LunaHdrNetWeights.W3
        let b3: FloatArray = LunaHdrNetWeights.B3
        for j in Swift.stride(from: Int32(0), to: 12, by: 1) {
            var s: Float = b3[j]
            for i in Swift.stride(from: Int32(0), to: 32, by: 1) {
                s += h2[i] * w3[i &* 12 &+ j]
            }
            out[j] = s
        }
        var bestCls: Int32 = 0
        var bestLogit: Float = out[0]
        for c in Swift.stride(from: Int32(1), to: 6, by: 1) {
            if out[c] > bestLogit {
                bestLogit = out[c]
                bestCls = c
            }
        }
        func sig(_ v: Float) -> Float {
            return 1.0 / (1.0 + kexp((-v.coerceIn(-18.0, 18.0))))
        }
        let prob: Float = sig(out[6])
        let optKnee: Float = (0.50 + 0.22 * sig(out[7])).coerceIn(0.50, 0.72)
        let optCeil: Float = (0.955 + 0.037 * sig(out[8])).coerceIn(0.955, 0.992)
        let optLogK: Float = (0.90 + 1.90 * sig(out[9])).coerceIn(0.90, 2.80)
        let optShadowLift: Float = (0.045 * sig(out[10])).coerceIn(0.0, 0.045)
        let optShortEv: Float = (-1.8 - 2.4 * sig(out[11])).coerceIn(-4.2, -1.8)
        return LunaHdrEngine.HdrAutoDecision(profile: bestCls, needHdrProb: prob, optKnee: optKnee, optCeil: optCeil, optLogK: optLogK, optShadowLift: optShadowLift, optShortEv: optShortEv)
    }

    static func extractHdrFeatures18(_ px: IntArray, _ w: Int32, _ h: Int32) -> KPair<FloatArray, IntArray> {
        let n: Int32 = w &* h
        let histY: IntArray = IntArray(256)
        let blockSum: IntArray = IntArray(48)
        let blockCnt: IntArray = IntArray(48)
        var clipCnt: Int32 = 0
        var nearClipCnt: Int32 = 0
        var dark55Cnt: Int32 = 0
        var deep28Cnt: Int32 = 0
        var warmClipCnt: Int32 = 0
        var midCnt: Int32 = 0
        for py in Swift.stride(from: Int32(0), to: h, by: 1) {
            let by: Int32 = (py &* 6) / h
            let ro: Int32 = py &* w
            for pxi in Swift.stride(from: Int32(0), to: w, by: 1) {
                let p: Int32 = px[ro &+ pxi]
                let r: Int32 = ((ushr(p, 16)) & 255)
                let g: Int32 = ((ushr(p, 8)) & 255)
                let b: Int32 = (p & 255)
                let y: Int32 = ushr((77 &* r &+ 150 &* g &+ 29 &* b), 8)
                let cmax: Int32 = (r >= g ? (r >= b ? r : b) : (g >= b ? g : b))
                histY[y] &+= 1
                let bi: Int32 = by &* 8 &+ (pxi &* 8) / w
                blockSum[bi] &+= y
                blockCnt[bi] &+= 1
                if cmax >= 251 {
                    clipCnt &+= 1
                }
                if y >= 225 {
                    nearClipCnt &+= 1
                }
                if y <= 55 {
                    dark55Cnt &+= 1
                }
                if y <= 28 {
                    deep28Cnt &+= 1
                }
                if (y >= 70 && y <= 200) {
                    midCnt &+= 1
                }
                if r >= 250 && (r &- b) >= 30 {
                    warmClipCnt &+= 1
                }
            }
        }
        func pctY(_ q: Float) -> Int32 {
            let tgt: Int32 = f2i(i2f(n) * q)
            var acc: Int32 = 0
            for v in Swift.stride(from: Int32(0), to: 256, by: 1) {
                acc &+= histY[v]
                if acc >= tgt {
                    return v
                }
            }
            return 255
        }
        let p05: Int32 = pctY(0.05)
        let p10: Int32 = pctY(0.10)
        let p25: Int32 = pctY(0.25)
        let p50: Int32 = pctY(0.50)
        let p75: Int32 = pctY(0.75)
        let p90: Int32 = pctY(0.90)
        let p98: Int32 = pctY(0.98)
        let p995: Int32 = pctY(0.995)
        let blkMean: FloatArray = FloatArray(48)
        var minBlk: Float = 255.0
        var maxBlk: Float = 0.0
        var brightBlk: Int32 = 0
        var darkBlk: Int32 = 0
        var validBlk: Int32 = 0
        for k in Swift.stride(from: Int32(0), to: 48, by: 1) {
            if blockCnt[k] > 0 {
                let m: Float = blockSum[k].toFloat() / i2f(blockCnt[k])
                blkMean[k] = m
                if m < minBlk {
                    minBlk = m
                }
                if m > maxBlk {
                    maxBlk = m
                }
                if m >= 215.0 {
                    brightBlk &+= 1
                }
                if m <= 60.0 {
                    darkBlk &+= 1
                }
                validBlk &+= 1
            }
        }
        var diffSum: Float = 0.0
        var diffCnt: Int32 = 0
        for by in Swift.stride(from: Int32(0), to: 6, by: 1) {
            for bx in Swift.stride(from: Int32(0), to: 8, by: 1) {
                let idx: Int32 = by &* 8 &+ bx
                if blockCnt[idx] <= 0 {
                    continue
                }
                if bx &+ 1 < 8 && blockCnt[idx &+ 1] > 0 {
                    diffSum += kabs(blkMean[idx] - blkMean[idx &+ 1])
                    diffCnt &+= 1
                }
                if by &+ 1 < 6 && blockCnt[idx &+ 8] > 0 {
                    diffSum += kabs(blkMean[idx] - blkMean[idx &+ 8])
                    diffCnt &+= 1
                }
            }
        }
        let vb: Float = kmax(1, validBlk).toFloat()
        let blockDr: Float = ((maxBlk - minBlk) / 255.0).coerceIn(0.0, 1.0)
        let brightBlkFrac: Float = (i2f(brightBlk) / vb).coerceIn(0.0, 1.0)
        let darkBlkFrac: Float = (i2f(darkBlk) / vb).coerceIn(0.0, 1.0)
        let localContrast: Float = (diffCnt > 0 ? (diffSum / i2f(diffCnt) / 128.0).coerceIn(0.0, 1.0) : 0.0)
        let clipFrac: Float = clipCnt.toFloat() / i2f(n)
        let nearClipFrac: Float = nearClipCnt.toFloat() / i2f(n)
        let darkFrac: Float = dark55Cnt.toFloat() / i2f(n)
        let deepDarkFrac: Float = deep28Cnt.toFloat() / i2f(n)
        let warmClipFrac: Float = warmClipCnt.toFloat() / i2f(n)
        let midFrac: Float = midCnt.toFloat() / i2f(n)
        let feat: FloatArray = FloatArray([i2f(p05) / 255.0, i2f(p10) / 255.0, i2f(p25) / 255.0, i2f(p50) / 255.0, i2f(p75) / 255.0, i2f(p90) / 255.0, i2f(p98) / 255.0, i2f(p995) / 255.0, kmin(1.0, clipFrac * 12.0), kmin(1.0, nearClipFrac * 4.0), darkFrac, deepDarkFrac, kmin(1.0, warmClipFrac * 12.0), blockDr, brightBlkFrac, darkBlkFrac, midFrac, localContrast] as [Float])
        let stats: IntArray = IntArray([p10, p995, clipCnt, warmClipCnt, n])
        return KPair(feat, stats)
    }

    static func diagnosePreview(_ bmp: Bitmap, _ iso: Int32, _ exposureNs: Int64, _ aperture: Float) -> LunaHdrEngine.HdrPlan {
        let w: Int32 = bmp.width
        let h: Int32 = bmp.height
        if w < 32 || h < 32 {
            return LunaHdrEngine.HdrPlan.OFF
        }
        let px: IntArray = IntArray(w &* h)
        bmp.getPixels(px, 0, w, 0, 0, w, h)
        let d1: KPair<FloatArray, IntArray> = LunaHdrEngine.extractHdrFeatures18(px, w, h)
        let feat: FloatArray = d1.first
        let stats: IntArray = d1.second
        let p10: Int32 = stats[0]
        let p995: Int32 = stats[1]
        let clipFrac: Float = stats[2].toFloat() / i2f(kmax(1, stats[4]))
        let warmClipFrac: Float = stats[3].toFloat() / i2f(kmax(1, stats[4]))
        let blockDr: Float = feat[13]
        let darkFrac: Float = feat[10]
        let dec: LunaHdrEngine.HdrAutoDecision = LunaHdrEngine.runHdrAutoNet200(feat)
        let nearClipFrac: Float = feat[9] * 0.25
        let hasTrueClip: Bool = (p995 >= 248 && clipFrac >= 0.0085 && nearClipFrac >= 0.028) || (p995 >= 250 && clipFrac >= 0.018) || (warmClipFrac >= 0.0075 && p995 >= 242)
        let hasRealContrast: Bool = (p995 &- p10) >= 126 && blockDr >= 0.38 && (darkFrac >= 0.045 || clipFrac >= 0.020)
        let need: Bool = dec.profile != LunaHdrEngine.PROFILE_NO_HDR && dec.needHdrProb >= 0.62 && hasTrueClip && hasRealContrast
        if !need {
            return LunaHdrEngine.HdrPlan.OFF
        }
        let scene: Int32 = ((dec.profile == LunaHdrEngine.PROFILE_NIGHT_NEON) ? LunaHdrEngine.SCENE_NIGHT_NEON : (dec.profile == LunaHdrEngine.PROFILE_LAMP_BULB) ? LunaHdrEngine.SCENE_LAMP_BULB : (dec.profile == LunaHdrEngine.PROFILE_WINDOW_PORTAL) ? LunaHdrEngine.SCENE_WINDOW_PORTAL : (dec.profile == LunaHdrEngine.PROFILE_BACKLIT_OUTDOOR) ? LunaHdrEngine.SCENE_OUTDOOR_BACKLIT : LunaHdrEngine.SCENE_BALANCED)
        let shortEv: Float = dec.optShortEv.coerceIn(-4.2, -2.0)
        let midEv: Float = (shortEv * 0.50).coerceIn(-2.1, -1.0)
        let toneStr: Float = ((dec.profile == LunaHdrEngine.PROFILE_HIGHLIGHT_PROTECT) ? 0.58 : (dec.profile == LunaHdrEngine.PROFILE_LAMP_BULB) ? 0.78 : (dec.profile == LunaHdrEngine.PROFILE_NIGHT_NEON) ? 0.80 : 0.82)
        return LunaHdrEngine.HdrPlan(needHdr: true, prob: dec.needHdrProb.coerceIn(0.55, 0.99), shortEv: shortEv, midEv: midEv, liftEv: 0.0, toneStrength: toneStr, sceneType: scene)
    }

    static func fuseBracket(baseBmp: Bitmap, extraFiles: KList<File>, region: Rect, evOffsets: FloatArray, toneStrength: Float = 0.82, algo: Int32 = LunaHdrEngine.ALGO_STANDARD, progress: ((Int32) -> Void)? = nil) -> Bitmap {
        if extraFiles.isEmpty() {
            return baseBmp
        }
        let w: Int32 = baseBmp.width
        let h: Int32 = baseBmp.height
        if w < 64 || h < 64 {
            return baseBmp
        }
        let isAuto: Bool = false
        let isLight: Bool = false
        let isAdvanced: Bool = false
        let isStdStrong: Bool = true
        let cores: Int32 = Runtime.getRuntime().availableProcessors().coerceIn(1, 8)
        progress?(10)
        let maxDim: Int32 = kmax(w, h)
        let scale: Float = (maxDim > 720 ? 720.0 / maxDim.toFloat() : 1.0)
        let lw: Int32 = kmax(64, f2i(i2f(w) * scale + 0.5))
        let lh: Int32 = kmax(64, f2i(i2f(h) * scale + 0.5))
        let lowFrames: KList<IntArray> = KList<IntArray>(extraFiles.size &+ 1)
        let validFiles: KList<File> = KList<File>(extraFiles.size)
        let validShifts: KList<KPair<Int32, Int32>> = KList<KPair<Int32, Int32>>(extraFiles.size)
        let evs: KList<Float> = KList<Float>(extraFiles.size &+ 1)
        let baseLowBmp: Bitmap = (lw == w && lh == h ? baseBmp : Bitmap.createScaledBitmap(baseBmp, lw, lh, true))
        let baseLowPx: IntArray = IntArray(lw &* lh)
        baseLowBmp.getPixels(baseLowPx, 0, lw, 0, 0, lw, lh)
        if baseLowBmp !== baseBmp {
            baseLowBmp.recycle()
        }
        _ = lowFrames.add(baseLowPx)
        _ = evs.add(evOffsets.getOrElse(0, { (_: Int32) -> Float in
            return 0.0
        }))
        let sampleLow: Int32 = Integer.highestOneBit(kmax(1, region.width() / lw))
        for idx in extraFiles.indices {
            let f: File = extraFiles[idx]
            if !f.exists() || f.length() < 1024 {
                continue
            }
            do {
                let dec: BitmapRegionDecoder = try BitmapRegionDecoder.newInstance(f.absolutePath, false)
                let opts: BitmapFactory.Options = ({ (this_: BitmapFactory.Options) -> BitmapFactory.Options in
                    this_.inPreferredConfig = Bitmap.Config.ARGB_8888
                    this_.inSampleSize = sampleLow
                    return this_
                })(BitmapFactory.Options())
                guard let raw = ({ () -> Bitmap? in
                    do {
                        defer {
                            dec.recycle()
                        }
                        do {
                            let safeReg: Rect = Rect(region.left.coerceIn(0, dec.width &- 1), region.top.coerceIn(0, dec.height &- 1), region.right.coerceIn(1, dec.width), region.bottom.coerceIn(1, dec.height))
                            return (safeReg.width() > 8 && safeReg.height() > 8 ? dec.decodeRegion(safeReg, opts) : nil)
                        }
                    }
                })() else {
                    continue
                }
                let scaled: Bitmap = (raw.width == lw && raw.height == lh ? raw : ({ (it: Bitmap) -> Bitmap in
                    raw.recycle()
                    return it
                })(Bitmap.createScaledBitmap(raw, lw, lh, true)))
                let pxLow: IntArray = IntArray(lw &* lh)
                scaled.getPixels(pxLow, 0, lw, 0, 0, lw, lh)
                scaled.recycle()
                let shiftSub: KPair<Float, Float> = LunaHdrEngine.alignByGradientSubpixel(baseLowPx, pxLow, lw, lh)
                let sxInt: Int32 = f2i(shiftSub.first + (shiftSub.first >= 0.0 ? 0.5 : -0.5))
                let syInt: Int32 = f2i(shiftSub.second + (shiftSub.second >= 0.0 ? 0.5 : -0.5))
                let alignedLow: IntArray = (sxInt != 0 || syInt != 0 ? LunaHdrEngine.shiftPixels(pxLow, lw, lh, sxInt, syInt, cores) : pxLow)
                let dxFull: Int32 = f2i((shiftSub.first * i2f(region.width())) / i2f(lw) + (shiftSub.first >= 0.0 ? 0.5 : -0.5))
                let dyFull: Int32 = f2i((shiftSub.second * i2f(region.height())) / i2f(lh) + (shiftSub.second >= 0.0 ? 0.5 : -0.5))
                _ = lowFrames.add(alignedLow)
                _ = validFiles.add(f)
                _ = validShifts.add(KPair(dxFull, dyFull))
                _ = evs.add(evOffsets.getOrElse(idx &+ 1, { (_: Int32) -> Float in
                    return -2.0 * i2f(idx &+ 1)
                }))
            } catch {
            }
        }
        let kCount: Int32 = lowFrames.size
        if kCount < 2 {
            return baseBmp
        }
        var workBaseBmp: Bitmap = baseBmp
        var workBaseLowPx: IntArray = baseLowPx
        let allHighlightBracket: Bool = evs.all({ (it: Float) -> Bool in
            return it <= 0.05
        })
        if allHighlightBracket && validFiles.isNotEmpty() {
            func avgLuma(_ px: IntArray) -> Float {
                var sum: Int64 = 0
                let step: Int32 = kmax(1, px.size / 4096)
                var cnt: Int32 = 0
                var i: Int32 = 0
                while i < px.size {
                    let p: Int32 = px[i]
                    let r: Int32 = ((ushr(p, 16)) & 255)
                    let g: Int32 = ((ushr(p, 8)) & 255)
                    let b: Int32 = (p & 255)
                    sum &+= i2l(ushr((77 &* r &+ 150 &* g &+ 29 &* b), 8))
                    cnt &+= 1
                    i &+= step
                }
                return (cnt > 0 ? sum.toFloat() / i2f(cnt) : 0.0)
            }
            let means: FloatArray = FloatArray(lowFrames.size, { (it: Int32) -> Float in
                return avgLuma(lowFrames[it])
            })
            var bestIdx: Int32 = 0
            for i in Swift.stride(from: Int32(1), to: means.size, by: 1) {
                if means[i] > means[bestIdx] {
                    bestIdx = i
                }
            }
            if bestIdx > 0 && means[bestIdx] > means[0] * 1.25 && (means[bestIdx] - means[0]) >= 14.0 {
                let trueFile: File = validFiles[bestIdx &- 1]
                let decodedBase: Bitmap?
                do {
                    let dec: BitmapRegionDecoder = try BitmapRegionDecoder.newInstance(trueFile.absolutePath, false)
                    if dec != nil {
                        do {
                            defer {
                                dec.recycle()
                            }
                            do {
                                let safeReg: Rect = Rect(region.left.coerceIn(0, dec.width &- 1), region.top.coerceIn(0, dec.height &- 1), region.right.coerceIn(1, dec.width), region.bottom.coerceIn(1, dec.height))
                                let opts: BitmapFactory.Options = ({ (this_: BitmapFactory.Options) -> BitmapFactory.Options in
                                    this_.inPreferredConfig = Bitmap.Config.ARGB_8888
                                    this_.inSampleSize = Integer.highestOneBit(kmax(1, region.width() / w))
                                    return this_
                                })(BitmapFactory.Options())
                                decodedBase = dec.decodeRegion(safeReg, opts).flatMap({ (rawB: Bitmap) -> Bitmap? in
                                    return (rawB.width == w && rawB.height == h ? rawB : ({ (it: Bitmap) -> Bitmap in
                                        rawB.recycle()
                                        return it
                                    })(Bitmap.createScaledBitmap(rawB, w, h, true)))
                                })
                            }
                        }
                    } else {
                        decodedBase = nil
                    }
                } catch {
                    decodedBase = nil
                }
                if decodedBase != nil {
                    workBaseBmp = decodedBase!
                    workBaseLowPx = lowFrames[bestIdx]
                    lowFrames[0] = workBaseLowPx
                    _ = lowFrames.removeAt(bestIdx)
                    _ = validFiles.removeAt(bestIdx &- 1)
                    _ = validShifts.removeAt(bestIdx &- 1)
                    _ = evs.removeAt(bestIdx)
                    if validFiles.isEmpty() {
                        progress?(100)
                        return workBaseBmp
                    }
                    for ei in validFiles.indices {
                        let shiftSub: KPair<Float, Float> = LunaHdrEngine.alignByGradientSubpixel(workBaseLowPx, lowFrames[ei &+ 1], lw, lh)
                        let sxInt: Int32 = f2i(shiftSub.first + (shiftSub.first >= 0.0 ? 0.5 : -0.5))
                        let syInt: Int32 = f2i(shiftSub.second + (shiftSub.second >= 0.0 ? 0.5 : -0.5))
                        if sxInt != 0 || syInt != 0 {
                            lowFrames[ei &+ 1] = LunaHdrEngine.shiftPixels(lowFrames[ei &+ 1], lw, lh, sxInt, syInt, cores)
                        }
                        let dxFull: Int32 = f2i((shiftSub.first * i2f(region.width())) / i2f(lw) + (shiftSub.first >= 0.0 ? 0.5 : -0.5))
                        let dyFull: Int32 = f2i((shiftSub.second * i2f(region.height())) / i2f(lh) + (shiftSub.second >= 0.0 ? 0.5 : -0.5))
                        validShifts[ei] = KPair(dxFull, dyFull)
                    }
                }
            }
            if validFiles.size >= 2 {
                let order: KList<Int32> = validFiles.indices.sortedByDescending({ (it: Int32) -> Float in
                    return avgLuma(lowFrames[it &+ 1])
                })
                let sortedLow: KList<IntArray> = order.map({ (it: Int32) -> IntArray in
                    return lowFrames[it &+ 1]
                })
                let sortedFiles: KList<File> = order.map({ (it: Int32) -> File in
                    return validFiles[it]
                })
                let sortedShifts: KList<KPair<Int32, Int32>> = order.map({ (it: Int32) -> KPair<Int32, Int32> in
                    return validShifts[it]
                })
                let sortedEvs: KList<Float> = (Swift.stride(from: Int32(1), to: evs.size, by: 1)).map({ (it: Int32) -> Float in
                    return evs[it]
                }).sortedDescending()
                for i in order.indices {
                    lowFrames[i &+ 1] = sortedLow[i]
                    validFiles[i] = sortedFiles[i]
                    validShifts[i] = sortedShifts[i]
                    evs[i &+ 1] = sortedEvs[i]
                }
            }
        }
        progress?(30)
        var midEi: Int32 = -1
        var midEv: Float = -99.0
        var shortEi: Int32 = -1
        var shortEv: Float = 0.0
        var liftEi: Int32 = -1
        for ei in validFiles.indices {
            let ev: Float = evs[ei &+ 1]
            if ev > 0.25 {
                liftEi = ei
            } else {
                if ev < shortEv {
                    shortEv = ev
                    shortEi = ei
                }
                if ev > midEv && ev < -0.25 {
                    midEv = ev
                    midEi = ei
                }
            }
        }
        if midEi == shortEi {
            midEi = -1
        }
        let gainMid: Float = (midEi >= 0 ? LunaHdrEngine.calibrateLinearGain(workBaseLowPx, lowFrames[midEi &+ 1], Float(2.0).pow((-midEv))) : 1.0)
        let gainShort: Float
        if shortEi >= 0 {
            if midEi >= 0 {
                let relShortToMid: Float = LunaHdrEngine.calibrateLinearGain(lowFrames[midEi &+ 1], lowFrames[shortEi &+ 1], Float(2.0).pow(midEv - shortEv))
                gainShort = (gainMid * relShortToMid).coerceIn(1.5, 36.0)
            } else {
                gainShort = LunaHdrEngine.calibrateLinearGain(workBaseLowPx, lowFrames[shortEi &+ 1], Float(2.0).pow((-shortEv)))
            }
        } else {
            gainShort = 1.0
        }
        let gainLift: Float = (liftEi >= 0 ? LunaHdrEngine.calibrateLinearGain(workBaseLowPx, lowFrames[liftEi &+ 1], Float(2.0).pow((-evs[liftEi &+ 1]))) : 1.0)
        progress?(42)
        let yPeak: Float = LunaHdrEngine.estimateHdrPeak(workBaseLowPx, (midEi >= 0 ? lowFrames[midEi &+ 1] : nil), (shortEi >= 0 ? lowFrames[shortEi &+ 1] : nil), gainMid, gainShort)
        var hiBrightCnt: Int32 = 0
        var hiWarmCnt: Int32 = 0
        for px in workBaseLowPx {
            let rr: Int32 = ((ushr(px, 16)) & 255)
            let gg: Int32 = ((ushr(px, 8)) & 255)
            let bb: Int32 = (px & 255)
            let cm: Int32 = (rr >= gg ? (rr >= bb ? rr : bb) : (gg >= bb ? gg : bb))
            if cm >= 205 {
                hiBrightCnt &+= 1
                if rr >= gg && rr &- bb >= 28 {
                    hiWarmCnt &+= 1
                }
            }
        }
        let warmBulbGate: Float = (hiBrightCnt >= 8 ? LunaHdrEngine.ss(0.20, 0.58, hiWarmCnt.toFloat() / hiBrightCnt.toFloat()) : 0.0)
        let autoDec: LunaHdrEngine.HdrAutoDecision?
        if isAuto {
            let d2: KPair<FloatArray, IntArray> = LunaHdrEngine.extractHdrFeatures18(workBaseLowPx, lw, lh)
            let feat18: FloatArray = d2.first
            autoDec = LunaHdrEngine.runHdrAutoNet200(feat18)
        } else {
            autoDec = nil
        }
        let autoSkipHdr: Bool = (autoDec != nil && (autoDec!.profile == LunaHdrEngine.PROFILE_NO_HDR || autoDec!.needHdrProb < 0.48))
        if autoSkipHdr {
            progress?(100)
            return workBaseBmp
        }
        let hasHdrPeak: Bool = ((autoSkipHdr) ? false : (isAuto) ? yPeak > 1.14 : (isLight) ? yPeak > 1.16 : yPeak > 1.12)
        let knee: Float = ((autoSkipHdr) ? 0.76 : (isAuto && autoDec != nil) ? (hasHdrPeak ? autoDec!.optKnee : 0.72) : (isLight) ? (hasHdrPeak ? 0.58 : 0.76) : (isAdvanced) ? (hasHdrPeak ? 0.60 : 0.74) : (hasHdrPeak ? 0.30 : 0.50))
        let stdLogPow: Float = 1.22
        let highlightCeil: Float = (hasHdrPeak ? 0.775 : 0.900)
        let headroom: Float = (highlightCeil - knee).coerceAtLeast(0.12)
        let logK: Float = 3.80
        let autoShadowLift: Float = (isAuto && autoDec != nil && !autoSkipHdr ? autoDec!.optShadowLift : 0.0)
        let logDenom: Float = kln(1.0 + logK * kmax(0.5, yPeak - knee))
        progress?(50)
        let outBmp: Bitmap = (workBaseBmp.isMutable && workBaseBmp.config == Bitmap.Config.ARGB_8888 ? workBaseBmp : workBaseBmp.copy(Bitmap.Config.ARGB_8888, true))
        let extraDecs: KArray<BitmapRegionDecoder?> = KArray<BitmapRegionDecoder?>(validFiles.size) { _ in nil }
        do {
            defer {
                for d in extraDecs {
                    do {
                        d?.recycle()
                    } catch {
                    }
                }
            }
            do {
                for i in validFiles.indices {
                    do {
                        extraDecs[i] = try BitmapRegionDecoder.newInstance(validFiles[i].absolutePath, false)
                    } catch {
                        extraDecs[i] = nil
                    }
                }
                let stripH: Int32 = (1048576 / kmax(1, w)).coerceIn(32, 256).coerceAtMost(h)
                let baseStrip: IntArray = IntArray(w &* stripH)
                let extraStrips: KArray<IntArray> = KArray<IntArray>(validFiles.size, { (_: Int32) -> IntArray in
                    return IntArray(w &* stripH)
                })
                let extraStripOk: BooleanArray = BooleanArray(validFiles.size)
                let fullSample: Int32 = Integer.highestOneBit(kmax(1, region.width() / w))
                let stripOpts: BitmapFactory.Options = ({ (this_: BitmapFactory.Options) -> BitmapFactory.Options in
                    this_.inPreferredConfig = Bitmap.Config.ARGB_8888
                    this_.inSampleSize = fullSample
                    return this_
                })(BitmapFactory.Options())
                let tStr: Float = toneStrength.coerceIn(0.25, 1.0)
                var y0: Int32 = 0
                while y0 < h {
                    let sh: Int32 = kmin(stripH, h &- y0)
                    outBmp.getPixels(baseStrip, 0, w, 0, y0, w, sh)
                    for ei in validFiles.indices {
                        let d: BitmapRegionDecoder? = extraDecs[ei]
                        if d == nil {
                            extraStripOk[ei] = false
                            continue
                        }
                        let d3: KPair<Int32, Int32> = validShifts[ei]
                        let dxFull: Int32 = d3.first
                        let dyFull: Int32 = d3.second
                        let rawL: Int32 = region.left &+ dxFull
                        let rawR: Int32 = region.right &+ dxFull
                        let rawT: Int32 = region.top &+ l2i((y0.toLong() &* i2l(region.height())) / i2l(h)) &+ dyFull
                        let rawB: Int32 = region.top &+ l2i((i2l(y0 &+ sh) &* i2l(region.height())) / i2l(h)) &+ dyFull
                        let imgW: Int32 = d!.width
                        let imgH: Int32 = d!.height
                        let cL: Int32 = rawL.coerceIn(0, imgW &- 1)
                        let cR: Int32 = rawR.coerceIn(cL &+ 1, imgW)
                        let cT: Int32 = rawT.coerceIn(0, imgH &- 1)
                        let cB: Int32 = rawB.coerceIn(cT &+ 1, imgH)
                        if cR &- cL < 8 || cB &- cT < 4 {
                            extraStripOk[ei] = false
                            continue
                        }
                        let ok: Bool
                        do {
                            let decoded: Bitmap? = d!.decodeRegion(Rect(cL, cT, cR, cB), stripOpts)
                            if decoded != nil {
                                let dstBuf: IntArray = extraStrips[ei]
                                let fullCoverage: Bool = (cL == rawL && cR == rawR && cT == rawT && cB == rawB)
                                if fullCoverage {
                                    let matched: Bitmap = (decoded!.width == w && decoded!.height == sh ? decoded! : ({ (it: Bitmap) -> Bitmap in
                                        decoded!.recycle()
                                        return it
                                    })(Bitmap.createScaledBitmap(decoded!, w, sh, true)))
                                    matched.getPixels(dstBuf, 0, w, 0, 0, w, sh)
                                    matched.recycle()
                                } else {
                                    let targetW: Int32 = kmax(1, l2i((i2l(cR &- cL) &* i2l(w)) / i2l(kmax(1, region.width())))).coerceAtMost(w)
                                    let targetH: Int32 = kmax(1, l2i((i2l(cB &- cT) &* i2l(sh)) / i2l(kmax(1, rawB &- rawT)))).coerceAtMost(sh)
                                    let matched: Bitmap = (decoded!.width == targetW && decoded!.height == targetH ? decoded! : ({ (it: Bitmap) -> Bitmap in
                                        decoded!.recycle()
                                        return it
                                    })(Bitmap.createScaledBitmap(decoded!, targetW, targetH, true)))
                                    let tmp: IntArray = IntArray(targetW &* targetH)
                                    matched.getPixels(tmp, 0, targetW, 0, 0, targetW, targetH)
                                    matched.recycle()
                                    let offX: Int32 = l2i((i2l(cL &- rawL) &* i2l(w)) / i2l(kmax(1, region.width())))
                                    let offY: Int32 = l2i((i2l(cT &- rawT) &* i2l(sh)) / i2l(kmax(1, rawB &- rawT)))
                                    for sy in Swift.stride(from: Int32(0), to: sh, by: 1) {
                                        let ty: Int32 = (sy &- offY).coerceIn(0, targetH &- 1) &* targetW
                                        let dr: Int32 = sy &* w
                                        for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                                            let tx: Int32 = (x &- offX).coerceIn(0, targetW &- 1)
                                            dstBuf[dr &+ x] = tmp[ty &+ tx]
                                        }
                                    }
                                }
                                ok = true
                            } else {
                                ok = false
                            }
                        } catch {
                            ok = false
                        }
                        extraStripOk[ei] = ok
                    }
                    let midBuf: IntArray? = (midEi >= 0 && extraStripOk[midEi] ? extraStrips[midEi] : nil)
                    let shBuf: IntArray? = (shortEi >= 0 && extraStripOk[shortEi] ? extraStrips[shortEi] : nil)
                    let liftBuf: IntArray? = (liftEi >= 0 && extraStripOk[liftEi] ? extraStrips[liftEi] : nil)
                    DspPool.parallelRange(count: sh, body: { (sy0: Int32, sy1: Int32, _: Int32) -> Void in
                        let s2l: FloatArray = LunaHdrEngine.SRGB_TO_LIN
                        for sy in Swift.stride(from: sy0, to: sy1, by: 1) {
                            let dstRow: Int32 = sy &* w
                            for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                                let idxP: Int32 = dstRow &+ x
                                let p0: Int32 = baseStrip[idxP]
                                let r0i: Int32 = ((ushr(p0, 16)) & 255)
                                let g0i: Int32 = ((ushr(p0, 8)) & 255)
                                let b0i: Int32 = (p0 & 255)
                                let cmax0: Int32 = (r0i >= g0i ? (r0i >= b0i ? r0i : b0i) : (g0i >= b0i ? g0i : b0i))
                                var rLin: Float = s2l[r0i]
                                var gLin: Float = s2l[g0i]
                                var bLin: Float = s2l[b0i]
                                let cMax0L: Float = kmax(rLin, kmax(gLin, bLin))
                                let cMin0L: Float = kmin(rLin, kmin(gLin, bLin))
                                let chroma0: Float = (cMax0L > 0.015 ? LunaHdrEngine.ss(0.015, 0.045, cMax0L) * LunaHdrEngine.ss(0.32, 0.62, (cMax0L - cMin0L) / cMax0L) : 0.0)
                                let warm0: Float
                                if rLin > 0.015 && rLin > bLin {
                                    let invR0: Float = 1.0 / rLin
                                    let rb0: Float = (rLin - bLin) * invR0
                                    let gb0: Float = LunaHdrEngine.ss(0.05, 0.22, (gLin - bLin) * invR0)
                                    let rg0: Float = LunaHdrEngine.ss(0.10, 0.35, (rLin - gLin) * invR0)
                                    warm0 = LunaHdrEngine.ss(0.015, 0.045, rLin) * LunaHdrEngine.ss(0.32, 0.62, rb0) * kmax(gb0, rg0)
                                } else {
                                    warm0 = 0.0
                                }
                                if cmax0 >= (isStdStrong ? 188 : (isAdvanced ? 214 : 210)) {
                                    let tBaseWhite: Float = ((autoSkipHdr) ? LunaHdrEngine.ss(236.0, 254.0, cmax0.toFloat()) : (isStdStrong) ? LunaHdrEngine.ss(188.0, 236.0, cmax0.toFloat()) : (isAdvanced) ? LunaHdrEngine.ss(214.0, 250.0, cmax0.toFloat()) : (isAuto) ? LunaHdrEngine.ss(212.0, 250.0, cmax0.toFloat()) : LunaHdrEngine.ss(216.0, 252.0, cmax0.toFloat()))
                                    let tBase: Float
                                    if chroma0 <= 1e-4 {
                                        tBase = tBaseWhite
                                    } else {
                                        let y0i: Float = i2f(ushr((77 &* r0i &+ 150 &* g0i &+ 29 &* b0i), 8))
                                        let trueBulb: Float = (isStdStrong ? LunaHdrEngine.ss(178.0, 226.0, y0i) : LunaHdrEngine.ss(195.0, 242.0, y0i))
                                        tBase = tBaseWhite * (1.0 - chroma0) + (tBaseWhite * trueBulb) * chroma0
                                    }
                                    if tBase > 1e-4 {
                                        if midBuf != nil {
                                            let pm: Int32 = midBuf![idxP]
                                            let rmi: Int32 = ((ushr(pm, 16)) & 255)
                                            let gmi: Int32 = ((ushr(pm, 8)) & 255)
                                            let bmi: Int32 = (pm & 255)
                                            let cmaxM: Int32 = (rmi >= gmi ? (rmi >= bmi ? rmi : bmi) : (gmi >= bmi ? gmi : bmi))
                                            var rHi: Float = s2l[rmi] * gainMid
                                            var gHi: Float = s2l[gmi] * gainMid
                                            var bHi: Float = s2l[bmi] * gainMid
                                            if shBuf != nil && cmaxM >= 214 {
                                                let tMid: Float = LunaHdrEngine.ss(214.0, 252.0, cmaxM.toFloat())
                                                let ps: Int32 = shBuf![idxP]
                                                let rSh: Float = s2l[((ushr(ps, 16)) & 255)] * gainShort
                                                let gSh: Float = s2l[((ushr(ps, 8)) & 255)] * gainShort
                                                let bSh: Float = s2l[(ps & 255)] * gainShort
                                                let yMidL: Float = 0.299 * rHi + 0.587 * gHi + 0.114 * bHi
                                                let yShL: Float = 0.299 * rSh + 0.587 * gSh + 0.114 * bSh
                                                let shOk: Float = LunaHdrEngine.ss(0.96, 1.22, yShL / kmax(1e-4, yMidL))
                                                let wSh: Float = tMid * shOk
                                                if wSh > 1e-4 {
                                                    rHi += (kmax(rHi, rSh) - rHi) * wSh
                                                    gHi += (kmax(gHi, gSh) - gHi) * wSh
                                                    bHi += (kmax(bHi, bSh) - bHi) * wSh
                                                }
                                            }
                                            let yBaseL: Float = 0.299 * rLin + 0.587 * gLin + 0.114 * bLin
                                            let yHiL: Float = 0.299 * rHi + 0.587 * gHi + 0.114 * bHi
                                            let hiOk: Float = LunaHdrEngine.ss(0.96, 1.22, yHiL / kmax(1e-4, yBaseL))
                                            let wFuse: Float = tBase * hiOk
                                            if wFuse > 1e-4 {
                                                rLin += (kmax(rLin, rHi) - rLin) * wFuse
                                                gLin += (kmax(gLin, gHi) - gLin) * wFuse
                                                bLin += (kmax(bLin, bHi) - bLin) * wFuse
                                            }
                                        } else if shBuf != nil {
                                            let ps: Int32 = shBuf![idxP]
                                            let rSh: Float = s2l[((ushr(ps, 16)) & 255)] * gainShort
                                            let gSh: Float = s2l[((ushr(ps, 8)) & 255)] * gainShort
                                            let bSh: Float = s2l[(ps & 255)] * gainShort
                                            let yBaseL: Float = 0.299 * rLin + 0.587 * gLin + 0.114 * bLin
                                            let yShL: Float = 0.299 * rSh + 0.587 * gSh + 0.114 * bSh
                                            let hiOk: Float = LunaHdrEngine.ss(0.96, 1.22, yShL / kmax(1e-4, yBaseL))
                                            let wFuse: Float = tBase * hiOk
                                            if wFuse > 1e-4 {
                                                rLin += (kmax(rLin, rSh) - rLin) * wFuse
                                                gLin += (kmax(gLin, gSh) - gLin) * wFuse
                                                bLin += (kmax(bLin, bSh) - bLin) * wFuse
                                            }
                                        }
                                    }
                                } else if liftBuf != nil && cmax0 < 72 {
                                    let pl: Int32 = liftBuf![idxP]
                                    let rLf: Float = s2l[((ushr(pl, 16)) & 255)] * gainLift
                                    let gLf: Float = s2l[((ushr(pl, 8)) & 255)] * gainLift
                                    let bLf: Float = s2l[(pl & 255)] * gainLift
                                    let yBaseL: Float = 0.299 * rLin + 0.587 * gLin + 0.114 * bLin
                                    let yLfL: Float = 0.299 * rLf + 0.587 * gLf + 0.114 * bLf
                                    let ghostOk: Float = 1.0 - LunaHdrEngine.ss(0.025, 0.08, kabs(yLfL - yBaseL))
                                    let shW: Float = (1.0 - LunaHdrEngine.ss(18.0, 70.0, cmax0.toFloat())) * ghostOk * 0.55
                                    rLin += (rLf - rLin) * shW
                                    gLin += (gLf - gLin) * shW
                                    bLin += (bLf - bLin) * shW
                                }
                                let cMaxL: Float = kmax(rLin, kmax(gLin, bLin))
                                let cMinL: Float = kmin(rLin, kmin(gLin, bLin))
                                let chromaW: Float = (cMaxL > 0.015 ? LunaHdrEngine.ss(0.015, 0.045, cMaxL) * LunaHdrEngine.ss(0.32, 0.62, (cMaxL - cMinL) / cMaxL) : 0.0)
                                let warmW: Float
                                if rLin > 0.015 && rLin > bLin {
                                    let invR: Float = 1.0 / rLin
                                    let rbL: Float = (rLin - bLin) * invR
                                    let gbL: Float = LunaHdrEngine.ss(0.05, 0.22, (gLin - bLin) * invR)
                                    let rgL: Float = LunaHdrEngine.ss(0.10, 0.35, (rLin - gLin) * invR)
                                    warmW = LunaHdrEngine.ss(0.015, 0.045, rLin) * LunaHdrEngine.ss(0.32, 0.62, rbL) * kmax(gbL, rgL)
                                } else {
                                    warmW = 0.0
                                }
                                let yLin: Float = 0.299 * rLin + 0.587 * gLin + 0.114 * bLin
                                if yLin > 1e-5 {
                                    let yMapped: Float
                                    if yLin <= knee {
                                        let inv: Float = (1.0 - (yLin / knee)).coerceIn(0.0, 1.0)
                                        let blackFloorGate: Float = LunaHdrEngine.ss(0.005, 0.032, yLin)
                                        let liftCoeff: Float = ((autoSkipHdr) ? 0.0 : (isAuto) ? autoShadowLift * blackFloorGate : (isLight) ? 0.008 * blackFloorGate : (isAdvanced) ? 0.032 * blackFloorGate : 0.010 * blackFloorGate)
                                        let midCoeff: Float = ((autoSkipHdr) ? 0.0 : (isAuto) ? -0.012 : (isLight) ? -0.010 : (isAdvanced) ? -0.008 : -0.018)
                                        let lift: Float = inv * inv * liftCoeff * tStr * yLin / (yLin + 0.045)
                                        let dMid: Float = (yLin - 0.19) / 0.13
                                        let midAnchor: Float = midCoeff * tStr * kexp((-dMid) * dMid) * (yLin / (yLin + 0.06))
                                        var yOutLow: Float = (yLin + lift + midAnchor).coerceAtLeast(0.0)
                                        if isAdvanced {
                                            let toe: Float = LunaHdrEngine.ss(0.0, 0.055, yLin)
                                            yOutLow *= (0.94 + 0.06 * toe)
                                        } else if isStdStrong {
                                            let toe: Float = LunaHdrEngine.ss(0.0, 0.09, yLin)
                                            yOutLow *= (0.90 + 0.10 * toe)
                                        } else if isAuto && autoDec?.profile == LunaHdrEngine.PROFILE_NIGHT_NEON {
                                            let toe: Float = LunaHdrEngine.ss(0.0, 0.07, yLin)
                                            yOutLow *= (0.94 + 0.06 * toe)
                                        }
                                        yMapped = yOutLow
                                    } else if hasHdrPeak {
                                        let u: Float = yLin - knee
                                        let dMidK: Float = (knee - 0.19) / 0.13
                                        let midK: Float = ((isAuto) ? -0.012 : (isLight) ? -0.010 : (isAdvanced) ? -0.008 : -0.018)
                                        let yAtKnee: Float = (knee + midK * tStr * kexp((-dMidK) * dMidK) * (knee / (knee + 0.06))).coerceAtLeast(0.0)
                                        let hr: Float = (highlightCeil - yAtKnee).coerceAtLeast(0.10)
                                        let reinhard: Float = u / (1.0 + u / hr)
                                        let tLog: Float = (kln(1.0 + logK * u) / logDenom).coerceIn(0.0, 1.0)
                                        let logComp: Float = hr * tLog.pow(stdLogPow)
                                        let blend: Float = ((isStdStrong) ? LunaHdrEngine.ss(0.06, 0.70, u) * 0.84 : (isAdvanced) ? LunaHdrEngine.ss(0.25, 1.80, u) * 0.45 : LunaHdrEngine.ss(0.28, 1.15, u) * 0.65)
                                        yMapped = (yAtKnee + reinhard * (1.0 - blend) + logComp * blend).coerceIn(yAtKnee, highlightCeil)
                                    } else {
                                        let u: Float = yLin - knee
                                        let dMidK: Float = (knee - 0.19) / 0.13
                                        let midK: Float = ((autoSkipHdr) ? 0.0 : (isAuto) ? -0.012 : (isLight) ? -0.010 : (isAdvanced) ? -0.008 : -0.018)
                                        let yAtKnee: Float = (knee + midK * tStr * kexp((-dMidK) * dMidK) * (knee / (knee + 0.06))).coerceAtLeast(0.0)
                                        let hrN: Float = (highlightCeil - yAtKnee).coerceAtLeast(0.10)
                                        yMapped = (yAtKnee + hrN * (u / (hrN + u))).coerceIn(yAtKnee, highlightCeil)
                                    }
                                    let yFinal: Float = yMapped
                                    let ratio: Float = yFinal / yLin
                                    var rOut: Float = rLin * ratio
                                    var gOut: Float = gLin * ratio
                                    var bOut: Float = bLin * ratio
                                    let isWarmHighlight: Bool = rOut > bOut * 1.06 && yFinal > 0.34
                                    if hasHdrPeak && ratio < 0.88 && yFinal < 0.72 && !isWarmHighlight && chromaW < 0.99 {
                                        let compGate: Float = LunaHdrEngine.ss(0.88, 0.32, ratio) * (1.0 - LunaHdrEngine.ss(0.52, 0.72, yFinal)) * (1.0 - chromaW * 0.80)
                                        let satScale: Float = 1.0 + 0.14 * tStr * compGate
                                        rOut = (yFinal + (rOut - yFinal) * satScale).coerceAtLeast(0.0)
                                        gOut = (yFinal + (gOut - yFinal) * satScale).coerceAtLeast(0.0)
                                        bOut = (yFinal + (bOut - yFinal) * satScale).coerceAtLeast(0.0)
                                    }
                                    if hasHdrPeak && yFinal > 0.28 && yLin > 0.42 && rOut > gOut && gOut > bOut {
                                        let rb: Float = rOut - bOut
                                        if rb > 0.012 {
                                            let rgFrac: Float = (rOut - gOut) / rb
                                            let peachExcess: Float = LunaHdrEngine.ss(0.22, 0.50, rgFrac)
                                            if peachExcess > 0.005 {
                                                let hiGate: Float = LunaHdrEngine.ss(0.32, 0.58, yFinal) * LunaHdrEngine.ss(0.42, 0.95, yLin)
                                                let fixW: Float = peachExcess * hiGate * 0.88
                                                let bLiftW: Float = LunaHdrEngine.ss(0.60, 0.77, yFinal) * peachExcess * 0.28
                                                let bTgt: Float = bOut + (yFinal - bOut) * bLiftW
                                                let rTgt: Float = ((yFinal - 0.2314 * bTgt) * (1.0 / 0.7686)).coerceIn(0.0, 1.0)
                                                let gTgt: Float = (0.80 * rTgt + 0.20 * bTgt).coerceIn(0.0, 1.0)
                                                rOut += (rTgt - rOut) * fixW
                                                gOut += (gTgt - gOut) * fixW
                                                bOut += (bTgt - bOut) * fixW
                                            }
                                        }
                                    }
                                    if hasHdrPeak && yFinal > 0.725 && rOut > bOut {
                                        let yCur: Float = 0.299 * rOut + 0.587 * gOut + 0.114 * bOut
                                        let coreClean: Float = LunaHdrEngine.ss(0.725, 0.775, yCur) * 0.45
                                        if coreClean > 0.005 {
                                            rOut += (yCur - rOut) * coreClean
                                            gOut += (yCur - gOut) * coreClean
                                            bOut += (yCur - bOut) * coreClean
                                        }
                                    }
                                    let cMaxOut: Float = kmax(rOut, kmax(gOut, bOut))
                                    if cMaxOut > 1.0 {
                                        let yCur2: Float = 0.299 * rOut + 0.587 * gOut + 0.114 * bOut
                                        let desat: Float = ((cMaxOut - 1.0) / (cMaxOut - yCur2 + 1e-4)).coerceIn(0.0, 1.0)
                                        rOut = yCur2 + (rOut - yCur2) * (1.0 - desat)
                                        gOut = yCur2 + (gOut - yCur2) * (1.0 - desat)
                                        bOut = yCur2 + (bOut - yCur2) * (1.0 - desat)
                                    }
                                    let ri: Int32 = LunaHdrEngine.linToSrgb(rOut)
                                    let gi: Int32 = LunaHdrEngine.linToSrgb(gOut)
                                    let bi: Int32 = LunaHdrEngine.linToSrgb(bOut)
                                    baseStrip[idxP] = (-16777216 | (ri &<< 16) | (gi &<< 8) | bi)
                                }
                            }
                        }
                    })
                    if hasHdrPeak && sh >= 3 && w >= 3 {
                        let clarRow: IntArray = IntArray(w)
                        let amt: Float = ((isLight) ? 0.22 : (isAdvanced) ? 0.16 : (isStdStrong) ? 0.30 : 0.24) * tStr
                        let yGateLo: Int32 = ((isLight) ? 178 : (isAdvanced) ? 182 : (isStdStrong) ? 134 : 148)
                        let nbGateLo: Int32 = ((isLight) ? 150 : (isAdvanced) ? 158 : (isStdStrong) ? 116 : 130)
                        let maxDelta: Float = ((isLight) ? 8.0 : (isAdvanced) ? 5.0 : (isStdStrong) ? 7.0 : 6.0)
                        for sy in Swift.stride(from: Int32(1), to: sh &- 1, by: 1) {
                            let rOff: Int32 = sy &* w
                            let rUp: Int32 = rOff &- w
                            let rDn: Int32 = rOff &+ w
                            for x in Swift.stride(from: Int32(1), to: w &- 1, by: 1) {
                                let p: Int32 = baseStrip[rOff &+ x]
                                let ri: Int32 = ((ushr(p, 16)) & 255)
                                let gi: Int32 = ((ushr(p, 8)) & 255)
                                let bi: Int32 = (p & 255)
                                let yc: Int32 = ushr((77 &* ri &+ 150 &* gi &+ 29 &* bi), 8)
                                if yc >= yGateLo {
                                    let pL: Int32 = baseStrip[rOff &+ x &- 1]
                                    let pR: Int32 = baseStrip[rOff &+ x &+ 1]
                                    let pU: Int32 = baseStrip[rUp &+ x]
                                    let pD: Int32 = baseStrip[rDn &+ x]
                                    let t4: Int32 = 77 &* ((ushr(pL, 16)) & 255) &+ 150 &* ((ushr(pL, 8)) & 255)
                                    let yL: Int32 = ushr((t4 &+ 29 &* (pL & 255)), 8)
                                    let t5: Int32 = 77 &* ((ushr(pR, 16)) & 255) &+ 150 &* ((ushr(pR, 8)) & 255)
                                    let yR: Int32 = ushr((t5 &+ 29 &* (pR & 255)), 8)
                                    let t6: Int32 = 77 &* ((ushr(pU, 16)) & 255) &+ 150 &* ((ushr(pU, 8)) & 255)
                                    let yU: Int32 = ushr((t6 &+ 29 &* (pU & 255)), 8)
                                    let t7: Int32 = 77 &* ((ushr(pD, 16)) & 255) &+ 150 &* ((ushr(pD, 8)) & 255)
                                    let yD: Int32 = ushr((t7 &+ 29 &* (pD & 255)), 8)
                                    let minNb: Int32 = kmin(kmin(yL, yR), kmin(yU, yD))
                                    let maxNb: Int32 = kmax(kmax(yL, yR), kmax(yU, yD))
                                    if minNb >= nbGateLo {
                                        let yAvg: Float = i2f(yL &+ yR &+ yU &+ yD) * 0.25
                                        let edgeCalm: Float = (isStdStrong || isAdvanced ? 1.0 - LunaHdrEngine.ss(10.0, 28.0, i2f(maxNb &- minNb)) : 1.0 - LunaHdrEngine.ss(22.0, 56.0, i2f(maxNb &- minNb)))
                                        let gate: Float = LunaHdrEngine.ss(yGateLo.toFloat(), i2f(yGateLo &+ 34), yc.toFloat()) * LunaHdrEngine.ss(nbGateLo.toFloat(), i2f(nbGateLo &+ 35), minNb.toFloat()) * edgeCalm
                                        var delta: Float = ((i2f(yc) - yAvg) * amt * gate).coerceIn((-maxDelta), maxDelta)
                                        if (isStdStrong || isAdvanced) && delta < 0.0 && maxNb > yc &+ 6 {
                                            delta = 0.0
                                        }
                                        let nr: Int32 = f2i(i2f(ri) + delta + 0.5).coerceIn(0, 255)
                                        let ng: Int32 = f2i(i2f(gi) + delta + 0.5).coerceIn(0, 255)
                                        let nb: Int32 = f2i(i2f(bi) + delta + 0.5).coerceIn(0, 255)
                                        clarRow[x] = (-16777216 | (nr &<< 16) | (ng &<< 8) | nb)
                                    } else {
                                        clarRow[x] = p
                                    }
                                } else {
                                    clarRow[x] = p
                                }
                            }
                            System.arraycopy(clarRow, 1, baseStrip, rOff &+ 1, w &- 2)
                        }
                    }
                    outBmp.setPixels(baseStrip, 0, w, 0, y0, w, sh)
                    y0 &+= sh
                    progress?(50 &+ l2i(y0.toLong() &* 48 / i2l(h)))
                }
            }
        }
        progress?(98)
        return outBmp
    }

    static func calibrateLinearGain(_ refPx: IntArray, _ otherPx: IntArray, _ fallbackGain: Float) -> Float {
        let s2l: FloatArray = LunaHdrEngine.SRGB_TO_LIN
        let n: Int32 = kmin(refPx.size, otherPx.size)
        let step: Int32 = kmax(1, n / 12000)
        var logSum: Double = 0.0
        var cnt: Int32 = 0
        var i: Int32 = 0
        while i < n {
            let p0: Int32 = refPx[i]
            let r0: Int32 = ((ushr(p0, 16)) & 255)
            let g0: Int32 = ((ushr(p0, 8)) & 255)
            let b0: Int32 = (p0 & 255)
            let y0: Int32 = ushr((77 &* r0 &+ 150 &* g0 &+ 29 &* b0), 8)
            if (y0 >= 56 && y0 <= 210) {
                let p1: Int32 = otherPx[i]
                let r1: Int32 = ((ushr(p1, 16)) & 255)
                let g1: Int32 = ((ushr(p1, 8)) & 255)
                let b1: Int32 = (p1 & 255)
                let y1: Int32 = ushr((77 &* r1 &+ 150 &* g1 &+ 29 &* b1), 8)
                if (y1 >= 24 && y1 <= 210) {
                    let l0: Float = s2l[y0]
                    let l1: Float = s2l[y1]
                    if l1 > 1e-4 {
                        logSum += kln(f2d(l0 / l1))
                        cnt &+= 1
                    }
                }
            }
            i &+= step
        }
        if cnt < 120 {
            return fallbackGain.coerceIn(0.25, 36.0)
        }
        let est: Float = kexp(logSum / i2d(cnt)).toFloat()
        let lo: Float = (fallbackGain * 0.45).coerceAtLeast(0.25)
        let hi: Float = (fallbackGain * 2.20).coerceAtMost(36.0)
        return est.coerceIn(lo, hi)
    }

    static func estimateHdrPeak(_ basePx: IntArray, _ midPx: IntArray?, _ shortPx: IntArray?, _ gainMid: Float, _ gainShort: Float) -> Float {
        let s2l: FloatArray = LunaHdrEngine.SRGB_TO_LIN
        let n: Int32 = basePx.size
        let step: Int32 = kmax(1, n / 16000)
        let samples: FloatArray = FloatArray((n &+ step &- 1) / step)
        var k: Int32 = 0
        var i: Int32 = 0
        while i < n && k < samples.size {
            let p0: Int32 = basePx[i]
            let r0: Int32 = ((ushr(p0, 16)) & 255)
            let g0: Int32 = ((ushr(p0, 8)) & 255)
            let b0: Int32 = (p0 & 255)
            let cmax0: Int32 = (r0 >= g0 ? (r0 >= b0 ? r0 : b0) : (g0 >= b0 ? g0 : b0))
            var yL: Float = 0.299 * s2l[r0] + 0.587 * s2l[g0] + 0.114 * s2l[b0]
            if cmax0 >= 220 {
                if midPx != nil {
                    let pm: Int32 = midPx![i]
                    let rm: Int32 = ((ushr(pm, 16)) & 255)
                    let gm: Int32 = ((ushr(pm, 8)) & 255)
                    let bm: Int32 = (pm & 255)
                    let cmaxM: Int32 = (rm >= gm ? (rm >= bm ? rm : bm) : (gm >= bm ? gm : bm))
                    var yHi: Float = (0.299 * s2l[rm] + 0.587 * s2l[gm] + 0.114 * s2l[bm]) * gainMid
                    if shortPx != nil && cmaxM >= 220 {
                        let ps: Int32 = shortPx![i]
                        let rs: Int32 = ((ushr(ps, 16)) & 255)
                        let gs: Int32 = ((ushr(ps, 8)) & 255)
                        let bs: Int32 = (ps & 255)
                        yHi = kmax(yHi, (0.299 * s2l[rs] + 0.587 * s2l[gs] + 0.114 * s2l[bs]) * gainShort)
                    }
                    yL = kmax(yL, yHi)
                } else if shortPx != nil {
                    let ps: Int32 = shortPx![i]
                    let rs: Int32 = ((ushr(ps, 16)) & 255)
                    let gs: Int32 = ((ushr(ps, 8)) & 255)
                    let bs: Int32 = (ps & 255)
                    yL = kmax(yL, (0.299 * s2l[rs] + 0.587 * s2l[gs] + 0.114 * s2l[bs]) * gainShort)
                }
            }
            samples[postInc(&k)] = yL
            i &+= step
        }
        if k == 0 {
            return 1.0
        }
        samples.sort(0, k)
        let p999: Float = samples[f2i(i2f(k &- 1) * 0.999).coerceIn(0, k &- 1)]
        return p999.coerceIn(1.0, 20.0)
    }

    static func alignByGradientSubpixel(_ base: IntArray, _ other: IntArray, _ w: Int32, _ h: Int32) -> KPair<Float, Float> {
        let ds: Int32 = kmax(2, kmax(w, h) / 200)
        let sw: Int32 = w / ds
        let sh: Int32 = h / ds
        if sw < 32 || sh < 32 {
            return KPair(Float(0.0), Float(0.0))
        }
        func gradMap(_ px: IntArray) -> FloatArray {
            let y: FloatArray = FloatArray(sw &* sh)
            for gy in Swift.stride(from: Int32(0), to: sh, by: 1) {
                let ro: Int32 = gy &* ds &* w
                let dr: Int32 = gy &* sw
                for gx in Swift.stride(from: Int32(0), to: sw, by: 1) {
                    let p: Int32 = px[ro &+ gx &* ds]
                    let t8: Int32 = 77 &* ((ushr(p, 16)) & 255) &+ 150 &* ((ushr(p, 8)) & 255)
                    let t9: Int32 = ushr((t8 &+ 29 &* (p & 255)), 8)
                    y[dr &+ gx] = i2f(t9)
                }
            }
            let g: FloatArray = FloatArray(sw &* sh)
            var sum: Double = 0.0
            for gy in Swift.stride(from: Int32(1), to: sh &- 1, by: 1) {
                let r: Int32 = gy &* sw
                for gx in Swift.stride(from: Int32(1), to: sw &- 1, by: 1) {
                    let t10: Float = y[r &+ gx &+ 1] - y[r &+ gx &- 1]
                    let t11: Float = y[r &+ sw &+ gx] - y[r &- sw &+ gx]
                    let v: Float = kabs(t10) + kabs(t11)
                    g[r &+ gx] = v
                    sum += f2d(v)
                }
            }
            let mean: Float = d2f(sum / i2d(sw &* sh)).coerceAtLeast(1.0)
            let inv: Float = 1.0 / mean
            for i in g.indices {
                g[i] = kmin(4.0, g[i] * inv)
            }
            return g
        }
        let g0: FloatArray = gradMap(base)
        let g1: FloatArray = gradMap(other)
        let maxR: Int32 = kmin(8, kmin(sw, sh) / 8)
        var bestDx: Int32 = 0
        var bestDy: Int32 = 0
        var bestErr: Float = Float.greatestFiniteMagnitude
        let margin: Int32 = maxR &+ 2
        for dy in Swift.stride(from: (0 &- maxR), through: maxR, by: 1) {
            for dx in Swift.stride(from: (0 &- maxR), through: maxR, by: 1) {
                var err: Float = 0.0
                var y: Int32 = margin
                while y < sh &- margin {
                    let r0: Int32 = y &* sw
                    let r1: Int32 = (y &+ dy) &* sw &+ dx
                    var x: Int32 = margin
                    while x < sw &- margin {
                        err += kabs(g0[r0 &+ x] - g1[r1 &+ x])
                        x &+= 2
                    }
                    y &+= 2
                }
                if err < bestErr {
                    bestErr = err
                    bestDx = dx
                    bestDy = dy
                }
            }
        }
        let cx: Int32 = bestDx &* ds
        let cy: Int32 = bestDy &* ds
        let fineR: Int32 = ds &+ 1
        let fy0: Int32 = kmax(2, kabs(cy) &+ fineR &+ 3)
        let fy1: Int32 = h &- fy0
        let fx0: Int32 = kmax(2, kabs(cx) &+ fineR &+ 3)
        let fx1: Int32 = w &- fx0
        if fy1 &- fy0 <= 32 || fx1 &- fx0 <= 32 {
            return KPair(cx.toFloat(), cy.toFloat())
        }
        func lumaAt(_ arr: IntArray, _ idx: Int32) -> Int32 {
            let p: Int32 = arr[idx]
            let t12: Int32 = 77 &* ((ushr(p, 16)) & 255) &+ 150 &* ((ushr(p, 8)) & 255)
            return ushr((t12 &+ 29 &* (p & 255)), 8)
        }
        let stepY: Int32 = kmax(2, (fy1 &- fy0) / 72)
        let stepX: Int32 = kmax(2, (fx1 &- fx0) / 72)
        var sumA: Double = 1.0
        var sumB: Double = 1.0
        var yS: Int32 = fy0
        while yS < fy1 {
            let r0: Int32 = yS &* w
            let r1: Int32 = (yS &+ cy) &* w &+ cx
            var xS: Int32 = fx0
            while xS < fx1 {
                let t13: Int32 = lumaAt(base, r0 &+ xS &+ 1) &- lumaAt(base, r0 &+ xS &- 1)
                let t14: Int32 = lumaAt(base, r0 &+ w &+ xS) &- lumaAt(base, r0 &- w &+ xS)
                sumA += i2d(kabs(t13) &+ kabs(t14))
                let t15: Int32 = lumaAt(other, r1 &+ xS &+ 1) &- lumaAt(other, r1 &+ xS &- 1)
                let t16: Int32 = lumaAt(other, r1 &+ w &+ xS) &- lumaAt(other, r1 &- w &+ xS)
                sumB += i2d(kabs(t15) &+ kabs(t16))
                xS &+= stepX
            }
            yS &+= stepY
        }
        let invA: Float = d2f(1.0 / sumA)
        let invB: Float = d2f(1.0 / sumB)
        func evalErr(_ dx: Int32, _ dy: Int32) -> Float {
            var err: Float = 0.0
            var y: Int32 = fy0
            while y < fy1 {
                let r0: Int32 = y &* w
                let r1: Int32 = (y &+ dy) &* w &+ dx
                var x: Int32 = fx0
                while x < fx1 {
                    let t17: Int32 = lumaAt(base, r0 &+ x &+ 1) &- lumaAt(base, r0 &+ x &- 1)
                    let t18: Int32 = lumaAt(base, r0 &+ w &+ x) &- lumaAt(base, r0 &- w &+ x)
                    let gA: Float = i2f(kabs(t17) &+ kabs(t18)) * invA
                    let t19: Int32 = lumaAt(other, r1 &+ x &+ 1) &- lumaAt(other, r1 &+ x &- 1)
                    let t20: Int32 = lumaAt(other, r1 &+ w &+ x) &- lumaAt(other, r1 &- w &+ x)
                    let gB: Float = i2f(kabs(t19) &+ kabs(t20)) * invB
                    err += kabs(gA - gB)
                    x &+= stepX
                }
                y &+= stepY
            }
            return err
        }
        let span: Int32 = fineR &* 2 &+ 1
        let errGrid: FloatArray = FloatArray(span &* span)
        var bestIx: Int32 = fineR
        var bestIy: Int32 = fineR
        var fineBestErr: Float = Float.greatestFiniteMagnitude
        for iy in Swift.stride(from: Int32(0), to: span, by: 1) {
            let dy: Int32 = cy &- fineR &+ iy
            for ix in Swift.stride(from: Int32(0), to: span, by: 1) {
                let dx: Int32 = cx &- fineR &+ ix
                let e: Float = evalErr(dx, dy)
                errGrid[iy &* span &+ ix] = e
                if e < fineBestErr {
                    fineBestErr = e
                    bestIx = ix
                    bestIy = iy
                }
            }
        }
        let bDx: Int32 = cx &- fineR &+ bestIx
        let bDy: Int32 = cy &- fineR &+ bestIy
        var subX: Float = 0.0
        if (bestIx >= 1 && bestIx < span &- 1) {
            let eL: Float = errGrid[bestIy &* span &+ bestIx &- 1]
            let eC: Float = errGrid[bestIy &* span &+ bestIx]
            let eR: Float = errGrid[bestIy &* span &+ bestIx &+ 1]
            let denom: Float = eL - 2.0 * eC + eR
            if denom > 1e-6 {
                subX = (0.5 * (eL - eR) / denom).coerceIn(-0.45, 0.45)
            }
        }
        var subY: Float = 0.0
        if (bestIy >= 1 && bestIy < span &- 1) {
            let eU: Float = errGrid[(bestIy &- 1) &* span &+ bestIx]
            let eC: Float = errGrid[bestIy &* span &+ bestIx]
            let eD: Float = errGrid[(bestIy &+ 1) &* span &+ bestIx]
            let denom: Float = eU - 2.0 * eC + eD
            if denom > 1e-6 {
                subY = (0.5 * (eU - eD) / denom).coerceIn(-0.45, 0.45)
            }
        }
        return KPair((i2f(bDx) + subX), (i2f(bDy) + subY))
    }

    static func shiftPixels(_ src: IntArray, _ w: Int32, _ h: Int32, _ dx: Int32, _ dy: Int32, _ cores: Int32) -> IntArray {
        let dst: IntArray = IntArray(w &* h)
        IntStream.range(0, cores).parallel().forEach({ (tid: Int32) -> Void in
            let y0: Int32 = (h &* tid) / cores
            let y1: Int32 = (h &* (tid &+ 1)) / cores
            for y in Swift.stride(from: y0, to: y1, by: 1) {
                let sy: Int32 = (y &+ dy).coerceIn(0, h &- 1) &* w
                let dr: Int32 = y &* w
                for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                    let sx: Int32 = (x &+ dx).coerceIn(0, w &- 1)
                    dst[dr &+ x] = src[sy &+ sx]
                }
            }
        })
        return dst
    }

}

