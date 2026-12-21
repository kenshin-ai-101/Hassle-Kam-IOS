// 由参考项目 LunaFrameEngine.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

struct LunaFrameProposal {
    var normCx: Float
    var normCy: Float
    var cropScale: Float
    var zoomMul: Float
    var caption: String
    var isCloud: Bool
    var suggestedFilterName: String
    var envLabel: String
    var rollMode: Int32
    var targetRollDeg: Float
    var elevMode: Int32
    var poseHint: String
    var alreadyOptimal: Bool
    var needsZoomOut: Bool
    var reconMode: Int32
    var compStyle: Int32
    init(normCx: Float, normCy: Float, cropScale: Float, zoomMul: Float, caption: String, isCloud: Bool, suggestedFilterName: String, envLabel: String, rollMode: Int32 = 0, targetRollDeg: Float = 0.0, elevMode: Int32 = 0, poseHint: String = "", alreadyOptimal: Bool = false, needsZoomOut: Bool = false, reconMode: Int32 = 0, compStyle: Int32 = 0) {
        self.normCx = normCx
        self.normCy = normCy
        self.cropScale = cropScale
        self.zoomMul = zoomMul
        self.caption = caption
        self.isCloud = isCloud
        self.suggestedFilterName = suggestedFilterName
        self.envLabel = envLabel
        self.rollMode = rollMode
        self.targetRollDeg = targetRollDeg
        self.elevMode = elevMode
        self.poseHint = poseHint
        self.alreadyOptimal = alreadyOptimal
        self.needsZoomOut = needsZoomOut
        self.reconMode = reconMode
        self.compStyle = compStyle
    }
    func copy(normCx: Float? = nil, normCy: Float? = nil, cropScale: Float? = nil, zoomMul: Float? = nil, caption: String? = nil, isCloud: Bool? = nil, suggestedFilterName: String? = nil, envLabel: String? = nil, rollMode: Int32? = nil, targetRollDeg: Float? = nil, elevMode: Int32? = nil, poseHint: String? = nil, alreadyOptimal: Bool? = nil, needsZoomOut: Bool? = nil, reconMode: Int32? = nil, compStyle: Int32? = nil) -> LunaFrameProposal {
        LunaFrameProposal(normCx: normCx ?? self.normCx, normCy: normCy ?? self.normCy, cropScale: cropScale ?? self.cropScale, zoomMul: zoomMul ?? self.zoomMul, caption: caption ?? self.caption, isCloud: isCloud ?? self.isCloud, suggestedFilterName: suggestedFilterName ?? self.suggestedFilterName, envLabel: envLabel ?? self.envLabel, rollMode: rollMode ?? self.rollMode, targetRollDeg: targetRollDeg ?? self.targetRollDeg, elevMode: elevMode ?? self.elevMode, poseHint: poseHint ?? self.poseHint, alreadyOptimal: alreadyOptimal ?? self.alreadyOptimal, needsZoomOut: needsZoomOut ?? self.needsZoomOut, reconMode: reconMode ?? self.reconMode, compStyle: compStyle ?? self.compStyle)
    }
}

struct LunaOrientAdvice {
    var recommendPortrait: Bool
    var confidence: Float
    var reason: String
    init(recommendPortrait: Bool, confidence: Float, reason: String) {
        self.recommendPortrait = recommendPortrait
        self.confidence = confidence
        self.reason = reason
    }
    func copy(recommendPortrait: Bool? = nil, confidence: Float? = nil, reason: String? = nil) -> LunaOrientAdvice {
        LunaOrientAdvice(recommendPortrait: recommendPortrait ?? self.recommendPortrait, confidence: confidence ?? self.confidence, reason: reason ?? self.reason)
    }
}

enum LunaFrameEngine {
    static let FILTER_NAMES: KArray<String> = KArray<String>(["CineStill 800T", "Hassle Cinema", "Golden Hour", "XPan Chrome", "Portra 400", "Portrait", "Landscape", "Fuji Film", "Vibrant", "Leica M9", "Vivo Zeiss", "Ektar 100", "Velvia 50", "Mono", "Tri-X 400", "Natural", "Real Color"])
    static let ALLOWED_FILTERS: KSet<String> = KSet<String>(["Hassle Cinema", "Vibrant", "Real Color", "Natural", "Portrait", "Landscape", "XPan Chrome", "Golden Hour", "Mono", "Fuji Film", "Leica M9", "Vivo Zeiss", "Portra 400", "Ektar 100", "Velvia 50", "Tri-X 400", "CineStill 800T"])
    static let ROLL_OK: Int32 = 0
    static let ROLL_FIX_LEVEL: Int32 = 1
    static let ROLL_CREATIVE_RIGHT: Int32 = 2
    static let ROLL_CREATIVE_LEFT: Int32 = 3
    static let ELEV_OK: Int32 = 0
    static let ELEV_LOWER: Int32 = 1
    static let ELEV_RAISE: Int32 = 2
    static let ELEV_EYE_LEVEL: Int32 = 3
    static let RECON_OK: Int32 = 0
    static let RECON_STEP_TO_1X: Int32 = 1
    static let RECON_STEP_TO_WIDE: Int32 = 2
    static let STYLE_THIRDS: Int32 = 0
    static let STYLE_FRAME_IN_FRAME: Int32 = 1
    static let STYLE_LEADING_LINES: Int32 = 2
    static let STYLE_DIAGONAL_CROSS: Int32 = 3
    static let STYLE_TRIANGLE: Int32 = 4
    static let STYLE_CHIAROSCURO: Int32 = 5
    static let STYLE_LAYERED_COLOR: Int32 = 6
    static let DOMAIN_SCENE: Int32 = 0
    static let DOMAIN_OBJECT: Int32 = 1
    static let DOMAIN_PERSON: Int32 = 2
    static let CONTENT_PERSON: Int32 = 0
    static let CONTENT_BUILDING: Int32 = 1
    static let CONTENT_TEMPLE_PAGODA: Int32 = 2
    static let CONTENT_NATURE_TREE: Int32 = 3
    static let CONTENT_LANDSCAPE_SKY: Int32 = 4
    static let CONTENT_STREET_CORRIDOR: Int32 = 5
    static let CONTENT_NIGHT_NEON: Int32 = 6
    static let CONTENT_STILL_LIFE: Int32 = 7
    static let CONTENT_FOOD_DRINK: Int32 = 8
    static let CONTENT_FLOWER_MACRO: Int32 = 9
    static let CONTENT_ANIMAL_PET: Int32 = 10
    static let CONTENT_MINIMAL_SHADOW: Int32 = 11
    struct ContentPrediction {
        var contentClass: Int32
        var confidence: Float
        var secondClass: Int32
        var secondConf: Float
        init(contentClass: Int32, confidence: Float, secondClass: Int32, secondConf: Float) {
            self.contentClass = contentClass
            self.confidence = confidence
            self.secondClass = secondClass
            self.secondConf = secondConf
        }
        func copy(contentClass: Int32? = nil, confidence: Float? = nil, secondClass: Int32? = nil, secondConf: Float? = nil) -> ContentPrediction {
            ContentPrediction(contentClass: contentClass ?? self.contentClass, confidence: confidence ?? self.confidence, secondClass: secondClass ?? self.secondClass, secondConf: secondConf ?? self.secondConf)
        }
    }

    static func contentLabel(_ cls: Int32) -> String {
        return ((cls == LunaFrameEngine.CONTENT_PERSON) ? tr("Người & Chân dung") : (cls == LunaFrameEngine.CONTENT_BUILDING) ? tr("Tòa nhà & Kiến trúc") : (cls == LunaFrameEngine.CONTENT_TEMPLE_PAGODA) ? tr("Chùa & Tháp cổ") : (cls == LunaFrameEngine.CONTENT_NATURE_TREE) ? tr("Cây cối & Tán lá") : (cls == LunaFrameEngine.CONTENT_LANDSCAPE_SKY) ? tr("Phong cảnh & Bầu trời") : (cls == LunaFrameEngine.CONTENT_STREET_CORRIDOR) ? tr("Đường phố & Hành lang") : (cls == LunaFrameEngine.CONTENT_NIGHT_NEON) ? tr("Đêm & Ánh đèn") : (cls == LunaFrameEngine.CONTENT_STILL_LIFE) ? tr("Vật tĩnh & Đồ vật") : (cls == LunaFrameEngine.CONTENT_FOOD_DRINK) ? tr("Đồ ăn & Cà phê") : (cls == LunaFrameEngine.CONTENT_FLOWER_MACRO) ? tr("Hoa & Cận cảnh") : (cls == LunaFrameEngine.CONTENT_ANIMAL_PET) ? tr("Thú cưng & Động vật") : tr("Tối giản & Sáng tối"))
    }

    static func inferSceneContent(_ feats: FloatArray) -> LunaFrameEngine.ContentPrediction {
        let h1: FloatArray = FloatArray(48)
        for j in Swift.stride(from: Int32(0), to: 48, by: 1) {
            var z: Float = SceneContentNetWeights.B1[j]
            for i in Swift.stride(from: Int32(0), to: 24, by: 1) {
                z += feats[i] * SceneContentNetWeights.W1[i &* 48 &+ j]
            }
            h1[j] = (z > 0.0 ? z : 0.0)
        }
        let h2: FloatArray = FloatArray(32)
        for j in Swift.stride(from: Int32(0), to: 32, by: 1) {
            var z: Float = SceneContentNetWeights.B2[j]
            for i in Swift.stride(from: Int32(0), to: 48, by: 1) {
                let hi: Float = h1[i]
                if hi > 0.0 {
                    z += hi * SceneContentNetWeights.W2[i &* 32 &+ j]
                }
            }
            h2[j] = (z > 0.0 ? z : 0.0)
        }
        let out: FloatArray = FloatArray(12)
        var mx: Float = -1e9
        for j in Swift.stride(from: Int32(0), to: 12, by: 1) {
            var z: Float = SceneContentNetWeights.B3[j]
            for i in Swift.stride(from: Int32(0), to: 32, by: 1) {
                let hi: Float = h2[i]
                if hi > 0.0 {
                    z += hi * SceneContentNetWeights.W3[i &* 12 &+ j]
                }
            }
            out[j] = z
            if z > mx {
                mx = z
            }
        }
        var sumExp: Float = 0.0
        let probs: FloatArray = FloatArray(12)
        for j in Swift.stride(from: Int32(0), to: 12, by: 1) {
            let e: Float = kexp(f2d(out[j] - mx)).toFloat()
            probs[j] = e
            sumExp += e
        }
        let inv: Float = 1.0 / sumExp.coerceAtLeast(1e-6)
        var top1: Int32 = 7
        var p1: Float = -1.0
        var top2: Int32 = 1
        var p2: Float = -1.0
        for j in Swift.stride(from: Int32(0), to: 12, by: 1) {
            let p: Float = probs[j] * inv
            if p > p1 {
                top2 = top1
                p2 = p1
                top1 = j
                p1 = p
            } else if p > p2 {
                top2 = j
                p2 = p
            }
        }
        return LunaFrameEngine.ContentPrediction(contentClass: top1, confidence: p1, secondClass: top2, secondConf: p2)
    }

    struct RealFaceInfo {
        var detected: Bool
        var conf: Float
        var cx: Float
        var cy: Float
        var span: Float
        init(detected: Bool, conf: Float, cx: Float, cy: Float, span: Float) {
            self.detected = detected
            self.conf = conf
            self.cx = cx
            self.cy = cy
            self.span = span
        }
        func copy(detected: Bool? = nil, conf: Float? = nil, cx: Float? = nil, cy: Float? = nil, span: Float? = nil) -> RealFaceInfo {
            RealFaceInfo(detected: detected ?? self.detected, conf: conf ?? self.conf, cx: cx ?? self.cx, cy: cy ?? self.cy, span: span ?? self.span)
        }
    }

    static func detectRealFace(_ src: Bitmap) -> LunaFrameEngine.RealFaceInfo {
        var rgb565: Bitmap? = nil
        do {
            defer {
                do {
                    rgb565?.recycle()
                } catch {
                }
            }
            do {
                let maxS: Int32 = 160
                let sc: Float = maxS.toFloat() / i2f(kmax(src.width, src.height).coerceAtLeast(1))
                let rw: Int32 = (f2i(i2f(src.width) * sc) & -2).coerceAtLeast(32)
                let rh: Int32 = (f2i(i2f(src.height) * sc) & -2).coerceAtLeast(32)
                let scaled: Bitmap = (src.width == rw && src.height == rh ? src : Bitmap.createScaledBitmap(src, rw, rh, true))
                rgb565 = scaled.copy(Bitmap.Config.RGB_565, false)
                if scaled !== src {
                    scaled.recycle()
                }
                if rgb565 == nil {
                    return LunaFrameEngine.RealFaceInfo(detected: false, conf: 0.0, cx: 0.5, cy: 0.45, span: 0.2)
                }
                let det: FaceDetector = FaceDetector(rw, rh, 3)
                let faces: KArray<FaceDetector.Face?> = KArray<FaceDetector.Face?>(3) { _ in nil }
                let cnt: Int32 = det.findFaces(rgb565!, faces)
                var bestConf: Float = 0.0
                var bestCx: Float = 0.5
                var bestCy: Float = 0.45
                var bestSpan: Float = 0.22
                let mid: PointF = PointF()
                for k in Swift.stride(from: Int32(0), to: cnt, by: 1) {
                    guard let f = faces[k] else {
                        continue
                    }
                    let c: Float = f.confidence()
                    if c >= 0.40 && c > bestConf {
                        f.getMidPoint(mid)
                        bestConf = c
                        bestCx = (mid.x / i2f(rw)).coerceIn(0.10, 0.90)
                        bestCy = (mid.y / i2f(rh)).coerceIn(0.10, 0.85)
                        bestSpan = ((f.eyesDistance() * 3.1) / i2f(kmin(rw, rh).coerceAtLeast(1))).coerceIn(0.12, 0.65)
                    }
                }
                return LunaFrameEngine.RealFaceInfo(detected: bestConf >= 0.40, conf: bestConf.coerceIn(0.0, 1.0), cx: bestCx, cy: bestCy, span: bestSpan)
            } catch {
                return LunaFrameEngine.RealFaceInfo(detected: false, conf: 0.0, cx: 0.5, cy: 0.45, span: 0.2)
            }
        }
    }

    struct DomainPrediction {
        var domain: Int32
        var pScene: Float
        var pObject: Float
        var pPerson: Float
        var gateFrame: Float
        var gateLeading: Float
        var gateCross: Float
        var gateChiaroscuro: Float
        init(domain: Int32, pScene: Float, pObject: Float, pPerson: Float, gateFrame: Float, gateLeading: Float, gateCross: Float, gateChiaroscuro: Float) {
            self.domain = domain
            self.pScene = pScene
            self.pObject = pObject
            self.pPerson = pPerson
            self.gateFrame = gateFrame
            self.gateLeading = gateLeading
            self.gateCross = gateCross
            self.gateChiaroscuro = gateChiaroscuro
        }
        func copy(domain: Int32? = nil, pScene: Float? = nil, pObject: Float? = nil, pPerson: Float? = nil, gateFrame: Float? = nil, gateLeading: Float? = nil, gateCross: Float? = nil, gateChiaroscuro: Float? = nil) -> DomainPrediction {
            DomainPrediction(domain: domain ?? self.domain, pScene: pScene ?? self.pScene, pObject: pObject ?? self.pObject, pPerson: pPerson ?? self.pPerson, gateFrame: gateFrame ?? self.gateFrame, gateLeading: gateLeading ?? self.gateLeading, gateCross: gateCross ?? self.gateCross, gateChiaroscuro: gateChiaroscuro ?? self.gateChiaroscuro)
        }
    }

