import AVFoundation
import SwiftUI
import UIKit

/// 原版 IntroHighlightsView.LoopingVideoTextureView：静音、无限循环，按比例裁切铺满（center-crop），
/// 不改动音频会话，所以不会打断别的 App 的声音。
struct LoopingVideo: UIViewRepresentable {
    var name: String
    var ext = "mp4"
    var playing = true

    final class PlayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
        var looper: AVPlayerLooper?
        var player: AVQueuePlayer?
    }

    func makeUIView(context: Context) -> PlayerView {
        let v = PlayerView()
        v.backgroundColor = .clear
        v.playerLayer.videoGravity = .resizeAspectFill
        if let url = Bundle.main.url(forResource: name, withExtension: ext) {
            let item = AVPlayerItem(url: url)
            let p = AVQueuePlayer()
            p.isMuted = true
            p.preventsDisplaySleepDuringVideoPlayback = false
            p.audiovisualBackgroundPlaybackPolicy = .pauses
            v.looper = AVPlayerLooper(player: p, templateItem: item)
            v.player = p
            v.playerLayer.player = p
            if playing { p.play() }
        }
        return v
    }

    func updateUIView(_ v: PlayerView, context: Context) {
        guard let p = v.player else { return }
        if playing { if p.timeControlStatus != .playing { p.play() } } else { p.pause() }
    }

    static func dismantleUIView(_ v: PlayerView, coordinator: ()) {
        v.player?.pause(); v.looper?.disableLooping(); v.playerLayer.player = nil
    }
}
