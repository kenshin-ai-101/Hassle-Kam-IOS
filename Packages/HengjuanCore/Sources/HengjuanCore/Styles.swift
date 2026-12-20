import Foundation

public struct FilmStyle: Codable, Equatable, Identifiable, Sendable {
    public enum Kind: String, Codable, Sendable { case original, adaptive, look, film, custom }
    public var id: String
    public var name: String
    public var note: String
    public var kind: Kind
    public var recipe: ColorRecipe

    public init(id: String, name: String, note: String, kind: Kind, recipe: ColorRecipe) {
        self.id = id; self.name = name; self.note = note; self.kind = kind; self.recipe = recipe
    }

    /// 内置风格。参数全部为本项目自行设计，名称取自中国画与日常光线。
    public static let builtIn: [FilmStyle] = [
        FilmStyle(id: "su", name: "素", note: "不加修饰", kind: .original, recipe: ColorRecipe()),
        FilmStyle(id: "auto-deep", name: "随景·沉", note: "按场景压暗、分层", kind: .adaptive, recipe: ColorRecipe {
            $0.contrast = 0.26; $0.rolloff = 0.45; $0.saturation = -0.10; $0.vibrance = 0.10
            $0.shadowA = -0.010; $0.shadowB = -0.016; $0.highlightA = 0.004; $0.highlightB = 0.014
        }),
        FilmStyle(id: "auto-vivid", name: "随景·艳", note: "按场景提色，护住肤色", kind: .adaptive, recipe: ColorRecipe {
            $0.contrast = 0.16; $0.rolloff = 0.30; $0.vibrance = 0.42; $0.saturation = 0.04
            $0.bands = [.init(center: 55, width: 34, chroma: -0.14)]
        }),
        FilmStyle(id: "auto-true", name: "随景·真", note: "按场景校正偏色", kind: .adaptive, recipe: ColorRecipe {
            $0.contrast = 0.06; $0.rolloff = 0.20
        }),
        FilmStyle(id: "pingchuan", name: "平川", note: "自然、干净", kind: .look, recipe: ColorRecipe {
            $0.contrast = 0.12; $0.rolloff = 0.35; $0.vibrance = 0.08; $0.temperature = 0.05
        }),
        FilmStyle(id: "qinglv", name: "青绿", note: "山水，绿与蓝更沉", kind: .look, recipe: ColorRecipe {
            $0.contrast = 0.20; $0.rolloff = 0.30; $0.vibrance = 0.24
            $0.bands = [.init(center: 135, width: 50, hue: 14, chroma: 0.12, light: -0.22), .init(center: 245, width: 48, hue: -10, chroma: 0.16, light: -0.25)]
            $0.shadowA = -0.010; $0.shadowB = -0.004
        }),
        FilmStyle(id: "qianjiang", name: "浅绛", note: "人像，暖而柔", kind: .look, recipe: ColorRecipe {
            $0.contrast = -0.04; $0.rolloff = 0.55; $0.temperature = 0.10; $0.fade = 0.10; $0.saturation = -0.06
            $0.bands = [.init(center: 50, width: 36, hue: 3, chroma: -0.06, light: 0.20)]
            $0.highlightA = 0.006; $0.highlightB = 0.010
        }),
        FilmStyle(id: "mushan", name: "暮山", note: "黄昏，金与紫", kind: .look, recipe: ColorRecipe {
            $0.contrast = 0.14; $0.rolloff = 0.45; $0.temperature = 0.26; $0.vibrance = 0.16
            $0.shadowA = 0.012; $0.shadowB = -0.020; $0.highlightA = 0.010; $0.highlightB = 0.030
        }),
        FilmStyle(id: "hanjiang", name: "寒江", note: "冷、低饱和", kind: .look, recipe: ColorRecipe {
            $0.contrast = 0.24; $0.rolloff = 0.35; $0.temperature = -0.16; $0.saturation = -0.28
            $0.shadowA = -0.012; $0.shadowB = -0.022; $0.highlightB = 0.010
        }),
        FilmStyle(id: "mo", name: "墨", note: "黑白，层次分明", kind: .look, recipe: ColorRecipe {
            $0.contrast = 0.34; $0.rolloff = 0.30; $0.monoMix = [0.34, 0.52, 0.14]
        }),
        FilmStyle(id: "f-nuan400", name: "暖卷 400", note: "负片，柔和颗粒", kind: .film, recipe: ColorRecipe {
            $0.contrast = 0.04; $0.rolloff = 0.60; $0.temperature = 0.08; $0.fade = 0.16; $0.saturation = -0.05
            $0.bands = [.init(center: 140, width: 50, hue: -8, chroma: -0.18), .init(center: 50, width: 36, light: 0.14)]
            $0.shadowA = -0.008; $0.shadowB = 0.004; $0.highlightB = 0.014
            $0.grain = 0.30; $0.halation = 0.18
        }),
        FilmStyle(id: "f-yan50", name: "艳卷 50", note: "反转片，浓郁", kind: .film, recipe: ColorRecipe {
            $0.contrast = 0.44; $0.rolloff = 0.22; $0.saturation = 0.18; $0.vibrance = 0.22
            $0.bands = [.init(center: 28, width: 34, chroma: 0.10, light: -0.15), .init(center: 250, width: 46, light: -0.35)]
            $0.shadowB = -0.012; $0.grain = 0.10; $0.halation = 0.06
        }),
        FilmStyle(id: "f-ye800", name: "夜卷 800", note: "灯光片，冷影红晕", kind: .film, recipe: ColorRecipe {
            $0.contrast = 0.16; $0.rolloff = 0.50; $0.temperature = -0.22; $0.fade = 0.10; $0.vibrance = 0.10
            $0.shadowA = -0.018; $0.shadowB = -0.020; $0.highlightA = 0.008; $0.highlightB = 0.006
            $0.grain = 0.42; $0.halation = 0.85
        }),
        FilmStyle(id: "f-mo400", name: "墨卷 400", note: "黑白，粗颗粒", kind: .film, recipe: ColorRecipe {
            $0.contrast = 0.46; $0.rolloff = 0.35; $0.fade = 0.06; $0.monoMix = [0.42, 0.44, 0.14]
            $0.grain = 0.66; $0.halation = 0.08
        }),
    ]

