import HengjuanCore
import SwiftUI

struct Finder: View {
    @Environment(CameraModel.self) private var model
    @State private var pinchBase: CGFloat?
    @State private var touch: CGPoint?

    var body: some View {
        GeometryReader { g in
            ZStack {
                FinderView(renderer: model.finder)
                if model.settings.grid { GridLines(format: model.format) }
                if model.settings.level { LevelMark(roll: model.roll, pitch: model.settings.body == .folio ? model.pitch : nil) }
                if let a = model.advice, model.settings.assistant, !model.isCapturing { AdviceLayer(advice: a, size: g.size) }
                if let p = model.focusMark { FocusMark().position(x: p.x * g.size.width, y: p.y * g.size.height) }
                if let t = model.timed { TimedOverlay(progress: t, mode: model.mode) }
                if let p = model.pano { PanoOverlay(pano: p) }
                if let c = model.countdown {
                    Text(verbatim: "\(Int(c.rounded(.up)))").font(.system(size: 84, weight: .light, design: .serif).monospacedDigit()).foregroundStyle(Theme.paper).shadow(radius: 12)
                }
                if model.hasFirstExposure {
                    Button { model.cancelDouble() } label: {
                        Label("放弃第一张", systemImage: "xmark").font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.paper)
                            .padding(.horizontal, 12).frame(height: 32).background(.black.opacity(0.55), in: Capsule())
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading).padding(10)
                }
                if model.holidayActive, model.settings.finderSnow, model.timed == nil, model.pano == nil { SnowView(count: 46, tilt: model.roll, touch: touch) }
                BootView(state: model.boot)
                Color.black.opacity(model.flash ? 1 : 0).allowsHitTesting(false)
            }
            .frame(width: g.size.width, height: g.size.height)
            .clipShape(RoundedRectangle(cornerRadius: 3))
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { model.tapFocus(CGPoint(x: $0.location.x / g.size.width, y: $0.location.y / g.size.height)) })
            .simultaneousGesture(DragGesture(minimumDistance: 8).onChanged { if model.holidayActive { touch = $0.location } }.onEnded { _ in touch = nil })
            .simultaneousGesture(MagnifyGesture()
                .onChanged { v in let b = pinchBase ?? model.digital; pinchBase = b; model.setDigital(b * v.magnification) }
                .onEnded { _ in pinchBase = nil })
        }
        .accessibilityLabel("取景框")
    }
}

struct GridLines: View {
    var format: FrameFormat
    var body: some View {
        Canvas { c, s in
            // 宽画幅用四分竖线，普通画幅用三分线
            let xs: [CGFloat] = format == .pano65x24 ? [0.25, 0.5, 0.75] : [1 / 3, 2 / 3]
            var p = Path()
            for x in xs { p.move(to: CGPoint(x: s.width * x, y: 0)); p.addLine(to: CGPoint(x: s.width * x, y: s.height)) }
            for y: CGFloat in [1 / 3, 2 / 3] { p.move(to: CGPoint(x: 0, y: s.height * y)); p.addLine(to: CGPoint(x: s.width, y: s.height * y)) }
            c.stroke(p, with: .color(.white.opacity(0.28)), lineWidth: 0.7)
        }
        .allowsHitTesting(false)
    }
}

struct LevelMark: View {
    var roll: Float
    var pitch: Float?
    var body: some View {
        let ok = abs(roll) < 0.8
        ZStack {
            HStack(spacing: 54) { Capsule().frame(width: 16, height: 1.5); Capsule().frame(width: 16, height: 1.5) }.foregroundStyle(.white.opacity(0.5))
            if abs(roll) < 25 {
                Capsule().fill(ok ? Theme.jade : .white).frame(width: 50, height: 1.5).rotationEffect(.degrees(Double(roll)))
                    .offset(y: CGFloat(clamp(pitch ?? 0, -15, 15)) * 1.6)
            }
        }
        .shadow(color: .black.opacity(0.5), radius: 1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct FocusMark: View {
    @State private var settled = false
    var body: some View {
        RoundedRectangle(cornerRadius: 3).stroke(Theme.jade, lineWidth: 1.5).frame(width: 62, height: 62)
            .scaleEffect(settled ? 1 : 1.35).opacity(settled ? 1 : 0.4).allowsHitTesting(false)
            .onAppear { withAnimation(.easeOut(duration: 0.22)) { settled = true } }
    }
}

struct AdviceLayer: View {
    @Environment(CameraModel.self) private var model
    var advice: CompositionAdvice
    var size: CGSize
    var body: some View {
        ZStack {
            if let t = advice.target {
                Circle().stroke(advice.move == .hold ? Theme.jade : .white.opacity(0.7), style: StrokeStyle(lineWidth: 1.2, dash: advice.move == .hold ? [] : [3, 3]))
                    .frame(width: 26, height: 26).position(x: CGFloat(t.x) * size.width, y: CGFloat(t.y) * size.height)
            }
            HStack(spacing: 8) {
                Text(advice.text).font(.system(size: 13, weight: .medium)).foregroundStyle(advice.move == .hold ? Theme.jade : Theme.paper)
                if case .zoom(let z) = advice.move { small("放大") { model.setDigital(model.digital * CGFloat(z)) } }
                if let s = model.library.style(advice.styleID), s.id != model.look.style.id { small("用「\(s.name)」") { model.select(s) } }
            }
            .padding(.leading, 12).padding(.trailing, 6).frame(height: 34).background(.black.opacity(0.5), in: Capsule())
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom).padding(.bottom, 8)
        }
    }
    private func small(_ t: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Text(t).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.ink).padding(.horizontal, 9).frame(height: 24).background(Theme.jade, in: Capsule()) }
    }
}

struct TimedOverlay: View {
    var progress: Double
    var mode: CaptureMode
    var body: some View {
        VStack(spacing: 8) {
            Spacer()
            Text(mode == .night ? "拿稳手机，再按一次快门可提前结束" : "正在记录光的轨迹，再按一次快门结束").font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.paper).shadow(radius: 3)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.25))
                    Capsule().fill(Theme.cinnabar).frame(width: g.size.width * progress)
                }
            }
            .frame(height: 3).padding(.horizontal, 24).padding(.bottom, 12)
        }
        .allowsHitTesting(false)
    }
}

struct PanoOverlay: View {
    var pano: CameraModel.Pano
    var body: some View {
        VStack(spacing: 8) {
            Spacer()
            Text(pano.tooFast ? "慢一点" : pano.progress < 0.03 ? "向左或向右，匀速转动手机" : "保持水平，继续转动")
                .font(.system(size: 14, weight: .medium)).foregroundStyle(pano.tooFast ? Theme.cinnabar : Theme.paper)
                .padding(.horizontal, 12).padding(.vertical, 5).background(.black.opacity(0.5), in: Capsule())
            GeometryReader { g in
                ZStack(alignment: pano.direction < 0 ? .trailing : .leading) {
                    RoundedRectangle(cornerRadius: 3).stroke(.white.opacity(0.6), lineWidth: 1)
                    RoundedRectangle(cornerRadius: 3).fill(Theme.jade.opacity(0.8)).frame(width: max(8, g.size.width * pano.progress))
                }
            }
            .frame(width: 220, height: 220 * 24 / 65 * 0.4).padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity)
        .allowsHitTesting(false)
    }
}
