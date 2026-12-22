import LunaCore
import SwiftUI

/// 取景框以及上面的所有叠加层，大小等于取景框。
struct FinderLayer: View {
    @Environment(CameraModel.self) private var model
    var radius: CGFloat = 0
    var body: some View {
        GeometryReader { g in
            let size = g.size
            ZStack {
                LensSwitch(count: model.lensFx, curtain: model.settings.transition == 1) { FinderView(renderer: model.finder) }
                if let d = model.doubleOverlay { Image(uiImage: d).resizable().scaledToFill().frame(width: size.width, height: size.height).clipped().opacity(0.42).allowsHitTesting(false) }
                if model.settings.grid { Grid3().allowsHitTesting(false) }
                if model.boot == .off { Level(roll: model.roll).allowsHitTesting(false) }
                if let p = model.focusMark { FocusBox(focusing: model.readout.isFocusing).position(x: p.x * size.width, y: p.y * size.height).allowsHitTesting(false) }
                ShutterFx(count: model.fx, curtain: model.settings.captureFx == 1).allowsHitTesting(false)
                if model.stack != nil || (model.mode.isHQ && model.isCapturing) || model.developing > 0 { CaptureFx().allowsHitTesting(false) }
                if model.mode == .pano { PanoOverlay() }
                if let g = model.guide { GuideOverlay(guide: g) }
                if let s = model.splash { ModeSplash(text: s).allowsHitTesting(false) }
                if model.showsLunaIdle && (model.isX2D || model.settings.classic) {
                    // X2D：右下角，距底 38、距右 14；XPAN 经典：上方居中，距顶 18
                    LunaIdlePill().frame(maxWidth: .infinity, maxHeight: .infinity, alignment: model.isX2D ? .bottomTrailing : .top)
                        .padding(model.isX2D ? EdgeInsets(top: 0, leading: 0, bottom: 38, trailing: 14) : EdgeInsets(top: 18, leading: 0, bottom: 0, trailing: 0))
                }
                if let n = model.mode.note, !model.isX2D, model.guide == nil { Text(n).font(.ui(size: 10, weight: .medium)).foregroundStyle(.white.opacity(0.75)).frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 8).allowsHitTesting(false) }
            }
            .contentShape(Rectangle())
            .onTapGesture { p in model.tapFocus(CGPoint(x: p.x / size.width, y: p.y / size.height)) }
            .gesture(MagnifyGesture().onChanged { v in model.setZoom(clamp(model.zoom * (1 + (v.magnification - 1) * 0.08), 1, 8)) })
        }
        .clipShape(RoundedRectangle(cornerRadius: radius))
    }
}

struct Grid3: View {
    var body: some View {
        GeometryReader { g in
            Path { p in for i in 1...2 { let x = g.size.width * CGFloat(i) / 3, y = g.size.height * CGFloat(i) / 3
                p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: g.size.height)); p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: g.size.width, y: y)) } }
                .stroke(.white.opacity(0.35), lineWidth: 0.7)
        }
    }
}

/// 水平仪：接近水平时变绿。
struct Level: View {
    var roll: Float
    var body: some View {
        let ok = abs(roll) < 1, w: CGFloat = 76
        ZStack {
            Rectangle().fill(.white.opacity(0.5)).frame(width: 14, height: 1.2).offset(x: -w / 2 - 12)
            Rectangle().fill(.white.opacity(0.5)).frame(width: 14, height: 1.2).offset(x: w / 2 + 12)
            Rectangle().fill(ok ? Theme.green : .white.opacity(0.9)).frame(width: w, height: 1.5).rotationEffect(.degrees(Double(ok ? 0 : roll)))
        }.opacity(abs(roll) > 30 ? 0 : 1).animation(.easeOut(duration: 0.12), value: roll)
    }
}

/// 原版 FocusBox：四个角的括号，对焦中白色，锁定后变黄，并带一次缩小动画。
struct FocusBox: View {
    var focusing: Bool
    @State private var shrink = false
    var body: some View {
        let color: Color = focusing ? .white : Color(hex: 0xFFD60A)
        Canvas { c, size in
            let side = min(size.width, size.height), half = side * 0.17 * 1.35, arm = half * 0.45
            let cx = size.width / 2, cy = size.height / 2
            var p = Path()
            func corner(_ x: CGFloat, _ y: CGFloat, _ sx: CGFloat, _ sy: CGFloat) {
                p.move(to: CGPoint(x: x + sx * arm, y: y)); p.addLine(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: x, y: y + sy * arm))
            }
            corner(cx - half, cy - half, 1, 1)
            corner(cx + half, cy - half, -1, 1)
            corner(cx - half, cy + half, 1, -1)
            corner(cx + half, cy + half, -1, -1)
            c.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: 1.6, lineCap: .square, lineJoin: .miter))
        }
        .frame(width: 72, height: 72)
        .scaleEffect(shrink ? 1 : 1.35).onAppear { withAnimation(.spring(duration: 0.25)) { shrink = true } }
    }
}

