import HengjuanCore
import SwiftUI

/// 册页机身的开机画面：册页逐折展开，墨线画出远山，再由一道光扫过。只覆盖取景框。
struct BootView: View {
    static let duration = 5.2
    var state: CameraModel.Boot
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        switch state {
        case .off: EmptyView()
        case .standby: StandbyView()
        case .running(let start):
            TimelineView(.animation) { t in
                // 减弱动态效果时直接显示展开完的画面
                let e = t.date.timeIntervalSince(start)
                Canvas { c, s in Self.draw(c, s, t: reduceMotion ? 2.8 : e) }
                    .opacity(1 - Self.ease(e, 4.5, 5.1))
            }
            .accessibilityLabel("正在开机")
        }
    }

    static func ease(_ t: Double, _ a: Double, _ b: Double) -> Double {
        let x = min(1, max(0, (t - a) / (b - a)))
        return x * x * (3 - 2 * x)
    }

    private static func draw(_ c: GraphicsContext, _ s: CGSize, t: Double) {
        c.fill(Path(CGRect(origin: .zero, size: s)), with: .color(.black))
        let leaves = 4
        let open = ease(t, 0.15, 1.9)
        let fold = (1 - open) * 1.45 + 0.12                       // 弧度。留一点折痕
        let fullH = s.height * 0.46, leafFull = min(s.width * 0.80 / CGFloat(leaves), fullH * 0.62)
        let leaf = leafFull * CGFloat(cos(fold)), zig = leafFull * 0.20 * CGFloat(sin(fold))
        let left = (s.width - leaf * CGFloat(leaves)) / 2, top = s.height * 0.40 - fullH / 2
        func point(_ u: Double, _ v: CGFloat) -> CGPoint {        // u 为横向 0…1，v 为纵向 0…1
            let k = u * Double(leaves), f = k - floor(k), odd = Int(floor(k)) % 2 == 1
            let z = CGFloat(odd ? 1 - f : f) * zig
            return CGPoint(x: left + leaf * CGFloat(k), y: top + z + (fullH - 2 * z) * v)
        }
        let show = ease(t, 0, 0.5)
        for i in 0..<leaves {
            let a = Double(i) / Double(leaves) + 1e-6, b = Double(i + 1) / Double(leaves) - 1e-6
            var p = Path()
            p.move(to: point(a, 0)); p.addLine(to: point(b, 0)); p.addLine(to: point(b, 1)); p.addLine(to: point(a, 1)); p.closeSubpath()
            let shade = (i % 2 == 0 ? 0.0 : 0.34) * sin(fold)
            c.fill(p, with: .color(Theme.paper.opacity(show)))
            c.fill(p, with: .color(.black.opacity(shade * show)))
        }
        // 墨线：两重远山
        for layer in 0..<2 {
            let start = 1.5 + 0.35 * Double(layer)
            let k = ease(t, start, start + 1.3)
            guard k > 0 else { continue }
            var line = Path()
            let n = 120
            for i in 0...Int(Double(n) * k) {
                let u = min(0.9999, Double(i) / Double(n))
                let w = sin(u * 6.2 + 0.6 + Double(layer) * 2.1) + 0.35 * sin(u * 14 + Double(layer))
                let v = CGFloat(0.50 + 0.25 * Double(layer) - 0.10 * w)
                let q = point(u, v)
                if i == 0 { line.move(to: q) } else { line.addLine(to: q) }
            }
            c.stroke(line, with: .color(layer == 0 ? Color(red: 0.45, green: 0.56, blue: 0.51) : Color(red: 0.12, green: 0.20, blue: 0.18)), style: StrokeStyle(lineWidth: layer == 0 ? 1.4 : 2.2, lineCap: .round, lineJoin: .round))
        }
        let dot = ease(t, 2.6, 2.9)
        if dot > 0 {
            let q = point(0.70, 0.24), r = fullH * 0.055 * CGFloat(0.7 + 0.3 * dot)
            c.fill(Path(ellipseIn: CGRect(x: q.x - r, y: q.y - r, width: r * 2, height: r * 2)), with: .color(Theme.cinnabar.opacity(dot)))
        }
        // 字样与扫过的光
        let name = ease(t, 2.2, 3.0), mid = CGPoint(x: s.width / 2, y: top + fullH + s.height * 0.16)
        let title = Text("册 页").font(.system(size: s.height * 0.085, weight: .medium, design: .serif))
        c.draw(title.foregroundStyle(Theme.paper.opacity(0.55 * name)), at: mid)
        let sweep = (t - 3.0) / 1.1
        if sweep > 0, sweep < 1 {
            let x = -s.width * 0.2 + s.width * 1.4 * CGFloat(sweep), w = s.width * 0.16
            let g = Gradient(colors: [.clear, Theme.jade.opacity(0.55), .white.opacity(0.75), Theme.jade.opacity(0.55), .clear])
            var lit = c
            lit.blendMode = .softLight
            lit.fill(Path(CGRect(x: x - w, y: 0, width: w * 2, height: s.height)), with: .linearGradient(g, startPoint: CGPoint(x: x - w, y: 0), endPoint: CGPoint(x: x + w, y: 0)))
        }
        let lit = ease(t, 3.2, 3.9)
        if lit > 0 { c.draw(title.foregroundStyle(Theme.paper.opacity(lit)), at: mid) }
    }
}

private struct StandbyView: View {
    @State private var glow = false
    var body: some View {
        ZStack {
            Color.black
            VStack(spacing: 12) {
                Image(systemName: "power").font(.system(size: 26, weight: .light))
                Text("长按快门开机").font(.system(size: 14))
            }
            .foregroundStyle(Theme.paper).opacity(glow ? 0.75 : 0.30)
        }
        .onAppear { withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { glow = true } }
    }
}
