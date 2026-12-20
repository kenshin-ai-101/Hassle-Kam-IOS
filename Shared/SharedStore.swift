import Foundation

/// App 与小部件共用的数据。App Group 没配好时退回各自的沙盒：App 功能不受影响，只是小部件读不到照片。
enum SharedStore {
    static let groupID = Bundle.main.object(forInfoDictionaryKey: "HJAppGroup") as? String ?? ""

    static var container: URL? { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) }
    static var defaults: UserDefaults { container != nil ? (UserDefaults(suiteName: groupID) ?? .standard) : .standard }

    static var latestPhotoURL: URL? { container?.appendingPathComponent("latest.jpg") }

    struct Latest: Codable { var caption: String; var date: String; var isScroll: Bool }

    static var latest: Latest? {
        get { defaults.data(forKey: "latest").flatMap { try? JSONDecoder().decode(Latest.self, from: $0) } }
        set { defaults.set(try? JSONEncoder().encode(newValue), forKey: "latest") }
    }

    /// 小部件拨盘选中的风格。App 回到前台时读取并清空。
    static var pendingStyleID: String? {
        get { defaults.string(forKey: "pendingStyle") }
        set { defaults.set(newValue, forKey: "pendingStyle") }
    }
    static var currentStyleID: String {
        get { defaults.string(forKey: "currentStyle") ?? "su" }
        set { defaults.set(newValue, forKey: "currentStyle") }
    }
}

/// hengjuan://open?body=scroll&mode=night
enum DeepLink {
    static let scheme = "hengjuan"
    static func url(body: String? = nil, mode: String? = nil) -> URL {
        var c = URLComponents()
        c.scheme = scheme; c.host = "open"
        c.queryItems = [body.map { URLQueryItem(name: "body", value: $0) }, mode.map { URLQueryItem(name: "mode", value: $0) }].compactMap { $0 }
        return c.url!
    }
    static func parse(_ url: URL) -> (body: String?, mode: String?)? {
        guard url.scheme == scheme, let c = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        func v(_ n: String) -> String? { c.queryItems?.first { $0.name == n }?.value }
        return (v("body"), v("mode"))
    }
}