/// 快门动画：“冲洗胶片”（负片 → 灰 → 成像）或“快门帘”（黑屏一闪）。
struct ShutterFx: View {
    var count: Int, curtain: Bool
    @State private var t = 1.0
    var body: some View {
        Group { if curtain { Color.black.opacity(t < 1 ? 1 - t : 0) } else { Color.white.opacity(t < 1 ? 0.55 * (1 - t) : 0).blendMode(.difference) } }
            .onChange(of: count) { t = 0; withAnimation(.easeOut(duration: curtain ? 0.18 : 0.6)) { t = 1 } }
    }
}

/// 多帧拍摄、弱光、长曝光期间的状态。
struct CaptureFx: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { t in
            VStack(spacing: 6) {
                if let s = model.stack {
                    let e = t.date.timeIntervalSince(s.started)
                    Text(s.long ? String(format: "%.1fs", e) : String(format: "%.0f / %ds", min(e, s.total), Int(s.total))).font(.ui(size: 26, weight: .semibold).monospacedDigit())
                    Text(s.stopping ? T("Đang dừng…") : s.long ? T("Giữ điện thoại ổn định · bấm nút chụp để dừng") : model.motion.isSteady ? T("Máy đang vững · bấm nút chụp để dừng sớm") : T("Giữ chắc máy hoặc đặt lên chân máy · bấm nút chụp để dừng sớm")).font(.ui(size: 11))
                    if !s.long { ProgressView(value: min(1, e / s.total)).tint(Color(hex: 0xFFD36B)).frame(width: 160) }
                } else {
                    Text("LUNA 引擎").font(.ui(size: 15, weight: .semibold)); Text(T("Ghép các khung") + " · " + T("Khử nhiễu, giữ chi tiết")).font(.ui(size: 11))
                }
            }
            .foregroundStyle(.white).padding(.horizontal, 16).padding(.vertical, 10).background(RoundedRectangle(cornerRadius: 14).fill(.black.opacity(0.55)))
        }
    }
}

/// 切换模式时的大字提示（REAL DETAILS 等）。
struct ModeSplash: View {
    var text: String
    @State private var on = false
    var body: some View {
        Text(text).font(.ui(size: 30, weight: .black)).tracking(6).foregroundStyle(.white).shadow(color: .black.opacity(0.5), radius: 8)
            .opacity(on ? 1 : 0).scaleEffect(on ? 1 : 1.12).onAppear { withAnimation(.easeOut(duration: 0.35)) { on = true } }
    }
}

/// XPAN 全景：方向、进度条、俯仰偏差。
struct PanoOverlay: View {
    @Environment(CameraModel.self) private var model
    var body: some View {
        @Bindable var model = model
        let p = model.pano, right = p.wanted > 0
        VStack(spacing: 8) {
            switch p.phase {
            case .idle:
                Button { model.pano.wanted = -model.pano.wanted; Haptics.tick() } label: {
                    Image(systemName: right ? "arrow.right" : "arrow.left").font(.system(size: 22, weight: .bold)).foregroundStyle(.white).frame(width: 52, height: 52).background(Circle().fill(Theme.orange.opacity(0.9)))
                }.pressable()
                Text(T("Chạm mũi tên để đổi hướng")).font(.ui(size: 11)).foregroundStyle(.white.opacity(0.85))
            case .sweeping:
                Text(T(right ? "Tiếp tục lia sang phải ({0}/{1})" : "Tiếp tục lia sang trái ({0}/{1})", p.frames, CapturePlan.panoFrames)).font(.ui(size: 12, weight: .semibold)).foregroundStyle(.white)
                ZStack(alignment: right ? .leading : .trailing) { Capsule().fill(.white.opacity(0.2)); Capsule().fill(Theme.orange).frame(width: 220 * p.progress) }.frame(width: 220, height: 6)
                if abs(p.pitch) > 3 { Text(T("Giữ máy thẳng ngang")).font(.ui(size: 11)).foregroundStyle(Color(hex: 0xFFD36B)) }
            case .stitching(let n):
                ProgressView().tint(.white); Text(T("Đang ghép Panorama LUNA. 4I...") + " \(n)%").font(.ui(size: 12)).foregroundStyle(.white)
            }
        }.padding(12).background(RoundedRectangle(cornerRadius: 14).fill(.black.opacity(p.phase == .idle ? 0 : 0.45)))
    }
}

