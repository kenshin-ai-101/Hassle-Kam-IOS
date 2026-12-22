import CoreImage
import LunaCore
import UIKit

struct Caption { var device: String, body: String, focal: Int, aperture: String, shutter: String, iso: Int
    init(device: String, body: String, facts f: ShotFacts) { self.device = device; self.body = body; focal = Int((f.focal35 * f.zoom).rounded()); aperture = ShotText.aperture(f.aperture); shutter = ShotText.shutter(f.seconds); iso = f.iso }
    var spec: String { "\(focal)mm  \(aperture)  \(shutter)\(shutter.hasSuffix("s") ? "" : "s")  ISO\(iso)" } }

/// 16 款相框。编号、次序、尺寸比例和颜色与参考项目 PhotoProcessor 的 compose 系列函数一致。
/// 0–5 号与原版一样印哈苏字标：1 号左上角 XPAN 标志（xpan_logo_dark），3、5 号 hb_wordmark，4 号 hb_wordmark_tag，
/// 0、1、2 号的“HASSELBLAD”与原版一样用 serif 粗斜体排字（Noto Serif BoldItalic）；6–10 号使用作者的 LUNA 字标。
enum Watermark {
    static let count = 16
    static func name(_ i: Int) -> String {
        let base = [tr("Cổ điển"), "Gallery", tr("Dải thông số"), tr("Logo + tên máy"), tr("Chỉ logo"), tr("Nền màu ảnh")]
        switch i {
        case 0...5: return base[i]
        case 6: return "Luna · " + base[0]
        case 7...10: return "Luna · " + base[i - 5]
        case 11: return tr("Noel Cổ điển"); case 12: return tr("Noel Đỏ lễ hội"); case 13: return tr("Noel Thông & Vàng")
        case 14: return tr("Noel Tuyết phủ"); case 15: return tr("Noel Khung Sắc Màu")
        default: return base[0] }
    }

