import Foundation

/// 一段程序合成的引导音效：时长、增益、是否走独占声道，以及逐样本的波形公式。
struct IntroWave: Sendable {
    var durMs: Int, gain: Double, exclusive: Bool
    var f: @Sendable (Int, Double, Double) -> Double
    init(_ durMs: Int, _ gain: Double, exclusive: Bool = false, _ f: @escaping @Sendable (Int, Double, Double) -> Double) { self.durMs = durMs; self.gain = gain; self.exclusive = exclusive; self.f = f }
}

/// 参考项目 IntroSfx.kt 的波形，逐个照搬。只依赖 Foundation，便于和原版逐样本比对。
/// 44.1 kHz 16 位单声道；尾部余弦淡出、tanh 软削波都与原版 playAsync 相同。
enum IntroWaves {
    static let sampleRate = 44100

    /// 生成 PCM。波形公式的参数依次是样本序号 i、时间 t（秒）和进度 u（0–1）。
    /// 生成 PCM。generator 的参数依次是样本序号 i、时间 t（秒）和进度 u（0–1）。
    static func render(_ w: IntroWave) -> [Int16] {
        let durMs = w.durMs, gain = w.gain, generator = w.f
        let sr = Double(sampleRate)
        let n = max(1, (sampleRate * durMs) / 1000)
        let durSec = Double(durMs) / 1000
        // 尾部 34%（长音至少 110 ms）用升余弦淡出，短音只留 14 ms 以内
        let tailSec = durMs >= 200 ? max(0.110, durSec * 0.34) : min(0.014, durSec * 0.35)
        var pcm = [Int16](repeating: 0, count: n)
        for i in 0..<n {
            let t = Double(i) / sr
            let u = min(max(t / durSec, 0), 1)
            let edgeIn = min(max(t / 0.004, 0), 1)
            let rem = durSec - t
            let edgeOut: Double
            if rem < tailSec { let r = min(max(rem / tailSec, 0), 1); edgeOut = 0.5 - 0.5 * cos(r * .pi) } else { edgeOut = 1 }
            let raw = generator(i, t, u) * gain * edgeIn * edgeOut
            let v = Int(tanh(raw) * 32767.0)    // Kotlin 的 toInt() 向零取整，Swift 的 Int() 相同
            pcm[i] = Int16(min(max(v, -32767), 32767))
        }
        return pcm
    }

    /// 把单声道 16 位 PCM 包成 WAV，交给 AVAudioPlayer。
    static func wav(_ pcm: [Int16]) -> Data {
        var d = Data(capacity: 44 + pcm.count * 2)
        func u32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        let bytes = UInt32(pcm.count * 2)
        d.append(contentsOf: Array("RIFF".utf8)); u32(36 + bytes); d.append(contentsOf: Array("WAVE".utf8))
        d.append(contentsOf: Array("fmt ".utf8)); u32(16); u16(1); u16(1); u32(UInt32(sampleRate)); u32(UInt32(sampleRate * 2)); u16(2); u16(16)
        d.append(contentsOf: Array("data".utf8)); u32(bytes)
        pcm.forEach { u16(UInt16(bitPattern: $0.littleEndian)) }
        return d
    }

    // MARK: 各个音效，编号和注释沿用原版

    /// 0a. 按下“长按以启动”红色按钮时清脆的机械咔哒。
    static func holdPress() -> IntroWave {
        IntroWave(32, 0.72) { _, t, _ in
            let envHi = exp(-t * 420.0), envLo = exp(-t * 145.0)
            let hi = sin(2 * .pi * 2650.0 * t) * 0.55 + sin(2 * .pi * 4400.0 * t) * 0.35
            let lo = sin(2 * .pi * 310.0 * t) * 0.55
            return hi * envHi + lo * envLo
        }
    }

    /// 0b. 按满 100% 时双响机械锁扣，加一声上扬的低音。
    static func holdComplete() -> IntroWave {
        IntroWave(380, 0.78, exclusive: true) { _, t, _ in
            let c1 = (sin(2 * .pi * 2800.0 * t) * 0.5 + sin(2 * .pi * 360.0 * t) * 0.5) * exp(-t * 320.0)
            let t2 = t - 0.028
            let c2 = t2 > 0 ? (sin(2 * .pi * 3600.0 * t2) * 0.45 + sin(2 * .pi * 520.0 * t2) * 0.45) * exp(-t2 * 260.0) : 0
            let subFreq = 105.0 + 55.0 * (1.0 - exp(-t * 8.0))
            let sub = sin(2 * .pi * subFreq * t) * (1.0 - exp(-t * 45.0)) * exp(-t * 7.5) * 0.48
            return c1 + c2 + sub
        }
    }

