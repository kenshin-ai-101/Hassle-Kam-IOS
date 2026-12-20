import Foundation

enum AppInfo {
    static let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    static let bundleID = Bundle.main.bundleIdentifier ?? ""

    /// 每次发版改这里，“新功能”页和设置里会显示。
    static let news: [(icon: String, title: String, text: String)] = [
        ("arrow.up.left.and.arrow.down.right", "亿像素", "多帧超分加插值放大，4:3 最高约 1 亿像素。"),
        ("cpu", "精合 RAW", "直接在传感器原始数据上合成，暗部更干净，并附带一张 DNG。"),
        ("sparkles", "随景风格换上神经网络", "在本机判断光源和曝光，颜色更准。"),
        ("snowflake", "冬日限定", "飘雪、5 款相框和 10 款图标，12 月 10 日到 1 月 2 日自动出现。"),
        ("scroll", "开卷与开机", "按住印章开卷，册页机身长按快门开机。"),
    ]
}

/// 社群、支持和更新源。内容写在 AppLinks.json，留空的条目不会显示。
struct AppLinks: Decodable {
    struct Item: Decodable, Identifiable {
        var title: String, detail: String?, url: String
        var qr: Bool?
        var id: String { title + url }
        /// 只认 https，避免误填其他协议。
        var link: URL? { URL(string: url).flatMap { $0.scheme == "https" && $0.host != nil ? $0 : nil } }
    }
    var updateRepo: String
    var appStoreID: String
    var groups: [Item]
    var follow: [Item]
    var support: [Item]
    var credits: [Item]

    static let shared: AppLinks = {
        guard let u = Bundle.main.url(forResource: "AppLinks", withExtension: "json"), let d = try? Data(contentsOf: u), var l = try? JSONDecoder().decode(AppLinks.self, from: d) else {
            return AppLinks(updateRepo: "", appStoreID: "", groups: [], follow: [], support: [], credits: [])
        }
        l.groups = l.groups.filter { $0.link != nil }; l.follow = l.follow.filter { $0.link != nil }
        l.support = l.support.filter { $0.link != nil }; l.credits = l.credits.filter { $0.link != nil }
        return l
    }()
    var hasCommunity: Bool { !groups.isEmpty || !follow.isEmpty || !support.isEmpty }
}