    static func inferSceneDomain(_ feats: FloatArray) -> LunaFrameEngine.DomainPrediction {
        let h1: FloatArray = FloatArray(32)
        for j in Swift.stride(from: Int32(0), to: 32, by: 1) {
            var z: Float = SceneDomainNetWeights.B1[j]
            for i in Swift.stride(from: Int32(0), to: 22, by: 1) {
                z += feats[i] * SceneDomainNetWeights.W1[i &* 32 &+ j]
            }
            h1[j] = (z > 0.0 ? z : 0.0)
        }
        let h2: FloatArray = FloatArray(20)
        for j in Swift.stride(from: Int32(0), to: 20, by: 1) {
            var z: Float = SceneDomainNetWeights.B2[j]
            for i in Swift.stride(from: Int32(0), to: 32, by: 1) {
                let hi: Float = h1[i]
                if hi > 0.0 {
                    z += hi * SceneDomainNetWeights.W2[i &* 20 &+ j]
                }
            }
            h2[j] = (z > 0.0 ? z : 0.0)
        }
        let out: FloatArray = FloatArray(7)
        for j in Swift.stride(from: Int32(0), to: 7, by: 1) {
            var z: Float = SceneDomainNetWeights.B3[j]
            for i in Swift.stride(from: Int32(0), to: 20, by: 1) {
                let hi: Float = h2[i]
                if hi > 0.0 {
                    z += hi * SceneDomainNetWeights.W3[i &* 7 &+ j]
                }
            }
            out[j] = z
        }
        let mxD: Float = kmax(out[0], kmax(out[1], out[2]))
        let e0: Float = kexp(f2d(out[0] - mxD)).toFloat()
        let e1: Float = kexp(f2d(out[1] - mxD)).toFloat()
        let e2: Float = kexp(f2d(out[2] - mxD)).toFloat()
        let inv: Float = 1.0 / (e0 + e1 + e2).coerceAtLeast(1e-6)
        let pS: Float = e0 * inv
        let pO: Float = e1 * inv
        let pP: Float = e2 * inv
        let dom: Int32 = ((pP >= pS && pP >= pO) ? LunaFrameEngine.DOMAIN_PERSON : (pO >= pS) ? LunaFrameEngine.DOMAIN_OBJECT : LunaFrameEngine.DOMAIN_SCENE)
        func sig(_ v: Float) -> Float {
            return d2f(1.0 / (1.0 + kexp((-v.toDouble().coerceIn(-15.0, 15.0)))))
        }
        return LunaFrameEngine.DomainPrediction(domain: dom, pScene: pS, pObject: pO, pPerson: pP, gateFrame: sig(out[3]), gateLeading: sig(out[4]), gateCross: sig(out[5]), gateChiaroscuro: sig(out[6]))
    }

    static func inferRecon(_ feats: FloatArray) -> KPair<Int32, Float> {
        let h1: FloatArray = FloatArray(32)
        for j in Swift.stride(from: Int32(0), to: 32, by: 1) {
            var z: Float = ReconNetWeights.B1[j]
            for i in Swift.stride(from: Int32(0), to: 16, by: 1) {
                z += feats[i] * ReconNetWeights.W1[i &* 32 &+ j]
            }
            h1[j] = (z > 0.0 ? z : 0.0)
        }
        let h2: FloatArray = FloatArray(20)
        for j in Swift.stride(from: Int32(0), to: 20, by: 1) {
            var z: Float = ReconNetWeights.B2[j]
            for i in Swift.stride(from: Int32(0), to: 32, by: 1) {
                let hi: Float = h1[i]
                if hi > 0.0 {
                    z += hi * ReconNetWeights.W2[i &* 20 &+ j]
                }
            }
            h2[j] = (z > 0.0 ? z : 0.0)
        }
        let out: FloatArray = FloatArray(3)
        var mx: Float = -1e9
        for j in Swift.stride(from: Int32(0), to: 3, by: 1) {
            var z: Float = ReconNetWeights.B3[j]
            for i in Swift.stride(from: Int32(0), to: 20, by: 1) {
                let hi: Float = h2[i]
                if hi > 0.0 {
                    z += hi * ReconNetWeights.W3[i &* 3 &+ j]
                }
            }
            out[j] = z
            if z > mx {
                mx = z
            }
        }
        var sumExp: Float = 0.0
        var bestIdx: Int32 = 0
        var bestExp: Float = -1.0
        for j in Swift.stride(from: Int32(0), to: 3, by: 1) {
            let e: Float = kexp(f2d(out[j] - mx)).toFloat()
            sumExp += e
            if e > bestExp {
                bestExp = e
                bestIdx = j
            }
        }
        return KPair<Int32, Float>(bestIdx, bestExp / sumExp.coerceAtLeast(1e-6))
    }

    struct PosePrediction {
        var rollMode: Int32
        var targetRollDeg: Float
        var elevMode: Int32
        var poseHint: String
        init(rollMode: Int32, targetRollDeg: Float, elevMode: Int32, poseHint: String) {
            self.rollMode = rollMode
            self.targetRollDeg = targetRollDeg
            self.elevMode = elevMode
            self.poseHint = poseHint
        }
        func copy(rollMode: Int32? = nil, targetRollDeg: Float? = nil, elevMode: Int32? = nil, poseHint: String? = nil) -> PosePrediction {
            PosePrediction(rollMode: rollMode ?? self.rollMode, targetRollDeg: targetRollDeg ?? self.targetRollDeg, elevMode: elevMode ?? self.elevMode, poseHint: poseHint ?? self.poseHint)
        }
    }

    static func inferPose(_ feats: FloatArray, _ rollDeg: Float, _ pitchDeg: Float) -> LunaFrameEngine.PosePrediction {
        let h1: FloatArray = FloatArray(36)
        for j in Swift.stride(from: Int32(0), to: 36, by: 1) {
            var z: Float = PoseNetWeights.B1[j]
            for i in Swift.stride(from: Int32(0), to: 18, by: 1) {
                z += feats[i] * PoseNetWeights.W1[i &* 36 &+ j]
            }
            h1[j] = (z > 0.0 ? z : 0.0)
        }
        let h2: FloatArray = FloatArray(24)
        for j in Swift.stride(from: Int32(0), to: 24, by: 1) {
            var z: Float = PoseNetWeights.B2[j]
            for i in Swift.stride(from: Int32(0), to: 36, by: 1) {
                let hi: Float = h1[i]
                if hi > 0.0 {
                    z += hi * PoseNetWeights.W2[i &* 24 &+ j]
                }
            }
            h2[j] = (z > 0.0 ? z : 0.0)
        }
        let out: FloatArray = FloatArray(9)
        for j in Swift.stride(from: Int32(0), to: 9, by: 1) {
            var z: Float = PoseNetWeights.B3[j]
            for i in Swift.stride(from: Int32(0), to: 24, by: 1) {
                let hi: Float = h2[i]
                if hi > 0.0 {
                    z += hi * PoseNetWeights.W3[i &* 9 &+ j]
                }
            }
            out[j] = z
        }
        var rMode: Int32 = 0
        var rBest: Float = out[0]
        for i in Swift.stride(from: Int32(1), to: 4, by: 1) {
            if out[i] > rBest {
                rBest = out[i]
                rMode = i
            }
        }
        var eMode: Int32 = 0
        var eBest: Float = out[4]
        for i in Swift.stride(from: Int32(1), to: 4, by: 1) {
            if out[4 &+ i] > eBest {
                eBest = out[4 &+ i]
                eMode = i
            }
        }
        var tRoll: Float = (out[8] * 15.0).coerceIn(-14.0, 14.0)
        if rMode == LunaFrameEngine.ROLL_FIX_LEVEL {
            tRoll = 0.0
            if kabs(rollDeg) < 2.8 {
                rMode = LunaFrameEngine.ROLL_OK
            }
        } else if rMode == LunaFrameEngine.ROLL_CREATIVE_RIGHT {
            tRoll = tRoll.coerceIn(9.0, 13.0)
            if kabs(rollDeg - tRoll) < 3.0 {
                rMode = LunaFrameEngine.ROLL_OK
            }
        } else if rMode == LunaFrameEngine.ROLL_CREATIVE_LEFT {
            tRoll = (-kabs(tRoll)).coerceIn(-13.0, -9.0)
            if kabs(rollDeg - tRoll) < 3.0 {
                rMode = LunaFrameEngine.ROLL_OK
            }
        } else {
            tRoll = 0.0
        }
        if eMode == LunaFrameEngine.ELEV_EYE_LEVEL && kabs(pitchDeg) < 7.5 {
            eMode = LunaFrameEngine.ELEV_OK
        }
        let parts: KList<String> = KList<String>(2)
        if rMode == LunaFrameEngine.ROLL_FIX_LEVEL {
            let deg: Int32 = kabs(rollDeg).toInt().coerceAtLeast(3)
            _ = parts.add((rollDeg > 0.0 ? tr("Xoay phải {0}° cho thẳng", deg) : tr("Xoay trái {0}° cho thẳng", deg)))
        } else if rMode == LunaFrameEngine.ROLL_CREATIVE_RIGHT {
            _ = parts.add(tr("Nghiêng +{0}° góc nghệ thuật", kabs(tRoll).toInt()))
        } else if rMode == LunaFrameEngine.ROLL_CREATIVE_LEFT {
            _ = parts.add(tr("Nghiêng -{0}° góc nghệ thuật", kabs(tRoll).toInt()))
        }
        if eMode == LunaFrameEngine.ELEV_LOWER {
            _ = parts.add(tr("Hạ thấp máy, hướng lên nhẹ"))
        } else if eMode == LunaFrameEngine.ELEV_RAISE {
            _ = parts.add(tr("Nâng cao máy, góc 45°"))
        } else if eMode == LunaFrameEngine.ELEV_EYE_LEVEL {
            _ = parts.add(tr("Giữ máy ngang tầm mắt"))
        }
        return LunaFrameEngine.PosePrediction(rollMode: rMode, targetRollDeg: tRoll, elevMode: eMode, poseHint: parts.joinToString(" · "))
    }

    struct ScenePrediction {
        var filterName: String
        var envLabel: String
        var compStrategy: Int32
        var targetEqMm: Float
        var optimalProb: Float
        init(filterName: String, envLabel: String, compStrategy: Int32, targetEqMm: Float, optimalProb: Float) {
            self.filterName = filterName
            self.envLabel = envLabel
            self.compStrategy = compStrategy
            self.targetEqMm = targetEqMm
            self.optimalProb = optimalProb
        }
        func copy(filterName: String? = nil, envLabel: String? = nil, compStrategy: Int32? = nil, targetEqMm: Float? = nil, optimalProb: Float? = nil) -> ScenePrediction {
            ScenePrediction(filterName: filterName ?? self.filterName, envLabel: envLabel ?? self.envLabel, compStrategy: compStrategy ?? self.compStrategy, targetEqMm: targetEqMm ?? self.targetEqMm, optimalProb: optimalProb ?? self.optimalProb)
        }
    }

    static func envLabelForFilter(idx: Int32, isPortrait: Bool = false) -> String {
        return ((idx == 0) ? tr("Đêm & Ánh đèn") : (idx == 1) ? (isPortrait ? tr("Chân dung điện ảnh") : tr("Thiếu sáng điện ảnh")) : (idx == 2) ? tr("Nắng vàng") : (idx == 3) ? tr("Sáng lạnh / Tuyết") : (idx == 4) ? tr("Chân dung ấm") : (idx == 5) ? tr("Chân dung cận cảnh") : (idx == 6) ? tr("Phong cảnh") : (idx == 7) ? tr("Thiên nhiên") : (idx == 8) ? tr("Màu sắc rực rỡ") : (idx == 9) ? tr("Kiến trúc & Đường phố") : (idx == 10) ? (isPortrait ? tr("Chân dung trong trẻo") : tr("Đô thị hiện đại")) : (idx == 11) ? tr("Tông ấm rực film") : (idx == 12) ? tr("Cảnh sắc đậm đà") : (idx == 13) ? tr("Đơn sắc tối giản") : (idx == 14) ? tr("Tương phản kịch tính") : (idx == 15) ? tr("Ánh sáng dịu nhẹ") : tr("Ánh sáng tự nhiên"))
    }

    static func inferColorFilter(feats: FloatArray, candidateOffset: Int32, domain: Int32 = LunaFrameEngine.DOMAIN_SCENE) -> KPair<String, String> {
        let h1: FloatArray = FloatArray(48)
        for j in Swift.stride(from: Int32(0), to: 48, by: 1) {
            var z: Float = ColorNetWeights.B1[j]
            for i in Swift.stride(from: Int32(0), to: 22, by: 1) {
                z += feats[i] * ColorNetWeights.W1[i &* 48 &+ j]
            }
            h1[j] = (z > 0.0 ? z : 0.0)
        }
        let h2: FloatArray = FloatArray(32)
        for j in Swift.stride(from: Int32(0), to: 32, by: 1) {
            var z: Float = ColorNetWeights.B2[j]
            for i in Swift.stride(from: Int32(0), to: 48, by: 1) {
                let hi: Float = h1[i]
                if hi > 0.0 {
                    z += hi * ColorNetWeights.W2[i &* 32 &+ j]
                }
            }
            h2[j] = (z > 0.0 ? z : 0.0)
        }
        let logits: FloatArray = FloatArray(17)
        var maxLogit: Float = -1e9
        for j in Swift.stride(from: Int32(0), to: 17, by: 1) {
            var z: Float = ColorNetWeights.B3[j]
            for i in Swift.stride(from: Int32(0), to: 32, by: 1) {
                let hi: Float = h2[i]
                if hi > 0.0 {
                    z += hi * ColorNetWeights.W3[i &* 17 &+ j]
                }
            }
            let isPortCheck: Bool = domain == LunaFrameEngine.DOMAIN_PERSON
            let adjZ: Float
            if j == 9 && isPortCheck {
                adjZ = z - 3.60
            } else if j == 9 {
                adjZ = z - 0.85
            } else if j == 5 && !isPortCheck {
                adjZ = z - 5.00
            } else if j == 4 && !isPortCheck {
                adjZ = z - 2.40
            } else if j == 10 && domain == LunaFrameEngine.DOMAIN_OBJECT {
                adjZ = z - 1.60
            } else if (j == 15 || j == 16 || j == 7) && domain == LunaFrameEngine.DOMAIN_OBJECT {
                adjZ = z + 0.45
            } else if (j == 10 || j == 4 || j == 5) && isPortCheck {
                adjZ = z + 0.40
            } else {
                adjZ = z
            }
            logits[j] = adjZ
            if adjZ > maxLogit {
                maxLogit = adjZ
            }
        }
        let probs: FloatArray = FloatArray(17)
        var sumExp: Float = 0.0
        for j in Swift.stride(from: Int32(0), to: 17, by: 1) {
            let e: Float = kexp(f2d(logits[j] - maxLogit)).toFloat()
            probs[j] = e
            sumExp += e
        }
        var top1: Int32 = 16
        var p1: Float = -1.0
        var top2: Int32 = 15
        var p2: Float = -1.0
        let inv: Float = 1.0 / sumExp.coerceAtLeast(1e-6)
        for j in Swift.stride(from: Int32(0), to: 17, by: 1) {
            let p: Float = probs[j] * inv
            if p > p1 {
                top2 = top1
                p2 = p1
                top1 = j
                p1 = p
            } else if p > p2 {
                top2 = j
                p2 = p
            }
        }
        let isPortrait: Bool = domain == LunaFrameEngine.DOMAIN_PERSON
        let chosen: Int32
        if isPortrait && candidateOffset > 0 && (candidateOffset % 2 == 1) {
            if top1 == 10 {
                let cinemaIds: IntArray = IntArray([1, 0, 2, 4, 14])
                var bestCin: Int32 = 1
                var bestLogit: Float = -1e9
                for cid in cinemaIds {
                    if logits[cid] > bestLogit {
                        bestLogit = logits[cid]
                        bestCin = cid
                    }
                }
                chosen = bestCin
            } else {
                chosen = 10
            }
        } else {
            chosen = (candidateOffset > 0 && (candidateOffset % 2 == 1) && p2 >= 0.14 ? top2 : top1)
        }
        let label: String = (domain == LunaFrameEngine.DOMAIN_OBJECT && IntArray([4, 5, 10, 15, 16]).contains(chosen) ? tr("Tĩnh vật & Đồ vật") : LunaFrameEngine.envLabelForFilter(idx: chosen, isPortrait: isPortrait))
        return KPair<String, String>(LunaFrameEngine.FILTER_NAMES[chosen], label)
    }

