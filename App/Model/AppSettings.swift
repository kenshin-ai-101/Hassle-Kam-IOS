import Foundation
import HengjuanCore

struct AppSettings: Codable, Equatable {
    var body: CameraBody = .scroll
    var folioFormat: FrameFormat = .classic4x3
    var mode: CaptureMode = .standard
    var look = Look()
    var resolution: CameraEngine.Resolution = .mp24
    var saveRAW = false
    var keepOriginal = false
    var jpeg = false
    var frame: FrameStyle = .none
    var aperture: Starburst.Aperture = .off
    var timedSeconds: Double = 5
    var flash: FlashMode = .off
    var grid = false
    var level = true
    var assistant = false
    var haptics = true
    var volumeShutter = true
    var deviceName = ""
    var deckTone: DeckTone = .ink
    var wheel: Wheel = .ev
    var holiday: HolidayTheme = .auto
    var finderSnow = true
    var sounds = true
    var autoUpdateCheck = true

    enum FlashMode: String, Codable, CaseIterable { case off, on, torch }
    enum DeckTone: String, Codable, CaseIterable { case ink, pine
        var label: String { self == .ink ? "玄黑" : "松青" } }
    enum Wheel: String, Codable { case ev, focus }

    private static let key = "settings.v1"
    static func load() -> AppSettings {
        guard let d = UserDefaults.standard.data(forKey: key) else { return AppSettings() }
        // 旧版本存下的设置缺少新字段：以默认值打底再覆盖，升级后不会丢掉用户原来的选择
        guard let base = try? JSONSerialization.jsonObject(with: JSONEncoder().encode(AppSettings())) as? [String: Any],
              let saved = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let merged = try? JSONSerialization.data(withJSONObject: base.merging(saved) { $1 }) else { return AppSettings() }
        return (try? JSONDecoder().decode(AppSettings.self, from: merged)) ?? AppSettings()
    }
    func save() { UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: Self.key) }
}
