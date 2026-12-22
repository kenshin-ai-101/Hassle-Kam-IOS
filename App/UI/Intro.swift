import LunaCore
import SwiftUI

/// 首次启动的引导。次序与参考项目 LaunchIntroView 相同：
/// 长按启动 → Yume. 标志与问候 → 功能导览 → 社群 → 选择机身 → 有什么新 → 亮点与图标 → 进入相机。
/// 每一步的音效和震动照参考项目 IntroSfx 的调用位置（见 IntroSfx.swift）。
struct IntroFlow: View {
    @Environment(CameraModel.self) private var model
    enum Step { case hold, greet, tour, community, body, news, highlights }
    @State private var step = Step.hold
    @State private var body2: CameraBody = .xpan
    @State private var snow = Snowfall(width: 800, height: 390)
    @State private var snowImpact = 0
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            switch step {
            case .hold: HoldToStart { go(.greet) }
            case .greet: YumeStage(impact: { snowImpact += 1 }) { go(.tour) }
            case .tour: FeatureTour { go(.community) }
            // 原版 showUpdateQrStep：出现时 playUpdatePopup，点“完成”时 playLangTick
            case .community: CommunityView(done: T("Xong")) { IntroSfx.playLangTick(); go(.body) }.onAppear { IntroSfx.playUpdatePopup() }
            // 原版选机身卡片：hapticConfirm + playModeSelect
            case .body: BodyPicker { IntroSfx.hapticConfirm(); IntroSfx.playModeSelect(); body2 = $0; go(.news) }
            case .news: WhatsNewView(button: T("Tiếp tục ›")) { IntroSfx.hapticTick(); go(.highlights) }.background(Color.black)
            case .highlights: Highlights { model.finishIntro(body: body2) }
            }
            // 原版的雪层盖在最上面，但不挡下面的按钮和红点；手指划过积雪时把雪扫开
            SnowLayer(snow: $snow, impactTick: snowImpact).allowsHitTesting(false)
        }
        .simultaneousGesture(DragGesture(minimumDistance: 0, coordinateSpace: .global).onChanged { v in
            guard step == .hold || step == .greet else { return }
            snow.sweep(x: Float(v.location.x), y: Float(v.location.y), dx: Float(v.velocity.width / 60), dy: Float(v.velocity.height / 60))
        })
        .transition(.opacity)
        .onAppear { IntroSfx.respectSilent = model.settings.respectSilent }
    }
    /// 震动由各步按原版自己发出，这里不再统一震一下。
    private func go(_ s: Step) { withAnimation(.easeInOut(duration: 0.32)) { step = s } }
}

/// 选择机身。
struct BodyPicker: View {
    var pick: (CameraBody) -> Void
    var body: some View {
        VStack(spacing: 20) {
            Text(T("Chọn chế độ")).font(.ui(size: 22, weight: .bold)).foregroundStyle(.white)
            HStack(spacing: 18) { card("CamXpan", "XPan 64:24", .xpan); card("CamX2d", "X2D 4:3", .x2d) }   // 原版选机身卡片用 cam_xpan / cam_x2d 机身照片
        }.padding(24)
    }
    private func card(_ img: String, _ t: String, _ b: CameraBody) -> some View {
        Button { pick(b) } label: {
            VStack(spacing: 10) { Image(img).resizable().scaledToFit().frame(width: 230, height: 150); Text(t).font(.ui(size: 15, weight: .bold)).foregroundStyle(.white) }
                .padding(12).background(RoundedRectangle(cornerRadius: 20).fill(Color(hex: 0x17171A))).overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(.white.opacity(0.14)))
        }.pressable(0.97)
    }
}