    static let ASPECT_4_3: Int32 = 0
    static let ASPECT_16_9: Int32 = 1
    static let ASPECT_XPAN: Int32 = 2
    static func inferNeural(feats: FloatArray, aspectMode: Int32 = LunaFrameEngine.ASPECT_4_3) -> LunaFrameEngine.ScenePrediction {
        let w1: FloatArray = ((aspectMode == LunaFrameEngine.ASPECT_16_9) ? FrameNet16x9Weights.W1 : (aspectMode == LunaFrameEngine.ASPECT_XPAN) ? FrameNetXpanWeights.W1 : FrameNet4x3Weights.W1)
        let b1: FloatArray = ((aspectMode == LunaFrameEngine.ASPECT_16_9) ? FrameNet16x9Weights.B1 : (aspectMode == LunaFrameEngine.ASPECT_XPAN) ? FrameNetXpanWeights.B1 : FrameNet4x3Weights.B1)
        let w2: FloatArray = ((aspectMode == LunaFrameEngine.ASPECT_16_9) ? FrameNet16x9Weights.W2 : (aspectMode == LunaFrameEngine.ASPECT_XPAN) ? FrameNetXpanWeights.W2 : FrameNet4x3Weights.W2)
        let b2: FloatArray = ((aspectMode == LunaFrameEngine.ASPECT_16_9) ? FrameNet16x9Weights.B2 : (aspectMode == LunaFrameEngine.ASPECT_XPAN) ? FrameNetXpanWeights.B2 : FrameNet4x3Weights.B2)
        let w3: FloatArray = ((aspectMode == LunaFrameEngine.ASPECT_16_9) ? FrameNet16x9Weights.W3 : (aspectMode == LunaFrameEngine.ASPECT_XPAN) ? FrameNetXpanWeights.W3 : FrameNet4x3Weights.W3)
        let b3: FloatArray = ((aspectMode == LunaFrameEngine.ASPECT_16_9) ? FrameNet16x9Weights.B3 : (aspectMode == LunaFrameEngine.ASPECT_XPAN) ? FrameNetXpanWeights.B3 : FrameNet4x3Weights.B3)
        let h1: FloatArray = FloatArray(40)
        for j in Swift.stride(from: Int32(0), to: 40, by: 1) {
            var z: Float = b1[j]
            for i in Swift.stride(from: Int32(0), to: 20, by: 1) {
                z += feats[i] * w1[i &* 40 &+ j]
            }
            h1[j] = (z > 0.0 ? z : 0.0)
        }
        let h2: FloatArray = FloatArray(28)
        for j in Swift.stride(from: Int32(0), to: 28, by: 1) {
            var z: Float = b2[j]
            for i in Swift.stride(from: Int32(0), to: 40, by: 1) {
                let hi: Float = h1[i]
                if hi > 0.0 {
                    z += hi * w2[i &* 28 &+ j]
                }
            }
            h2[j] = (z > 0.0 ? z : 0.0)
        }
        let out: FloatArray = FloatArray(10)
        for j in Swift.stride(from: Int32(0), to: 10, by: 1) {
            var z: Float = b3[j]
            for i in Swift.stride(from: Int32(0), to: 28, by: 1) {
                let hi: Float = h2[i]
                if hi > 0.0 {
                    z += hi * w3[i &* 10 &+ j]
                }
            }
            out[j] = z
        }
        var bestC: Int32 = 0
        var bestCv: Float = out[0]
        for i in Swift.stride(from: Int32(1), to: 8, by: 1) {
            if out[i] > bestCv {
                bestCv = out[i]
                bestC = i
            }
        }
        let targetEqMm: Float = (out[8] * 100.0).coerceIn(13.0, 125.0)
        let optLogit: Double = out[9].toDouble().coerceIn(-15.0, 15.0)
        let optimalProb: Float = d2f(1.0 / (1.0 + kexp((-optLogit))))
        return LunaFrameEngine.ScenePrediction(filterName: "Real Color", envLabel: tr("Ánh sáng tự nhiên"), compStrategy: bestC, targetEqMm: targetEqMm, optimalProb: optimalProb)
    }

    static func rotateUpright(_ src: Bitmap, _ cwDeg: Int32) -> Bitmap {
        let rot: Int32 = ((cwDeg % 360) &+ 360) % 360
        if rot == 0 {
            return src
        }
        do {
            let mat: Matrix = ({ (this_: Matrix) -> Matrix in
                _ = this_.postRotate(rot.toFloat())
                return this_
            })(Matrix())
            return Bitmap.createBitmap(src, 0, 0, src.width, src.height, mat, true)
        } catch {
            return src
        }
    }

    static func mapUprightToViewfinder(_ uX: Float, _ uY: Float, _ cwDeg: Int32) -> KPair<Float, Float> {
        let s1: Int32 = ((cwDeg % 360) &+ 360) % 360
        if s1 == 90 {
            return KPair<Float, Float>(uY, 1.0 - uX)
        } else if s1 == 180 {
            return KPair<Float, Float>(1.0 - uX, 1.0 - uY)
        } else if s1 == 270 {
            return KPair<Float, Float>(1.0 - uY, uX)
        } else {
            return KPair<Float, Float>(uX, uY)
        }
    }

