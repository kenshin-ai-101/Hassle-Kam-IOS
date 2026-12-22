import Foundation
import LunaCore
import Observation

/// 拍摄模式。参考项目用一组互斥开关表示，这里合并成一个值；次序沿用它的模式列表。
enum CaptureMode: String, Codable, CaseIterable { case normal, fast, hq, hqRaw, up, night, longExp, liveArt, double, pano
    /// X2D 机身模式按钮上的名字。
    var title: String {
        switch self {
        case .normal: return "Normal"; case .fast: return tr("Chụp nhanh"); case .hq: return "LUNA. HQ"; case .hqRaw: return "LUNA. HQ RAW"; case .up: return "LUNA. UP"
        case .night, .longExp: return "LUNA. Night Art"; case .liveArt: return "LUNA. Live Art"; case .double: return tr("Phơi sáng kép"); case .pano: return tr("Panorama XPAN") } }
    var isHQ: Bool { self == .hq || self == .hqRaw || self == .up }
    var isNight: Bool { self == .night || self == .longExp }
    /// XPAN 取景框底部的提示。
    var note: String? { switch self { case .up: return "Shot with LUNA. UP"; case .hq, .hqRaw: return "Shot with LUNA Quality"; case .pano: return "XPAN Panorama · Full Sensor"; case .fast: return "Fast · Device ISP"; case .liveArt: return "Shot with LUNA. Live Art"; default: return nil } } }

/// 手动相机参数。nil 为自动。
struct CamParams: Codable, Equatable { var ev: Float = 0, seconds: Double?, iso: Float?, wb: Int?, focus: Float?
    static let shutters = [8000, 4000, 2000, 1000, 500, 250, 125, 60, 30, 15, 8, 4, 2].map { 1.0 / Double($0) }, isos: [Float] = [50, 100, 200, 400, 800, 1600, 3200, 6400]
    /// 白平衡档位和对应色温。
    static let whites: [(id: Int, name: String, kelvin: Float)] = [(2, tr("Đèn dây tóc"), 2850), (4, tr("Huỳnh quang ấm"), 3500), (3, tr("Huỳnh quang"), 4200), (5, tr("Nắng"), 5500), (6, tr("Trời mây"), 6500), (8, tr("Bóng râm"), 7500)]
    var isManualExposure: Bool { seconds != nil || iso != nil } }

struct Preset: Codable, Identifiable, Equatable {
    var id = UUID().uuidString, name: String, look: LookState, cam: CamParams
    init(id: String = UUID().uuidString, name: String, look: LookState, cam: CamParams) {
        self.id = id; self.name = name; self.look = look; self.cam = cam
    }
}
struct LUTEntry: Codable, Identifiable, Equatable {
    var id = UUID().uuidString, name: String
    init(id: String = UUID().uuidString, name: String) { self.id = id; self.name = name }
}

/// 全部设置，默认值与参考项目 Prefs 相同。
struct Settings: Codable, Equatable {
    var body: CameraBody = .xpan, wide169 = false, classic = true, light = false, x2dGreen = false
    var mode: CaptureMode = .normal, nightSeconds = 5
    var look = LookState()
    var presetID: String?
    var cam = CamParams()
    var star = 0, flash = 0, hdr = 0, grid = false, timer = false
    var captureFx = 0, shutterSound = 0, transition = 0
    var normalAlgorithm = 0, hdrAlgorithm = 0
    var saveRAW = false, upDeviceISP = false, nightDevice = false, hqLogo = true, keepOriginal = false
    var autoFrame = false, watermark = 0, deviceName = "", brand = ""
    var volumeShutter = true, sound = true, focusSound = true, respectSilent = true, dialFocus = false
    var x2dBooted = false, introVersion = "", seenFrames = false, seenVivoFilm = false
    /// 看过音量键提示弹窗的版本（参考项目 Prefs.lunaFrVolHintSeen）。
    var lunaFrVolHintSeen = ""
    /// LUNA.FRAME 可选 Gemini 密钥。留空则只用本地离线分析，与原版相同。
    var geminiKey = ""
    /// 界面语言：zh 简体中文，en English。
    var language = "zh"