/// 功能导览：XPAN、X2D II、五种模式、AI 色彩、HDR 对比。
/// 翻页音效照原版 showSlide：每页一声 playSlideWhoosh(页码)，最后一页换成收尾和弦 playClosingChord。
struct FeatureTour: View {
    var done: () -> Void
    @State private var page = 0
    @State private var split = 0.5
    @State private var pastMid = true
    @State private var card = 0
    var body: some View {
        VStack(spacing: 16) {
            Group {
                switch page {
                case 0: shot("TourXpan", T("Panorama chuẩn tuyệt tác Hasselblad"), "XPAN · 65:24")
                case 1: HStack(spacing: 12) { Image("TourX2d1").resizable().scaledToFit(); Image("TourX2d2").resizable().scaledToFit() }.frame(maxHeight: 220).overlay(alignment: .bottom) { caption(T("经典 4:3 与 16:9 画幅 — 层次丰富，质感细腻"), "X2D II") }
                case 2: modes
                case 3: colors
                default: hdr
                }
            }.frame(maxWidth: 760, maxHeight: .infinity)
            HStack {
                if page > 0 { Button(T("Quay lại")) { show(page - 1) }.foregroundStyle(.white.opacity(0.7)) }
                Spacer()
                HStack(spacing: 6) { ForEach(0..<5) { Circle().fill($0 == page ? Theme.orange : .white.opacity(0.3)).frame(width: 6, height: 6) } }
                Spacer()
                // 原版 advanceSlide：hapticTick，然后翻页或结束
                Button(T("Tiếp tục ›")) { IntroSfx.hapticTick(); if page == 4 { done() } else { show(page + 1) } }.font(.ui(size: 15, weight: .semibold)).foregroundStyle(Theme.orange)
            }.frame(maxWidth: 760)
        }.padding(24).foregroundStyle(.white)
        .onAppear { IntroSfx.playSlideWhoosh(0) }
    }
    private func show(_ i: Int) {
        if i == 4 { IntroSfx.playClosingChord() } else { IntroSfx.playSlideWhoosh(i) }
        withAnimation { page = i }
    }
    private func tab(_ i: Int) {
        IntroSfx.hapticTick(); IntroSfx.playTabSwitch(i)
        withAnimation(.easeInOut(duration: 0.42)) { split = i == 1 ? 0 : 1 }; pastMid = split >= 0.5
    }
    private func shot(_ i: String, _ t: String, _ sub: String) -> some View { VStack(spacing: 12) { Image(i).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 10)); caption(t, sub) } }
    private func caption(_ t: String, _ s: String) -> some View { VStack(spacing: 3) { Text(s).font(.ui(size: 11, weight: .heavy)).tracking(2).foregroundStyle(Theme.orange); Text(t).font(.ui(size: 18, weight: .semibold)).multilineTextAlignment(.center) }.padding(10) }
    private var modes: some View {
        let l = [("FAST", T("Chụp nhanh"), T("Bấm là chụp tức thì, gần như không độ trễ để bắt trọn khoảnh khắc chuyển động.")), ("NORMAL", T("Chế độ thường"), T("Cân bằng tốc độ và chất lượng nhờ LUNA.4I, tối ưu ánh sáng và màu sắc hằng ngày.")), ("HQ", T("Chế độ HQ"), T("Ghép đa khung thông minh giúp khử nhiễu sạch và giữ chi tiết sắc nét hơn.")), ("HQ RAW", T("HQ RAW"), T("Xử lý từ dữ liệu thô cảm biến, bảo toàn dải tương phản rộng và chiều sâu màu tối đa.")), ("UP", T("Chế độ UP"), T("Tăng cường độ phân giải và chi tiết siêu mịn, rõ nét từng đường vân nhỏ."))]
        return VStack(spacing: 14) {
            Text(T("5 chế độ chụp cho mọi tình huống")).font(.ui(size: 20, weight: .bold))
            HStack(alignment: .top, spacing: 10) { ForEach(l, id: \.0) { m in VStack(alignment: .leading, spacing: 5) { Text(m.0).font(.ui(size: 11, weight: .heavy)).foregroundStyle(Theme.orange); Text(m.1).font(.ui(size: 14, weight: .bold)); Text(m.2).font(.ui(size: 11)).foregroundStyle(.secondary) }.padding(12).frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading).background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0x17171A))) } }
            Text(T("Trải nghiệm thêm nhiều tính năng nữa ở trong ứng dụng.")).font(.ui(size: 12)).foregroundStyle(.secondary)
        }
    }
    private var colors: some View {
        let l = [("TourCinema", "Hassle Cinema", T("Đậm đà, sâu lắng, chất điện ảnh bụi bặm")), ("TourReal", "Real Color", T("Màu sắc chân thực sát với mắt nhìn thực tế")), ("TourVibrant", "Vibrant", T("Rực rỡ hài hòa tùy biến theo môi trường"))]
        return VStack(spacing: 14) {
            Text(T("Xử lý hình ảnh cùng với các bộ lọc màu AI")).font(.ui(size: 20, weight: .bold))
            // 原版点按卡片把下一张翻到最上面：playCardSwipe(新顶上那张的序号) + hapticTick
            HStack(spacing: 12) { ForEach(l, id: \.0) { c in VStack(spacing: 6) { Image(c.0).resizable().scaledToFill().frame(height: 150).frame(maxWidth: .infinity).clipShape(RoundedRectangle(cornerRadius: 12)); Text(c.1).font(.ui(size: 14, weight: .bold)); Text(c.2).font(.ui(size: 11)).foregroundStyle(.secondary).multilineTextAlignment(.center) }
                .contentShape(Rectangle()).onTapGesture { card = (card + 1) % 3; IntroSfx.playCardSwipe(card); IntroSfx.hapticTick() } } }
        }
    }
    private var hdr: some View {
        VStack(spacing: 12) {
            Text(T("平衡强光区域，完整保留暗部细节")).font(.ui(size: 19, weight: .bold)).multilineTextAlignment(.center)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Image("TourHdrOn").resizable().scaledToFit()
                    Image("TourHdrOff").resizable().scaledToFit().mask(alignment: .leading) { Rectangle().frame(width: g.size.width * split) }
                    Rectangle().fill(.white).frame(width: 2).offset(x: g.size.width * split - 1)
                    // 原版两个标签：点按切换并 playTabSwitch(0 普通 / 1 HDR) + hapticTick
                    Text(T("普通照片")).font(.caption.bold()).padding(6).background(Capsule().fill(.black.opacity(0.6))).highPriorityGesture(TapGesture().onEnded { tab(0) }).padding(8).frame(maxHeight: .infinity, alignment: .top)
                    Text("AI HDR").font(.caption.bold()).padding(6).background(Capsule().fill(Theme.orange)).highPriorityGesture(TapGesture().onEnded { tab(1) }).padding(8).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }
                // 原版拖动分隔线越过中点时 hapticTick
                .contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 0).onChanged { split = clamp($0.location.x / g.size.width, 0, 1); let over = split >= 0.5; if over != pastMid { pastMid = over; IntroSfx.hapticTick() } })
            }.aspectRatio(16 / 9, contentMode: .fit)
            Text(T("点按或拖动图片进行对比")).font(.ui(size: 11)).foregroundStyle(.secondary)
        }
    }
}