    static func analyzeOrientation(src: Bitmap, pitchDeg: Float = 0.0, uprightCwDeg: Int32 = 0) -> LunaOrientAdvice {
        let up: Bitmap = LunaFrameEngine.rotateUpright(src, uprightCwDeg)
        do {
            defer {
                if up !== src {
                    do {
                        up.recycle()
                    } catch {
                    }
                }
            }
            do {
                let maxSide: Int32 = 96
                let scale: Float = maxSide.toFloat() / i2f(kmax(up.width, up.height).coerceAtLeast(1))
                let w: Int32 = kmax(32, f2i(i2f(up.width) * scale))
                let h: Int32 = kmax(32, f2i(i2f(up.height) * scale))
                let bmp: Bitmap = (up.width == w && up.height == h ? up : Bitmap.createScaledBitmap(up, w, h, true))
                let px: IntArray = IntArray(w &* h)
                bmp.getPixels(px, 0, w, 0, 0, w, h)
                if bmp !== up {
                    bmp.recycle()
                }
                let luma: FloatArray = FloatArray(w &* h)
                let sat: FloatArray = FloatArray(w &* h)
                var sumL: Float = 0.0
                var sumL2: Float = 0.0
                var sumSat: Float = 0.0
                var sumWarm: Float = 0.0
                var topBlue: Int32 = 0
                var topOvercast: Int32 = 0
                var topCount: Int32 = 0
                var greenPts: Int32 = 0
                var skinHits: Int32 = 0
                var centerPts: Int32 = 0
                let rf: FloatArray = FloatArray(w &* h)
                let gf: FloatArray = FloatArray(w &* h)
                let bf: FloatArray = FloatArray(w &* h)
                for y in Swift.stride(from: Int32(0), to: h, by: 1) {
                    let inTop: Bool = y < f2i(i2f(h) * 0.35)
                    let inCenterY: Bool = (y >= (h / 5) && y <= (h &* 4 / 5))
                    let row: Int32 = y &* w
                    for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                        let i: Int32 = row &+ x
                        let c: Int32 = px[i]
                        let r: Float = i2f(Color.red(c)) / 255.0
                        let g: Float = i2f(Color.green(c)) / 255.0
                        let b: Float = i2f(Color.blue(c)) / 255.0
                        rf[i] = r
                        gf[i] = g
                        bf[i] = b
                        let l: Float = 0.299 * r + 0.587 * g + 0.114 * b
                        luma[i] = l
                        let mx: Float = kmax(r, kmax(g, b))
                        let mn: Float = kmin(r, kmin(g, b))
                        let sv: Float = (mx > 0.01 ? (mx - mn) / mx : 0.0)
                        sat[i] = sv
                        sumL += l
                        sumL2 += l * l
                        sumSat += sv
                        sumWarm += (r - b)
                        if inTop {
                            topCount &+= 1
                            if b > r + 0.07 && b > g - 0.02 && l > 0.34 {
                                topBlue &+= 1
                            } else if l > 0.62 && sv < 0.14 {
                                topOvercast &+= 1
                            }
                        }
                        if g > r + 0.045 && g > b + 0.045 && sv > 0.15 && (l >= 0.12 && l <= 0.82) {
                            greenPts &+= 1
                        }
                        if inCenterY && (x >= (w / 5) && x <= (w &* 4 / 5)) {
                            centerPts &+= 1
                            let cb: Float = (b - l) * 255.0
                            let cr: Float = (r - l) * 255.0
                            let rgDiff: Float = r - g
                            let gbDiff: Float = g - b
                            let notYellowWall: Bool = rgDiff > 0.045 && (gbDiff / rgDiff.coerceAtLeast(0.01)) < 2.2
                            if (l >= 0.24 && l <= 0.84) && (cb >= -26.0 && cb <= -4.0) && (cr >= 10.0 && cr <= 34.0) && notYellowWall && (sv >= 0.12 && sv <= 0.48) {
                                skinHits &+= 1
                            }
                        }
                    }
                }
                var vertHits: Int32 = 0
                var horizHits: Int32 = 0
                var diagHits: Int32 = 0
                var fgEnergySum: Float = 0.0
                var bgClutterSum: Float = 0.0
                let subjMap: FloatArray = FloatArray(w &* h)
                let edge: FloatArray = FloatArray(w &* h)
                for y in Swift.stride(from: Int32(1), to: h &- 1, by: 1) {
                    let ny: Float = y.toFloat() / i2f(h)
                    let row: Int32 = y &* w
                    for x in Swift.stride(from: Int32(1), to: w &- 1, by: 1) {
                        let nx: Float = x.toFloat() / i2f(w)
                        let idx: Int32 = row &+ x
                        let gx: Float = kabs(luma[idx &+ 1] - luma[idx &- 1])
                        let gy: Float = kabs(luma[idx &+ w] - luma[idx &- w])
                        let ed: Float = kmin(1.0, (gx + gy) * 1.9)
                        edge[idx] = ed
                        if gx > 0.11 && gy < 0.045 {
                            vertHits &+= 1
                        }
                        if gy > 0.11 && gx < 0.045 {
                            horizHits &+= 1
                        }
                        if gx > 0.08 && gy > 0.08 {
                            diagHits &+= 1
                        }
                        if (ny > 0.70 || nx < 0.18 || nx > 0.82) && ed > 0.14 && luma[idx] < 0.65 {
                            fgEnergySum += (ed * (1.1 - luma[idx])).coerceIn(0.0, 1.0)
                        }
                        let dxC: Float = (nx - 0.5) / 0.5
                        let dyC: Float = (ny - 0.48) / 0.52
                        let centerPrior: Float = (1.0 - 0.35 * (dxC * dxC + dyC * dyC)).coerceIn(0.30, 1.0)
                        subjMap[idx] = (ed * 0.55 + sat[idx] * 0.45) * centerPrior
                        bgClutterSum += ed
                    }
                }
                let sorted: FloatArray = ({ (this_: FloatArray) -> FloatArray in
                    this_.sort()
                    return this_
                })(subjMap.clone())
                let thresh: Float = sorted[f2i(i2f(sorted.size) * 0.86).coerceIn(0, sorted.lastIndex)].coerceAtLeast(0.08)
                var sumW: Float = 0.0
                var sumX: Float = 0.0
                var sumY: Float = 0.0
                var sumX2: Float = 0.0
                var sumY2: Float = 0.0
                for y in Swift.stride(from: Int32(2), to: h &- 2, by: 1) {
                    let row: Int32 = y &* w
                    for x in Swift.stride(from: Int32(2), to: w &- 2, by: 1) {
                        let v: Float = subjMap[row &+ x]
                        if v >= thresh {
                            let wt: Float = v - thresh + 0.03
                            let nx: Float = x.toFloat() / i2f(w)
                            let ny: Float = y.toFloat() / i2f(h)
                            sumW += wt
                            sumX += nx * wt
                            sumY += ny * wt
                            sumX2 += nx * nx * wt
                            sumY2 += ny * ny * wt
                        }
                    }
                }
                let cx: Float = (sumW > 1e-3 ? sumX / sumW : 0.5)
                let cy: Float = (sumW > 1e-3 ? sumY / sumW : 0.5)
                let stdX: Float = (sumW > 1e-3 ? ksqrt(kmax(0.002, sumX2 / sumW - cx * cx)) : 0.15)
                let stdY: Float = (sumW > 1e-3 ? ksqrt(kmax(0.002, sumY2 / sumW - cy * cy)) : 0.15)
                let n: Float = px.size.coerceAtLeast(1).toFloat()
                let meanL: Float = sumL / n
                let stdL: Float = ksqrt(kmax(0.0, sumL2 / n - meanL * meanL))
                let meanSat: Float = sumSat / n
                let meanWarm: Float = sumWarm / n
                let topBlueFrac: Float = i2f(topBlue) / topCount.coerceAtLeast(1).toFloat()
                let topOvercastFrac: Float = i2f(topOvercast) / topCount.coerceAtLeast(1).toFloat()
                let greenFrac: Float = i2f(greenPts) / n
                let rawSkin: Float = i2f(skinHits) / centerPts.coerceAtLeast(1).toFloat()
                let trueSkin: Float = (rawSkin > 0.55 ? 0.02 : rawSkin)
                let vertEdge: Float = ((i2f(vertHits) / n) * 6.5).coerceIn(0.0, 1.0)
                let horizEdge: Float = ((i2f(horizHits) / n) * 6.5).coerceIn(0.0, 1.0)
                let diagEdge: Float = ((i2f(diagHits) / n) * 5.8).coerceIn(0.0, 1.0)
                let edgeRatioVH: Float = vertEdge / (vertEdge + horizEdge + 0.01)
                let subjAspect: Float = stdY / (stdX + stdY + 0.01)
                let fgDepth: Float = ((fgEnergySum / (n * 0.35)) * 2.4).coerceIn(0.0, 1.0)
                let bgClutter: Float = ((bgClutterSum / n) * 3.0).coerceIn(0.0, 1.0)
                let pitchNorm: Float = (pitchDeg / 45.0).coerceIn(-1.0, 1.0)
                let f: FloatArray = FloatArray([meanL, stdL, meanSat, meanWarm, topBlueFrac, topOvercastFrac, greenFrac, trueSkin, vertEdge, horizEdge, diagEdge, edgeRatioVH, stdX, stdY, subjAspect, fgDepth, bgClutter, pitchNorm])
                let h1: FloatArray = FloatArray(32)
                for j in Swift.stride(from: Int32(0), to: 32, by: 1) {
                    var z: Float = OrientNetWeights.B1[j]
                    for i in Swift.stride(from: Int32(0), to: 18, by: 1) {
                        z += f[i] * OrientNetWeights.W1[i &* 32 &+ j]
                    }
                    h1[j] = (z > 0.0 ? z : 0.0)
                }
                let h2: FloatArray = FloatArray(20)
                for j in Swift.stride(from: Int32(0), to: 20, by: 1) {
                    var z: Float = OrientNetWeights.B2[j]
                    for i in Swift.stride(from: Int32(0), to: 32, by: 1) {
                        let hi: Float = h1[i]
                        if hi > 0.0 {
                            z += hi * OrientNetWeights.W2[i &* 20 &+ j]
                        }
                    }
                    h2[j] = (z > 0.0 ? z : 0.0)
                }
                var z0: Float = OrientNetWeights.B3[0]
                var z1: Float = OrientNetWeights.B3[1]
                for i in Swift.stride(from: Int32(0), to: 20, by: 1) {
                    let hi: Float = h2[i]
                    if hi > 0.0 {
                        z0 += hi * OrientNetWeights.W3[i &* 2]
                        z1 += hi * OrientNetWeights.W3[i &* 2 &+ 1]
                    }
                }
                let mxZ: Float = kmax(z0, z1)
                let e0: Float = kexp(f2d(z0 - mxZ)).toFloat()
                let e1: Float = kexp(f2d(z1 - mxZ)).toFloat()
                let pPort: Float = e1 / (e0 + e1).coerceAtLeast(1e-6)
                let recPort: Bool = pPort >= 0.5
                let conf: Float = (recPort ? pPort : 1.0 - pPort)
                let reason: String = (recPort ? ((trueSkin > 0.10) ? tr("Chân dung dáng đứng, chụp dọc nổi bật hơn") : (vertEdge > horizEdge * 1.25) ? tr("Chủ thể vươn cao, chụp dọc lấy trọn chiều sâu") : tr("Bố cục dọc gọn gàng, tôn chủ thể hơn")) : ((horizEdge > vertEdge * 1.25) ? tr("Đường chân trời rộng, chụp ngang thoáng đãng hơn") : (trueSkin > 0.10) ? tr("Khung ngang cân đối chủ thể và không gian") : tr("Bối cảnh trải rộng, chụp ngang giàu chiều sâu hơn")))
                return LunaOrientAdvice(recommendPortrait: recPort, confidence: conf, reason: reason)
            }
        }
    }

    static func analyze(bmp: Bitmap, currentZoom: Float, maxZoom: Float, currentEq35Mm: Float, geminiApiKey: String, langCode: String, candidateOffset: Int32 = 0, rollDeg: Float = 0.0, pitchDeg: Float = 0.0, uprightCwDeg: Int32 = 0, allowRecon: Bool = true, hasTele: Bool = false, teleBaseEqMm: Float = 0.0) -> KList<LunaFrameProposal> {
        let upBmp: Bitmap = LunaFrameEngine.rotateUpright(bmp, uprightCwDeg)
        do {
            defer {
                if upBmp !== bmp {
                    do {
                        upBmp.recycle()
                    } catch {
                    }
                }
            }
            do {
                let offlineRaw: KList<LunaFrameProposal> = LunaFrameEngine.analyzeOffline(src: upBmp, currentZoom: currentZoom, maxZoom: maxZoom, currentEq35Mm: currentEq35Mm, candidateOffset: candidateOffset, rollDeg: rollDeg, pitchDeg: pitchDeg, allowRecon: allowRecon, hasTele: hasTele, teleBaseEqMm: teleBaseEqMm)
                let offline: KList<LunaFrameProposal> = (uprightCwDeg % 360 == 0 ? offlineRaw : offlineRaw.map({ (p: LunaFrameProposal) -> LunaFrameProposal in
                    let d2: KPair<Float, Float> = LunaFrameEngine.mapUprightToViewfinder(p.normCx, p.normCy, uprightCwDeg)
                    let vx: Float = d2.first
                    let vy: Float = d2.second
                    return p.copy(normCx: vx, normCy: vy)
                }))
                let fallback: LunaFrameProposal? = offline.firstOrNull()
                return offline
            }
        }
    }

    static func analyzeOffline(src: Bitmap, currentZoom: Float, maxZoom: Float, currentEq35Mm: Float, candidateOffset: Int32, rollDeg: Float = 0.0, pitchDeg: Float = 0.0, allowRecon: Bool = true, hasTele: Bool = false, teleBaseEqMm: Float = 0.0) -> KList<LunaFrameProposal> {
        let w: Int32 = 128
        let h: Int32 = kmax(48, f2i(src.height.toFloat() * i2f(w) / i2f(src.width.coerceAtLeast(1))).coerceAtMost(128))
        let bmp: Bitmap = (src.width == w && src.height == h ? src : Bitmap.createScaledBitmap(src, w, h, true))
        let px: IntArray = IntArray(w &* h)
        bmp.getPixels(px, 0, w, 0, 0, w, h)
        if bmp !== src {
            bmp.recycle()
        }
        let rf: FloatArray = FloatArray(w &* h)
        let gf: FloatArray = FloatArray(w &* h)
        let bf: FloatArray = FloatArray(w &* h)
        let luma: FloatArray = FloatArray(w &* h)
        let sat: FloatArray = FloatArray(w &* h)
        var sumL: Float = 0.0
        var sumL2: Float = 0.0
        var sumSat: Float = 0.0
        var sumSat2: Float = 0.0
        var sumWarm: Float = 0.0
        var sumTint: Float = 0.0
        var brightPts: Int32 = 0
        var darkPts: Int32 = 0
        var midPts: Int32 = 0
        var hueRO: Int32 = 0
        var hueYG: Int32 = 0
        var hueGT: Int32 = 0
        var hueBC: Int32 = 0
        var huePP: Int32 = 0
        var topBlue: Int32 = 0
        var topOvercast: Int32 = 0
        var topCount: Int32 = 0
        var greenPts: Int32 = 0
        for y in Swift.stride(from: Int32(0), to: h, by: 1) {
            let inTop: Bool = y < f2i(i2f(h) * 0.35)
            let row: Int32 = y &* w
            for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                let i: Int32 = row &+ x
                let c: Int32 = px[i]
                let r: Float = i2f(Color.red(c)) / 255.0
                let g: Float = i2f(Color.green(c)) / 255.0
                let b: Float = i2f(Color.blue(c)) / 255.0
                rf[i] = r
                gf[i] = g
                bf[i] = b
                let l: Float = 0.299 * r + 0.587 * g + 0.114 * b
                luma[i] = l
                let mx: Float = kmax(r, kmax(g, b))
                let mn: Float = kmin(r, kmin(g, b))
                let s: Float = (mx > 0.01 ? (mx - mn) / mx : 0.0)
                sat[i] = s
                sumL += l
                sumL2 += l * l
                sumSat += s
                sumSat2 += s * s
                sumWarm += (r - b)
                sumTint += (g - 0.5 * (r + b))
                if l > 0.84 {
                    brightPts &+= 1
                }
                if l < 0.22 {
                    darkPts &+= 1
                }
                if (l >= 0.30 && l <= 0.72) {
                    midPts &+= 1
                }
                if s > 0.16 && (l >= 0.08 && l <= 0.92) {
                    let deltaC: Float = (mx - mn).coerceAtLeast(1e-4)
                    let hDeg: Float
                    if mx == r {
                        hDeg = fmod((((g - b) / deltaC) * 60.0 + 360.0), 360.0)
                    } else if mx == g {
                        hDeg = ((b - r) / deltaC) * 60.0 + 120.0
                    } else {
                        hDeg = ((r - g) / deltaC) * 60.0 + 240.0
                    }
                    if hDeg < 35.0 || hDeg >= 345.0 {
                        hueRO &+= 1
                    } else if hDeg < 70.0 {
                        hueYG &+= 1
                    } else if hDeg < 175.0 {
                        hueGT &+= 1
                    } else if hDeg < 255.0 {
                        hueBC &+= 1
                    } else {
                        huePP &+= 1
                    }
                }
                if inTop {
                    topCount &+= 1
                    if b > r + 0.07 && b > g - 0.02 && l > 0.34 {
                        topBlue &+= 1
                    } else if l > 0.62 && s < 0.14 {
                        topOvercast &+= 1
                    }
                }
                if g > r + 0.045 && g > b + 0.045 && s > 0.15 && (l >= 0.12 && l <= 0.82) {
                    greenPts &+= 1
                }
            }
        }
        var topR: Float = 0.0
        var topG: Float = 0.0
        var topB: Float = 0.0
        var topN: Int32 = 0
        var botR: Float = 0.0
        var botG: Float = 0.0
        var botB: Float = 0.0
        var botN: Int32 = 0
        var sideR: Float = 0.0
        var sideG: Float = 0.0
        var sideB: Float = 0.0
        var sideN: Int32 = 0
        let stripY: Int32 = kmax(4, h / 8)
        let stripX: Int32 = kmax(4, w / 10)
        for y in Swift.stride(from: Int32(0), to: h, by: 1) {
            let row: Int32 = y &* w
            for x in Swift.stride(from: Int32(0), to: w, by: 1) {
                let i: Int32 = row &+ x
                if y < stripY {
                    topR += rf[i]
                    topG += gf[i]
                    topB += bf[i]
                    topN &+= 1
                } else if y >= h &- stripY {
                    botR += rf[i]
                    botG += gf[i]
                    botB += bf[i]
                    botN &+= 1
                }
                if x < stripX || x >= w &- stripX {
                    sideR += rf[i]
                    sideG += gf[i]
                    sideB += bf[i]
                    sideN &+= 1
                }
            }
        }
        topR /= i2f(topN.coerceAtLeast(1))
        topG /= i2f(topN.coerceAtLeast(1))
        topB /= i2f(topN.coerceAtLeast(1))
        botR /= i2f(botN.coerceAtLeast(1))
        botG /= i2f(botN.coerceAtLeast(1))
        botB /= i2f(botN.coerceAtLeast(1))
        sideR /= i2f(sideN.coerceAtLeast(1))
        sideG /= i2f(sideN.coerceAtLeast(1))
        sideB /= i2f(sideN.coerceAtLeast(1))
        let edge: FloatArray = FloatArray(w &* h)
        let subjMap: FloatArray = FloatArray(w &* h)
        let skinMap: FloatArray = FloatArray(w &* h)
        let hairMap: FloatArray = FloatArray(w &* h)
        let fgMap: FloatArray = FloatArray(w &* h)
        let bgCleanMap: FloatArray = FloatArray(w &* h)
        var archHits: Int32 = 0
        var diagHits: Int32 = 0
        var horizHits: Int32 = 0
        var skinHits: Int32 = 0
        var skinPts: Int32 = 0
        var fgEnergySum: Float = 0.0
        for y in Swift.stride(from: Int32(1), to: h &- 1, by: 1) {
            let ny: Float = y.toFloat() / i2f(h)
            let row: Int32 = y &* w
            for x in Swift.stride(from: Int32(1), to: w &- 1, by: 1) {
                let nx: Float = x.toFloat() / i2f(w)
                let idx: Int32 = row &+ x
                let gx: Float = kabs(luma[idx &+ 1] - luma[idx &- 1])
                let gy: Float = kabs(luma[idx &+ w] - luma[idx &- w])
                let ed: Float = kmin(1.0, (gx + gy) * 1.9)
                edge[idx] = ed
                if (gx > 0.14 && gy < 0.038) || (gy > 0.14 && gx < 0.038) {
                    archHits &+= 1
                }
                if gx > 0.08 && gy > 0.08 {
                    diagHits &+= 1
                }
                if gy > 0.11 && gx < 0.045 {
                    horizHits &+= 1
                }
                skinPts &+= 1
                let r: Float = rf[idx]
                let g: Float = gf[idx]
                let b: Float = bf[idx]
                let l: Float = luma[idx]
                let cb: Float = (b - l) * 255.0
                let cr: Float = (r - l) * 255.0
                let rgDiff: Float = r - g
                let gbDiff: Float = g - b
                let notYellowWall: Bool = rgDiff > 0.035 && (gbDiff / rgDiff.coerceAtLeast(0.01)) < 2.2
                let notRedBrick: Bool = !(sat[idx] > 0.56 || cr > 44.0 || (sat[idx] > 0.48 && ed > 0.28))
                let isSkinPx: Bool = (l >= 0.18 && l <= 0.88) && (cb >= -30.0 && cb <= -2.0) && (cr >= 8.0 && cr <= 42.0) && notYellowWall && notRedBrick && (sat[idx] >= 0.10 && sat[idx] <= 0.52)
                if isSkinPx {
                    skinHits &+= 1
                    skinMap[idx] = (ed < 0.34 ? 1.0 : 0.35)
                }
                if l < 0.24 && sat[idx] < 0.30 {
                    hairMap[idx] = 1.0
                }
                let t3: Float = (r - topR) * (r - topR) + (g - topG) * (g - topG)
                let t4: Float = t3 + (b - topB) * (b - topB)
                let dTop: Float = ksqrt(t4)
                let t5: Float = (r - botR) * (r - botR) + (g - botG) * (g - botG)
                let t6: Float = t5 + (b - botB) * (b - botB)
                let dBot: Float = ksqrt(t6)
                let t7: Float = (r - sideR) * (r - sideR) + (g - sideG) * (g - sideG)
                let t8: Float = t7 + (b - sideB) * (b - sideB)
                let dSide: Float = ksqrt(t8)
                let bgDist: Float = kmin(dTop, kmin(dBot, dSide))
                bgCleanMap[idx] = ((1.0 - kmin(1.0, bgDist * 2.2)) * (1.0 - ed)).coerceIn(0.0, 1.0)
                let inFgZone: Bool = (ny > 0.70 || nx < 0.18 || nx > 0.82)
                let fgVal: Float = (inFgZone && ed > 0.14 && l < 0.65 ? (ed * (1.1 - l)).coerceIn(0.0, 1.0) : 0.0)
                fgMap[idx] = fgVal
                fgEnergySum += fgVal
                let borderDist: Float = kmin(kmin(nx, 1.0 - nx), kmin(ny, 1.0 - ny))
                let edgeWeight: Float = (borderDist < 0.04 ? 0.85 : 1.0)
                let skySuppress: Float = (ny < 0.24 && ed < 0.11 && dTop < 0.18 ? 0.14 : 1.0)
                let floorSuppress: Float = (ny > 0.82 && ed < 0.14 && dBot < 0.20 ? 0.18 : 1.0)
                let isBorderFoliage: Bool = (nx < 0.16 || nx > 0.84 || ny < 0.14) && ((g > r + 0.025 && g > b + 0.02 && l < 0.50) || (l < 0.22 && ed > 0.12))
                let foliageBorderSuppress: Float = (isBorderFoliage ? 0.35 : 1.0)
                let skinBoost: Float = (isSkinPx ? 0.52 : 0.0)
                let isBrickOrBar: Bool = (sat[idx] > 0.46 && r > g + 0.18 && ed > 0.22)
                let colorPop: Float = (!isBrickOrBar && sat[idx] > 0.42 && bgDist > 0.18 ? 0.12 : 0.0)
                let t9: Float = bgDist * 0.46 + ed * 0.28 + sat[idx] * 0.16
                let t10: Float = (t9 + skinBoost + colorPop) * edgeWeight * skySuppress
                let rawSubj: Float = t10 * floorSuppress * foliageBorderSuppress
                subjMap[idx] = rawSubj.coerceIn(0.0, 1.55)
            }
        }
        let stride: Int32 = w &+ 1
        func makeIntegral(_ srcArr: FloatArray) -> FloatArray {
            let out: FloatArray = FloatArray((w &+ 1) &* (h &+ 1))
            for y in Swift.stride(from: Int32(1), through: h, by: 1) {
                var rSum: Float = 0.0
                for x in Swift.stride(from: Int32(1), through: w, by: 1) {
                    rSum += srcArr[(y &- 1) &* w &+ (x &- 1)]
                    out[y &* stride &+ x] = out[(y &- 1) &* stride &+ x] + rSum
                }
            }
            return out
        }
        let subjInt: FloatArray = makeIntegral(subjMap)
        let skinInt: FloatArray = makeIntegral(skinMap)
        let hairInt: FloatArray = makeIntegral(hairMap)
        let fgInt: FloatArray = makeIntegral(fgMap)
        let bgInt: FloatArray = makeIntegral(bgCleanMap)
        let totalSubjEnergy: Float = subjInt[h &* stride &+ w].coerceAtLeast(1e-4)
        func boxMean(_ integ: FloatArray, _ x0: Int32, _ y0: Int32, _ x1: Int32, _ y1: Int32) -> Float {
            let ax: Int32 = x0.coerceIn(0, w)
            let ay: Int32 = y0.coerceIn(0, h)
            let bx: Int32 = x1.coerceIn(ax, w)
            let by: Int32 = y1.coerceIn(ay, h)
            let t11: Float = integ[by &* stride &+ bx] - integ[ay &* stride &+ bx]
            let sum: Float = t11 - integ[by &* stride &+ ax] + integ[ay &* stride &+ ax]
            return sum / i2f(((bx &- ax) &* (by &- ay)).coerceAtLeast(1))
        }
        func boxSum(_ integ: FloatArray, _ x0: Int32, _ y0: Int32, _ x1: Int32, _ y1: Int32) -> Float {
            let ax: Int32 = x0.coerceIn(0, w)
            let ay: Int32 = y0.coerceIn(0, h)
            let bx: Int32 = x1.coerceIn(ax, w)
            let by: Int32 = y1.coerceIn(ay, h)
            let t12: Float = integ[by &* stride &+ bx] - integ[ay &* stride &+ bx]
            return t12 - integ[by &* stride &+ ax] + integ[ay &* stride &+ ax]
        }
        let globalMeanSubj: Float = totalSubjEnergy / i2f((w &* h).coerceAtLeast(1))
        var bestCellScore: Float = -1.0
        var bestCellX0: Int32 = w / 4
        var bestCellY0: Int32 = h / 4
        var bestCellX1: Int32 = w &* 3 / 4
        var bestCellY1: Int32 = h &* 3 / 4
        let gridCols: Int32 = 5
        let gridRows: Int32 = 4
        let winW: Int32 = kmax(14, 35)
        let winH: Int32 = kmax(12, f2i(i2f(h) * 0.30))
        for gy in Swift.stride(from: Int32(0), to: gridRows, by: 1) {
            let cy0: Int32 = f2i((gy.toFloat() / i2f(gridRows &- 1)) * i2f(h &- winH)).coerceIn(0, h &- winH)
            for gx in Swift.stride(from: Int32(0), to: gridCols, by: 1) {
                let cx0: Int32 = f2i((gx.toFloat() / i2f(gridCols &- 1)) * i2f(w &- winW)).coerceIn(0, w &- winW)
                let meanVal: Float = boxMean(subjInt, cx0, cy0, cx0 &+ winW, cy0 &+ winH)
                if meanVal > bestCellScore {
                    bestCellScore = meanVal
                    bestCellX0 = cx0
                    bestCellY0 = cy0
                    bestCellX1 = cx0 &+ winW
                    bestCellY1 = cy0 &+ winH
                }
            }
        }
        let sortedSubj: FloatArray = ({ (this_: FloatArray) -> FloatArray in
            this_.sort()
            return this_
        })(subjMap.clone())
        let peakThresh: Float = sortedSubj[f2i(i2f(sortedSubj.size) * 0.88).coerceIn(0, sortedSubj.lastIndex)].coerceAtLeast(0.10)
        let padX: Int32 = 17
        let padY: Int32 = f2i(i2f(h) * 0.14)
        let roiX0: Int32 = (bestCellX0 &- padX).coerceIn(1, w &- 2)
        let roiY0: Int32 = (bestCellY0 &- padY).coerceIn(1, h &- 2)
        let roiX1: Int32 = (bestCellX1 &+ padX).coerceIn(roiX0 &+ 1, w &- 1)
        let roiY1: Int32 = (bestCellY1 &+ padY).coerceIn(roiY0 &+ 1, h &- 1)
        var sumW: Float = 0.0
        var sumX: Float = 0.0
        var sumY: Float = 0.0
        var sumX2: Float = 0.0
        var sumY2: Float = 0.0
        var allPeakCnt: Int32 = 0
        var borderPeakCnt: Int32 = 0
        var bgClutterSum: Float = 0.0
        var bgClutterCnt: Int32 = 0
        for y in Swift.stride(from: Int32(1), to: h &- 1, by: 1) {
            let row: Int32 = y &* w
            let ny: Float = y.toFloat() / i2f(h)
            let onBorderY: Bool = ny < 0.085 || ny > 0.915
            for x in Swift.stride(from: Int32(1), to: w &- 1, by: 1) {
                let idx: Int32 = row &+ x
                let v: Float = subjMap[idx]
                let nx: Float = x.toFloat() / i2f(w)
                if v >= peakThresh {
                    allPeakCnt &+= 1
                    if onBorderY || nx < 0.085 || nx > 0.915 {
                        let bR: Float = rf[idx]
                        let bG: Float = gf[idx]
                        let bB: Float = bf[idx]
                        let bL: Float = luma[idx]
                        let isDarkFoliageEdge: Bool = (bG > bR + 0.025 && bG > bB + 0.02 && bL < 0.50) || bL < 0.22
                        if !isDarkFoliageEdge {
                            borderPeakCnt &+= 1
                        }
                    }
                    if (x >= roiX0 && x <= roiX1) && (y >= roiY0 && y <= roiY1) {
                        let wt: Float = (v - peakThresh + 0.05)
                        sumW += wt
                        sumX += nx * wt
                        sumY += ny * wt
                        sumX2 += nx * nx * wt
                        sumY2 += ny * ny * wt
                    }
                } else {
                    bgClutterSum += edge[idx]
                    bgClutterCnt &+= 1
                }
            }
        }
        var bestFaceScore: Float = 0.0
        var faceCx: Float = 0.5
        var faceCy: Float = 0.45
        var faceSpanEst: Float = 0.0
        let skinTotalFrac: Float = skinInt[h &* stride &+ w] / (w &* h).coerceAtLeast(1).toFloat()
        if (skinTotalFrac >= 0.008 && skinTotalFrac <= 0.46) {
            let faceScales: FloatArray = FloatArray([0.13, 0.19, 0.27])
            for fs in faceScales {
                let fw: Int32 = kmax(8, f2i(i2f(w) * fs))
                let fh: Int32 = kmax(8, f2i(i2f(h) * fs * 1.15).coerceAtMost(h &- 2))
                let stepX: Int32 = kmax(3, fw / 3)
                let stepY: Int32 = kmax(3, fh / 3)
                var fy: Int32 = 2
                while fy &+ fh < h &- 2 {
                    var fx: Int32 = 2
                    while fx &+ fw < w &- 2 {
                        let sMean: Float = boxMean(skinInt, fx, fy, fx &+ fw, fy &+ fh)
                        if sMean >= 0.16 {
                            let crownY0: Int32 = (fy &- f2i(i2f(fh) * 0.55)).coerceAtLeast(0)
                            let hairAbove: Float = (fy > crownY0 &+ 2 ? boxMean(hairInt, fx, crownY0, fx &+ fw, fy) : 0.0)
                            let hairBonus: Float = 1.0 + kmin(1.20, hairAbove * 2.4)
                            let candCy: Float = (i2f(fy) + i2f(fh) * 0.5) / i2f(h)
                            let vertPrior: Float = (candCy > 0.76 ? 0.38 : ((candCy >= 0.16 && candCy <= 0.68) ? 1.15 : 0.90))
                            let sizeBonus: Float = 0.85 + fs * 0.8
                            let score: Float = sMean * hairBonus * vertPrior * sizeBonus
                            if score > bestFaceScore {
                                bestFaceScore = score
                                faceCx = ((i2f(fx) + i2f(fw) * 0.5) / i2f(w)).coerceIn(0.12, 0.88)
                                faceCy = ((i2f(fy) + i2f(fh) * 0.5) / i2f(h)).coerceIn(0.12, 0.85)
                                faceSpanEst = (fs * 1.55).coerceIn(0.14, 0.62)
                            }
                        }
                        fx &+= stepX
                    }
                    fy &+= stepY
                }
            }
        }
        let realFace: LunaFrameEngine.RealFaceInfo = LunaFrameEngine.detectRealFace(src)
        if realFace.detected {
            faceCx = realFace.cx
            faceCy = realFace.cy
            faceSpanEst = realFace.span
        }
        let skinFaceFallback: Bool = !realFace.detected && pitchDeg > -25.0 && bestFaceScore >= 0.38 && (skinTotalFrac >= 0.015 && skinTotalFrac <= 0.28)
        let hasPerson: Bool = realFace.detected || skinFaceFallback
        let rawSubjCx: Float = (sumW > 1e-3 ? (sumX / sumW).coerceIn(0.10, 0.90) : (i2f(bestCellX0 &+ bestCellX1) * 0.5 / i2f(w)).coerceIn(0.10, 0.90))
        let rawSubjCy: Float = (sumW > 1e-3 ? (sumY / sumW).coerceIn(0.10, 0.88) : (i2f(bestCellY0 &+ bestCellY1) * 0.5 / i2f(h)).coerceIn(0.10, 0.88))
        let subjCx: Float = (hasPerson ? faceCx : rawSubjCx)
        let subjCy: Float = (hasPerson ? (faceCy + faceSpanEst * 0.16).coerceIn(0.18, 0.82) : rawSubjCy)
        var gSumW: Float = 0.0
        var gSumX: Float = 0.0
        var gSumY: Float = 0.0
        var gSumX2: Float = 0.0
        var gSumY2: Float = 0.0
        for y in Swift.stride(from: Int32(1), to: h &- 1, by: 1) {
            let row: Int32 = y &* w
            let ny: Float = y.toFloat() / i2f(h)
            for x in Swift.stride(from: Int32(1), to: w &- 1, by: 1) {
                let v: Float = subjMap[row &+ x]
                if v >= peakThresh {
                    let wt: Float = (v - peakThresh + 0.04)
                    let nx: Float = x.toFloat() / i2f(w)
                    gSumW += wt
                    gSumX += nx * wt
                    gSumY += ny * wt
                    gSumX2 += nx * nx * wt
                    gSumY2 += ny * ny * wt
                }
            }
        }
        let gCx: Float = (gSumW > 1e-3 ? gSumX / gSumW : subjCx)
        let gCy: Float = (gSumW > 1e-3 ? gSumY / gSumW : subjCy)
        let stdX: Float = (sumW > 1e-3 ? ksqrt(kmax(0.002, sumX2 / sumW - subjCx * subjCx)) : 0.14)
        let stdY: Float = (sumW > 1e-3 ? ksqrt(kmax(0.002, sumY2 / sumW - subjCy * subjCy)) : 0.14)
        let gStdX: Float = (gSumW > 1e-3 ? ksqrt(kmax(0.002, gSumX2 / gSumW - gCx * gCx)) : stdX)
        let gStdY: Float = (gSumW > 1e-3 ? ksqrt(kmax(0.002, gSumY2 / gSumW - gCy * gCy)) : stdY)
        let borderFrac: Float = i2f(borderPeakCnt) / allPeakCnt.coerceAtLeast(1).toFloat()
        let globalSpan: Float = kmax(gStdX * 2.3, gStdY * 2.3).coerceIn(0.10, 0.78)
        let localSpan: Float = kmax(stdX * 2.15, stdY * 2.15).coerceIn(0.08, 0.72)
        let subjPeakSpan: Float = (borderFrac > 0.24 ? kmax(localSpan, globalSpan) : localSpan)
        let rawBorderClip: Float = (borderFrac * 2.2 + ((globalSpan - 0.52).coerceAtLeast(0.0) * 1.4)).coerceIn(0.0, 1.0)
        let centerDistPrelim: Float = ksqrt((subjCx - 0.5) * (subjCx - 0.5) + (subjCy - 0.48) * (subjCy - 0.48))
        let borderClipScore: Float = (currentEq35Mm <= 24.5 && centerDistPrelim < 0.22 ? rawBorderClip * 0.55 : rawBorderClip)
        let n: Float = px.size.coerceAtLeast(1).toFloat()
        let meanL: Float = sumL / n
        let stdL: Float = ksqrt(kmax(0.0, sumL2 / n - meanL * meanL))
        let meanSat: Float = sumSat / n
        let meanWarm: Float = sumWarm / n
        let brightFrac: Float = i2f(brightPts) / n
        let darkFrac: Float = i2f(darkPts) / n
        let topBlueFrac: Float = i2f(topBlue) / topCount.coerceAtLeast(1).toFloat()
        let topOvercastFrac: Float = i2f(topOvercast) / topCount.coerceAtLeast(1).toFloat()
        let greenFrac: Float = i2f(greenPts) / n
        let rawSkinFrac: Float = i2f(skinHits) / skinPts.coerceAtLeast(1).toFloat()
        let baseSkinFrac: Float = (rawSkinFrac > 0.55 ? 0.02 : rawSkinFrac)
        let trueSkinFrac: Float = (hasPerson ? kmax(baseSkinFrac, (kmax(bestFaceScore, realFace.conf) * 0.36).coerceIn(0.09, 0.30)) : 0.0)
        let rawArchScore: Float = ((i2f(archHits) / n) * 4.2).coerceIn(0.0, 1.0)
        let archLineScore: Float = (hasPerson ? rawArchScore * 0.35 : rawArchScore)
        let diagLineScore: Float = ((i2f(diagHits) / n) * 5.8).coerceIn(0.0, 1.0)
        let horizLineScore: Float = ((i2f(horizHits) / n) * 6.5).coerceIn(0.0, 1.0)
        let subjCenterDist: Float = ksqrt((subjCx - 0.5) * (subjCx - 0.5) + (subjCy - 0.48) * (subjCy - 0.48)).coerceIn(0.0, 0.65)
        let peakContrast: Float = ((bestCellScore / globalMeanSubj.coerceAtLeast(0.02)) - 1.0).coerceIn(0.0, 2.0) * 0.5
        let cornerSalience: Float = ((subjCenterDist / 0.42).coerceIn(0.0, 1.0) * (0.55 + 0.45 * peakContrast)).coerceIn(0.0, 1.0)
        let fgDepthScore: Float = ((fgEnergySum / (n * 0.35)) * 2.4).coerceIn(0.0, 1.0)
        let bgClutter: Float = ((bgClutterSum / i2f(bgClutterCnt.coerceAtLeast(1))) * 3.2).coerceIn(0.0, 1.0)
        let curEqNorm: Float = (currentEq35Mm / 100.0).coerceIn(0.10, 1.50)
        let feats: FloatArray = FloatArray([meanL, stdL, meanSat, meanWarm, brightFrac, darkFrac, topBlueFrac, topOvercastFrac, greenFrac, trueSkinFrac, archLineScore, subjPeakSpan, subjCenterDist, fgDepthScore, bgClutter, curEqNorm, borderClipScore, cornerSalience, diagLineScore, horizLineScore])
        let aspectMode: Int32 = (!Body.x2d ? LunaFrameEngine.ASPECT_XPAN : (Body.x2d169 ? LunaFrameEngine.ASPECT_16_9 : LunaFrameEngine.ASPECT_4_3))
        let pred: LunaFrameEngine.ScenePrediction = LunaFrameEngine.inferNeural(feats: feats, aspectMode: aspectMode)
        let poseFeats: FloatArray = FloatArray([meanL, stdL, meanSat, meanWarm, topBlueFrac, topOvercastFrac, greenFrac, trueSkinFrac, archLineScore, diagLineScore, horizLineScore, subjPeakSpan.coerceIn(0.10, 0.55), subjCy, fgDepthScore, bgClutter, curEqNorm, (rollDeg / 30.0).coerceIn(-1.0, 1.0), (pitchDeg / 45.0).coerceIn(-1.0, 1.0)])
        let pose: LunaFrameEngine.PosePrediction = LunaFrameEngine.inferPose(poseFeats, rollDeg, pitchDeg)
        let satStd: Float = ksqrt(kmax(0.0, sumSat2 / n - meanSat * meanSat))
        let meanTint: Float = sumTint / n
        let midFrac: Float = i2f(midPts) / n
        let fRO: Float = i2f(hueRO) / n
        let fYG: Float = i2f(hueYG) / n
        let fGT: Float = i2f(hueGT) / n
        let fBC: Float = i2f(hueBC) / n
        let fPP: Float = i2f(huePP) / n
        let hueTotal: Float = i2f(hueRO &+ hueYG &+ hueGT &+ hueBC &+ huePP)
        let colorDiversity: Float
        if hueTotal > n * 0.04 {
            var ent: Float = 0.0
            for cnt in IntArray([hueRO, hueYG, hueGT, hueBC, huePP]) {
                if cnt > 0 {
                    let p: Float = i2f(cnt) / hueTotal
                    ent -= p * kln(p.toDouble()).toFloat()
                }
            }
            colorDiversity = (ent / 1.6094).coerceIn(0.0, 1.0)
        } else {
            colorDiversity = 0.0
        }
        let colorFeats: FloatArray = FloatArray([meanL, stdL, meanSat, satStd, meanWarm, meanTint, brightFrac, darkFrac, midFrac, fRO, fYG, fGT, fBC, fPP, colorDiversity, topBlueFrac, topOvercastFrac, trueSkinFrac, archLineScore, diagLineScore, horizLineScore, bgClutter])
        let lumaInt: FloatArray = makeIntegral(luma)
        let edgeInt: FloatArray = makeIntegral(edge)
        var diagPosE: Float = 0.0
        var diagNegE: Float = 0.0
        var leadConvSum: Float = 0.0
        var leadWeightSum: Float = 0.0
        var crossXSum: Float = 0.0
        var crossYSum: Float = 0.0
        var crossWSum: Float = 0.0
        let scxPx: Float = subjCx * i2f(w)
        let scyPx: Float = subjCy * i2f(h)
        for y in Swift.stride(from: Int32(2), to: h &- 2, by: 2) {
            let row: Int32 = y &* w
            for x in Swift.stride(from: Int32(2), to: w &- 2, by: 2) {
                let idx: Int32 = row &+ x
                let gxS: Float = luma[idx &+ 1] - luma[idx &- 1]
                let gyS: Float = luma[idx &+ w] - luma[idx &- w]
                let mag: Float = ksqrt(gxS * gxS + gyS * gyS)
                if mag > 0.09 {
                    let agx: Float = kabs(gxS)
                    let agy: Float = kabs(gyS)
                    if agx > 0.04 && agy > 0.04 {
                        let ratio: Float = kmin(agx, agy) / kmax(agx, agy)
                        if ratio > 0.35 {
                            if (gxS * gyS) > 0.0 {
                                diagNegE += mag
                            } else {
                                diagPosE += mag
                            }
                            crossXSum += (x.toFloat() / i2f(w)) * mag
                            crossYSum += (y.toFloat() / i2f(h)) * mag
                            crossWSum += mag
                        }
                    }
                    let dxToS: Float = scxPx - i2f(x)
                    let dyToS: Float = scyPx - i2f(y)
                    let dist: Float = ksqrt(dxToS * dxToS + dyToS * dyToS)
                    if dist > i2f(w) * 0.14 {
                        let tx: Float = (-gyS) / mag
                        let ty: Float = gxS / mag
                        let align: Float = kabs((tx * dxToS + ty * dyToS) / dist)
                        if align > 0.80 {
                            leadConvSum += mag * align
                        }
                        leadWeightSum += mag
                    }
                }
            }
        }
        let normGrid: Float = ((w / 2) &* (h / 2)).coerceAtLeast(1).toFloat()
        let diagPosNorm: Float = (diagPosE / normGrid * 11.0).coerceIn(0.0, 1.0)
        let diagNegNorm: Float = (diagNegE / normGrid * 11.0).coerceIn(0.0, 1.0)
        let crossScore: Float = (kmin(diagPosNorm, diagNegNorm) * 2.1 + (diagPosNorm + diagNegNorm) * 0.25).coerceIn(0.0, 1.0)
        let crossCx: Float = (crossWSum > 1e-3 ? (crossXSum / crossWSum).coerceIn(0.22, 0.78) : subjCx)
        let crossCy: Float = (crossWSum > 1e-3 ? (crossYSum / crossWSum).coerceIn(0.22, 0.78) : subjCy)
        let leadingScore: Float = (leadWeightSum > 0.5 ? ((leadConvSum / leadWeightSum) * 1.45).coerceIn(0.0, 1.0) : 0.0)
        var bestFrameScore: Float = 0.0
        var bestFrameCx: Float = subjCx
        var bestFrameCy: Float = subjCy
        var bestFrameScale: Float = 0.65
        var bestFrameType: Int32 = 0
        do {
            let prelimScales: FloatArray = FloatArray([0.62, 0.74])
            for fs in prelimScales {
                let fw: Int32 = f2i(i2f(w) * fs).coerceIn(18, w)
                let fh: Int32 = f2i(i2f(h) * fs).coerceIn(18, h)
                let rimX: Int32 = kmax(3, f2i(i2f(fw) * 0.16))
                let rimY: Int32 = kmax(3, f2i(i2f(fh) * 0.16))
                for oy in Swift.stride(from: Int32(-1), through: 1, by: 1) {
                    for ox in Swift.stride(from: Int32(-1), through: 1, by: 1) {
                        let fcx: Float = (subjCx + i2f(ox) * 0.08).coerceIn(fs * 0.5, 1.0 - fs * 0.5)
                        let fcy: Float = (subjCy + i2f(oy) * 0.08).coerceIn(fs * 0.5, 1.0 - fs * 0.5)
                        let x0: Int32 = f2i((fcx * i2f(w)) - i2f(fw) * 0.5).coerceIn(0, w &- fw)
                        let y0: Int32 = f2i((fcy * i2f(h)) - i2f(fh) * 0.5).coerceIn(0, h &- fh)
                        let x1: Int32 = x0 &+ fw
                        let y1: Int32 = y0 &+ fh
                        let innerL: Float = boxMean(lumaInt, x0 &+ rimX, y0 &+ rimY, x1 &- rimX, y1 &- rimY)
                        let innerSubj: Float = boxMean(subjInt, x0 &+ rimX, y0 &+ rimY, x1 &- rimX, y1 &- rimY)
                        let topL: Float = boxMean(lumaInt, x0, y0, x1, y0 &+ rimY)
                        let botL: Float = boxMean(lumaInt, x0, y1 &- rimY, x1, y1)
                        let leftL: Float = boxMean(lumaInt, x0, y0, x0 &+ rimX, y1)
                        let rightL: Float = boxMean(lumaInt, x1 &- rimX, y0, x1, y1)
                        let rimEdge: Float = (boxMean(edgeInt, x0, y0, x1, y0 &+ rimY) + boxMean(edgeInt, x0, y0, x0 &+ rimX, y1) + boxMean(edgeInt, x1 &- rimX, y0, x1, y1)) / 3.0
                        let t13: Int32 = (innerL - topL > 0.12 ? 1 : 0) &+ (innerL - botL > 0.10 ? 1 : 0)
                        let darkSides4: Int32 = t13 &+ (innerL - leftL > 0.12 ? 1 : 0) &+ (innerL - rightL > 0.12 ? 1 : 0)
                        let s4: Float
                        if darkSides4 >= 3 {
                            let t14: Float = innerL - (topL + botL + leftL + rightL) * 0.25
                            s4 = (t14).coerceAtLeast(0.0) * 2.1 + rimEdge * 0.35 + innerSubj * 0.55
                        } else {
                            s4 = 0.0
                        }
                        let sPillar: Float
                        if innerL - leftL > 0.14 && innerL - rightL > 0.14 {
                            let t15: Float = (innerL - (leftL + rightL) * 0.5).coerceAtLeast(0.0) * 2.2 + innerSubj * 0.55
                            sPillar = t15 + archLineScore * 0.20
                        } else {
                            sPillar = 0.0
                        }
                        let sideDark: Float = kmin(leftL, rightL)
                        let sEave: Float
                        if innerL - topL > 0.13 && innerL - sideDark > 0.13 {
                            let t16: Float = (innerL - (topL + sideDark) * 0.5).coerceAtLeast(0.0) * 1.95 + rimEdge * 0.30
                            sEave = t16 + innerSubj * 0.50
                        } else {
                            sEave = 0.0
                        }
                        let bestLocal: Float = kmax(s4, kmax(sPillar, sEave))
                        if bestLocal > bestFrameScore {
                            bestFrameScore = bestLocal
                            bestFrameCx = (i2f(x0) + i2f(fw) * 0.5) / i2f(w)
                            bestFrameCy = (i2f(y0) + i2f(fh) * 0.5) / i2f(h)
                            bestFrameScale = fs
                            bestFrameType = ((sPillar >= s4 && sPillar >= sEave) ? 1 : (s4 >= sEave) ? 0 : 2)
                        }
                    }
                }
            }
        }
        let frameInFrameScore: Float = bestFrameScore.coerceIn(0.0, 1.0)
        let domainFeats: FloatArray = FloatArray([meanL, stdL, meanSat, meanWarm, brightFrac, darkFrac, topBlueFrac, topOvercastFrac, greenFrac, baseSkinFrac, (realFace.detected ? 1.0 : 0.0), (realFace.detected ? realFace.conf : (skinFaceFallback ? 0.48 : 0.0)), archLineScore, diagLineScore, horizLineScore, fgDepthScore, bgClutter, subjPeakSpan, curEqNorm, (pitchDeg / 60.0).coerceIn(-1.0, 1.0), frameInFrameScore, leadingScore])
        let rawDom: LunaFrameEngine.DomainPrediction = LunaFrameEngine.inferSceneDomain(domainFeats)
        let contentFeats: FloatArray = FloatArray([meanL, stdL, meanSat, meanWarm, brightFrac, darkFrac, topBlueFrac, topOvercastFrac, greenFrac, fRO, fYG, fBC, baseSkinFrac, (realFace.detected ? 1.0 : 0.0), (realFace.detected ? realFace.conf : (skinFaceFallback ? 0.48 : 0.0)), archLineScore, diagLineScore, horizLineScore, fgDepthScore, bgClutter, subjPeakSpan, curEqNorm, (pitchDeg / 60.0).coerceIn(-1.0, 1.0), frameInFrameScore])
        let rawContent: LunaFrameEngine.ContentPrediction = LunaFrameEngine.inferSceneContent(contentFeats)
        let contentClass: Int32
        if realFace.detected {
            contentClass = LunaFrameEngine.CONTENT_PERSON
        } else if !hasPerson && rawContent.contentClass == LunaFrameEngine.CONTENT_PERSON {
            contentClass = (rawContent.secondClass != LunaFrameEngine.CONTENT_PERSON ? rawContent.secondClass : (pitchDeg < -24.0 || rawDom.domain == LunaFrameEngine.DOMAIN_OBJECT ? LunaFrameEngine.CONTENT_STILL_LIFE : (archLineScore > 0.35 ? LunaFrameEngine.CONTENT_BUILDING : LunaFrameEngine.CONTENT_NATURE_TREE)))
        } else {
            contentClass = rawContent.contentClass
        }
        let contentConf: Float = (contentClass == rawContent.contentClass ? rawContent.confidence : rawContent.secondConf)
        let isContentObject: Bool = contentClass == LunaFrameEngine.CONTENT_STILL_LIFE || contentClass == LunaFrameEngine.CONTENT_FOOD_DRINK
        let sceneDomain: Int32
        if realFace.detected || contentClass == LunaFrameEngine.CONTENT_PERSON {
            sceneDomain = LunaFrameEngine.DOMAIN_PERSON
        } else if isContentObject && contentConf >= 0.50 {
            sceneDomain = LunaFrameEngine.DOMAIN_OBJECT
        } else if !hasPerson && pitchDeg < -30.0 {
            sceneDomain = LunaFrameEngine.DOMAIN_OBJECT
        } else if !hasPerson && rawDom.domain == LunaFrameEngine.DOMAIN_PERSON {
            sceneDomain = (topBlueFrac + greenFrac + topOvercastFrac > 0.25 ? LunaFrameEngine.DOMAIN_SCENE : LunaFrameEngine.DOMAIN_OBJECT)
        } else {
            sceneDomain = rawDom.domain
        }
        let gateFrameOk: Bool = sceneDomain != LunaFrameEngine.DOMAIN_OBJECT && !isContentObject && pitchDeg > -22.0 && rawDom.gateFrame >= 0.52 && frameInFrameScore >= 0.36
        let gateLeadingOk: Bool = sceneDomain != LunaFrameEngine.DOMAIN_OBJECT && !isContentObject && pitchDeg > -24.0 && rawDom.gateLeading >= 0.52 && leadingScore >= 0.44
        let gateCrossOk: Bool = sceneDomain != LunaFrameEngine.DOMAIN_OBJECT && !isContentObject && pitchDeg > -24.0 && rawDom.gateCross >= 0.52 && crossScore >= 0.36
        let gateChiaroscuroOk: Bool = rawDom.gateChiaroscuro >= 0.52 && stdL > 0.22 && brightFrac > 0.08 && darkFrac > 0.14
        let d17: KPair<String, String> = LunaFrameEngine.inferColorFilter(feats: colorFeats, candidateOffset: candidateOffset, domain: sceneDomain)
        let chosenFilterName: String = d17.first
        let baseEnvLabel: String = d17.second
        let chosenEnvLabel: String = (realFace.detected || contentConf >= 0.45 ? LunaFrameEngine.contentLabel(contentClass) : baseEnvLabel)
        var reconDecision: Int32 = LunaFrameEngine.RECON_OK
        if allowRecon && candidateOffset == 0 {
            var edgeSum: Float = 0.0
            var edgeSum2: Float = 0.0
            var lowDetailCnt: Int32 = 0
            var bgCleanSum: Float = 0.0
            for k in edge.indices {
                let e: Float = edge[k]
                edgeSum += e
                edgeSum2 += e * e
                if e < 0.08 {
                    lowDetailCnt &+= 1
                }
                bgCleanSum += bgCleanMap[k]
            }
            let edgeMean: Float = (edgeSum / n).coerceIn(0.0, 1.0)
            let edgeStd: Float = ksqrt(kmax(0.0, edgeSum2 / n - edgeMean * edgeMean)).coerceIn(0.0, 0.5)
            let lowDetailFrac: Float = (i2f(lowDetailCnt) / n).coerceIn(0.0, 1.0)
            let bgCleanMean: Float = (bgCleanSum / n).coerceIn(0.0, 1.0)
            let curZoomNorm: Float = ((currentZoom - 1.0) / 4.0).coerceIn(0.0, 1.0)
            let reconFeats: FloatArray = FloatArray([meanL, stdL, meanSat, satStd, edgeMean, edgeStd, peakContrast, borderClipScore, subjPeakSpan, bgCleanMean, trueSkinFrac, archLineScore, colorDiversity, curEqNorm, curZoomNorm, lowDetailFrac])
            let d18: KPair<Int32, Float> = LunaFrameEngine.inferRecon(reconFeats)
            let rMode: Int32 = d18.first
            let rConf: Float = d18.second
            if rMode != LunaFrameEngine.RECON_OK && rConf >= 0.70 {
                reconDecision = rMode
            }
        }
        if reconDecision != LunaFrameEngine.RECON_OK {
            return KList<LunaFrameProposal>([LunaFrameProposal(normCx: 0.5, normCy: 0.5, cropScale: 1.0, zoomMul: (reconDecision == LunaFrameEngine.RECON_STEP_TO_WIDE ? 0.60 : 0.75), caption: tr("Mở rộng khung hình để lấy trọn chủ thể"), isCloud: false, suggestedFilterName: chosenFilterName, envLabel: chosenEnvLabel, rollMode: pose.rollMode, targetRollDeg: pose.targetRollDeg, elevMode: pose.elevMode, poseHint: pose.poseHint, alreadyOptimal: false, needsZoomOut: true, reconMode: reconDecision)])
        }
        let nearThirds: Bool = (kabs(subjCx - 0.333) < 0.09 || kabs(subjCx - 0.667) < 0.09 || kabs(subjCx - 0.50) < 0.09) && (kabs(subjCy - 0.36) < 0.12 || kabs(subjCy - 0.50) < 0.12 || kabs(subjCy - 0.62) < 0.12)
        let rawEqRatio: Float = pred.targetEqMm / currentEq35Mm.coerceAtLeast(12.0)
        let frameLooksBalanced: Bool = nearThirds && borderClipScore < 0.22 && (subjPeakSpan >= 0.22 && subjPeakSpan <= 0.48) && bgClutter < 0.32 && (rawEqRatio >= 0.80 && rawEqRatio <= 1.25) && pose.rollMode == LunaFrameEngine.ROLL_OK
        let optThresh: Float = (aspectMode == LunaFrameEngine.ASPECT_XPAN ? 0.56 : 0.62)
        if candidateOffset == 0 && (pred.optimalProb >= optThresh || frameLooksBalanced) && borderClipScore < 0.28 {
            return KList<LunaFrameProposal>([LunaFrameProposal(normCx: 0.5, normCy: 0.5, cropScale: 1.0, zoomMul: 1.0, caption: tr("Bố cục hiện tại đã chuẩn, có thể bấm chụp ngay"), isCloud: false, suggestedFilterName: chosenFilterName, envLabel: chosenEnvLabel, rollMode: LunaFrameEngine.ROLL_OK, targetRollDeg: 0.0, elevMode: LunaFrameEngine.ELEV_OK, poseHint: "", alreadyOptimal: true, needsZoomOut: false)])
        }
        let availMul: Float = (maxZoom / currentZoom.coerceAtLeast(0.5)).coerceAtLeast(1.15)
        let noTeleEqCap: Float = 35.0
        let noTeleMaxMul: Float = (currentEq35Mm >= 20.0 ? kmin(1.48, (noTeleEqCap / currentEq35Mm.coerceAtLeast(12.0)).coerceIn(1.10, 1.48)) : (noTeleEqCap / currentEq35Mm.coerceAtLeast(12.0)).coerceIn(1.20, 2.45))
        let rawMaxMul: Float = (hasTele ? kmin(6.5, availMul) : kmin(noTeleMaxMul, availMul))
        let maxAllowedMul: Float
        if aspectMode == LunaFrameEngine.ASPECT_XPAN {
            let xpanCap: Float
            if hasTele && teleBaseEqMm >= 42.0 && pred.compStrategy == 1 && currentEq35Mm < teleBaseEqMm * 0.90 {
                xpanCap = (teleBaseEqMm / currentEq35Mm.coerceAtLeast(12.0)).coerceIn(1.35, 4.4)
            } else {
                xpanCap = (currentEq35Mm < 20.0 ? 1.75 : 1.35)
            }
            maxAllowedMul = kmin(rawMaxMul, xpanCap)
        } else {
            maxAllowedMul = rawMaxMul
        }
        let personTooClose: Bool = hasPerson && (faceSpanEst >= 0.36 || (borderClipScore >= 0.42 && currentEq35Mm >= 22.0))
        let wantsZoomOut: Bool = pred.compStrategy == 4 || borderClipScore >= 0.48 || rawEqRatio < 0.80 || personTooClose
        let portraitAdjustedEq: Float = (hasPerson && !wantsZoomOut ? ((faceSpanEst >= 0.26) ? pred.targetEqMm.coerceIn(28.0, 52.0) : (faceSpanEst >= 0.18) ? pred.targetEqMm.coerceIn(34.0, 62.0) : pred.targetEqMm.coerceIn(42.0, 85.0)) : pred.targetEqMm)
        let effectiveTargetEqMm: Float
        if wantsZoomOut {
            effectiveTargetEqMm = portraitAdjustedEq
        } else {
            if !hasTele {
                effectiveTargetEqMm = kmin(portraitAdjustedEq, noTeleEqCap)
            } else {
                if teleBaseEqMm >= 42.0 && currentEq35Mm < teleBaseEqMm * 0.92 && !hasPerson && (portraitAdjustedEq >= teleBaseEqMm * 0.74 || (pred.compStrategy == 1 && portraitAdjustedEq >= 46.0)) {
                    effectiveTargetEqMm = kmax(portraitAdjustedEq, teleBaseEqMm * 1.03)
                } else {
                    if teleBaseEqMm >= 42.0 && hasPerson && faceSpanEst < 0.18 && currentEq35Mm < teleBaseEqMm * 0.92 && portraitAdjustedEq >= 52.0 {
                        effectiveTargetEqMm = kmax(portraitAdjustedEq, teleBaseEqMm * 1.02)
                    } else {
                        effectiveTargetEqMm = portraitAdjustedEq
                    }
                }
            }
        }
        let effEqRatio: Float = effectiveTargetEqMm / currentEq35Mm.coerceAtLeast(12.0)
        let zoomOutMul: Float = kmin(rawEqRatio, 0.66).coerceIn(0.35, 0.84)
        let safeMaxAllowedMul: Float = maxAllowedMul.coerceAtLeast(1.04)
        let nnDesiredMul: Float
        if wantsZoomOut {
            nnDesiredMul = zoomOutMul
        } else if aspectMode == LunaFrameEngine.ASPECT_XPAN {
            nnDesiredMul = effEqRatio.coerceIn(1.04, kmax(1.04, safeMaxAllowedMul))
        } else {
            let minInMul: Float = (hasTele ? 1.30 : 1.12)
            let loIn: Float = kmin(minInMul, safeMaxAllowedMul)
            nnDesiredMul = effEqRatio.coerceIn(loIn, kmax(loIn, safeMaxAllowedMul))
        }
        let minScale: Float = (aspectMode == LunaFrameEngine.ASPECT_XPAN ? (1.0 / safeMaxAllowedMul).coerceIn(0.58, 0.78) : (1.0 / safeMaxAllowedMul).coerceIn(0.15, 0.72))
        let nnScale: Float = (wantsZoomOut ? (aspectMode == LunaFrameEngine.ASPECT_XPAN ? 0.94 : 0.92) : (aspectMode == LunaFrameEngine.ASPECT_XPAN ? (1.0 / nnDesiredMul).coerceIn(minScale, kmax(minScale, 0.95)) : (1.0 / nnDesiredMul).coerceIn(minScale, kmax(minScale, 0.78))))
        let tightTeleScale: Float = (aspectMode == LunaFrameEngine.ASPECT_XPAN ? (nnScale * 0.92).coerceIn(minScale, kmax(minScale, 0.90)) : (nnScale * 0.78).coerceIn(minScale, kmax(minScale, 0.58)))
        let balancedScale: Float = (aspectMode == LunaFrameEngine.ASPECT_XPAN ? (nnScale * 1.06).coerceIn(minScale, kmax(minScale, 0.96)) : (nnScale * 1.15).coerceIn(minScale, kmax(minScale, 0.80)))
        let cornerScale: Float = (aspectMode == LunaFrameEngine.ASPECT_XPAN ? (1.0 / kmax(1.12, nnDesiredMul)).coerceIn(minScale, kmax(minScale, 0.92)) : (1.0 / kmax(1.65, nnDesiredMul)).coerceIn(minScale, kmax(minScale, 0.66)))
        let expertParts: KList<String> = KList<String>(2)
        if pose.rollMode == LunaFrameEngine.ROLL_FIX_LEVEL {
            let deg: Int32 = kabs(rollDeg).toInt().coerceAtLeast(3)
            _ = expertParts.add((rollDeg > 0.0 ? tr("Xoay phải {0}° cho thẳng", deg) : tr("Xoay trái {0}° cho thẳng", deg)))
        } else if pose.rollMode == LunaFrameEngine.ROLL_CREATIVE_RIGHT && !hasPerson {
            _ = expertParts.add(tr("Nghiêng +{0}° góc nghệ thuật", kabs(pose.targetRollDeg).toInt()))
        } else if pose.rollMode == LunaFrameEngine.ROLL_CREATIVE_LEFT && !hasPerson {
            _ = expertParts.add(tr("Nghiêng -{0}° góc nghệ thuật", kabs(pose.targetRollDeg).toInt()))
        }
        let expertTip: String
        if hasPerson && personTooClose {
            expertTip = tr("Lùi ra xa 1–2 bước để lấy trọn dáng & không gian")
        } else if hasPerson && (pitchDeg < -10.0 || faceCy > 0.56) {
            expertTip = tr("Hạ máy ngang tầm mắt để góc chụp tự nhiên hơn")
        } else if hasPerson && pitchDeg > 10.0 {
            expertTip = tr("Nâng góc máy lên nhẹ 10–15° cho gương mặt thanh thoát")
        } else if hasPerson && faceSpanEst < 0.17 && !hasTele {
            expertTip = tr("Tiến lại gần 1–2 bước để chủ thể nổi bật hơn")
        } else if hasPerson && bgClutter > 0.50 {
            expertTip = tr("Nâng nhẹ góc máy hoặc đổi hướng né hậu cảnh rối")
        } else if hasPerson {
            expertTip = tr("Giữ ngang tầm mắt, chừa khoảng thở trên đầu")
        } else if contentClass == LunaFrameEngine.CONTENT_FOOD_DRINK && pitchDeg < -35.0 {
            expertTip = tr("Giữ máy song song mặt bàn (góc flat-lay), lấy nét vào món chính")
        } else if contentClass == LunaFrameEngine.CONTENT_FOOD_DRINK {
            expertTip = tr("Chụp góc nghiêng 45° để món ăn & đồ uống có chiều sâu hấp dẫn")
        } else if contentClass == LunaFrameEngine.CONTENT_FLOWER_MACRO {
            expertTip = tr("Tiến gần hoặc dùng tele để xóa phông làm nổi bật cánh hoa")
        } else if contentClass == LunaFrameEngine.CONTENT_ANIMAL_PET {
            expertTip = tr("Hạ thấp máy ngang tầm mắt thú cưng để bắt khoảnh khắc tự nhiên")
        } else if contentClass == LunaFrameEngine.CONTENT_TEMPLE_PAGODA && pitchDeg < 8.0 {
            expertTip = tr("Hạ thấp góc máy hướng lên mái chùa/tháp, giữ trục đối xứng uy nghi")
        } else if contentClass == LunaFrameEngine.CONTENT_BUILDING && pitchDeg < 6.0 {
            expertTip = tr("Hạ thấp máy, hướng lên nhẹ để tòa nhà vươn cao sắc nét")
        } else if contentClass == LunaFrameEngine.CONTENT_NIGHT_NEON {
            expertTip = tr("Giữ chắc tay & hạ nhẹ EV để đèn đêm rực nét không bị cháy sáng")
        } else if sceneDomain == LunaFrameEngine.DOMAIN_OBJECT && pitchDeg < -35.0 {
            expertTip = tr("Giữ máy song song mặt phẳng (góc chụp từ trên xuống)")
        } else if sceneDomain == LunaFrameEngine.DOMAIN_OBJECT && bgClutter > 0.45 {
            expertTip = tr("Thu gọn góc hoặc dọn bớt chi tiết thừa quanh vật thể")
        } else if sceneDomain == LunaFrameEngine.DOMAIN_OBJECT {
            expertTip = tr("Lấy nét chuẩn vào vật thể, giữ góc máy ổn định")
        } else if wantsZoomOut {
            expertTip = tr("Lùi ra xa 1–2 bước để mở rộng bố cục")
        } else if !hasTele && subjPeakSpan < 0.16 && pred.targetEqMm > 48.0 {
            expertTip = tr("Tiến lại gần 2–3 bước để chủ thể rõ nét hơn")
        } else if archLineScore > 0.36 && pitchDeg < 6.0 {
            expertTip = tr("Hạ thấp máy, hướng lên nhẹ để kiến trúc vươn cao")
        } else if pose.elevMode == LunaFrameEngine.ELEV_RAISE {
            expertTip = tr("Nâng góc máy lên nhẹ để mở rộng góc nhìn")
        } else if pose.elevMode == LunaFrameEngine.ELEV_LOWER {
            expertTip = tr("Hạ thấp máy, hướng lên nhẹ")
        } else if pose.elevMode == LunaFrameEngine.ELEV_EYE_LEVEL {
            expertTip = tr("Giữ máy ngang tầm mắt")
        } else {
            expertTip = ""
        }
        if !expertTip.isEmpty {
            _ = expertParts.add(expertTip)
        }
        let finalPoseHint: String = expertParts.joinToString(" · ")
        let leftClean: Float = boxMean(bgInt, 0, 0, w / 2, h)
        let rightClean: Float = boxMean(bgInt, w / 2, 0, w, h)
        let thirdShiftX: Float = (leftClean >= rightClean ? (-nnScale) * 0.14 : nnScale * 0.14)
        let negShiftX: Float = (leftClean >= rightClean ? (-balancedScale) * 0.22 : balancedScale * 0.22)
        let diagShiftX: Float = (subjCx >= 0.5 ? (-nnScale) * 0.10 : nnScale * 0.10)
        let diagShiftY: Float = (subjCy >= 0.5 ? (-nnScale) * 0.08 : nnScale * 0.08)
        let topSubjE: Float = boxMean(subjInt, 35, f2i(i2f(h) * 0.10), 92, f2i(i2f(h) * 0.45))
        let botWideSubjE: Float = boxMean(subjInt, 15, f2i(i2f(h) * 0.48), 112, f2i(i2f(h) * 0.90))
        let t19: Float = boxMean(lumaInt, 0, 0, w / 4, h / 3) + boxMean(lumaInt, w &* 3 / 4, 0, w, h / 3)
        let topCornerDark: Float = 1.0 - ((t19) * 0.5)
        let triangleScore: Float = (kmin(topSubjE, botWideSubjE) * 1.8 + topCornerDark * 0.28 + (kabs(subjCx - 0.5) < 0.16 ? 0.20 : 0.0)).coerceIn(0.0, 1.0)
        let chiaroscuroScore: Float = (stdL > 0.22 && brightFrac > 0.08 && darkFrac > 0.14 ? (stdL - 0.16) * 2.4 + kmin(brightFrac, darkFrac) * 1.6 : 0.0).coerceIn(0.0, 1.0)
        let warmCoolEcho: Float = (kmin(fRO + fYG, fBC + fGT) * 4.5).coerceIn(0.0, 1.0)
        let layeredColorScore: Float = (fgDepthScore * 0.48 + warmCoolEcho * 0.42 + colorDiversity * 0.25).coerceIn(0.0, 1.0)
        let chiaroscuroHint: String
        if gateChiaroscuroOk && chiaroscuroScore > 0.42 {
            let evTip: String = tr("Hạ nhẹ EV -0.7 để giữ khối sáng tối & bóng ngược sáng")
            chiaroscuroHint = (finalPoseHint.isEmpty ? evTip : "\(finalPoseHint) · \(evTip)")
        } else {
            chiaroscuroHint = finalPoseHint
        }
        struct CandDef {
            var cx: Float
            var cy: Float
            var scale: Float
            var stratIdx: Int32
            var caption: String
            var compStyle: Int32
            var styleBonus: Float
            var customPoseHint: String?
            var explicitZoomMul: Float?
            var isZoomOut: Bool
            init(cx: Float, cy: Float, scale: Float, stratIdx: Int32, caption: String, compStyle: Int32 = LunaFrameEngine.STYLE_THIRDS, styleBonus: Float = 0.0, customPoseHint: String? = nil, explicitZoomMul: Float? = nil, isZoomOut: Bool = false) {
                self.cx = cx
                self.cy = cy
                self.scale = scale
                self.stratIdx = stratIdx
                self.caption = caption
                self.compStyle = compStyle
                self.styleBonus = styleBonus
                self.customPoseHint = customPoseHint
                self.explicitZoomMul = explicitZoomMul
                self.isZoomOut = isZoomOut
            }
            func copy(cx: Float? = nil, cy: Float? = nil, scale: Float? = nil, stratIdx: Int32? = nil, caption: String? = nil, compStyle: Int32? = nil, styleBonus: Float? = nil, customPoseHint: String?? = nil, explicitZoomMul: Float?? = nil, isZoomOut: Bool? = nil) -> CandDef {
                CandDef(cx: cx ?? self.cx, cy: cy ?? self.cy, scale: scale ?? self.scale, stratIdx: stratIdx ?? self.stratIdx, caption: caption ?? self.caption, compStyle: compStyle ?? self.compStyle, styleBonus: styleBonus ?? self.styleBonus, customPoseHint: customPoseHint ?? self.customPoseHint, explicitZoomMul: explicitZoomMul ?? self.explicitZoomMul, isZoomOut: isZoomOut ?? self.isZoomOut)
            }
        }

        let frameCaption: String = ((bestFrameType == 1) ? tr("Đóng khung cột đôi hai bên, đặt chủ thể nổi bật ở giữa") : (bestFrameType == 2) ? tr("Đóng khung mái hiên & tán lá, tạo chiều sâu đậm chất nghệ thuật") : tr("Đóng khung tự nhiên (Frame-in-Frame), gom ánh nhìn vào chủ thể"))
        let crossCaption: String = (kmin(diagPosNorm, diagNegNorm) > 0.16 ? tr("Bố cục đường chéo giao cắt (X/V), tạo nhịp hình học sắc nét") : tr("Bố cục đường chéo năng động, chia mảng sáng tối có lực hút"))
        let isObj: Bool = sceneDomain == LunaFrameEngine.DOMAIN_OBJECT
        let defs: KList<CandDef> = KList<CandDef>([CandDef(cx: (subjCx + thirdShiftX * (hasPerson ? 0.65 : 1.0)).coerceIn(nnScale * 0.5, 1.0 - nnScale * 0.5), cy: (hasPerson ? faceCy + nnScale * 0.11 : subjCy - nnScale * 0.04).coerceIn(nnScale * 0.5, 1.0 - nnScale * 0.5), scale: nnScale, stratIdx: 0, caption: ((hasPerson) ? tr("Chân dung đặt điểm 1/3, chừa khoảng thở trên đầu") : (contentClass == LunaFrameEngine.CONTENT_TEMPLE_PAGODA) ? tr("Đặt chùa/tháp tại điểm 1/3, giữ trọn dáng mái cong & khoảng trời") : (contentClass == LunaFrameEngine.CONTENT_BUILDING) ? tr("Đặt tòa nhà tại điểm 1/3, giữ thẳng trục đứng kiến trúc") : (contentClass == LunaFrameEngine.CONTENT_FOOD_DRINK) ? tr("Bố cục ẩm thực gọn sạch, đặt món chính nổi bật ở điểm 1/3") : (contentClass == LunaFrameEngine.CONTENT_FLOWER_MACRO) ? tr("Đặt bông hoa tại điểm 1/3, hậu cảnh dịu mắt làm nổi bật cánh hoa") : (contentClass == LunaFrameEngine.CONTENT_ANIMAL_PET) ? tr("Đặt thú cưng tại điểm 1/3, chừa khoảng trống theo hướng nhìn") : (isObj) ? tr("Đặt vật thể tại điểm 1/3, bố cục tĩnh vật gọn sạch") : tr("Chủ thể đặt điểm 1/3, hậu cảnh thoáng sạch")), compStyle: LunaFrameEngine.STYLE_THIRDS, styleBonus: (isObj ? 0.22 : 0.0)), CandDef(cx: subjCx.coerceIn(tightTeleScale * 0.5, 1.0 - tightTeleScale * 0.5), cy: (hasPerson ? faceCy + tightTeleScale * 0.10 : subjCy).coerceIn(tightTeleScale * 0.5, 1.0 - tightTeleScale * 0.5), scale: tightTeleScale, stratIdx: 1, caption: ((hasPerson) ? tr("Xóa phông nhẹ bằng tele, tách chủ thể khỏi nền rối") : (isObj) ? tr("Cận cảnh tách vật thể, loại bỏ chi tiết thừa xung quanh") : tr("Kéo gần chủ thể bằng tele, loại bỏ chi tiết thừa")), compStyle: LunaFrameEngine.STYLE_THIRDS, styleBonus: (isObj ? 0.24 : 0.0)), CandDef(cx: subjCx.coerceIn(nnScale * 0.5, 1.0 - nnScale * 0.5), cy: (hasPerson ? faceCy + nnScale * 0.10 : subjCy).coerceIn(nnScale * 0.5, 1.0 - nnScale * 0.5), scale: nnScale, stratIdx: 3, caption: ((hasPerson) ? tr("Chân dung cân đối giữa khung, tập trung biểu cảm") : (isObj) ? tr("Tĩnh vật cân đối giữa khung, làm nổi bật hình khối & chi tiết") : tr("Tách chủ thể khỏi hậu cảnh, bố cục cân đối")), compStyle: LunaFrameEngine.STYLE_THIRDS, styleBonus: (isObj ? 0.20 : 0.0)), CandDef(cx: (subjCx + negShiftX * (hasPerson ? 0.7 : 1.0)).coerceIn(balancedScale * 0.5, 1.0 - balancedScale * 0.5), cy: (hasPerson ? faceCy + balancedScale * 0.10 : subjCy + balancedScale * 0.05).coerceIn(balancedScale * 0.5, 1.0 - balancedScale * 0.5), scale: balancedScale, stratIdx: 6, caption: ((hasPerson) ? tr("Chừa khoảng thở hướng nhìn, làm nổi bật chủ thể") : (isObj) ? tr("Góc chụp tối giản, chừa khoảng trống làm nổi bật vật thể") : tr("Khoảng trống tối giản, làm nổi bật chủ thể")), compStyle: LunaFrameEngine.STYLE_THIRDS, styleBonus: (isObj ? 0.14 : 0.0)), CandDef(cx: subjCx.coerceIn(cornerScale * 0.5, 1.0 - cornerScale * 0.5), cy: (hasPerson ? faceCy + cornerScale * 0.10 : subjCy).coerceIn(cornerScale * 0.5, 1.0 - cornerScale * 0.5), scale: cornerScale, stratIdx: 5, caption: (hasPerson ? tr("Bắt trọn khoảnh khắc tự nhiên ở góc khung hình") : tr("Bắt trọn điểm nhấn nổi bật ở góc khung hình")), compStyle: LunaFrameEngine.STYLE_THIRDS)])
        if !isObj {
            _ = defs.add(CandDef(cx: subjCx.coerceIn(balancedScale * 0.5, 1.0 - balancedScale * 0.5), cy: (hasPerson ? faceCy + balancedScale * 0.12 : subjCy + balancedScale * 0.09).coerceIn(balancedScale * 0.5, 1.0 - balancedScale * 0.5), scale: balancedScale, stratIdx: 2, caption: (hasPerson ? tr("Lồng tiền cảnh mờ nhẹ, tạo chiều sâu chân dung") : tr("Tiền cảnh tạo chiều sâu, chủ thể nổi bật")), compStyle: LunaFrameEngine.STYLE_LAYERED_COLOR))
        }
        if gateFrameOk {
            _ = defs.add(CandDef(cx: bestFrameCx, cy: bestFrameCy, scale: bestFrameScale.coerceIn(minScale, kmax(minScale, 0.84)), stratIdx: 8, caption: frameCaption, compStyle: LunaFrameEngine.STYLE_FRAME_IN_FRAME, styleBonus: 0.24 + frameInFrameScore * 0.42 * rawDom.gateFrame))
        }
        if gateLeadingOk {
            _ = defs.add(CandDef(cx: (subjCx * 0.72 + 0.5 * 0.28).coerceIn(balancedScale * 0.5, 1.0 - balancedScale * 0.5), cy: (subjCy - balancedScale * 0.06).coerceIn(balancedScale * 0.5, 1.0 - balancedScale * 0.5), scale: balancedScale, stratIdx: 9, caption: tr("Đường dẫn hội tụ từ tiền cảnh, hút ánh nhìn thẳng vào chủ thể"), compStyle: LunaFrameEngine.STYLE_LEADING_LINES, styleBonus: 0.22 + leadingScore * 0.40 * rawDom.gateLeading))
        }
        if gateCrossOk {
            _ = defs.add(CandDef(cx: (subjCx * 0.55 + crossCx * 0.45).coerceIn(nnScale * 0.5, 1.0 - nnScale * 0.5), cy: (subjCy * 0.55 + crossCy * 0.45).coerceIn(nnScale * 0.5, 1.0 - nnScale * 0.5), scale: nnScale, stratIdx: 10, caption: crossCaption, compStyle: LunaFrameEngine.STYLE_DIAGONAL_CROSS, styleBonus: 0.22 + crossScore * 0.42 * rawDom.gateCross))
        }
        if sceneDomain == LunaFrameEngine.DOMAIN_SCENE && triangleScore >= 0.46 {
            _ = defs.add(CandDef(cx: (subjCx * 0.75 + 0.5 * 0.25).coerceIn(nnScale * 0.5, 1.0 - nnScale * 0.5), cy: (subjCy + nnScale * 0.05).coerceIn(nnScale * 0.5, 1.0 - nnScale * 0.5), scale: nnScale, stratIdx: 11, caption: tr("Bố cục tam giác vững chãi, tôn dáng chủ thể ở đỉnh trung tâm"), compStyle: LunaFrameEngine.STYLE_TRIANGLE, styleBonus: 0.18 + triangleScore * 0.32))
        }
        if gateChiaroscuroOk && chiaroscuroScore >= 0.40 {
            _ = defs.add(CandDef(cx: (subjCx - thirdShiftX * 0.55).coerceIn(tightTeleScale * 0.5, 1.0 - tightTeleScale * 0.5), cy: (subjCy - tightTeleScale * 0.05).coerceIn(tightTeleScale * 0.5, 1.0 - tightTeleScale * 0.5), scale: tightTeleScale, stratIdx: 12, caption: tr("Tương phản sáng tối rõ khối, nhấn bóng ngược sáng đầy cảm xúc"), compStyle: LunaFrameEngine.STYLE_CHIAROSCURO, styleBonus: 0.20 + chiaroscuroScore * 0.36 * rawDom.gateChiaroscuro, customPoseHint: chiaroscuroHint))
        }
        if sceneDomain == LunaFrameEngine.DOMAIN_SCENE && layeredColorScore >= 0.44 {
            _ = defs.add(CandDef(cx: (subjCx + thirdShiftX * 0.45).coerceIn(balancedScale * 0.5, 1.0 - balancedScale * 0.5), cy: (subjCy + balancedScale * 0.04).coerceIn(balancedScale * 0.5, 1.0 - balancedScale * 0.5), scale: balancedScale, stratIdx: 13, caption: tr("Đa lớp tiền-trung-hậu cảnh, hòa sắc ấm lạnh tạo chiều sâu"), compStyle: LunaFrameEngine.STYLE_LAYERED_COLOR, styleBonus: 0.18 + layeredColorScore * 0.34))
        }
        if wantsZoomOut || borderClipScore >= 0.30 {
            _ = defs.add(CandDef(cx: subjCx.coerceIn(0.32, 0.68), cy: subjCy.coerceIn(0.32, 0.68), scale: 0.94, stratIdx: 4, caption: (hasPerson ? tr("Lùi ra xa hoặc mở rộng khung, tránh cắt đầu & tay chân") : tr("Mở rộng khung hình để lấy trọn chủ thể")), compStyle: LunaFrameEngine.STYLE_THIRDS, explicitZoomMul: zoomOutMul, isZoomOut: true))
        }
        struct Scored {
            var score: Float
            var prop: LunaFrameProposal
            init(score: Float, prop: LunaFrameProposal) {
                self.score = score
                self.prop = prop
            }
            func copy(score: Float? = nil, prop: LunaFrameProposal? = nil) -> Scored {
                Scored(score: score ?? self.score, prop: prop ?? self.prop)
            }
        }

        let scored: KList<Scored> = KList<Scored>(defs.size)
        for d in defs {
            let cw: Int32 = f2i(i2f(w) * d.scale).coerceIn(14, w)
            let ch: Int32 = f2i(i2f(h) * d.scale).coerceIn(14, h)
            let x0: Int32 = f2i((d.cx * i2f(w)) - i2f(cw) * 0.5).coerceIn(0, w &- cw)
            let y0: Int32 = f2i((d.cy * i2f(h)) - i2f(ch) * 0.5).coerceIn(0, h &- ch)
            let subjRecall: Float = (boxSum(subjInt, x0, y0, x0 &+ cw, y0 &+ ch) / totalSubjEnergy).coerceIn(0.0, 1.0)
            let subjDensity: Float = boxMean(subjInt, x0, y0, x0 &+ cw, y0 &+ ch)
            let bgClean: Float = boxMean(bgInt, x0, y0, x0 &+ cw, y0 &+ ch)
            let fgDepth: Float = boxMean(fgInt, x0, y0 &+ f2i(i2f(ch) * 0.65), x0 &+ cw, y0 &+ ch)
            let nnBonus: Float = (d.stratIdx == pred.compStrategy ? 0.54 : 0.0)
            let cornerBonus: Float = (d.stratIdx == 5 && cornerSalience > 0.52 ? 0.32 : 0.0)
            let zoomOutBonus: Float = (d.isZoomOut && wantsZoomOut ? 0.55 : 0.0)
            let t20: Float = nnBonus + cornerBonus + zoomOutBonus + d.styleBonus + subjRecall * 0.32
            let t21: Float = t20 + subjDensity * 0.34 + bgClean * 0.16
            let score: Float = t21 + fgDepth * 0.12
            let finalCx: Float = (i2f(x0) + i2f(cw) * 0.5) / i2f(w)
            let finalCy: Float = (i2f(y0) + i2f(ch) * 0.5) / i2f(h)
            let minZoomFloor: Float = (aspectMode == LunaFrameEngine.ASPECT_XPAN ? 1.0 : (hasTele ? 1.25 : 1.08))
            let zoomMul: Float = (d.explicitZoomMul ?? (1.0 / d.scale).coerceIn(minZoomFloor, kmax(minZoomFloor, maxAllowedMul)))
            _ = scored.add(Scored(score: score, prop: LunaFrameProposal(normCx: finalCx, normCy: finalCy, cropScale: d.scale, zoomMul: zoomMul, caption: d.caption, isCloud: false, suggestedFilterName: chosenFilterName, envLabel: chosenEnvLabel, rollMode: pose.rollMode, targetRollDeg: pose.targetRollDeg, elevMode: pose.elevMode, poseHint: (d.customPoseHint ?? finalPoseHint), alreadyOptimal: false, needsZoomOut: d.isZoomOut, compStyle: d.compStyle)))
        }
        scored.sortByDescending({ (it: Scored) -> Float in
            return it.score
        })
        let pool: KList<Scored> = scored.toMutableList()
        let diverse: KList<LunaFrameProposal> = KList<LunaFrameProposal>(pool.size)
        if pool.isNotEmpty() {
            _ = diverse.add(pool.removeAt(0).prop)
            while pool.isNotEmpty() {
                var bestIdx: Int32 = 0
                var bestMmr: Float = -1e9
                for i in pool.indices {
                    let cand: Scored = pool[i]
                    var maxSim: Float = 0.0
                    var styleCount: Int32 = 0
                    for picked in diverse {
                        if picked.compStyle == cand.prop.compStyle {
                            styleCount &+= 1
                        }
                        let dx: Float = picked.normCx - cand.prop.normCx
                        let dy: Float = picked.normCy - cand.prop.normCy
                        let ds: Float = kabs(picked.cropScale - cand.prop.cropScale)
                        let geomSim: Float = (1.0 - (ksqrt(dx * dx + dy * dy) * 3.2 + ds * 2.2)).coerceIn(0.0, 1.0)
                        if geomSim > maxSim {
                            maxSim = geomSim
                        }
                    }
                    let stylePen: Float = i2f(styleCount) * 0.28
                    let mmr: Float = cand.score - maxSim * 0.34 - stylePen
                    if mmr > bestMmr {
                        bestMmr = mmr
                        bestIdx = i
                    }
                }
                _ = diverse.add(pool.removeAt(bestIdx).prop)
            }
        }
        if diverse.isEmpty() {
            return KList<LunaFrameProposal>()
        }
        let shift: Int32 = ((candidateOffset % diverse.size) &+ diverse.size) % diverse.size
        return (diverse.drop(shift) + diverse.take(shift))
    }

}

