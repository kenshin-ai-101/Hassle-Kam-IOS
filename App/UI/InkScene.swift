import HengjuanCore
import SwiftUI

/// 程序绘制的山水，开卷动画、欢迎页和机身卡片共用。
struct InkScene: View, Animatable {
    enum Mood: CaseIterable { case day, dusk, night, mist, snow }
    var mood: Mood = .day
    var seed: Double = 0
    /// 0 为白纸，1 为画完。由远及近依次显现。
    var reveal: CGFloat = 1
    var animatableData: CGFloat { get { reveal } set { reveal = newValue } }

    private struct Palette { var sky: [Color]; var ridges: [Color]; var orb: Color; var cap: Color? }
    private var palette: Palette {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
        switch mood {
        case .day: return Palette(sky: [c(0.955, 0.935, 0.885), c(0.925, 0.90, 0.84)], ridges: [c(0.74, 0.81, 0.76), c(0.48, 0.64, 0.57), c(0.16, 0.42, 0.36)], orb: Theme.cinnabar, cap: nil)
        case .dusk: return Palette(sky: [c(0.93, 0.80, 0.66), c(0.96, 0.89, 0.78)], ridges: [c(0.80, 0.62, 0.52), c(0.56, 0.38, 0.35), c(0.27, 0.20, 0.23)], orb: c(0.80, 0.29, 0.21), cap: nil)
        case .night: return Palette(sky: [c(0.07, 0.10, 0.18), c(0.18, 0.25, 0.36)], ridges: [c(0.22, 0.30, 0.42), c(0.14, 0.20, 0.30), c(0.07, 0.10, 0.16)], orb: c(0.96, 0.93, 0.82), cap: nil)
        case .mist: return Palette(sky: [c(0.90, 0.91, 0.89), c(0.97, 0.965, 0.94)], ridges: [c(0.83, 0.85, 0.83), c(0.64, 0.68, 0.66), c(0.22, 0.25, 0.25)], orb: c(0.86, 0.62, 0.50), cap: nil)
        case .snow: return Palette(sky: [c(0.16, 0.23, 0.37), c(0.36, 0.47, 0.62)], ridges: [c(0.46, 0.57, 0.70), c(0.33, 0.44, 0.58), c(0.18, 0.27, 0.40)], orb: c(0.98, 0.94, 0.82), cap: c(0.95, 0.97, 0.99))
        }
    }

    var body: some View {
        Canvas { c, s in draw(c, s) }.accessibilityHidden(true)
    }

    private func draw(_ c: GraphicsContext, _ s: CGSize) {
        let p = palette
        let all = Path(CGRect(origin: .zero, size: s))
        c.fill(all, with: .linearGradient(Gradient(colors: p.sky), startPoint: .zero, endPoint: CGPoint(x: 0, y: s.height)))
        let r = s.height * 0.11
        let orb = CGRect(x: s.width * 0.66 - r, y: s.height * 0.26 - r, width: r * 2, height: r * 2)
        c.fill(Path(ellipseIn: orb), with: .color(p.orb.opacity(phase(0.45, 0.75))))
        for i in 0..<p.ridges.count {
            let start = 0.10 + 0.22 * CGFloat(i)
            let k = phase(start, start + 0.40)
            guard k > 0 else { continue }
            let path = ridge(i, s, drop: (1 - k) * s.height * 0.12)
            if let cap = p.cap {
                c.fill(path, with: .color(cap.opacity(Double(k))))
                c.fill(ridge(i, s, drop: (1 - k) * s.height * 0.12 + s.height * 0.045), with: .color(p.ridges[i].opacity(Double(k))))
            } else {
                c.fill(path, with: .color(p.ridges[i].opacity(Double(k))))
            }
        }
    }
    private func phase(_ a: CGFloat, _ b: CGFloat) -> Double {
        let t = min(1, max(0, (reveal - a) / (b - a)))
        return Double(t * t * (3 - 2 * t))
    }
    private func ridge(_ layer: Int, _ s: CGSize, drop: CGFloat) -> Path {
        let base = 0.60 + 0.14 * Double(layer), amp = 0.16 + 0.05 * Double(layer)
        let shift = seed * 1.7 + Double(layer) * 2.3
        var path = Path()
        path.move(to: CGPoint(x: 0, y: s.height))
        let n = 72
        for i in 0...n {
            let u = Double(i) / Double(n)
            let a = sin(u * 5.1 + shift), b = sin(u * 11.3 + shift * 1.9) * 0.36, d = sin(u * 23.7 + shift * 2.7) * 0.10
            let y = base - amp * (a + b + d)
            path.addLine(to: CGPoint(x: s.width * CGFloat(u), y: s.height * CGFloat(y) + drop))
        }
        path.addLine(to: CGPoint(x: s.width, y: s.height))
        path.closeSubpath()
        return path
    }
}

/// 朱文印章“横卷”。
struct SealMark: View {
    var size: CGFloat
    var body: some View {
        VStack(spacing: -size * 0.04) { Text("横"); Text("卷") }
            .font(.system(size: size * 0.38, weight: .semibold, design: .serif)).foregroundStyle(Theme.paper)
            .frame(width: size, height: size)
            .background(Theme.cinnabar, in: RoundedRectangle(cornerRadius: size * 0.12, style: .continuous))
    }
}

/// 飘雪。手机倾斜时随之飘移，手指划过会吹开。
struct SnowView: View {
    var count = 60
    var tilt: Float = 0
    var touch: CGPoint?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var field = Field()

    final class Field {
        private var snow: Snowfall?
        private var last: Date?
        private var time: Float = 0
        func advance(to now: Date, size: CGSize, count: Int, tilt: Float, touch: CGPoint?) -> [Snowfall.Flake] {
            let w = Float(size.width), h = Float(size.height)
            var s = snow ?? Snowfall(width: w, height: h, count: count)
            s.resize(width: w, height: h)
            let dt = Float(last.map { now.timeIntervalSince($0) } ?? 0)
            last = now; time += min(max(dt, 0), 0.05)
            s.step(dt, time: time, tilt: tilt, touch: touch.map { SIMD2(Float($0.x), Float($0.y)) })
            snow = s
            return s.flakes
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { t in
            Canvas { c, s in
                for f in field.advance(to: t.date, size: s, count: count, tilt: tilt, touch: touch) {
                    let r = CGFloat(f.radius)
                    c.fill(Path(ellipseIn: CGRect(x: CGFloat(f.x) - r, y: CGFloat(f.y) - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(Double(f.opacity))))
                }
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}
