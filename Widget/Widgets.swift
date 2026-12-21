import AppIntents
import LunaCore
import SwiftUI
import UIKit
import WidgetKit

/// 三种小部件，各有深色和白色两款，与参考项目 HassleWidgets 对应。
@main
struct HassleWidgets: WidgetBundle {
    var body: some Widget { QuickBarDark(); QuickBarWhite(); FilmStripDark(); FilmStripWhite(); ShutterDialDark(); ShutterDialWhite() }
}

private let orange = Color(red: 0.957, green: 0.482, blue: 0.125)
private func bg(_ l: Bool) -> Color { l ? Color(white: 0.96) : Color(red: 0.07, green: 0.07, blue: 0.08) }
private func fg(_ l: Bool) -> Color { l ? Color(red: 0.07, green: 0.07, blue: 0.08) : .white }

struct Entry: TimelineEntry { var date: Date; var photo: UIImage?; var latest: SharedStore.Latest?; var filter: Int }
struct Provider: TimelineProvider {
    private func entry() -> Entry { Entry(date: .now, photo: SharedStore.latestPhotoURL.flatMap { UIImage(contentsOfFile: $0.path) }, latest: SharedStore.latest, filter: SharedStore.pendingFilter ?? SharedStore.currentFilter) }
    func placeholder(in context: Context) -> Entry { Entry(date: .now, photo: nil, latest: nil, filter: 0) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(entry()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) { completion(Timeline(entries: [entry()], policy: .never)) }
}

/// 快捷栏：XPAN、X2D II、FAST。
@MainActor struct QuickBar {
    var light: Bool
    var config: some WidgetConfiguration {
        StaticConfiguration(kind: light ? "quickbar.light" : "quickbar", provider: Provider()) { _ in
            HStack(spacing: 8) {
                Link(destination: DeepLink.url(body: "xpan")) { HasselLogoTile(light: light).frame(height: 42) }
                Spacer(minLength: 4)
                pill("XPAN", DeepLink.url(body: "xpan")); pill("X2D II", DeepLink.url(body: "x2d")); pill("FAST", DeepLink.url(mode: "fast"))
            }.containerBackground(for: .widget) { bg(light) }
        }.configurationDisplayName(light ? "Quick Bar · White" : "Quick Bar · Dark").description(tr("Chụp nhanh")).supportedFamilies([.systemMedium])
    }
    private func pill(_ t: String, _ u: URL) -> some View { Link(destination: u) { Text(t).font(.ui(size: 12, weight: .bold)).foregroundStyle(fg(light)).padding(.horizontal, 10).frame(height: 30).background(Capsule().fill(light ? .black.opacity(0.07) : .white.opacity(0.1))).overlay(Capsule().strokeBorder(orange.opacity(0.6))) } }
}

/// XPAN 胶片条：最近一张照片和拍摄参数。
@MainActor struct FilmStrip {
    var light: Bool
    var config: some WidgetConfiguration {
        StaticConfiguration(kind: light ? "filmstrip.light" : "filmstrip", provider: Provider()) { e in
            VStack(spacing: 6) {
                HStack { Text(e.latest?.body ?? "XPAN 65:24").font(.ui(size: 10, weight: .heavy)).tracking(1.5).foregroundStyle(orange); Spacer(); HStack(spacing: 3) { ForEach(0..<10, id: \.self) { _ in RoundedRectangle(cornerRadius: 1).fill(fg(light).opacity(0.25)).frame(width: 6, height: 4) } } }
                ZStack { RoundedRectangle(cornerRadius: 3).fill(fg(light).opacity(0.08)); if let p = e.photo { Color.clear.overlay { Image(uiImage: p).resizable().scaledToFill() }.clipShape(RoundedRectangle(cornerRadius: 3)) } else { Image(systemName: "camera").foregroundStyle(fg(light).opacity(0.4)) } }
                HStack { Text(e.latest?.caption ?? "24mm · f/1.8 · ISO 400").font(.ui(size: 10, weight: .medium).monospacedDigit()).foregroundStyle(fg(light).opacity(0.7)); Spacer() }
            }.widgetURL(DeepLink.url(body: "xpan")).containerBackground(for: .widget) { bg(light) }
        }.configurationDisplayName(light ? "XPAN Strip · White" : "XPAN Strip · Dark").description("XPAN 65:24").supportedFamilies([.systemMedium])
    }
}

/// 快门拨盘：四档 AI 色彩，点按切换，中间是快门。
@MainActor struct ShutterDial {
    var light: Bool
    static let slots: [(angle: Double, label: String, filter: Int)] = [(180, "HASSLE CINEMA", 1), (270, "VIBRANT", 2), (0, "REAL COLOR", 3), (90, "ORIGINAL", 0)]
    var config: some WidgetConfiguration {
        StaticConfiguration(kind: light ? "shutterdial.light" : "shutterdial", provider: Provider()) { e in
            GeometryReader { g in
                let r = min(g.size.width, g.size.height) / 2, c = CGPoint(x: g.size.width / 2, y: g.size.height / 2)
                ZStack {
                    Circle().strokeBorder(fg(light).opacity(0.15), lineWidth: 1).frame(width: 2 * r - 4, height: 2 * r - 4).position(c)
                    ForEach(ShutterDial.slots, id: \.filter) { s in
                        let a = s.angle * .pi / 180, sel = s.filter == e.filter
                        Button(intent: SelectFilterIntent(filter: s.filter)) { Text(s.label).font(.ui(size: 7.5, weight: .heavy)).foregroundStyle(sel ? orange : fg(light).opacity(0.6)).fixedSize() }.buttonStyle(.plain)
                            .position(x: c.x + cos(a) * r * 0.72, y: c.y + sin(a) * r * 0.72)
                    }
                    Link(destination: DeepLink.url()) { ZStack { Circle().fill(light ? .white : Color(white: 0.16)); Circle().fill(orange).padding(6) }.frame(width: r * 0.8, height: r * 0.8) }.position(c)
                }
            }.containerBackground(for: .widget) { bg(light) }
        }.configurationDisplayName(light ? "Shutter · White" : "Shutter · Dark").description("LUNA.4I - AI COLOR").supportedFamilies([.systemSmall])
    }
}

struct SelectFilterIntent: AppIntent {
    static var title: LocalizedStringResource = "选择滤镜"
    @Parameter(title: "滤镜") var filter: Int
    init() {}
    init(filter: Int) { self.filter = filter }
    func perform() async throws -> some IntentResult { SharedStore.pendingFilter = filter; SharedStore.currentFilter = filter; WidgetCenter.shared.reloadAllTimelines(); return .result() }
}

struct QuickBarDark: Widget { var body: some WidgetConfiguration { QuickBar(light: false).config } }
struct QuickBarWhite: Widget { var body: some WidgetConfiguration { QuickBar(light: true).config } }
struct FilmStripDark: Widget { var body: some WidgetConfiguration { FilmStrip(light: false).config } }
struct FilmStripWhite: Widget { var body: some WidgetConfiguration { FilmStrip(light: true).config } }
struct ShutterDialDark: Widget { var body: some WidgetConfiguration { ShutterDial(light: false).config } }
struct ShutterDialWhite: Widget { var body: some WidgetConfiguration { ShutterDial(light: true).config } }

/// 快捷栏左侧的哈苏标志块（原版 renderHasselLogoTile，220×136）：上方斜体 H 标，下方 HASSELBLAD 字标（hb_wordmark 着色）。
/// 浅色款用 #3E444F，深色款用 #C8CDD6。
struct HasselLogoTile: View {
    var light: Bool
    var body: some View {
        let color = light ? Color(red: 0x3E / 255, green: 0x44 / 255, blue: 0x4F / 255) : Color(red: 0xC8 / 255, green: 0xCD / 255, blue: 0xD6 / 255)
        GeometryReader { g in
            let k = min(g.size.width / 220, g.size.height / 136), ox = (g.size.width - 220 * k) / 2, oy = (g.size.height - 136 * k) / 2
            HasselEmblem(r: 26 * k).fill(color).frame(width: 220 * k, height: 136 * k).offset(x: ox, y: oy + (136 * 0.36 - 68) * k)
            Image("HbWordmark").resizable().foregroundStyle(color).frame(width: 186 * k, height: 186 * k * 130 / 1600)
                .position(x: g.size.width / 2, y: oy + 136 * 0.78 * k)
        }
    }
}

/// 原版 drawHasselbladEmblem：两根斜切竖杠加一道斜横杠，以所在区域中心为圆心、r 为半径。
struct HasselEmblem: Shape {
    var r: CGFloat
    func path(in rect: CGRect) -> Path {
        let cx = rect.midX, cy = rect.midY, skew = r * 0.24, stem = r * 0.34, hw = r * 0.78, hh = r * 0.92, bar = r * 0.28
        var p = Path()
        func quad(_ a: [(CGFloat, CGFloat)]) { p.move(to: CGPoint(x: a[0].0, y: a[0].1)); for v in a.dropFirst() { p.addLine(to: CGPoint(x: v.0, y: v.1)) }; p.closeSubpath() }
        quad([(cx - hw + skew, cy - hh), (cx - hw + stem + skew, cy - hh), (cx - hw + stem - skew, cy + hh), (cx - hw - skew, cy + hh)])
        quad([(cx + hw - stem + skew, cy - hh), (cx + hw + skew, cy - hh), (cx + hw - skew, cy + hh), (cx + hw - stem - skew, cy + hh)])
        quad([(cx - hw + stem * 0.65, cy - bar * 0.52), (cx + hw - stem * 0.35, cy - bar * 0.52), (cx + hw - stem * 0.65, cy + bar * 0.52), (cx - hw + stem * 0.35, cy + bar * 0.52)])
        return p
    }
}
