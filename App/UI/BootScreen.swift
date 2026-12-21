import LunaCore
import SwiftUI

/// X2D II 开机画面，照参考项目 X2dBootView 逐段移植（5.6 秒）：
/// 0.00–0.58 斜体 H 标从暗处浮现，金属高光从左上扫过，左上方体积光亮起、H 标转白并闪光后熄灭；
/// 0.62–0.96 HASSELBLAD 字标（hb_wordmark）由中心向四周展开后淡出；0.92–1.00 整屏黑色淡出，露出取景画面。
/// 待机时是纯黑屏，等待长按快门（电源键）开机。
struct BootScreen: View {
    static let duration = 5.6
    @Environment(CameraModel.self) private var model
    var body: some View {
        Group {
            switch model.boot {
            case .standby: Color.black
            case .running(let start):
                TimelineView(.animation) { tl in
                    let t = min(1, max(0, tl.date.timeIntervalSince(start) / Self.duration))
                    Canvas { c, size in Self.draw(c, size, t) }
                }
            case .off: EmptyView()
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .allowsHitTesting(false)
    }

    private static func sm(_ a: Double, _ b: Double, _ x: Double) -> Double { let t = min(max((x - a) / (b - a), 0), 1); return t * t * (3 - 2 * t) }
    private static func rgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double) -> Color { Color(red: r / 255, green: g / 255, blue: b / 255).opacity(min(max(a, 0), 1)) }

    /// Hasselblad 的斜体 H：两根竖杠，横杠向左伸出，整体右斜 0.255，最后按几何外框居中。
    static func hPath(cx: CGFloat, cy: CGFloat, h: CGFloat) -> Path {
        let slant: CGFloat = 0.255, barW = h * 0.195, gap = h * 0.255, crossH = h * 0.145, protrude = h * 0.145, half = h * 0.5
        let leftX0 = -gap * 0.5 - barW, rightX0 = gap * 0.5
        var p = Path()
        func slanted(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat) {
            let dxTop = -y0 * slant, dxBot = -y1 * slant
            p.move(to: CGPoint(x: cx + x0 + dxTop, y: cy + y0)); p.addLine(to: CGPoint(x: cx + x1 + dxTop, y: cy + y0))
            p.addLine(to: CGPoint(x: cx + x1 + dxBot, y: cy + y1)); p.addLine(to: CGPoint(x: cx + x0 + dxBot, y: cy + y1)); p.closeSubpath()
        }
        slanted(leftX0, -half, leftX0 + barW, half)
        slanted(rightX0, -half, rightX0 + barW, half)
        let bar = h * 0.01
        slanted(leftX0 - protrude, bar - crossH * 0.5, rightX0 + barW * 0.5, bar + crossH * 0.5)
        let b = p.boundingRect
        return p.offsetBy(dx: cx - b.midX, dy: cy - b.midY)
    }

    static func draw(_ c: GraphicsContext, _ size: CGSize, _ t: Double) {
        let w = size.width, h = size.height, cx = w / 2, cy = h / 2, all = Path(CGRect(origin: .zero, size: size))
        c.fill(all, with: .color(.black.opacity(1 - sm(0.92, 1.00, t))))

        if t < 0.60 {
            let hs = min(w, h) * 0.255, path = hPath(cx: cx, cy: cy, h: hs)
            let bloomIn = sm(0.20, 0.40, t), bloom = bloomIn * (1 - sm(0.49, 0.58, t))
            let peak = sm(0.28, 0.41, t) * (1 - sm(0.41, 0.51, t))
            if bloom > 0.005 {
                let settle = sm(0.20, 0.42, t), gx = cx - hs * 0.12 * (1 - settle), gy = cy - hs * 0.10 * (1 - settle)
                let rad = max(max(w, h) * (0.48 + 0.28 * bloomIn), 1)
                c.fill(all, with: .radialGradient(Gradient(stops: [
                    .init(color: rgb(224, 232, 240, 0.52 * bloom + 0.30 * peak), location: 0), .init(color: rgb(118, 130, 145, 0.22 * bloom + 0.14 * peak), location: 0.36),
                    .init(color: rgb(38, 44, 52, 0.08 * bloom), location: 0.72), .init(color: .clear, location: 1)]), center: CGPoint(x: gx, y: gy), startRadius: 0, endRadius: rad))
            }
            let vis = sm(0.03, 0.17, t) * (1 - sm(0.51, 0.58, t))
            if vis > 0.005 {
                let white = sm(0.30, 0.44, t)
                let halo = sm(0.28, 0.41, t) * (1 - sm(0.48, 0.57, t))
                if halo > 0.01 {
                    for step in stride(from: 3, through: 1, by: -1) {
                        let k = Double(step)
                        c.stroke(path, with: .color(rgb(235, 242, 252, halo * (0.14 / k) + peak * 0.10 / k)), style: StrokeStyle(lineWidth: hs * 0.055 * k, lineCap: .round, lineJoin: .round))
                    }
                }
                // 金属高光：渐变带从左上斜向右下缓慢扫过（0.04–0.43）
                let sweep = sm(0.04, 0.43, t)
                let sx0 = cx - hs * 0.95 + sweep * hs * 1.40, sy0 = cy - hs * 0.65 + sweep * hs * 0.85
                c.fill(path, with: .linearGradient(Gradient(stops: [.init(color: rgb(10, 12, 15, vis), location: 0), .init(color: rgb(246, 250, 255, vis), location: 0.28),
                                                                   .init(color: rgb(165, 174, 186, vis), location: 0.58), .init(color: rgb(22, 25, 30, vis), location: 1)]),
                                                   startPoint: CGPoint(x: sx0, y: sy0), endPoint: CGPoint(x: sx0 + hs * 0.95, y: sy0 + hs * 0.70)))
                let rim = vis * (1 - white * 0.8) * 190 / 255
                if rim > 4 / 255 {
                    c.stroke(path, with: .linearGradient(Gradient(colors: [rgb(240, 246, 255, rim), rgb(240, 246, 255, 0)]), startPoint: CGPoint(x: cx - hs * 0.55, y: cy - hs * 0.55), endPoint: CGPoint(x: cx + hs * 0.45, y: cy + hs * 0.45)),
                             lineWidth: max(1.2, hs * 0.014))
                }
                if white > 0.005 { c.fill(path, with: .color(.white.opacity(vis * white))) }
            }
        }

        if t >= 0.62 {
            let vis = sm(0.62, 0.83, t) * (1 - sm(0.89, 0.96, t))
            if vis > 0.005 {
                // hb_wordmark 为 1600×130
                let tw = w * 0.42, th = tw * 130 / 1600
                let hw = tw * (0.20 + 0.32 * sm(0.62, 0.81, t)), hh = th * (0.18 + 0.36 * sm(0.64, 0.84, t))
                var l = c
                l.clip(to: Path(CGRect(x: cx - hw, y: cy - hh - 2, width: hw * 2, height: hh * 2 + 4)))
                l.opacity = vis
                l.draw(l.resolve(Image("HbWordmark")), in: CGRect(x: cx - tw / 2, y: cy - th / 2, width: tw, height: th))
            }
        }
    }
}
