import AVFoundation
import Foundation

/// 界面音效。用“环境”类别播放：静音时不出声，也不会打断正在放的音乐。
@MainActor
enum Sounds {
    enum Effect: String { case unroll, stamp, boot }
    private static var players: [Effect: AVAudioPlayer] = [:]
    static func play(_ e: Effect, enabled: Bool) {
        guard enabled else { return }
        if players[e] == nil, let u = Bundle.main.url(forResource: e.rawValue, withExtension: "wav") {
            try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
            players[e] = try? AVAudioPlayer(contentsOf: u)
        }
        players[e]?.currentTime = 0
        players[e]?.play()
    }
}