/// LUNA.FR 构图引导。
struct GuideOverlay: View {
    @Environment(CameraModel.self) private var model
    var guide: CameraModel.Guide
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack {
                switch guide.phase {
                case .scanning(let s): pill(Image(systemName: "viewfinder"), s).frame(maxHeight: .infinity, alignment: .top).padding(.top, 10)
                case .orient(let portrait):
                    VStack(spacing: 10) {
                        pill(Image(systemName: portrait ? "rectangle.portrait.rotate" : "rectangle.landscape.rotate"), T(portrait ? "Xoay dọc máy để chụp đẹp hơn" : "Xoay ngang máy để chụp rộng hơn"))
                        Button { model.startGuide(skipOrientation: true) } label: { Text(T(portrait ? "Chụp ảnh, tôi muốn chụp ảnh ngang" : "Chụp ảnh, tôi muốn chụp ảnh dọc")).font(.ui(size: 11, weight: .semibold)).foregroundStyle(.white).padding(.horizontal, 12).frame(height: 28).background(Capsule().fill(Theme.orange)) }
                    }
                case .optimal:
                    VStack(spacing: 6) { Image(systemName: "checkmark.circle.fill").font(.system(size: 34)).foregroundStyle(Theme.green); Text(T("Bố cục hiện tại đã chuẩn")).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white); if let a = guide.advice { Text(a.caption).font(.system(size: 11)).foregroundStyle(.white.opacity(0.8)) } }
                case .guiding, .locked:
                    let cx = w / 2 + CGFloat(guide.dx) * w * 0.42, cy = h / 2 + CGFloat(guide.dy) * h * 0.42
                    Circle().strokeBorder(.white.opacity(0.8), lineWidth: 1.5).frame(width: 34, height: 34)
                    Circle().fill(guide.phase == .locked ? Theme.green : Theme.orange).frame(width: 16, height: 16).position(x: cx, y: cy)
                    VStack(spacing: 6) {
                        pill(Image(systemName: "arrow.up.and.down.and.arrow.left.and.right"), guide.phase == .locked ? (guide.advice?.caption ?? "") : T("Di chuyển điện thoại đến vị trí đề xuất"))
                        if !guide.poseText.isEmpty { HStack(spacing: 6) { Text(guide.poseIcon).foregroundStyle(guide.poseOK ? Theme.green : Theme.orange); Text(guide.poseText) }.font(.ui(size: 11, weight: .medium)).foregroundStyle(.white).padding(.horizontal, 10).frame(height: 26).background(Capsule().fill(.black.opacity(0.6))) }
                    }.frame(maxHeight: .infinity, alignment: .top).padding(.top, 10)
                    Text(guide.zoomText).font(.ui(size: 12, weight: .bold)).foregroundStyle(Theme.orange).padding(6).background(Capsule().fill(.black.opacity(0.6))).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading).padding(10)
                }
                HStack(spacing: 8) {
                    if let f = guide.advice?.filter, !f.isEmpty, guide.phase == .locked || guide.phase == .optimal {
                        Button { model.applyGuideFilter() } label: { Text((guide.filterApplied ? "✓ " : "") + f).font(.ui(size: 11, weight: .semibold)).foregroundStyle(.white).padding(.horizontal, 10).frame(height: 28).background(Capsule().fill(guide.filterApplied ? Theme.orange : .black.opacity(0.6))) }
                    }
                    if guide.phase == .locked || guide.phase == .optimal { Button { model.reframe() } label: { Label(T("Tái cấu trúc"), systemImage: "arrow.triangle.2.circlepath").font(.ui(size: 11, weight: .semibold)).padding(.horizontal, 10).frame(height: 28).background(Capsule().fill(.black.opacity(0.6))).foregroundStyle(.white) } }
                    Button { model.stopGuide() } label: { Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).frame(width: 28, height: 28).background(Circle().fill(.black.opacity(0.6))).foregroundStyle(.white) }
                }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(10)
            }
        }
    }
    func pill(_ i: Image, _ t: String) -> some View { HStack(spacing: 6) { i; Text(t) }.font(.ui(size: 12, weight: .medium)).foregroundStyle(.white).padding(.horizontal, 12).frame(height: 30).background(Capsule().fill(.black.opacity(0.6))) }
}

/// 换镜头的转场：变焦模糊或快门帘，与参考项目设置里的两种效果对应。
struct LensSwitch<C: View>: View {
    var count: Int, curtain: Bool
    @ViewBuilder var content: () -> C
    @State private var t = 1.0
    var body: some View {
        content()
            .blur(radius: curtain ? 0 : 16 * (1 - t)).scaleEffect(curtain ? 1 : 1 + 0.08 * (1 - t))
            .overlay { if curtain { GeometryReader { g in VStack(spacing: 0) { Color.black.frame(height: g.size.height / 2 * (1 - t)); Spacer(minLength: 0); Color.black.frame(height: g.size.height / 2 * (1 - t)) } } } }
            .onChange(of: count) { t = 0; withAnimation(.easeOut(duration: 0.45)) { t = 1 } }
    }
}