/// “值得关注”：LUNA.FR 与光圈模拟，最后一页选图标。
struct Highlights: View {
    var done: () -> Void
    @State private var icons = false
    @State private var icon: String? = UIApplication.shared.alternateIconName
    var body: some View {
        VStack(spacing: 16) {
            if !icons {
                Text(T("Đáng chú ý")).font(.ui(size: 24, weight: .bold))
                Text(T("Hai điểm nhấn cốt lõi mới trên phiên bản 8.0 — xem trực tiếp cách hoạt động bên dưới.")).font(.ui(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                HStack(spacing: 14) {
                    // 原版两张卡片各放一段循环播放的介绍视频（res/raw/intro_luna_fr、intro_starburst）
                    card("intro_luna_fr", "LUNA.FR", "LUNA AI", 0xFF6E24, T("Trợ lý bố cục AI thời gian thực — nhận diện chủ thể, gợi ý góc chụp và cân bằng khung hình tự động."))
                    card("intro_starburst", T("Giả lập lá khẩu"), "60 FPS", 0xFF3B30, T("Hiệu ứng tia sao quang học 6–12 cánh theo khẩu độ f/1.8 – f/4, theo dõi mượt 60 FPS từ khung ngắm đến ảnh xuất."))
                }
                // 原版进入选图标页：hapticTick + playSlideWhoosh(4)
                Button { IntroSfx.hapticTick(); IntroSfx.playSlideWhoosh(4); withAnimation { icons = true } } label: { cta(T("Tiếp tục ›")) }.pressable(0.97)
            } else {
                Text(T("Biểu tượng ứng dụng")).font(.ui(size: 24, weight: .bold))
                Text(T("Vuốt ngang để chọn biểu tượng ứng dụng yêu thích cho mùa Giáng sinh.")).font(.ui(size: 12)).foregroundStyle(.secondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 16) { ForEach(IconPicker.names, id: \.self) { n in Button { icon = n; IntroSfx.hapticTick() } label: { Image((n ?? "AppIcon") + "Preview").resizable().frame(width: 92, height: 92).clipShape(RoundedRectangle(cornerRadius: 21)).overlay(RoundedRectangle(cornerRadius: 23).strokeBorder(icon == n ? Theme.orange : .clear, lineWidth: 3).padding(-4)) }.padding(4) } }.padding(.horizontal, 20)
                }
                let change = icon != UIApplication.shared.alternateIconName
                Text(change ? T("新图标会在你离开应用时自动更新 · 之后可在设置中更改。") : T("Có thể thay đổi lại bất cứ lúc nào trong phần Cài đặt.")).font(.ui(size: 11)).foregroundStyle(.secondary)
                HStack(spacing: 14) {
                    // 原版 backToHighlightsSlide：hapticTick + playSlideWhoosh(3)
                    Button(T("Quay lại")) { IntroSfx.hapticTick(); IntroSfx.playSlideWhoosh(3); withAnimation { icons = false } }.foregroundStyle(.white.opacity(0.7))
                    // 原版“开始拍摄”：hapticConfirm + playClosingChord
                    Button { IntroSfx.hapticConfirm(); IntroSfx.playClosingChord(); if change { UIApplication.shared.setAlternateIconName(icon) }; done() } label: { cta(change ? T("Đổi biểu tượng & Bắt đầu ›") : T("Bắt đầu chụp ›")) }.pressable(0.97)
                }
            }
        }.foregroundStyle(.white).padding(24).frame(maxWidth: 720)
    }
    private func cta(_ t: String) -> some View { Text(t).font(.ui(size: 15, weight: .semibold)).foregroundStyle(.white).padding(.horizontal, 28).frame(height: 44).background(Capsule().fill(Theme.orange)) }
    /// 原版 buildFeatureCard：卡片 14161C、圆角 20、描边 0x24FFFFFF；视频框 0B0C10、圆角 14；
    /// 名称 15 粗体，右侧小标签 9.5 粗体、字距 0.08、强调色；说明 11.2、A0A7B4、最多两行。
    private func card(_ video: String, _ t: String, _ tag: String, _ accent: UInt32, _ d: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack { Color(hex: 0x0B0C10); LoopingVideo(name: video, playing: !icons) }
                .frame(maxWidth: .infinity, minHeight: 90, maxHeight: .infinity).clipShape(RoundedRectangle(cornerRadius: 14)).padding(.bottom, 10)
            HStack(spacing: 8) {
                Text(t).font(.ui(size: 15, weight: .bold)).foregroundStyle(.white).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                Text(tag).font(.ui(size: 9.5, weight: .bold)).tracking(9.5 * 0.08).foregroundStyle(Color(hex: accent))
                    .padding(.horizontal, 8).padding(.vertical, 2.5)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0x24000000 | accent)).overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color(hex: 0x55000000 | accent), lineWidth: 1)))
            }.padding(.bottom, 4)
            Text(d).font(.ui(size: 11.2)).foregroundStyle(Color(hex: 0xA0A7B4)).lineLimit(2).lineSpacing(1.5)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color(hex: 0x14161C)).overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Color(hex: 0x24FFFFFF), lineWidth: 1)))
    }
}