    var format: FrameFormat { body == .xpan ? .pano65x24 : wide169 ? .cine16x9 : .classic4x3 }
    var isX2D: Bool { body == .x2d }
    var device: String { deviceName.isEmpty ? DeviceInfo.name : deviceName }
    /// 相框上印的品牌字，与原版相同固定为 HASSELBLAD（brand 字段保留只为兼容旧版存档）。
    var brandText: String { "HASSELBLAD" }

    private static let key = "settings.v2"
    static func load() -> Settings {
        guard let d = UserDefaults.standard.data(forKey: key) else { return Settings() }
        // 旧版本存下的设置缺少新字段：以默认值打底再覆盖
        guard let base = try? JSONSerialization.jsonObject(with: JSONEncoder().encode(Settings())) as? [String: Any], let saved = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let m = try? JSONSerialization.data(withJSONObject: base.merging(saved) { $1 }) else { return Settings() }
        return (try? JSONDecoder().decode(Settings.self, from: m)) ?? Settings()
    }
    func save() { UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: Self.key) }
}

/// 导入的 LUT 和自存滤镜。
@MainActor @Observable
final class Library {
    private(set) var luts: [LUTEntry] = []
    var presets: [Preset] = [] { didSet { write(presets, "presets.json") } }
    @ObservationIgnored private let dir = URL.applicationSupportDirectory.appendingPathComponent("Library2", isDirectory: true)

    init() {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        luts = read("luts.json") ?? []; presets = read("presets.json") ?? []
    }
    private func read<T: Decodable>(_ n: String) -> T? { (try? Data(contentsOf: dir.appendingPathComponent(n))).flatMap { try? JSONDecoder().decode(T.self, from: $0) } }
    private func write<T: Encodable>(_ v: T, _ n: String) { try? JSONEncoder().encode(v).write(to: dir.appendingPathComponent(n), options: .atomic) }
    private func file(_ id: String) -> URL { dir.appendingPathComponent("\(id).cube") }

    /// 选用前把 LUT 载入引擎。文件损坏时返回 false。
    @discardableResult func prepare(_ id: String?) -> Bool {
        guard let id, !LutLibrary.has(id) else { return true }
        guard let d = try? Data(contentsOf: file(id)) else { return false }
        return (try? LutLibrary.load(id: id, data: d)) != nil
    }
    /// 解析放在后台：65 级色表有 80 多万个数。
    func importLUTs(_ urls: [URL]) async -> (added: [LUTEntry], failures: [String]) {
        var ok: [LUTEntry] = [], bad: [String] = []
        for u in urls.prefix(LutLibrary.maxPerImport) {
            let e = LUTEntry(name: u.deletingPathExtension().lastPathComponent)
            let r = await Task.detached { () -> Result<Data, Error> in
                let scoped = u.startAccessingSecurityScopedResource(); defer { if scoped { u.stopAccessingSecurityScopedResource() } }
                return Result {
                    if let n = try u.resourceValues(forKeys: [.fileSizeKey]).fileSize, n > LutLibrary.maxBytes { throw CameraError.captureFailed(T("文件超过 25 MB")) }
                    let d = try Data(contentsOf: u); try LutLibrary.load(id: e.id, data: d); return d }
            }.value
            switch r {
            case .success(let d): do { try d.write(to: file(e.id), options: .atomic); luts.append(e); ok.append(e) } catch { bad.append("\(e.name)：\(error.localizedDescription)") }
            case .failure(let x): bad.append("\(e.name)：\(x.localizedDescription)") }
        }
        if urls.count > LutLibrary.maxPerImport { bad.append(T("一次最多导入 {0} 个，其余已跳过", LutLibrary.maxPerImport)) }
        write(luts, "luts.json")
        return (ok, bad)
    }
    func renameLUT(_ id: String, _ n: String) { if let i = luts.firstIndex(where: { $0.id == id }) { luts[i].name = n; write(luts, "luts.json") } }
    func removeLUT(_ id: String) { luts.removeAll { $0.id == id }; try? FileManager.default.removeItem(at: file(id)); write(luts, "luts.json") }
}
