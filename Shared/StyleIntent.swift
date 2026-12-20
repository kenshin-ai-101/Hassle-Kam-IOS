import AppIntents
import HengjuanCore
import WidgetKit

/// 小部件拨盘：换到下一个风格，App 下次打开时生效。
struct NextStyleIntent: AppIntent {
    static let title: LocalizedStringResource = "换一个风格"
    static let description = IntentDescription("在常用风格之间切换，下次打开横卷时生效")

    static let ring = ["su", "pingchuan", "qinglv", "qianjiang", "mushan", "mo", "f-nuan400", "f-ye800"]

    func perform() async throws -> some IntentResult {
        let cur = SharedStore.currentStyleID
        let i = Self.ring.firstIndex(of: cur).map { ($0 + 1) % Self.ring.count } ?? 0
        SharedStore.currentStyleID = Self.ring[i]
        SharedStore.pendingStyleID = Self.ring[i]
        WidgetCenter.shared.reloadTimelines(ofKind: "dial")
        return .result()
    }
}