    /// 先转正再加框。style 为 nil 时只转正。logo：是否在左上角印 LUNA。
    static func compose(_ src: CGImage, rotation: Int, caption c: Caption, style: Int?, brand: String, lunaLogo: Bool) -> CGImage? {
        guard rotation != 0 || style != nil || lunaLogo else { return src }
        let turn = rotation == 90 || rotation == 270, pw = turn ? src.height : src.width, ph = turn ? src.width : src.height
        let w = CGFloat(pw), l = layout(style, pw, ph), f = UIGraphicsImageRendererFormat()
        f.scale = 1; f.opaque = true; f.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: l.width, height: l.height), format: f).image { ctx in
            let p = Pen(g: ctx.cgContext), box = CGRect(x: l.left, y: l.top, width: w, height: CGFloat(ph))
            if let s = style { under(s, p, src, rotation, l, box) } else { p.fill(CGRect(x: 0, y: 0, width: l.width, height: l.height), .black) }
            p.photo(src, rotation, box)
            if lunaLogo { logoText(p, box) }
            if let s = style { over(s, p, l, box, c, brand) }
        }.cgImage
    }

    struct Layout {
        var left: CGFloat = 0, top: CGFloat = 0, width: CGFloat, height: CGFloat
        init(left: CGFloat = 0, top: CGFloat = 0, width: CGFloat, height: CGFloat) {
            self.left = left; self.top = top; self.width = width; self.height = height
        }
    }
    static func layout(_ s: Int?, _ pw: Int, _ ph: Int) -> Layout {
        let w = CGFloat(pw), h = CGFloat(ph); func i(_ k: CGFloat) -> CGFloat { (w * k).rounded(.down) }
        switch s {
        case 0, 6: return Layout(left: i(0.012), top: i(0.075), width: w + 2 * i(0.012), height: h + i(0.075) + i(0.115))
        case 1: return Layout(left: i(0.064), top: i(0.125), width: w + 2 * i(0.064), height: h + i(0.125) + i(0.131))
        case 2, 7: return Layout(width: w, height: h + i(0.068))
        case 5, 10: let m = max(2, i(0.009)); return Layout(left: m, top: i(0.082), width: w + 2 * m, height: h + i(0.082) + i(0.088))
        case 11, 12, 13: return Layout(width: w, height: h + i(0.088))
        case 15: let m = max(8, i(0.024)), t = max(36, i(0.072)); return Layout(left: m, top: t, width: w + 2 * m, height: h + t + max(48, i(0.098)))
        default: return Layout(width: w, height: h) }
    }

    // MARK: 画笔

    struct Pen { let g: CGContext
        func fill(_ r: CGRect, _ c: UIColor) { g.setFillColor(c.cgColor); g.fill(r) }
        func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: UIColor) { g.setFillColor(c.cgColor); g.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)) }
        func photo(_ img: CGImage, _ rot: Int, _ b: CGRect) {
            g.saveGState(); g.interpolationQuality = .none
            g.translateBy(x: b.midX, y: b.midY); g.rotate(by: CGFloat(rot) * .pi / 180); g.scaleBy(x: 1, y: -1)
            let w = CGFloat(img.width), h = CGFloat(img.height)
            g.draw(img, in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h)); g.restoreGState() }
        func gradient(_ r: CGRect, _ c: [(UIColor, CGFloat)], from a: CGPoint, to b: CGPoint) {
            guard let q = CGGradient(colorsSpace: LookRenderer.srgb, colors: c.map(\.0.cgColor) as CFArray, locations: c.map(\.1)) else { return }
            g.saveGState(); g.clip(to: r); g.drawLinearGradient(q, start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]); g.restoreGState() }
        func glow(_ r: CGRect, _ c: [(UIColor, CGFloat)], _ o: CGPoint, _ radius: CGFloat) {
            guard let q = CGGradient(colorsSpace: LookRenderer.srgb, colors: c.map(\.0.cgColor) as CFArray, locations: c.map(\.1)) else { return }
            g.saveGState(); g.clip(to: r); g.drawRadialGradient(q, startCenter: o, startRadius: 0, endCenter: o, endRadius: radius, options: []); g.restoreGState() }
        private func attributed(_ t: String, _ f: UIFont, _ spacing: CGFloat, _ c: UIColor) -> NSAttributedString { NSAttributedString(string: t, attributes: [.font: f, .kern: spacing * f.pointSize, .foregroundColor: c]) }
        func width(_ t: String, _ f: UIFont, _ spacing: CGFloat = 0) -> CGFloat { attributed(t, f, spacing, .black).size().width }
        /// y 是文字基线。align：0 左、0.5 中、1 右。
        func text(_ t: String, _ x: CGFloat, _ y: CGFloat, _ f: UIFont, _ c: UIColor, spacing: CGFloat = 0, align: CGFloat = 0, shadow: (CGFloat, CGFloat, UIColor)? = nil) {
            let a = attributed(t, f, spacing, c)
            g.saveGState(); if let s = shadow { g.setShadow(offset: CGSize(width: 0, height: s.1), blur: s.0 * 2, color: s.2.cgColor) }
            a.draw(at: CGPoint(x: x - a.size().width * align, y: y - f.ascender)); g.restoreGState() }
        /// 以 cy 为垂直中心。
        func centered(_ t: String, _ x: CGFloat, _ cy: CGFloat, _ f: UIFont, _ c: UIColor, spacing: CGFloat = 0, align: CGFloat = 0) { text(t, x, cy + (f.ascender + f.descender) / 2, f, c, spacing: spacing, align: align) }
        func logo(_ name: String, x: CGFloat, y: CGFloat, width w: CGFloat, shadow: CGFloat = 0) { guard let i = UIImage(named: name) else { return }
            g.saveGState(); if shadow > 0 { g.setShadow(offset: CGSize(width: 0, height: shadow * 0.3), blur: shadow * 2, color: UIColor(white: 0, alpha: 0.69).cgColor) }
            i.draw(in: CGRect(x: x, y: y, width: w, height: w * i.size.height / i.size.width)); g.restoreGState() }
    }
    static func logoHeight(_ name: String, _ w: CGFloat) -> CGFloat { UIImage(named: name).map { w * $0.size.height / $0.size.width } ?? 0 }

    /// 原版 Typeface.SANS_SERIF（Roboto）和 Typeface.SERIF 粗斜体（Noto Serif）。
    static func sans(_ s: CGFloat, _ w: UIFont.Weight = .regular) -> UIFont { AppFont.ui(s, w) }
    static func serif(_ s: CGFloat) -> UIFont { AppFont.serifBoldItalic(s) }
    /// 参考项目 Noel 相框（11–15 号）专用字体 xpan_mech.ttf（Noto Sans Medium，SIL OFL 1.1），找不到时与原版一样退回系统中粗体。
    static func mech(_ s: CGFloat) -> UIFont { UIFont(name: "XPANMech-Medium", size: s) ?? .systemFont(ofSize: s, weight: .bold) }
    static func argb(_ v: UInt32) -> UIColor { UIColor(red: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: CGFloat(v >> 24) / 255) }

    private static func logoText(_ p: Pen, _ b: CGRect) {
        let f = sans(b.width * 0.017, .bold), m = b.width * 0.022
        p.text("LUNA.", b.minX + m, b.minY + m + f.ascender, f, .white, spacing: 0.28, shadow: (b.width * 0.0016, b.width * 0.0008, argb(0x66000000)))
    }

    // MARK: 照片下层

    private static func under(_ s: Int, _ p: Pen, _ src: CGImage, _ rot: Int, _ l: Layout, _ b: CGRect) {
        let all = CGRect(x: 0, y: 0, width: l.width, height: l.height), w = b.width, y = b.maxY, sh = l.height - y
        switch s {
        case 5, 10:
            // 照片缩到很小再放大铺满，压暗并提高饱和度
            p.fill(all, .black)
            if let t = ambient(src, rot) { p.g.interpolationQuality = .high; UIImage(cgImage: t).draw(in: all) }
            p.gradient(all, [(argb(0x40FFFFFF), 0), (argb(0), 0.35), (argb(0x30000000), 1)], from: .zero, to: CGPoint(x: 0, y: l.height))
        case 12: p.gradient(CGRect(x: 0, y: y, width: w, height: sh), [(argb(0xFF660E15), 0), (argb(0xFF8E1A22), 0.5), (argb(0xFF660E15), 1)], from: CGPoint(x: 0, y: y), to: CGPoint(x: w, y: y + sh))
        case 13: p.gradient(CGRect(x: 0, y: y, width: w, height: sh), [(argb(0xFF0C261B), 0), (argb(0xFF17402E), 0.5), (argb(0xFF0C261B), 1)], from: CGPoint(x: 0, y: y), to: CGPoint(x: w, y: y + sh))
        case 15:
            p.fill(all, .white); let r = max(l.width, l.height) * 0.64
            p.glow(all, [(argb(0x48D8222C), 0), (argb(0x26E43A44), 0.34), (argb(0x0DE43A44), 0.66), (argb(0x00FFFFFF), 1)], CGPoint(x: 0, y: l.height), r)
            p.glow(all, [(argb(0x44127A43), 0), (argb(0x241D8E52), 0.34), (argb(0x0C1D8E52), 0.66), (argb(0x00FFFFFF), 1)], CGPoint(x: l.width, y: 0), r)
            let t = l.top, bt = l.height - y
            clipped(p, CGRect(x: 0, y: 0, width: l.width, height: t)) { pine(p, l.width * 0.945, t * 1.06, t * 0.56, t * 0.82, 0x16127A43); pine(p, l.width * 0.912, t * 1.06, t * 0.40, t * 0.58, 0x0E127A43) }
            clipped(p, CGRect(x: 0, y: y, width: l.width, height: bt)) { pine(p, l.width * 0.055, l.height + bt * 0.04, bt * 0.58, bt * 0.84, 0x16C8222C); pine(p, l.width * 0.090, l.height + bt * 0.04, bt * 0.42, bt * 0.60, 0x0EC8222C) }
        case 11: p.fill(all, argb(0xFFFAFBFD))
        default: p.fill(all, .white) }
    }
    private static func ambient(_ src: CGImage, _ rot: Int) -> CGImage? {
        func shrink(_ i: CGImage, _ w: Int, _ h: Int) -> CGImage? { let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: LookRenderer.srgb, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue); c?.interpolationQuality = .high; c?.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h)); return c?.makeImage() }
        guard let a = shrink(src, 256, max(1, 256 * src.height / src.width)), let t = shrink(a, 16, 6), let m = shrink(t, 64, 24) else { return nil }
        // 饱和度 1.15，再乘 0.62 加 6
        let s: CGFloat = 1.15, i = 1 - s, R = 0.213 * i, G = 0.715 * i, B = 0.072 * i, k: CGFloat = 0.62, o: CGFloat = 6.0 / 255
        let f = CIFilter(name: "CIColorMatrix", parameters: [kCIInputImageKey: CIImage(cgImage: m, options: [.colorSpace: NSNull()]).oriented(rot == 90 ? .right : rot == 180 ? .down : rot == 270 ? .left : .up),
            "inputRVector": CIVector(x: (R + s) * k, y: G * k, z: B * k, w: 0), "inputGVector": CIVector(x: R * k, y: (G + s) * k, z: B * k, w: 0), "inputBVector": CIVector(x: R * k, y: G * k, z: (B + s) * k, w: 0), "inputBiasVector": CIVector(x: o, y: o, z: o, w: 0)])
        guard let q = f?.outputImage else { return nil }
        return CIContext(options: [.workingColorSpace: NSNull(), .outputColorSpace: NSNull()]).createCGImage(q, from: q.extent)
    }

    // MARK: 文字与装饰

    private static func over(_ s: Int, _ p: Pen, _ l: Layout, _ b: CGRect, _ c: Caption, _ brand: String) {
        let w = b.width, tw = l.width, y0 = b.maxY, bt = l.height - y0, cx = tw / 2, ink = argb(0xFF111111), shade = argb(0xB0000000)
        func columns(_ y: CGFloat) {
            let f = sans(w * 0.0095), gi = w * 0.008, go = w * 0.022, it = [("FL", "\(c.focal)mm"), ("Aperture", c.aperture), ("Shutter", c.shutter), ("ISO", "\(c.iso)")]
            var x = cx - (it.reduce(0) { $0 + p.width($1.0, f) + gi + p.width($1.1, f) } + go * 3) / 2
            for (a, v) in it { p.text(a, x, y, f, argb(0xFF8A8A8A)); x += p.width(a, f) + gi; p.text(v, x, y, f, argb(0xFF222222)); x += p.width(v, f) + go }
        }
        func specDot(_ y: CGFloat, _ dot: UInt32, _ r: CGFloat) { let f = sans(w * 0.0075), pad = w * 0.022; p.text(c.spec, w - pad, y, f, argb(0xFF444444), align: 1); p.circle(w - pad - p.width(c.spec, f) - w * 0.0085, y - f.pointSize * 0.36, w * r, argb(dot)) }
        func inImage(luna: Bool) {
            let f = luna ? mech(w * 0.0165) : sans(w * 0.0165, .bold), sp: CGFloat = luna ? 0.06 : 0.1, white = argb(0xF2FFFFFF), gap = w * 0.014, div = max(2, w * 0.0016)
            let a = p.width(c.device, f, sp), lw = luna ? w * 0.115 : w * 0.17, x = (w - a - gap * 2 - div - lw) / 2, y = l.height - w * (luna ? 0.026 : 0.024), cap = f.pointSize * 0.72, sd = (w * 0.004, w * 0.0012, shade)
            p.text(c.device, x, y, f, white, spacing: sp, shadow: sd)
            p.g.saveGState(); p.g.setShadow(offset: CGSize(width: 0, height: w * 0.001), blur: w * 0.006, color: shade.cgColor); p.fill(CGRect(x: x + a + gap, y: y - cap * 1.12, width: div, height: cap * 1.24), argb(0xCCFFFFFF)); p.g.restoreGState()
            let lx = x + a + gap + div + gap
            if luna { p.logo("LunaWordmarkWhite", x: lx, y: y - cap * 0.48 - logoHeight("LunaWordmarkWhite", lw) * 0.56, width: lw, shadow: w * 0.0035) } else { p.logo("HbWordmark", x: lx, y: y - logoHeight("HbWordmark", lw), width: lw, shadow: w * 0.0035) }
        }
        func ambientText(luna: Bool) {
            let sd = (tw * 0.003, tw * 0.0012, argb(0x66000000))
            if luna { let lw = tw * 0.125; p.logo("LunaWordmarkWhite", x: (tw - lw) / 2, y: (l.top - logoHeight("LunaWordmarkWhite", lw)) / 2, width: lw, shadow: tw * 0.004) }
            else { let lw = tw * 0.16; p.logo("HbWordmark", x: (tw - lw) / 2, y: (l.top - logoHeight("HbWordmark", lw)) / 2, width: lw, shadow: tw * 0.004) }
            p.text(c.device, cx, y0 + bt * 0.46, luna ? sans(tw * 0.0135, .bold) : mech(tw * 0.0135), .white, spacing: luna ? 0 : 0.03, align: 0.5, shadow: sd)
            p.text(c.spec, cx, y0 + bt * 0.72, sans(tw * 0.0082), argb(0xCCFFFFFF), align: 0.5, shadow: sd)
        }
        /// 节日款下方条带的文字。
        func strip(_ pad: CGFloat, _ title: String, _ device: UInt32, _ head: UInt32, _ spec: UInt32) {
            p.centered(c.device, pad, y0 + bt * 0.5, mech(w * 0.0218), argb(device), spacing: 0.045)
            p.centered(title, w - pad, y0 + bt * 0.37, mech(w * 0.0118), argb(head), spacing: 0.17, align: 1)
            p.centered(c.spec, w - pad, y0 + bt * 0.67, sans(w * 0.0086, .medium), argb(spec), spacing: 0.03, align: 1)
        }
        let band = CGRect(x: 0, y: y0, width: w, height: bt), lw = max(1.1, w * 0.0013)
        switch s {
        case 0: p.text(brand, cx, l.top * 0.62, serif(w * 0.017), ink, spacing: 0.4, align: 0.5); p.text(c.device, cx, y0 + bt * 0.38, sans(w * 0.0175), ink, align: 0.5); columns(y0 + bt * 0.64)
        case 6: let g = w * 0.115; p.logo("LunaWordmarkDark", x: cx - g / 2, y: (l.top - logoHeight("LunaWordmarkDark", g)) / 2, width: g); p.text(c.device, cx, y0 + bt * 0.38, mech(w * 0.0175), ink, spacing: 0.03, align: 0.5); columns(y0 + bt * 0.64)
        case 1: let pad = tw * 0.027, xl = tw * 0.105; p.logo("XpanLogoDark", x: pad, y: l.top * 0.34 - logoHeight("XpanLogoDark", xl) / 2, width: xl); p.text(c.device, pad, y0 + bt * 0.70, sans(tw * 0.0195), ink); p.text(brand, tw - pad, y0 + bt * 0.70, serif(tw * 0.0215), ink, spacing: 0.3, align: 1)
        case 2: let f = mech(w * 0.0155), pad = w * 0.022; p.text(c.device, pad, y0 + bt / 2 + f.pointSize * 0.35, f, ink, spacing: 0.03); p.text(brand, w - pad, y0 + bt * 0.42, serif(w * 0.0105), ink, spacing: 0.25, align: 1); specDot(y0 + bt * 0.76, 0xFFF47B20, 0.0042)
        case 7: let f = sans(w * 0.0155, .bold), pad = w * 0.022; p.text(c.device, pad, y0 + bt / 2 + f.pointSize * 0.35, f, ink); p.logo("LunaWordmarkDark", x: w - pad - w * 0.072, y: y0 + bt * 0.14, width: w * 0.072); specDot(y0 + bt * 0.80, 0xFFE82828, 0.0040)
        case 3: inImage(luna: false)
        case 8: inImage(luna: true)
        case 4: let lw = w * 0.20; p.logo("HbWordmarkTag", x: (w - lw) / 2, y: l.height - w * 0.022 - logoHeight("HbWordmarkTag", lw), width: lw, shadow: w * 0.0038)
        case 9: let f = sans(w * 0.0115, .light), bp = w * 0.022, g = w * 0.145, tag = f.ascender - f.descender
            p.logo("LunaWordmarkWhite", x: cx - g / 2, y: l.height - bp - tag - w * 0.006 - logoHeight("LunaWordmarkWhite", g), width: g, shadow: w * 0.0038)
            p.text("Create your moment", cx, l.height - bp + f.descender, f, argb(0xF2FFFFFF), spacing: 0.2, align: 0.5, shadow: (w * 0.0032, w * 0.001, argb(0xB8000000)))
        case 5: ambientText(luna: false)
        case 10: ambientText(luna: true)
        case 11:
            p.fill(CGRect(x: 0, y: y0, width: w, height: max(1, w * 0.0012)), argb(0x16141820))
            clipped(p, band) { for (x, k, v, a) in [(0.024, 0.62, 0.90, 0x1D1E5A3E), (0.058, 0.44, 0.64, 0x131E5A3E), (0.976, 0.62, 0.90, 0x1D1E5A3E), (0.942, 0.44, 0.64, 0x131E5A3E)] as [(CGFloat, CGFloat, CGFloat, UInt32)] { pine(p, w * x, y0 + bt * 1.04, bt * k, bt * v, a) } }
            for x in [0.030, 0.970] as [CGFloat] { flake(p, w * x, y0 + bt * 0.34, bt * 0.145, 0xFFC62828, lw * 0.95) }
            for x in [0.056, 0.944] as [CGFloat] { star(p, w * x, y0 + bt * 0.25, bt * 0.07, 0xFFC89B4B) }
            let pad = w * 0.078, r = max(2.2, bt * 0.048); p.circle(pad - r * 2.5, y0 + bt * 0.5, r, argb(0xFFD0262A)); strip(pad, "MERRY CHRISTMAS", 0xFF15171C, 0xFFB07E32, 0xFF565A64)
        case 12:
            p.fill(CGRect(x: 0, y: y0, width: w, height: max(1.5, w * 0.0016)), argb(0x80E2C17A))
            clipped(p, band) { pine(p, w * 0.44, y0 + bt * 1.05, bt * 0.56, bt * 0.80, 0x16000000); pine(p, w * 0.50, y0 + bt * 1.05, bt * 0.72, bt * 0.98, 0x1A000000); pine(p, w * 0.56, y0 + bt * 1.05, bt * 0.52, bt * 0.74, 0x14000000) }
            flake(p, w * 0.025, y0 + bt * 0.52, bt * 0.27, 0xDCFFFFFF, lw); flake(p, w * 0.049, y0 + bt * 0.28, bt * 0.125, 0x88FFFFFF, lw * 0.8); flake(p, w * 0.975, y0 + bt * 0.46, bt * 0.27, 0xDCFFFFFF, lw); flake(p, w * 0.951, y0 + bt * 0.74, bt * 0.125, 0x88FFFFFF, lw * 0.8)
            strip(w * 0.072, "HOLIDAY EDITION", 0xFFFFFFFF, 0xF5FFF6E6, 0xD2FFFFFF)
        case 13:
            let gold: UInt32 = 0xFFDFBE7E; p.fill(CGRect(x: 0, y: y0, width: w, height: max(2, w * 0.002)), argb(gold))
            clipped(p, band) { for (x, d, k, v, a) in [(0.028, 1.04, 0.64, 0.92, 0x36DFBE7E), (0.060, 1.04, 0.44, 0.66, 0x22DFBE7E), (0.972, 1.04, 0.64, 0.92, 0x36DFBE7E), (0.940, 1.04, 0.44, 0.66, 0x22DFBE7E), (0.47, 1.05, 0.50, 0.72, 0x16FFFFFF), (0.51, 1.05, 0.64, 0.92, 0x1CFFFFFF), (0.55, 1.05, 0.44, 0.64, 0x14FFFFFF)] as [(CGFloat, CGFloat, CGFloat, CGFloat, UInt32)] { pine(p, w * x, y0 + bt * d, bt * k, bt * v, a) } }
            for x in [0.056, 0.944] as [CGFloat] { flake(p, w * x, y0 + bt * 0.28, bt * 0.115, 0xBBDFBE7E, max(1, w * 0.0012)) }
            for x in [0.028, 0.972] as [CGFloat] { star(p, w * x, y0 + bt * 0.15, bt * 0.065, gold) }
            strip(w * 0.082, "NOEL EDITION", 0xFFFFFFFF, gold, 0xD2E4EFE8)
        case 14:
            let h = l.height, bh = h * 0.22, fw = max(1.2, w * 0.0014)
            p.gradient(CGRect(x: 0, y: h - bh, width: w, height: bh), [(argb(0), 0), (argb(0x55161820), 0.55), (argb(0x9C12151C), 1)], from: CGPoint(x: 0, y: h - bh), to: CGPoint(x: 0, y: h))
            flake(p, w * 0.045, h - bh * 0.34, w * 0.022, 0xC4FFFFFF, fw); flake(p, w * 0.095, h - bh * 0.62, w * 0.011, 0x82FFFFFF, fw * 0.8); flake(p, w * 0.955, h - bh * 0.36, w * 0.022, 0xC4FFFFFF, fw); flake(p, w * 0.905, h - bh * 0.64, w * 0.011, 0x82FFFFFF, fw * 0.8)
            for (x, v, r) in [(0.14, 0.28, 0.0022), (0.19, 0.45, 0.0015), (0.24, 0.22, 0.0018), (0.86, 0.30, 0.0022), (0.81, 0.46, 0.0015), (0.76, 0.24, 0.0018)] as [(CGFloat, CGFloat, CGFloat)] { p.circle(w * x, h - bh * v, max(1.5, w * r), argb(0xCCE8C87A)) }
            let sd = (w * 0.0045, w * 0.0014, argb(0xB8000000))
            p.text("\(c.device)  ·  MERRY CHRISTMAS", cx, h - w * 0.038, mech(w * 0.0195), .white, spacing: 0.055, align: 0.5, shadow: sd); p.text(c.spec, cx, h - w * 0.018, sans(w * 0.0092, .medium), argb(0xE2FFFFFF), spacing: 0.035, align: 0.5, shadow: sd)
        case 15:
            p.g.setStrokeColor(argb(0x18000000).cgColor); p.g.setLineWidth(max(1, tw * 0.0012)); p.g.stroke(b)
            let mf = mech(tw * 0.0138), m = "MERRY CHRISTMAS", half = p.width(m, mf, 0.24) / 2, r = max(3.5, l.top * 0.095)
            p.centered(m, cx, l.top / 2, mf, argb(0xFF1A1D22), spacing: 0.24, align: 0.5); star(p, cx - half - tw * 0.022, l.top / 2, r, 0xFFC8282E); star(p, cx + half + tw * 0.022, l.top / 2, r, 0xFF1A7A46)
            let df = mech(tw * 0.0225), dy = y0 + bt * 0.39, dr = max(2.4, bt * 0.036)
            p.centered(c.device, cx, dy, df, argb(0xFF14161A), spacing: 0.055, align: 0.5); p.circle(cx + p.width(c.device, df, 0.055) / 2 + dr * 2.4, dy, dr, argb(0xFFD6282E))
            p.centered(c.spec.replacingOccurrences(of: "  ", with: "   "), cx, y0 + bt * 0.72, sans(tw * 0.0094, .medium), argb(0xFF525762), spacing: 0.06, align: 0.5)
        default: break }
    }

    private static func clipped(_ p: Pen, _ r: CGRect, _ f: () -> Void) { p.g.saveGState(); p.g.clip(to: r); f(); p.g.restoreGState() }
    static func flake(_ p: Pen, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: UInt32, _ w: CGFloat) {
        p.g.setStrokeColor(argb(c).cgColor); p.g.setLineWidth(max(1, w)); p.g.setLineCap(.round)
        for k in 0..<6 { let a = CGFloat(k) * .pi / 3, bx = x + cos(a) * r * 0.58, by = y + sin(a) * r * 0.58
            p.g.move(to: CGPoint(x: x, y: y)); p.g.addLine(to: CGPoint(x: x + cos(a) * r, y: y + sin(a) * r))
            for s in [0.65, -0.65] as [CGFloat] { p.g.move(to: CGPoint(x: bx, y: by)); p.g.addLine(to: CGPoint(x: bx + cos(a + s) * r * 0.3, y: by + sin(a + s) * r * 0.3)) } }
        p.g.strokePath() }
    private static func pine(_ p: Pen, _ x: CGFloat, _ base: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: UInt32) {
        let th = h * 0.14, tw = w * 0.14, fb = base - th * 0.72, fh = h - th * 0.72; p.fill(CGRect(x: x - tw / 2, y: base - th, width: tw, height: th), argb(c))
        for (top, half, bot) in [(0.52, 0.50, 0), (0.78, 0.39, 0.28), (1, 0.27, 0.56)] as [(CGFloat, CGFloat, CGFloat)] { p.g.move(to: CGPoint(x: x, y: fb - fh * top)); p.g.addLine(to: CGPoint(x: x + w * half, y: fb - fh * bot)); p.g.addLine(to: CGPoint(x: x - w * half, y: fb - fh * bot)); p.g.closePath() }
        p.g.setFillColor(argb(c).cgColor); p.g.fillPath() }
    private static func star(_ p: Pen, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: UInt32) {
        let i = r * 0.24, q = [(0, -r), (i, -i), (r, 0), (i, i), (0, r), (-i, i), (-r, 0), (-i, -i)] as [(CGFloat, CGFloat)]
        p.g.move(to: CGPoint(x: x + q[0].0, y: y + q[0].1)); for v in q.dropFirst() { p.g.addLine(to: CGPoint(x: x + v.0, y: y + v.1)) }; p.g.closePath(); p.g.setFillColor(argb(c).cgColor); p.g.fillPath() }
}
