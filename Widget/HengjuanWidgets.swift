import AppIntents
import HengjuanCore
import SwiftUI
import UIKit
import WidgetKit

@main
struct HengjuanWidgets: WidgetBundle {
    var body: some Widget { StripWidget(); QuickWidget(); DialWidget() }
}

private enum W {
    static let ink = Color(red: 0.062, green: 0.070, blue: 0.067)
    static let paper = Color(red: 0.955, green: 0.935, blue: 0.885)
    static let jade = Color(red: 0.400, green: 0.745, blue: 0.620)
    static let seal = Color(red: 0.72, green: 0.18, blue: 0.13)
}

struct Entry: TimelineEntry {
    var date: Date
    var photo: UIImage?
    var latest: SharedStore.Latest?
    var styleID: String
}

struct Provider: TimelineProvider {
    private func entry() -> Entry {
        Entry(date: .now, photo: SharedStore.latestPhotoURL.flatMap { UIImage(contentsOfFile: $0.path) }, latest: SharedStore.latest, styleID: SharedStore.currentStyleID)
    }
    func placeholder(in context: Context) -> Entry { Entry(date: .now, photo: nil, latest: nil, styleID: "su") }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(entry()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        // 内容只在拍照或换风格时变化，由 App 主动刷新
        completion(Timeline(entries: [entry()], policy: .never))
    }
}

/// 长卷：最近一张照片。
struct StripWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "strip", provider: Provider()) { e in StripView(entry: e).containerBackground(for: .widget) { StripBackground() } }
            .configurationDisplayName("最近一张").description("像手卷一样展开最近拍的照片").supportedFamilies([.systemMedium])
    }
}
private struct StripBackground: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View { scheme == .dark ? W.ink : W.paper }
}
private struct StripView: View {
    var entry: Entry
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let fg = scheme == .dark ? W.paper : W.ink
        VStack(alignment: .leading, spacing: 8) {
            if let p = entry.photo {
                Color.clear.overlay { Image(uiImage: p).resizable().scaledToFill() }.clipShape(RoundedRectangle(cornerRadius: 3))
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 2).fill(W.seal).frame(width: 9, height: 9)
                    Text(entry.latest?.caption ?? "").lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 4)
                    Text(entry.latest?.date ?? "")
                }
                .font(.system(size: 11, weight: .medium, design: .rounded)).foregroundStyle(fg.opacity(0.75))
            } else {
                Text("拍一张，长卷就从这里展开").font(.system(size: 15, weight: .medium, design: .serif)).foregroundStyle(fg).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .widgetURL(DeepLink.url())
    }
}

/// 四个快捷入口。
struct QuickWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "quick", provider: Provider()) { _ in QuickView().containerBackground(for: .widget) { W.ink } }
            .configurationDisplayName("快捷拍摄").description("直接进入常用机身和模式").supportedFamilies([.systemMedium])
    }
}
private struct QuickView: View {
    private let items: [(String, String, URL)] = [
        ("长卷", "rectangle", DeepLink.url(body: "scroll", mode: "standard")), ("册页", "square", DeepLink.url(body: "folio", mode: "standard")),
        ("横扫", "pano", DeepLink.url(body: "scroll", mode: "pano")), ("夜景", "moon.stars", DeepLink.url(mode: "night")),
    ]
    var body: some View {
        HStack(spacing: 10) {
            ForEach(items, id: \.0) { i in
                Link(destination: i.2) {
                    VStack(spacing: 8) { Image(systemName: i.1).font(.system(size: 22)); Text(i.0).font(.system(size: 13, weight: .medium)) }
                        .foregroundStyle(W.paper).frame(maxWidth: .infinity, maxHeight: .infinity).background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
    }
}

/// 风格拨盘：点圆盘换风格，点下方打开相机。
struct DialWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "dial", provider: Provider()) { e in DialView(styleID: e.styleID).containerBackground(for: .widget) { W.ink } }
            .configurationDisplayName("风格拨盘").description("点一下换一个风格").supportedFamilies([.systemSmall])
    }
}
private struct DialView: View {
    var styleID: String
    var body: some View {
        let ring = NextStyleIntent.ring, i = ring.firstIndex(of: styleID)
        Button(intent: NextStyleIntent()) {
            ZStack {
                ForEach(0..<ring.count, id: \.self) { k in
                    Capsule().fill(k == i ? W.jade : W.paper.opacity(0.3)).frame(width: k == i ? 4 : 2.5, height: 12).offset(y: -52).rotationEffect(.degrees(Double(k) / Double(ring.count) * 360))
                }
                VStack(spacing: 2) {
                    Text(FilmStyle.builtIn(id: styleID)?.name ?? "自存").font(.system(size: 20, weight: .semibold, design: .serif)).foregroundStyle(W.paper).lineLimit(1).minimumScaleFactor(0.6)
                    Text("点按切换").font(.system(size: 10)).foregroundStyle(W.paper.opacity(0.55))
                }
                .frame(width: 76)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
