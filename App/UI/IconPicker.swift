import HengjuanCore
import SwiftUI
import UIKit

/// App 图标选择，带预览。冬日图标在节日主题开启时出现。
struct IconPicker: View {
    @Environment(CameraModel.self) private var model
    @State private var current = UIApplication.shared.alternateIconName
    @State private var failure: String?

    struct Choice: Identifiable { var name: String?; var title: String; var id: String { name ?? "AppIcon" } }
    static let regular = [Choice(name: nil, title: "墨"), Choice(name: "IconPaper", title: "纸"), Choice(name: "IconJade", title: "石绿")]
    static let winter = [
        Choice(name: "IconWinterNight", title: "雪夜"), Choice(name: "IconWinterRed", title: "朱红"), Choice(name: "IconWinterPine", title: "松林"),
        Choice(name: "IconWinterWhite", title: "初雪"), Choice(name: "IconWinterIce", title: "冰川"), Choice(name: "IconWinterGold", title: "暖金"),
        Choice(name: "IconWinterCandy", title: "糖杖"), Choice(name: "IconWinterGift", title: "系带"), Choice(name: "IconWinterLantern", title: "灯笼"), Choice(name: "IconWinterLights", title: "彩灯"),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let f = failure { Text(f).font(.system(size: 13)).foregroundStyle(Theme.cinnabar) }
                if model.holidayActive || Self.winter.contains(where: { $0.name == current }) { grid("冬日限定", Self.winter) }
                grid("常备", Self.regular)
            }
            .padding(.vertical, 12)
        }
        .scrollIndicators(.hidden)
    }
    private func grid(_ title: String, _ items: [Choice]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.faint)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 12)], alignment: .leading, spacing: 12) {
                ForEach(items) { i in
                    let on = i.name == current
                    Button { choose(i) } label: {
                        VStack(spacing: 5) {
                            Image("\(i.id)Preview").resizable().frame(width: 64, height: 64).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(on ? Theme.jade : Theme.line, lineWidth: on ? 2.5 : 1) }
                            Text(i.title).font(.system(size: 12, weight: on ? .semibold : .regular)).foregroundStyle(on ? Theme.jade : Theme.paper)
                        }
                    }
                    .buttonStyle(PressStyle()).accessibilityLabel("图标：\(i.title)").accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }
    private func choose(_ c: Choice) {
        guard c.name != current else { return }
        UIApplication.shared.setAlternateIconName(c.name) { e in
            Task { @MainActor in
                failure = e.map { "没有换成：\($0.localizedDescription)" }
                current = UIApplication.shared.alternateIconName
            }
        }
    }
}
