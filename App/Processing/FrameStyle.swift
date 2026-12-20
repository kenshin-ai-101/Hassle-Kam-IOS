import CoreGraphics
import CoreText
import Foundation
import HengjuanCore
import UIKit

/// 相框。全部由代码绘制，尺寸按照片短边折算。
enum FrameStyle: String, Codable, CaseIterable, Identifiable {
    case none, matte, colophon, inscription, scrollMount, ink
    case snowPaper, crimson, pineGold, snowing, corners       // 冬日限定
    var id: String { rawValue }
    var isHoliday: Bool { [.snowPaper, .crimson, .pineGold, .snowing, .corners].contains(self) }

    var title: String {
        switch self {
        case .none: return "无"
        case .matte: return "素边"
        case .colophon: return "题跋"
        case .inscription: return "画内题字"
        case .scrollMount: return "手卷装裱"
        case .ink: return "玄边"
        case .snowPaper: return "瑞雪"
        case .crimson: return "朱红"
        case .pineGold: return "松金"
        case .snowing: return "落雪"
        case .corners: return "红绿角"
        }
    }
    var detail: String {
        switch self {
        case .none: return "只保存照片"
        case .matte: return "四周等宽白边，不写字"
        case .colophon: return "下方留白，写机型和参数"
        case .inscription: return "参数小字写在画面右下角"
        case .scrollMount: return "绫边加引首，一侧钤印"
        case .ink: return "黑色宽边，底部居中参数"
        case .snowPaper: return "白边，点缀朱色雪花"
        case .crimson: return "朱红宽边，泥金小字"
        case .pineGold: return "松绿宽边，双道金线"
        case .snowing: return "不加边，画面里飘雪"
        case .corners: return "白边，左下红角、右上绿角"
        }
    }