    /// 1. Yume. 标志在黑底上浮现时温暖的铺底和声。
    static func logoBloom() -> IntroWave {
        IntroWave(940, 0.52, exclusive: true) { _, t, u in
            let env = pow(sin(u * .pi), 1.45) * (1.0 - 0.25 * u)
            let s1 = sin(2 * .pi * 130.81 * t) * 0.40
            let s2 = sin(2 * .pi * 196.00 * t) * 0.30
            let s3 = sin(2 * .pi * 293.66 * t) * 0.20
            let s4 = sin(2 * .pi * 329.63 * t) * 0.14 * (0.6 + 0.4 * sin(2 * .pi * 2.5 * t))
            return (s1 + s2 + s3 + s4) * env
        }
    }



    /// 5. 问候出现时两音玻璃铃（原版定义了但没有调用，保留以便对照）。
    static func greetingReveal() -> IntroWave {
        IntroWave(760, 0.54, exclusive: true) { _, t, _ in
            let n1 = (sin(2 * .pi * 659.25 * t) * 0.52 + sin(2 * .pi * 1318.5 * t) * 0.16) * exp(-t * 6.2)
            let t2 = t - 0.11
            let n2 = t2 > 0 ? (sin(2 * .pi * 987.77 * t2) * 0.48 + sin(2 * .pi * 1975.5 * t2) * 0.14) * exp(-t2 * 4.8) : 0
            return n1 + n2
        }
    }

    /// 6. 点选语言或“完成”时像拨光圈环的轻响。
    static func langTick() -> IntroWave {
        IntroWave(38, 0.48) { _, t, _ in (sin(2 * .pi * 1480.0 * t) * 0.52 + sin(2 * .pi * 2960.0 * t) * 0.20) * exp(-t * 175.0) }
    }

    /// 7. 功能导览翻页：一阵风声加两音铃。
    static func slideWhoosh(_ slideIndex: Int) -> IntroWave {
        IntroWave(460, 0.52, exclusive: true) { i, t, u in
            let whoosh = (KotlinRandom.double(seed: i * 23 + slideIndex) * 2.0 - 1.0) * 0.08 * pow(sin(u * .pi), 1.6)
            let notes = [523.25, 587.33, 659.25, 783.99, 880.00]
            let f0 = notes[min(max(slideIndex, 0), notes.count - 1)], f1 = f0 * 1.25
            let chime1 = sin(2 * .pi * f0 * t) * exp(-t * 8.5) * 0.34
            let t2 = t - 0.052
            let chime2 = t2 > 0 ? sin(2 * .pi * f1 * t2) * exp(-t2 * 6.8) * 0.28 : 0
            return whoosh + chime1 + chime2
        }
    }

    /// 8. 翻动三张 AI 色彩卡片。
    static func cardSwipe(_ cardIndex: Int) -> IntroWave {
        IntroWave(380, 0.54, exclusive: true) { i, t, u in
            let flick = (KotlinRandom.double(seed: i * 19 + cardIndex) * 2.0 - 1.0) * 0.12 * exp(-t * 36.0)
            let freqs = [523.25, 659.25, 783.99]
            let f = freqs[((cardIndex % 3) + 3) % 3]
            let bell = (sin(2 * .pi * f * t) * 0.46 + sin(2 * .pi * f * 2.0 * t) * 0.12) * exp(-t * 8.8) * (1.0 - 0.18 * u)
            return flick + bell
        }
    }

    /// 9. 进入相机前的收尾和弦。
    static func closingChord() -> IntroWave {
        IntroWave(1450, 0.56, exclusive: true) { _, t, u in
            let env = (1.0 - exp(-t * 6.5)) * exp(-t * 1.85) * (1.0 - 0.12 * u)
            let a = sin(2 * .pi * 220.00 * t) * 0.28, e = sin(2 * .pi * 329.63 * t) * 0.24, gs = sin(2 * .pi * 415.30 * t) * 0.18
            let b = sin(2 * .pi * 493.88 * t) * 0.16, e5 = sin(2 * .pi * 659.25 * t) * 0.11
            return (a + e + gs + b + e5) * env
        }
    }

    /// 10. 打开社群（加群、获取更新）一步时的提示音。
    static func updatePopup() -> IntroWave {
        IntroWave(520, 0.50, exclusive: true) { _, t, _ in
            let n1 = sin(2 * .pi * 587.33 * t) * exp(-t * 8.8) * 0.38
            let t2 = t - 0.080
            let n2 = t2 > 0 ? sin(2 * .pi * 880.00 * t2) * exp(-t2 * 6.5) * 0.42 : 0
            return n1 + n2
        }
    }