    public static func builtIn(id: String) -> FilmStyle? { builtIn.first { $0.id == id } }
}

/// 一次拍摄的完整调色状态。预览和成片都只从这里取值，两边不会各算各的。
public struct Look: Codable, Equatable, Sendable {
    public var style: FilmStyle = FilmStyle.builtIn[0]
    public var strength: Float = 1
    public var palette = PalettePoint()
    public var adjust = ColorRecipe()
    public var lutID: String? = nil
    public var lutAmount: Float = 1

    public init() {}

    /// 最终配方。`scene` 只影响“随景”风格。
    public func recipe(scene: SceneStats? = nil) -> ColorRecipe {
        var base = style.recipe
        if style.kind == .adaptive, let s = scene { base = base.adding(s.correction(for: style.id)) }
        return base.scaled(strength).adding(palette.recipe).adding(adjust)
    }
}

/// 画面统计，驱动“随景”风格与构图提示里的风格推荐。
public struct SceneStats: Codable, Equatable, Sendable {
    public var p05: Float, median: Float, p95: Float
    public var clipped: Float        // 过曝像素占比
    public var castA: Float, castB: Float   // 近中性像素的平均偏色
    public var chroma: Float
    public var greenShare: Float, skyShare: Float, warmShare: Float
    /// 神经网络对光源和曝光的判断。
    public var judgement = SceneJudgement()

    public init(p05: Float = 0.1, median: Float = 0.5, p95: Float = 0.9, clipped: Float = 0, castA: Float = 0, castB: Float = 0,
                chroma: Float = 0.06, greenShare: Float = 0, skyShare: Float = 0, warmShare: Float = 0) {
        self.p05 = p05; self.median = median; self.p95 = p95; self.clipped = clipped; self.castA = castA; self.castB = castB
        self.chroma = chroma; self.greenShare = greenShare; self.skyShare = skyShare; self.warmShare = warmShare
    }

