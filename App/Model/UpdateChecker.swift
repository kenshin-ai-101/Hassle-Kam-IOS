import Foundation
import HengjuanCore

/// 检查新版本。iOS 不允许 App 自己安装更新，所以只负责发现和跳转。
actor UpdateChecker {
    static let shared = UpdateChecker()
    enum Outcome { case available(ReleaseInfo), current, unconfigured, failed, skipped }
    private var checked = false

    func check(manual: Bool) async -> Outcome {
        let d = UserDefaults.standard
        if !manual {
            if checked { return .skipped }
            if let t = d.object(forKey: "updateCheckedAt") as? Date, abs(t.timeIntervalSinceNow) < 86_400 { return .skipped }
        }
        checked = true
        let l = AppLinks.shared
        let source: (URL, (Data) -> ReleaseInfo?)
        if l.updateRepo.split(separator: "/").count == 2, let u = URL(string: "https://api.github.com/repos/\(l.updateRepo)/releases/latest") { source = (u, ReleaseInfo.fromGitHub) }
        else if !l.appStoreID.isEmpty, l.appStoreID.allSatisfy(\.isNumber), let u = URL(string: "https://itunes.apple.com/lookup?id=\(l.appStoreID)") { source = (u, ReleaseInfo.fromAppStore) }
        else { return .unconfigured }

        var req = URLRequest(url: source.0, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let (data, resp) = try? await URLSession.shared.data(for: req), (resp as? HTTPURLResponse)?.statusCode == 200, let r = source.1(data) else { return .failed }
        d.set(Date(), forKey: "updateCheckedAt")
        guard let cur = AppVersion(AppInfo.version), r.version > cur else { return .current }
        if !manual, d.string(forKey: "updateSkipped") == r.version.description { return .skipped }
        return .available(r)
    }
    nonisolated func skip(_ r: ReleaseInfo) { UserDefaults.standard.set(r.version.description, forKey: "updateSkipped") }
}