/// 飘雪和积雪，随手机倾斜流动，手指划过可以扫开。
struct SnowLayer: View {
    @Environment(CameraModel.self) private var model
    @Binding var snow: Snowfall
    /// 每加 1，就在底部中央扬起一次雪（原版红点触底时的 snowOverlay.triggerImpactBurst(cx, h)）。
    var impactTick = 0
    @State private var last: Date?
    var body: some View {
        GeometryReader { g in
            TimelineView(.animation) { t in
                Canvas { c, size in
                    for f in snow.flakes {
                        let r = CGFloat(f.size)
                        if f.crystal >= 0 { c.drawLayer { l in
                            l.translateBy(x: CGFloat(f.x), y: CGFloat(f.y)); l.rotate(by: .degrees(Double(f.rotation)))
                            // 原版 NoelSnowOverlayView：三款六角晶体，主干 + 侧枝，中心圆点，外圈柔光
                            l.fill(Path(ellipseIn: CGRect(x: -r * 1.15, y: -r * 1.15, width: r * 2.3, height: r * 2.3)), with: .radialGradient(Gradient(colors: [.white.opacity(Double(f.alpha) * 0.55), .white.opacity(0)]), center: .zero, startRadius: 0, endRadius: r * 1.15))
                            var p = Path()
                            for k in 0..<6 {
                                let a = CGFloat(k) * .pi / 3
                                p.move(to: .zero); p.addLine(to: CGPoint(x: cos(a) * r, y: sin(a) * r))
                                let mid = r * 0.52, branch = r * (f.crystal == 1 ? 0.34 : 0.28)
                                let bx = cos(a) * mid, by = sin(a) * mid
                                for s: CGFloat in [-1, 1] {
                                    let ba = a + s * 0.98
                                    p.move(to: CGPoint(x: bx, y: by)); p.addLine(to: CGPoint(x: bx + cos(ba) * branch, y: by + sin(ba) * branch))
                                }
                                if f.crystal != 2 {
                                    let tip = r * 0.78, twig = r * 0.18
                                    let tx = cos(a) * tip, ty = sin(a) * tip
                                    for s: CGFloat in [-1, 1] {
                                        let ta = a + s * .pi / 3
                                        p.move(to: CGPoint(x: tx, y: ty)); p.addLine(to: CGPoint(x: tx + cos(ta) * twig, y: ty + sin(ta) * twig))
                                    }
                                }
                            }
                            l.stroke(p, with: .color(.white.opacity(Double(f.alpha))), style: StrokeStyle(lineWidth: max(1.1, r * (f.crystal == 0 ? 0.13 : 0.11)), lineCap: .round))
                            l.fill(Path(ellipseIn: CGRect(x: -r * 0.13, y: -r * 0.13, width: r * 0.26, height: r * 0.26)), with: .color(.white.opacity(Double(f.alpha))))
                        } }
                        else {
                            let glow = r * 1.8
                            c.fill(Path(ellipseIn: CGRect(x: CGFloat(f.x) - glow, y: CGFloat(f.y) - glow, width: glow * 2, height: glow * 2)), with: .radialGradient(Gradient(colors: [.white.opacity(Double(f.alpha) * 0.35), .clear]), center: CGPoint(x: CGFloat(f.x), y: CGFloat(f.y)), startRadius: 0, endRadius: glow))
                            c.fill(Path(ellipseIn: CGRect(x: CGFloat(f.x) - r, y: CGFloat(f.y) - r, width: 2 * r, height: 2 * r)), with: .color(.white.opacity(Double(f.alpha))))
                        }
                    }
                    for (h, a) in [(snow.back, 0.55), (snow.bank, 0.95)] {
                        var p = Path(); p.move(to: CGPoint(x: 0, y: size.height))
                        for i in h.indices { p.addLine(to: CGPoint(x: size.width * CGFloat(i) / CGFloat(h.count - 1), y: size.height - CGFloat(h[i]))) }
                        p.addLine(to: CGPoint(x: size.width, y: size.height)); p.closeSubpath(); c.fill(p, with: .color(.white.opacity(a)))
                    }
                }
                .onChange(of: t.date) { _, d in
                    let dt = last.map { Float(d.timeIntervalSince($0)) } ?? 1.0 / 60; last = d
                    snow.resize(width: Float(g.size.width), height: Float(g.size.height)); snow.step(dt, tilt: model.tilt / 35)
                }
            }
            .onChange(of: impactTick) { _, _ in snow.impact(x: Float(g.size.width / 2), y: Float(g.size.height)) }
        }.ignoresSafeArea()
    }
}
