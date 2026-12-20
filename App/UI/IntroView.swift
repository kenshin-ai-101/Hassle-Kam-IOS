import HengjuanCore
import SwiftUI

/// 开卷：按住印章 → 手卷展开 → 问候 → 新功能与社群等 → 选机身 → 操作提示。
struct IntroView: View {
    @Environment(CameraModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var kind: CameraModel.Intro

    enum Stage { case seal, scroll, greeting, pages, choose, tips }
    enum Page: CaseIterable { case news, community, widgets, icons }
    @State private var stage: Stage = .seal
    @State private var hold: CGFloat = 0
    @State private var open: CGFloat = 0
    @State private var paint: CGFloat = 0
    @State private var stamped = false
    @State private var page: Page = .news
    @State private var pick: CameraBody = .scroll
    @State private var holding: Task<Void, Never>?
    @State private var touch: CGPoint?

    private var holiday: Bool { model.holidayActive }
    private var pages: [Page] { Page.allCases.filter { $0 != .community || AppLinks.shared.hasCommunity } }

    var body: some View {
        GeometryReader { g in
            ZStack {
                LinearGradient(colors: holiday ? [Color(red: 0.05, green: 0.08, blue: 0.16), Theme.ink] : [Theme.pine, Theme.ink], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
                switch stage {
                case .seal, .scroll: scroll(g.size)
                case .greeting: greeting(g.size).transition(.opacity)
                case .pages: pager.transition(.opacity)
                case .choose: chooser(g.size).transition(.opacity)
                case .tips: tips.transition(.opacity)
                }
                if holiday { SnowView(count: 80, tilt: model.tilt, touch: touch).ignoresSafeArea() }
                if stage != .tips {
                    Button("跳过") { finish() }.font(.system(size: 14)).foregroundStyle(Theme.faint)
                        .frame(width: 60, height: 44).contentShape(Rectangle())
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
            // 有滚动内容的页面不挂拖动手势，免得和滚动抢
            .simultaneousGesture(DragGesture(minimumDistance: 6).onChanged { touch = $0.location }.onEnded { _ in touch = nil }, including: stage == .pages ? .subviews : .all)
        }
        .onAppear { pick = model.settings.body; model.startMotion() }
        .onDisappear { holding?.cancel() }
    }

    // MARK: 开卷

    private func scroll(_ s: CGSize) -> some View {
        let w = min(s.width * 0.78, s.height * 0.50 * 65 / 24), h = w * 24 / 65
        return ZStack {
            ZStack {
                InkScene(mood: holiday ? .snow : .day, seed: 2.2, reveal: paint)
                VStack(spacing: 2) { Text("横"); Text("卷") }
                    .font(.system(size: h * 0.20, weight: .semibold, design: .serif))
                    .foregroundStyle(holiday ? Theme.paper : Theme.ink).opacity(Double(max(0, paint * 2 - 1)))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(.leading, w * 0.07).padding(.top, h * 0.11)
                if stamped {
                    SealMark(size: h * 0.17).transition(.scale(scale: 2.2).combined(with: .opacity))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(h * 0.09)
                }
            }
            .frame(width: w, height: h)
            .frame(width: max(1, w * open)).clipped()
            .background { Rectangle().fill(Theme.paper.opacity(0.8)).frame(width: max(1, w * open), height: h + 18) }
            rod(h).offset(x: -w / 2 * open - 9)
            rod(h).offset(x: w / 2 * open + 9)
            if stage == .seal { sealButton(h) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .bottom) {
            Text(stage == .seal ? "按住印章开卷" : holiday ? "冬日限定" : " ").font(.system(size: 14)).foregroundStyle(Theme.faint).padding(.bottom, 18)
        }
        .contentShape(Rectangle())
        .onTapGesture { if stage == .scroll, stamped { go(.greeting) } }
    }
    private func rod(_ h: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 4).fill(LinearGradient(colors: [Color(red: 0.22, green: 0.15, blue: 0.10), Color(red: 0.42, green: 0.29, blue: 0.19), Color(red: 0.18, green: 0.12, blue: 0.08)], startPoint: .leading, endPoint: .trailing))
            .frame(width: 18, height: h + 46)
    }
    private func sealButton(_ h: CGFloat) -> some View {
        ZStack {
            Circle().fill(Theme.ink.opacity(0.75)).frame(width: 106, height: 106)
            Circle().stroke(Theme.line, lineWidth: 3).frame(width: 96, height: 96)
            Circle().trim(from: 0, to: hold).stroke(Theme.cinnabar, style: StrokeStyle(lineWidth: 3.5, lineCap: .round)).rotationEffect(.degrees(-90)).frame(width: 96, height: 96)
            SealMark(size: 56).scaleEffect(1 - 0.10 * hold)
        }
        .contentShape(Circle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { _ in beginHold() }.onEnded { _ in cancelHold() })
        .accessibilityElement().accessibilityLabel("开卷").accessibilityAddTraits(.isButton).accessibilityAction { unroll() }
    }
    private func beginHold() {
        guard stage == .seal, holding == nil else { return }
        withAnimation(.linear(duration: 0.9)) { hold = 1 }
        holding = Task {
            for _ in 0..<9 {
                Haptics.tick(model.settings.haptics)
                try? await Task.sleep(for: .milliseconds(100))
                if Task.isCancelled { return }
            }
            unroll()
        }
    }
    private func cancelHold() {
        guard stage == .seal else { return }
        holding?.cancel(); holding = nil
        withAnimation(.easeOut(duration: 0.25)) { hold = 0 }
    }
    private func unroll() {
        guard stage == .seal else { return }
        stage = .scroll
        Haptics.shutter(model.settings.haptics)
        Sounds.play(.unroll, enabled: model.settings.sounds)
        if reduceMotion { open = 1; paint = 1 } else {
            withAnimation(.easeInOut(duration: 1.7)) { open = 1 }
            withAnimation(.linear(duration: 2.2).delay(0.6)) { paint = 1 }
        }
        holding = Task {
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.6 : 2.9))
            guard !Task.isCancelled else { return }
            withAnimation(.spring(duration: 0.28)) { stamped = true }
            Haptics.shutter(model.settings.haptics); Sounds.play(.stamp, enabled: model.settings.sounds)
            try? await Task.sleep(for: .seconds(1.6))
            if !Task.isCancelled, stage == .scroll { go(.greeting) }
        }
    }
    private func go(_ s: Stage) { withAnimation(.easeInOut(duration: 0.45)) { stage = s } }
    private func finish() { holding?.cancel(); model.finishIntro(body: stage == .tips || stage == .choose ? pick : nil) }

    // MARK: 问候

    private func greeting(_ s: CGSize) -> some View {
        ZStack {
            FloatingPrints(size: s, holiday: holiday)
            VStack(spacing: 10) {
                Text(holiday ? "冬日好" : "你好").font(.system(size: 40, weight: .semibold, design: .serif)).foregroundStyle(Theme.paper)
                Text(holiday ? "雪落下来了，去拍一段长长的冬天。" : "今天想把哪一段风景收进卷里？").font(.system(size: 16)).foregroundStyle(Theme.paper.opacity(0.8))
                WideButton(title: "看看有什么") { page = .news; go(.pages) }.padding(.top, 12)
            }
            .padding(28).background(Theme.ink.opacity(0.72), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }

    // MARK: 新功能、社群、小部件、图标

    private var pager: some View {
        VStack(spacing: 0) {
            Text(title(page)).font(.system(size: 22, weight: .semibold, design: .serif)).foregroundStyle(Theme.paper).frame(maxWidth: .infinity, alignment: .leading).frame(height: 44)
            Group {
                switch page {
                case .news: news
                case .community: CommunityView(showsCredits: false)
                case .widgets: WidgetShowcase()
                case .icons: IconPicker()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack {
                HStack(spacing: 7) { ForEach(pages, id: \.self) { p in Capsule().fill(p == page ? Theme.jade : Theme.line).frame(width: p == page ? 18 : 7, height: 7) } }.accessibilityHidden(true)
                Spacer()
                if page != pages.first { WideButton(title: "上一页", prominent: false) { step(-1) } }
                WideButton(title: page == pages.last && kind == .updated ? "开始拍照" : "继续") { step(1) }
            }
            .frame(height: 56)
        }
        .padding(.horizontal, 24)
    }
    private func title(_ p: Page) -> String { switch p { case .news: return "\(AppInfo.version) 新功能"; case .community: return "社群"; case .widgets: return "桌面小部件"; case .icons: return "换个图标" } }
    private func step(_ d: Int) {
        guard let i = pages.firstIndex(of: page) else { return }
        if pages.indices.contains(i + d) { withAnimation(.easeInOut(duration: 0.25)) { page = pages[i + d] } }
        else if d > 0 { if kind == .updated { finish() } else { go(.choose) } }
    }
    private var news: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 10)], alignment: .leading, spacing: 10) {
                ForEach(AppInfo.news, id: \.title) { n in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: n.icon).font(.system(size: 18)).foregroundStyle(Theme.jade).frame(width: 26)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(n.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.paper)
                            Text(n.text).font(.system(size: 13)).foregroundStyle(Theme.faint)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(12).background(Theme.raised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
            .padding(.vertical, 8)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: 选机身

    private func chooser(_ s: CGSize) -> some View {
        VStack(spacing: 14) {
            Text("先用哪台机身？").font(.system(size: 24, weight: .semibold, design: .serif)).foregroundStyle(Theme.paper)
            HStack(spacing: 16) {
                card(.scroll, "长卷", "65:24 宽幅，适合风景和街道", 65.0 / 24, s)
                card(.folio, "册页", "4:3 与 16:9，带滚轮，适合日常", 4.0 / 3, s)
            }
            HStack(spacing: 14) {
                Text("之后点左上角的机身名就能换").font(.system(size: 13)).foregroundStyle(Theme.faint)
                WideButton(title: "就用\(pick == .scroll ? "长卷" : "册页")") { go(.tips) }
            }
        }
        .padding(.horizontal, 24)
    }
    private func card(_ b: CameraBody, _ name: String, _ text: String, _ ratio: CGFloat, _ s: CGSize) -> some View {
        let on = pick == b, h = min(s.height * 0.30, (s.width - 120) / 2 / (65.0 / 24))
        return Button { pick = b; Haptics.tick(model.settings.haptics) } label: {
            VStack(spacing: 10) {
                InkScene(mood: holiday ? .snow : b == .scroll ? .day : .dusk, seed: b == .scroll ? 0 : 2).frame(width: h * ratio, height: h).clipShape(RoundedRectangle(cornerRadius: 4))
                    .frame(maxWidth: .infinity)
                VStack(spacing: 2) {
                    Text(name).font(.system(size: 18, weight: .semibold, design: .serif)).foregroundStyle(on ? Theme.jade : Theme.paper)
                    Text(text).font(.system(size: 12.5)).foregroundStyle(Theme.faint)
                }
            }
            .padding(14).background(Theme.raised, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(on ? Theme.jade : .clear, lineWidth: 2) }
        }
        .buttonStyle(PressStyle()).accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: 操作提示

    private var tips: some View {
        let list: [(String, String, String)] = pick == .scroll
            ? [("hand.draw", "拨杆定时", "按住右下角拨杆往上推，最长 10 秒"), ("camera.filters", "风格", "点画面下方的风格名，换色调或导入 LUT"), ("square.stack.3d.up", "模式", "点上方的模式名，选亿像素、精合 RAW、夜景等"), ("slider.horizontal.3", "手动", "快门、ISO、对焦都能单独锁定")]
            : [("power", "长按快门", "第一次使用时开机，之后可以重播开机画面"), ("dial.medium", "滚轮", "左右拨动调曝光，点标签换成对焦"), ("square.stack.3d.up", "模式", "点上方的模式名，也在那里换 4:3 和 16:9"), ("camera.filters", "风格", "点滚轮下方的风格名，换色调或导入 LUT")]
        return VStack(spacing: 18) {
            Text("先认识四处").font(.system(size: 24, weight: .semibold, design: .serif)).foregroundStyle(Theme.paper)
            HStack(alignment: .top, spacing: 12) {
                ForEach(list, id: \.1) { t in
                    VStack(alignment: .leading, spacing: 8) {
                        Image(systemName: t.0).font(.system(size: 22)).foregroundStyle(Theme.jade).frame(height: 28)
                        Text(t.1).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.paper)
                        Text(t.2).font(.system(size: 13)).foregroundStyle(Theme.faint).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading).frame(height: 150)
                    .background(Theme.raised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            WideButton(title: "开始拍照") { finish() }
        }
        .padding(.horizontal, 24)
    }
}

/// 问候页背后缓慢浮动的几张小画。
private struct FloatingPrints: View {
    var size: CGSize
    var holiday: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let items: [(x: CGFloat, y: CGFloat, w: CGFloat, ratio: CGFloat, turn: Double, mood: InkScene.Mood)] = [
        (0.15, 0.24, 0.26, 65.0 / 24, -5, .day), (0.85, 0.22, 0.17, 4.0 / 3, 6, .dusk), (0.12, 0.76, 0.15, 4.0 / 3, 4, .night), (0.84, 0.78, 0.27, 65.0 / 24, -3, .mist), (0.50, 0.95, 0.24, 65.0 / 24, 2, .dusk),
    ]
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { t in
            let time = t.date.timeIntervalSinceReferenceDate
            ZStack {
                ForEach(0..<items.count, id: \.self) { i in
                    let it = items[i], w = size.width * it.w, sway = sin(time * 0.6 + Double(i) * 1.4)
                    InkScene(mood: holiday ? .snow : it.mood, seed: Double(i) * 1.3)
                        .frame(width: w, height: w / it.ratio).padding(5).background(Theme.paper, in: RoundedRectangle(cornerRadius: 2))
                        .rotationEffect(.degrees(it.turn + sway * 1.2)).shadow(color: .black.opacity(0.4), radius: 10, y: 5)
                        .position(x: size.width * it.x, y: size.height * it.y + CGFloat(sway) * 6)
                }
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct WidgetShowcase: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 14) {
                item("最近一张", "像手卷一样展开") {
                    InkScene(mood: .day).frame(height: 62).clipShape(RoundedRectangle(cornerRadius: 3)).padding(.horizontal, 12)
                }
                item("快捷拍摄", "直达常用机身和模式") {
                    HStack(spacing: 8) { ForEach(["pano", "camera", "moon.stars", "sun.max"], id: \.self) { Image(systemName: $0).font(.system(size: 17)).foregroundStyle(Theme.paper).frame(width: 38, height: 38).background(Theme.raised, in: Circle()) } }
                }
                item("风格拨盘", "点一下换一个风格") {
                    ZStack { Circle().stroke(Theme.line, lineWidth: 7); Circle().trim(from: 0.1, to: 0.35).stroke(Theme.jade, style: StrokeStyle(lineWidth: 7, lineCap: .round)); Text("青绿").font(.system(size: 14, weight: .semibold, design: .serif)).foregroundStyle(Theme.paper) }.frame(width: 72, height: 72)
                }
            }
            Text("回到桌面，按住空白处，点左上角的“编辑”添加小部件，搜索“横卷”。").font(.system(size: 13)).foregroundStyle(Theme.faint)
        }
        .frame(maxHeight: .infinity)
    }
    private func item<V: View>(_ t: String, _ d: String, @ViewBuilder _ v: () -> V) -> some View {
        VStack(spacing: 8) {
            v().frame(maxWidth: .infinity).frame(height: 112).background(Theme.ink, in: RoundedRectangle(cornerRadius: 18, style: .continuous)).overlay { RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.line) }
            Text(t).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.paper)
            Text(d).font(.system(size: 12)).foregroundStyle(Theme.faint)
        }
        .accessibilityElement(children: .combine)
    }
}