    /// 11. 选择 XPan / X2D 机身时的机械快门和余音。
    static func modeSelect() -> IntroWave {
        IntroWave(560, 0.72, exclusive: true) { i, t, _ in
            let click1 = (sin(2 * .pi * 1950.0 * t) * 0.5 + sin(2 * .pi * 360.0 * t) * 0.5) * exp(-t * 240.0)
            let t2 = t - 0.036
            let click2 = t2 > 0 ? (sin(2 * .pi * 2400.0 * t2) * 0.42 + (KotlinRandom.double(seed: i * 13) * 2.0 - 1.0) * 0.22) * exp(-t2 * 190.0) : 0
            let ring = (sin(2 * .pi * 440.0 * t) * 0.26 + sin(2 * .pi * 659.25 * t) * 0.20) * (1.0 - exp(-t * 24.0)) * exp(-t * 5.2)
            return click1 + click2 + ring
        }
    }

    /// 12. “值得关注”里 4I 变成 AI 时的低音撞击和红光。
    static func aiMorphImpact() -> IntroWave {
        IntroWave(880, 0.80, exclusive: true) { _, t, u in
            let thudFreq = 118.0 * exp(-t * 9.5) + 46.0
            let thud = sin(2 * .pi * thudFreq * t) * exp(-t * 8.2) * 0.72
            let snap = (sin(2 * .pi * 1850.0 * t) * 0.32 + sin(2 * .pi * 3200.0 * t) * 0.18) * exp(-t * 95.0)
            let bloomEnv = (1.0 - exp(-t * 14.0)) * exp(-t * 3.1) * (1.0 - 0.18 * u)
            let shimmer = (sin(2 * .pi * 293.66 * t) * 0.24 + sin(2 * .pi * 440.00 * t) * 0.20 + sin(2 * .pi * 587.33 * t) * 0.14) * bloomEnv
            return thud + snap + shimmer
        }
    }

    /// 13. 普通照片 ↔ AI HDR 切换。
    static func tabSwitch(_ tabIndex: Int) -> IntroWave {
        IntroWave(240, 0.56) { i, t, u in
            let isHdr = tabIndex % 2 != 0
            let tick = (sin(2 * .pi * (isHdr ? 1920.0 : 1560.0) * t) * 0.34 + (KotlinRandom.double(seed: i * 31 + tabIndex) * 2.0 - 1.0) * 0.08) * exp(-t * 165.0)
            let f1 = 659.25, f2 = isHdr ? 880.00 : 523.25
            let n1 = sin(2 * .pi * f1 * t) * exp(-t * 17.5) * 0.34
            let t2 = t - 0.042
            let n2 = t2 > 0 ? (sin(2 * .pi * f2 * t2) * 0.36 + sin(2 * .pi * f2 * 2.0 * t2) * 0.08) * exp(-t2 * 13.5) * (1.0 - 0.15 * u) : 0
            return tick + n1 + n2
        }
    }

}

/// Kotlin 标准库的 Random(seed)（XorWow），原版的风声和噪声用它逐样本取随机数。
/// 照搬同样的算法，生成的数和原版逐位相同。
struct KotlinRandom {
    private var x: Int32, y: Int32, z: Int32, w: Int32, v: Int32, addend: Int32
    init(seed: Int32) {
        let s1 = seed, s2 = seed >> 31
        x = s1; y = s2; z = 0; w = 0; v = ~s1
        addend = (s1 << 10) ^ Int32(bitPattern: UInt32(bitPattern: s2) >> 4)
        for _ in 0..<64 { _ = nextInt() }
    }
    mutating func nextInt() -> Int32 {
        var t = x
        t = t ^ Int32(bitPattern: UInt32(bitPattern: t) >> 2)
        x = y; y = z; z = w
        let v0 = v
        w = v0
        t = (t ^ (t << 1)) ^ v0 ^ (v0 << 4)
        v = t
        addend = addend &+ 362437
        return t &+ addend
    }
    mutating func nextBits(_ n: Int) -> Int32 { Int32(bitPattern: UInt32(bitPattern: nextInt()) >> UInt32(32 - n)) & (Int32(-n) >> 31) }
    /// 原版每个样本都 new 一个 Random(seed) 再取 nextDouble()。
    static func double(seed: Int) -> Double { var r = KotlinRandom(seed: Int32(truncatingIfNeeded: seed)); return r.nextDouble() }
    mutating func nextDouble() -> Double {
        let hi = Int64(nextBits(26)), lo = Int64(nextBits(27))
        return Double((hi << 27) + lo) / Double(Int64(1) << 53)
    }
}
