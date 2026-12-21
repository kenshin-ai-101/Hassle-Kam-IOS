import AVFoundation
import LunaCore
import UIKit

enum AppInfo {
    static let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    /// 对应的参考项目版本。
    static let reference = "8.0 Noel"
}

/// 社群、支持和更新源。写在 AppLinks.json，留空的条目不显示。
struct AppLinks: Decodable {
    struct Item: Decodable, Identifiable { var title: String, detail: String?, url: String; var qr: Bool?; var id: String { title + url }
        var link: URL? { URL(string: url).flatMap { $0.scheme == "https" && $0.host != nil ? $0 : nil } } }
    var updateRepo = "", appStoreID = "", groups: [Item] = [], follow: [Item] = [], support: [Item] = []
    static let shared: AppLinks = {
        guard let u = Bundle.main.url(forResource: "AppLinks", withExtension: "json"), let d = try? Data(contentsOf: u), var l = try? JSONDecoder().decode(AppLinks.self, from: d) else { return AppLinks() }
        l.groups = l.groups.filter { $0.link != nil }; l.follow = l.follow.filter { $0.link != nil }; l.support = l.support.filter { $0.link != nil }
        return l
    }()
}

/// 音效文件取自参考项目 res/raw（14 个 WAV，文件名改成这里的名字），触发时机、音量和音调照参考项目 MainActivity 的 SoundPool 调用。
/// 用“环境”类别播放时静音键有效；关闭“跟随静音”后改用“播放”类别。
@MainActor enum Sounds {
    enum Effect: String {
        case shutter, shutter2 = "shutter_short", curtain, curtainX2d = "curtain_x2d", mech = "shutter_mech"
        case focus, tick, timerRun = "timer_run", locked, frameAI = "frame_ai", lensClose = "lens_close", lensOpen = "lens_open"
        case drop, suck
    }
    private static var players: [Effect: AVAudioPlayer] = [:]
    static func play(_ e: Effect, _ s: Settings, volume: Float = 1, rate: Float = 1, loop: Bool = false) {
        if players[e] == nil, let u = Bundle.main.url(forResource: e.rawValue, withExtension: "wav") { players[e] = try? AVAudioPlayer(contentsOf: u); players[e]?.enableRate = true }
        try? AVAudioSession.sharedInstance().setCategory(s.respectSilent ? .ambient : .playback, options: [.mixWithOthers])
        guard let p = players[e] else { return }
        p.volume = volume; p.rate = rate; p.numberOfLoops = loop ? -1 : 0; p.currentTime = 0; p.play()
    }
    static func stop(_ e: Effect) { players[e]?.stop() }
    static func fade(_ e: Effect, to v: Float, over t: TimeInterval) { players[e]?.setVolume(v, fadeDuration: t) }

    // 以下对应参考项目的 playShutterSound / playCurtainSound / playHqMechSound
    /// 选了“Oppo”时，所有快门声都换成同一种。
    static func shutter(_ s: Settings, volume: Float = 1, rate: Float = 1) {
        guard s.sound else { return }
        if s.shutterSound == 1 { play(.shutter2, s, volume: volume) } else { play(.shutter, s, volume: volume, rate: rate) }
    }
    static func curtain(_ s: Settings, force: Bool = false) {
        guard force || s.sound else { return }
        if s.shutterSound == 1 { play(.shutter2, s) } else { play(s.body == .x2d ? .curtainX2d : .curtain, s) }
    }
    static func mechHQ(_ s: Settings) {
        guard s.sound else { return }
        if s.shutterSound == 1 { play(.shutter2, s) } else { play(.mech, s) }
    }
    /// 选中或滑过一个滤镜时的“咔哒”，音调随机 0.96–1.06。
    static func filterTick(_ s: Settings) { if s.sound { play(.tick, s, volume: 0.7, rate: 0.96 + Float.random(in: 0..<0.1)) } }
}

@MainActor enum Haptics {
    private static let light = UISelectionFeedbackGenerator(), heavy = UIImpactFeedbackGenerator(style: .rigid), done = UINotificationFeedbackGenerator()
    static func tick() { light.selectionChanged() }
    static func shutter() { heavy.impactOccurred() }
    static func confirm() { done.notificationOccurred(.success) }
}

enum DeviceInfo {
    /// 系统只提供内部型号代码。设置里可以改成想显示的名字。
    static let name: String = {
        var u = utsname(); uname(&u)
        let id = withUnsafeBytes(of: &u.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        return known[id] ?? "iPhone"
    }()
    private static let known: [String: String] = [
        "iPhone14,2": "iPhone 13 Pro", "iPhone14,3": "iPhone 13 Pro Max", "iPhone14,4": "iPhone 13 mini", "iPhone14,5": "iPhone 13", "iPhone14,7": "iPhone 14", "iPhone14,8": "iPhone 14 Plus",
        "iPhone15,2": "iPhone 14 Pro", "iPhone15,3": "iPhone 14 Pro Max", "iPhone15,4": "iPhone 15", "iPhone15,5": "iPhone 15 Plus", "iPhone16,1": "iPhone 15 Pro", "iPhone16,2": "iPhone 15 Pro Max",
        "iPhone17,1": "iPhone 16 Pro", "iPhone17,2": "iPhone 16 Pro Max", "iPhone17,3": "iPhone 16", "iPhone17,4": "iPhone 16 Plus",
    ]
}