    private static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }

    func compose(_ photo: CGImage, info: ShotInfo) -> CGImage? {
        guard self != .none else { return photo }
        let w = CGFloat(photo.width), h = CGFloat(photo.height), u = min(w, h)
        var top = u * 0.05, left = top, right = top, bottom = top
        var paper = Self.rgb(0.985, 0.98, 0.965)
        switch self {
        case .none: break
        case .matte: break
        case .colophon: bottom = u * 0.19
        case .inscription: top = 0; left = 0; right = 0; bottom = 0
        case .scrollMount:
            top = u * 0.13; bottom = u * 0.13
            if w >= h { left = u * 0.16; right = u * 0.46 } else { left = u * 0.08; right = left; bottom = u * 0.36 }
            paper = Self.rgb(0.80, 0.83, 0.78)
        case .ink: top = u * 0.09; left = u * 0.09; right = left; bottom = u * 0.19; paper = Self.rgb(0.055, 0.06, 0.06)
        case .snowPaper: top = u * 0.10; left = u * 0.07; right = left; bottom = u * 0.19
        case .crimson: top = u * 0.09; left = top; right = top; bottom = u * 0.20; paper = Self.rgb(0.53, 0.09, 0.09)
        case .pineGold: top = u * 0.10; left = top; right = top; bottom = u * 0.21; paper = Self.rgb(0.06, 0.20, 0.16)
        case .snowing: top = 0; left = 0; right = 0; bottom = 0
        case .corners: top = u * 0.07; left = top; right = top; bottom = u * 0.18
        }
        let W = Int((w + left + right).rounded()), H = Int((h + top + bottom).rounded())
        guard let c = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: LookRenderer.p3,
                                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        c.interpolationQuality = .none
        c.setFillColor(paper)
        c.fill(CGRect(x: 0, y: 0, width: W, height: H))
        let box = CGRect(x: left.rounded(), y: bottom.rounded(), width: w, height: h)    // CG 原点在左下

        let ink = Self.rgb(0.16, 0.15, 0.14), soft = Self.rgb(0.45, 0.43, 0.40), seal = Self.rgb(0.72, 0.18, 0.13)
        switch self {
        case .scrollMount:
            let line = max(1, u * 0.004)
            c.setFillColor(Self.rgb(0.955, 0.935, 0.885))
            c.fill(box.insetBy(dx: -u * 0.02, dy: -u * 0.02))
            c.setStrokeColor(Self.rgb(0.55, 0.50, 0.40)); c.setLineWidth(line)
            c.stroke(box.insetBy(dx: -u * 0.02, dy: -u * 0.02))
            c.draw(photo, in: box)
            if w >= h {
                let slip = CGRect(x: box.maxX + u * 0.09, y: box.minY + h * 0.06, width: u * 0.28, height: h * 0.88)
                c.setFillColor(Self.rgb(0.965, 0.945, 0.895)); c.fill(slip)
                text(c, info.device, size: u * 0.034, weight: .semibold, color: ink, at: CGPoint(x: slip.midX, y: slip.maxY - u * 0.10), align: .center, limit: slip.width * 0.88)
                var y = slip.maxY - u * 0.17
                for p in info.parameters.components(separatedBy: "  ") + [info.dateText] {
                    text(c, p, size: u * 0.026, color: soft, at: CGPoint(x: slip.midX, y: y), align: .center, limit: slip.width * 0.88)
                    y -= u * 0.045
                }
                stamp(c, CGRect(x: slip.midX - u * 0.032, y: slip.minY + u * 0.06, width: u * 0.064, height: u * 0.064), seal)
            } else {
                text(c, info.device, size: u * 0.042, weight: .semibold, color: ink, at: CGPoint(x: CGFloat(W) / 2, y: bottom * 0.62), align: .center, limit: w * 0.9)
                text(c, info.parameters, size: u * 0.030, color: ink, at: CGPoint(x: CGFloat(W) / 2, y: bottom * 0.42), align: .center, limit: w * 0.9)
                stamp(c, CGRect(x: CGFloat(W) / 2 - u * 0.03, y: bottom * 0.12, width: u * 0.06, height: u * 0.06), seal)
            }
        case .colophon:
            c.draw(photo, in: box)
            let y = bottom * 0.40
            text(c, info.device, size: u * 0.042, weight: .semibold, color: ink, at: CGPoint(x: box.minX + u * 0.095, y: y), align: .left, limit: w * 0.42)
            stamp(c, CGRect(x: box.minX, y: y - u * 0.016, width: u * 0.062, height: u * 0.062), seal)
            text(c, info.parameters, size: u * 0.032, color: soft, at: CGPoint(x: box.maxX, y: y), align: .right, limit: w * 0.46)
        case .ink:
            c.draw(photo, in: box)
            text(c, info.parameters, size: u * 0.034, color: Self.rgb(0.86, 0.83, 0.76), at: CGPoint(x: CGFloat(W) / 2, y: bottom * 0.40), align: .center, limit: w * 0.9)
        case .inscription:
            c.draw(photo, in: box)
            c.setShadow(offset: .zero, blur: u * 0.012, color: Self.rgb(0, 0, 0, 0.55))
            text(c, info.parameters, size: u * 0.030, color: Self.rgb(1, 0.985, 0.95, 0.92), at: CGPoint(x: w - u * 0.045, y: u * 0.045), align: .right, limit: w * 0.8)
        case .snowPaper:
            c.draw(photo, in: box)
            let y = bottom * 0.46
            for (dx, dy, r) in [(0.035, 0.10, 0.036), (0.115, -0.12, 0.022), (0.185, 0.16, 0.028)] as [(CGFloat, CGFloat, CGFloat)] {
                flake(c, CGPoint(x: box.minX + u * dx, y: y + bottom * dy), u * r, seal)
                flake(c, CGPoint(x: box.maxX - u * dx, y: y - bottom * dy), u * r, seal)
            }
            flake(c, CGPoint(x: box.minX + u * 0.03, y: box.maxY + top * 0.50), u * 0.026, seal)
            flake(c, CGPoint(x: box.maxX - u * 0.03, y: box.maxY + top * 0.50), u * 0.026, seal)
            text(c, info.parameters, size: u * 0.032, color: soft, at: CGPoint(x: CGFloat(W) / 2, y: bottom * 0.40), align: .center, limit: w * 0.50)
        case .crimson:
            let gold = Self.rgb(0.90, 0.75, 0.45)
            c.draw(photo, in: box)
            c.setStrokeColor(gold); c.setLineWidth(max(1, u * 0.003)); c.stroke(box.insetBy(dx: -u * 0.018, dy: -u * 0.018))
            text(c, info.parameters, size: u * 0.034, color: gold, at: CGPoint(x: CGFloat(W) / 2, y: bottom * 0.36), align: .center, limit: w * 0.62)
            flake(c, CGPoint(x: box.minX + u * 0.04, y: bottom * 0.42), u * 0.030, gold)
            flake(c, CGPoint(x: box.maxX - u * 0.04, y: bottom * 0.42), u * 0.030, gold)
        case .pineGold:
            let gold = Self.rgb(0.86, 0.72, 0.42)
            c.draw(photo, in: box)
            c.setStrokeColor(gold)
            c.setLineWidth(max(1, u * 0.005)); c.stroke(box.insetBy(dx: -u * 0.016, dy: -u * 0.016))
            c.setLineWidth(max(1, u * 0.002)); c.stroke(box.insetBy(dx: -u * 0.030, dy: -u * 0.030))
            text(c, info.device, size: u * 0.036, weight: .semibold, color: gold, at: CGPoint(x: CGFloat(W) / 2, y: bottom * 0.46), align: .center, limit: w * 0.8)
            text(c, info.parameters, size: u * 0.026, color: Self.rgb(0.80, 0.84, 0.78), at: CGPoint(x: CGFloat(W) / 2, y: bottom * 0.22), align: .center, limit: w * 0.8)
        case .snowing:
            c.draw(photo, in: box)
            for f in Snowfall(width: Float(w), height: Float(h), count: Int(min(420, 150 * max(w, h) / u))).flakes {
                let r = u * CGFloat(0.0020 + 0.0130 * f.depth * f.depth), p = CGPoint(x: CGFloat(f.x), y: CGFloat(f.y))
                // 近处的大雪片失焦，用径向渐变画软边
                let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [Self.rgb(1, 1, 1, CGFloat(f.opacity)), Self.rgb(1, 1, 1, CGFloat(f.opacity) * 0.75), Self.rgb(1, 1, 1, 0)] as CFArray, locations: [0, CGFloat(0.75 - 0.5 * f.depth), 1])
                if let g { c.drawRadialGradient(g, startCenter: p, startRadius: 0, endCenter: p, endRadius: r, options: []) }
            }
        case .corners:
            let k = u * 0.30, green = Self.rgb(0.13, 0.40, 0.30)
            c.setFillColor(seal); c.move(to: .zero); c.addLine(to: CGPoint(x: k, y: 0)); c.addLine(to: CGPoint(x: 0, y: k)); c.closePath(); c.fillPath()
            c.setFillColor(green); c.move(to: CGPoint(x: W, y: H)); c.addLine(to: CGPoint(x: CGFloat(W) - k, y: CGFloat(H))); c.addLine(to: CGPoint(x: CGFloat(W), y: CGFloat(H) - k)); c.closePath(); c.fillPath()
            c.setFillColor(paper); c.fill(box.insetBy(dx: -u * 0.012, dy: -u * 0.012))
            c.draw(photo, in: box)
            text(c, info.parameters, size: u * 0.032, color: soft, at: CGPoint(x: box.maxX, y: bottom * 0.40), align: .right, limit: w * 0.62)
        default:
            c.draw(photo, in: box)
        }
        return c.makeImage()
    }

    private enum Align { case left, center, right }

    /// 超过 limit 时等比缩小字号，长机型名不会压到参数上。
    private func text(_ c: CGContext, _ s: String, size: CGFloat, weight: UIFont.Weight = .regular, color: CGColor, at p: CGPoint, align: Align, limit: CGFloat) {
        func line(_ z: CGFloat) -> (CTLine, CGFloat) {
            let a = NSAttributedString(string: s, attributes: [.font: UIFont.systemFont(ofSize: z, weight: weight), NSAttributedString.Key(kCTForegroundColorAttributeName as String): color])
            let l = CTLineCreateWithAttributedString(a)
            return (l, CGFloat(CTLineGetTypographicBounds(l, nil, nil, nil)))
        }
        var (l, width) = line(size)
        if width > limit { (l, width) = line(size * limit / width) }
        let x: CGFloat
        switch align { case .left: x = p.x; case .center: x = p.x - width / 2; case .right: x = p.x - width }
        c.textPosition = CGPoint(x: x, y: p.y)
        CTLineDraw(l, c)
    }

    /// 六角雪花。
    private func flake(_ c: CGContext, _ o: CGPoint, _ r: CGFloat, _ color: CGColor) {
        c.setStrokeColor(color); c.setLineWidth(max(1, r * 0.11)); c.setLineCap(.round)
        for k in 0..<6 {
            let a = CGFloat(k) * .pi / 3 + .pi / 6, d = CGPoint(x: cos(a), y: sin(a))
            c.move(to: o); c.addLine(to: CGPoint(x: o.x + d.x * r, y: o.y + d.y * r))
            for q in [0.5, 0.75] as [CGFloat] {
                for s in [-1, 1] as [CGFloat] {
                    let b = a + s * .pi / 3.4, l = r * 0.28 * (1.35 - q)
                    c.move(to: CGPoint(x: o.x + d.x * r * q, y: o.y + d.y * r * q))
                    c.addLine(to: CGPoint(x: o.x + d.x * r * q + cos(b) * l, y: o.y + d.y * r * q + sin(b) * l))
                }
            }
        }
        c.strokePath()
    }

    /// 朱文小印“横卷”。
    private func stamp(_ c: CGContext, _ r: CGRect, _ color: CGColor) {
        c.saveGState()
        c.setFillColor(color)
        c.addPath(CGPath(roundedRect: r, cornerWidth: r.width * 0.12, cornerHeight: r.width * 0.12, transform: nil)); c.fillPath()
        let white = Self.rgb(0.985, 0.97, 0.94)
        text(c, "横", size: r.height * 0.42, weight: .semibold, color: white, at: CGPoint(x: r.midX, y: r.midY + r.height * 0.06), align: .center, limit: r.width)
        text(c, "卷", size: r.height * 0.42, weight: .semibold, color: white, at: CGPoint(x: r.midX, y: r.minY + r.height * 0.12), align: .center, limit: r.width)
        c.restoreGState()
    }
}
