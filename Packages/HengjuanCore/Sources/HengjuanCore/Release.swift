import Foundation

/// 点分版本号。容忍前缀 v 与后缀说明，例如 “v8.0 Noel”。
public struct AppVersion: Comparable, Sendable, CustomStringConvertible {
    public let parts: [Int]
    public init?(_ s: String) {
        guard let start = s.firstIndex(where: \.isNumber) else { return nil }
        let body = s[start...].prefix { $0.isNumber || $0 == "." }
        let p = body.split(separator: ".").compactMap { Int($0) }
        guard !p.isEmpty else { return nil }
        parts = p
    }
    public static func == (a: AppVersion, b: AppVersion) -> Bool { !(a < b) && !(b < a) }
    public static func < (a: AppVersion, b: AppVersion) -> Bool {
        for i in 0..<max(a.parts.count, b.parts.count) {
            let x = i < a.parts.count ? a.parts[i] : 0, y = i < b.parts.count ? b.parts[i] : 0
            if x != y { return x < y }
        }
        return false
    }
    public var description: String { parts.map(String.init).joined(separator: ".") }
}

public struct ReleaseInfo: Equatable, Sendable {
    public var version: AppVersion
    public var title: String
    public var notes: String
    public var page: URL

    /// 解析 GitHub “latest release” 接口的返回。草稿和预发布版一律忽略。
    public static func fromGitHub(_ data: Data) -> ReleaseInfo? {
        struct R: Decodable { var tag_name: String; var name: String?; var body: String?; var html_url: String; var draft: Bool?; var prerelease: Bool? }
        guard let r = try? JSONDecoder().decode(R.self, from: data), r.draft != true, r.prerelease != true,
              let v = AppVersion(r.tag_name) ?? r.name.flatMap(AppVersion.init), let u = web(r.html_url) else { return nil }
        return ReleaseInfo(version: v, title: (r.name?.isEmpty ?? true) ? r.tag_name : r.name!, notes: plain(r.body ?? ""), page: u)
    }
    /// 解析 App Store 查询接口的返回。
    public static func fromAppStore(_ data: Data) -> ReleaseInfo? {
        struct L: Decodable { struct A: Decodable { var version: String; var releaseNotes: String?; var trackViewUrl: String }; var results: [A] }
        guard let a = (try? JSONDecoder().decode(L.self, from: data))?.results.first, let v = AppVersion(a.version), let u = web(a.trackViewUrl) else { return nil }
        return ReleaseInfo(version: v, title: a.version, notes: a.releaseNotes ?? "", page: u)
    }
    /// 网络返回的链接只接受 https，避免被改成能唤起其他 App 的地址。
    private static func web(_ s: String) -> URL? { URL(string: s).flatMap { $0.scheme == "https" && $0.host != nil ? $0 : nil } }

    /// 去掉发布说明里常见的 Markdown 记号。
    static func plain(_ s: String) -> String {
        s.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n").map { line -> String in
            var t = line.trimmingCharacters(in: .whitespaces)
            while t.hasPrefix("#") { t.removeFirst() }
            t = t.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("- ") || t.hasPrefix("* ") { t = "· " + t.dropFirst(2) }
            return t.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "`", with: "")
        }.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