    /// 在缩小图上统计（最多约 2 万个采样点）。
    public init(image: PixelImage) {
        let n = image.width * image.height, step = max(1, n / 20_000)
        var hist = [Int](repeating: 0, count: 256)
        var ca: Float = 0, cb: Float = 0, cn: Float = 0, cSum: Float = 0
        var green = 0, sky = 0, warm = 0, clip = 0, total = 0
        var i = 0
        while i < n {
            let R = image.data[i * 4], G = image.data[i * 4 + 1], B = image.data[i * 4 + 2]
            let lin = Transfer.linearFromByte
            let (L, a, b) = Oklab.fromLinearP3(lin[Int(R)], lin[Int(G)], lin[Int(B)])
            hist[Int(clamp(L * 255, 0, 255))] += 1
            let C = sqrtf(a * a + b * b)
            cSum += C; total += 1
            if max(R, max(G, B)) >= 252 { clip += 1 }
            if C < 0.06 && L > 0.25 && L < 0.92 { ca += a; cb += b; cn += 1 }
            if C > 0.04 {
                let h = atan2f(b, a) * 180 / .pi
                if h > 105 && h < 165 { green += 1 }
                if h < -80 && h > -140 { sky += 1 }
                if h > 25 && h < 100 { warm += 1 }
            }
            i += step
        }
        func pct(_ q: Float) -> Float {
            var acc = 0; let target = Int(Float(total) * q)
            for (k, v) in hist.enumerated() { acc += v; if acc > target { return Float(k) / 255 } }
            return 1
        }
        let t = Float(max(1, total))
        self.init(p05: pct(0.05), median: pct(0.5), p95: pct(0.95), clipped: Float(clip) / t,
                  castA: cn > 50 ? ca / cn : 0, castB: cn > 50 ? cb / cn : 0, chroma: cSum / t,
                  greenShare: Float(green) / t, skyShare: Float(sky) / t, warmShare: Float(warm) / t)
        judgement = SceneNet.judge(image)
    }

    /// “随景”三种风格的自动调整。光源和曝光听网络的判断，反差和高光由画面统计决定。
    func correction(for styleID: String) -> ColorRecipe {
        ColorRecipe {
            let deep = styleID == "auto-deep", real = styleID == "auto-true"
            // 网络对曝光的把握不如对光源准，只采纳一部分；已经过曝时不再提亮
            let ev = judgement.exposure * (real ? 0.7 : 0.5) - (deep ? 0.18 : 0)
            $0.exposure = clamp(ev, -0.6, 0.6) * (clipped > 0.04 && ev > 0 ? 0.4 : 1)
            $0.rolloff = clamp(clipped * 4, 0, 0.35)
            $0.contrast = clamp(0.75 - (p95 - p05), -0.15, 0.2) * 0.8      // 动态范围已经很大时少加反差
            // “真”尽量还原中性光；另外两种保留大部分现场气氛
            let wb: Float = real ? 0.85 : 0.30
            $0.temperature = clamp(judgement.temperature * wb, -1.5, 1.5)
            $0.tint = clamp(judgement.tint * wb, -1, 1)
            if styleID == "auto-vivid" { $0.vibrance = clamp((0.09 - chroma) * 2.4, -0.2, 0.2) }
        }
    }
}

extension SceneStats {
    /// 向新统计值靠拢，k 为每次靠拢的比例。
    public func blended(with n: SceneStats, _ k: Float) -> SceneStats {
        func m(_ p: KeyPath<SceneStats, Float>) -> Float { lerp(self[keyPath: p], n[keyPath: p], k) }
        var o = SceneStats(p05: m(\.p05), median: m(\.median), p95: m(\.p95), clipped: m(\.clipped), castA: m(\.castA), castB: m(\.castB),
                          chroma: m(\.chroma), greenShare: m(\.greenShare), skyShare: m(\.skyShare), warmShare: m(\.warmShare))
        o.judgement = SceneJudgement(temperature: m(\.judgement.temperature), tint: m(\.judgement.tint), exposure: m(\.judgement.exposure))
        return o
    }
}
