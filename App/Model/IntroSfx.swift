import AVFoundation
import Foundation
import UIKit

/// 开机引导的音效和震动，照参考项目 IntroSfx.kt 移植，波形见 IntroWaves。
/// “独占”音效共用一个声道：新的一声开始时，上一声在约 75 ms 内淡出后停止，不会叠在一起或被硬切。
/// 字母吸入和红点落下两声是 WAV 文件（Sounds 里的 suck、drop），同样走独占声道。
///
/// AVAudioPlayer 的准备和播放会同步等待音频队列，队列启动时又可能回到主线程。
/// 若在 MainActor 上做这件事，模拟器上会和主线程互相等待，引导页就此冻住。
/// 因此会话激活和 play 都放到专用串行队列，主线程只负责触发和震动，并且不等待这条队列。
enum IntroSfx {
    /// 跟随静音键时用“环境”类别，和相机其他音效一致。由 CameraModel 同步设置。
    @MainActor static var respectSilent = true

    private static let audio = DispatchQueue(label: "hasslekam.intro-sfx")
    private static let state = NSLock()
    nonisolated(unsafe) private static var active: AVAudioPlayer?
    nonisolated(unsafe) private static var generation = 0
    nonisolated(unsafe) private static var oneShots: [ObjectIdentifier: AVAudioPlayer] = [:]

    private static func play(_ w: IntroWave) {
        let exclusive = w.exclusive
        let gen = exclusive ? next() : 0
        Task { @MainActor in
            let silent = respectSilent
            let data = await Task.detached(priority: .userInitiated) {
                IntroWaves.wav(IntroWaves.render(w))
            }.value
            audio.async {
                if exclusive, gen != currentGeneration() { return }
                guard let p = try? AVAudioPlayer(data: data) else { return }
                start(p, volume: 1, exclusive: exclusive, silent: silent)
            }
        }
    }

    /// 参考项目 playRawWav：从资源里读 WAV。
    private static func file(_ name: String, gain: Float) {
        let gen = next()
        Task { @MainActor in
            let silent = respectSilent
            audio.async {
                guard gen == currentGeneration(),
                      let u = Bundle.main.url(forResource: name, withExtension: "wav"),
                      let p = try? AVAudioPlayer(contentsOf: u) else { return }
                start(p, volume: min(max(gain, 0), 1), exclusive: true, silent: silent)
            }
        }
    }

    private static func next() -> Int {
        state.lock()
        generation += 1
        let gen = generation
        state.unlock()
        return gen
    }

    private static func currentGeneration() -> Int {
        state.lock()
        let gen = generation
        state.unlock()
        return gen
    }

    /// 只在 audio 队列上调用。
    private static func start(_ p: AVAudioPlayer, volume: Float, exclusive: Bool, silent: Bool) {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(silent ? .ambient : .playback, options: [.mixWithOthers])
        try? session.setActive(true)
        p.volume = volume
        // 不调用 prepareToPlay()：它会同步占住音频队列，队列启动时又可能回到主线程。
        // 长按完成时主线程若再等待这条队列，引导页会冻住。play() 会自行准备。
        let id = ObjectIdentifier(p)
        if exclusive {
            if let prev = active, prev !== p {
                // 约 75 ms 淡出后释放（原版 8 步 × 9 ms）
                prev.setVolume(0, fadeDuration: 0.072)
                audio.asyncAfter(deadline: .now() + 0.08) { prev.stop() }
            }
            active = p
            p.play()
            audio.asyncAfter(deadline: .now() + p.duration + 0.09) {
                if let a = active, ObjectIdentifier(a) == id { active = nil }
            }
        } else {
            oneShots[id] = p
            p.play()
            audio.asyncAfter(deadline: .now() + p.duration + 0.08) {
                oneShots[id] = nil
            }
        }
    }

    // MARK: 各个音效，编号沿用原版

    /// 0a. 按下“长按以启动”按钮。
    static func playHoldPress() { play(IntroWaves.holdPress()) }
    /// 0b. 按满 100%。
    static func playHoldComplete() { play(IntroWaves.holdComplete()) }
    /// 1. Yume. 标志浮现。
    static func playLogoBloom() { play(IntroWaves.logoBloom()) }
    /// 2. 字母被吸进红点（res/raw/sfx_letter_suck，增益 0.96）。
    static func playLetterSuck() { file("suck", gain: 0.96) }
    /// 4. 红点落下荡开波纹（res/raw/sfx_dot_drop，增益 1.0）。
    static func playDotDropImpact() { file("drop", gain: 1.0) }
    /// 5. 问候两音铃（原版定义了但没有调用）。
    static func playGreetingReveal() { play(IntroWaves.greetingReveal()) }
    /// 6. 选语言、点“完成”。
    static func playLangTick() { play(IntroWaves.langTick()) }
    /// 7. 导览翻页。
    static func playSlideWhoosh(_ i: Int) { play(IntroWaves.slideWhoosh(i)) }
    /// 8. 翻 AI 色彩卡片。
    static func playCardSwipe(_ i: Int) { play(IntroWaves.cardSwipe(i)) }
    /// 9. 收尾和弦。
    static func playClosingChord() { play(IntroWaves.closingChord()) }
    /// 10. 打开社群一步。
    static func playUpdatePopup() { play(IntroWaves.updatePopup()) }
    /// 11. 选择机身。
    static func playModeSelect() { play(IntroWaves.modeSelect()) }
    /// 12. 4I 变成 AI。
    static func playAiMorphImpact() { play(IntroWaves.aiMorphImpact()) }
    /// 13. 普通照片 ↔ AI HDR。
    static func playTabSwitch(_ i: Int) { play(IntroWaves.tabSwitch(i)) }

    // MARK: 震动（参考项目 hapticTick / hapticConfirm / hapticImpact）

    @MainActor private static let tickGen = UIImpactFeedbackGenerator(style: .light)
    @MainActor private static let confirmGen = UIImpactFeedbackGenerator(style: .medium)
    @MainActor private static let impactGen = UIImpactFeedbackGenerator(style: .heavy)
    /// 14 ms、强度 125/255。
    @MainActor static func hapticTick() { tickGen.impactOccurred(intensity: 125.0 / 255) }
    /// 22 ms、强度 185/255。
    @MainActor static func hapticConfirm() { confirmGen.impactOccurred(intensity: 185.0 / 255) }
    /// 波形 0-42-24-26 ms，强度 255 后接 145。
    @MainActor static func hapticImpact() {
        impactGen.impactOccurred(intensity: 1)
        Task { try? await Task.sleep(for: .milliseconds(66)); IntroSfx.tickGen.impactOccurred(intensity: 145.0 / 255) }
    }
    /// 长按开始（LaunchIntroView.triggerHaptic(false)）：22 ms、175/255。
    @MainActor static func hapticHoldStart() { confirmGen.impactOccurred(intensity: 175.0 / 255) }
    /// 按满（triggerHaptic(true)）：0-26-38-18 ms，220 后接 160。
    @MainActor static func hapticHoldDone() {
        confirmGen.impactOccurred(intensity: 220.0 / 255)
        Task { try? await Task.sleep(for: .milliseconds(64)); IntroSfx.tickGen.impactOccurred(intensity: 160.0 / 255) }
    }
    /// 红点落地（triggerWaveImpactHaptic）：0-30-22-48 ms，230 后接 95。
    @MainActor static func hapticWave() {
        impactGen.impactOccurred(intensity: 230.0 / 255)
        Task { try? await Task.sleep(for: .milliseconds(52)); IntroSfx.tickGen.impactOccurred(intensity: 95.0 / 255) }
    }
}
