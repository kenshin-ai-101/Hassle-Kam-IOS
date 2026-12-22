import SwiftUI

// 首次启动的前两步，逐段移植参考项目 LaunchIntroNoelView：
// HoldStartButtonView（长按启动的红色按钮）和 IntroCanvasView（Yume. 标志 → 字母吸进红点 → 拖动红点 → 甩下去荡开波纹 → 漂浮样片 → 问候）。
// 数值、颜色、时间点都照原版；原版的 dp 在这里就是 pt。

// MARK: - 绘图小工具（对应 Android 的 RadialGradient / LinearGradient / Color.argb）

private func argb(_ a: Int, _ rgb: UInt32) -> Color {
    Color(.sRGB, red: Double(rgb >> 16 & 255) / 255, green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255, opacity: Double(min(255, max(0, a))) / 255)
}
/// Kotlin 的 `(v).toInt().coerceIn(0, 255)`。
private func a8(_ v: CGFloat) -> Int { v.isFinite ? min(255, max(0, Int(v))) : 0 }
private func ss(_ e0: CGFloat, _ e1: CGFloat, _ x: CGFloat) -> CGFloat { let t = min(max((x - e0) / (e1 - e0), 0), 1); return t * t * (3 - 2 * t) }
private func grad(_ c: [Color], _ s: [CGFloat]) -> Gradient { Gradient(stops: zip(c, s).map { Gradient.Stop(color: $0, location: $1) }) }
private func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)) }

private extension GraphicsContext {
    /// 用径向渐变填满 rect。scale/pivot 对应原版 shaderMatrix.setScale(sx, sy, px, py)。
    func radialRect(_ rect: CGRect, center: CGPoint, radius: CGFloat, _ g: Gradient, scale: CGSize = CGSize(width: 1, height: 1), pivot: CGPoint? = nil) {
        var l = self
        l.clip(to: Path(rect))
        let p = pivot ?? center
        l.translateBy(x: p.x, y: p.y); l.scaleBy(x: scale.width, y: scale.height); l.translateBy(x: -p.x, y: -p.y)
        let local = CGRect(x: (rect.minX - p.x) / scale.width + p.x, y: (rect.minY - p.y) / scale.height + p.y, width: rect.width / scale.width, height: rect.height / scale.height)
        l.fill(Path(local), with: .radialGradient(g, center: center, startRadius: 0, endRadius: max(1, radius)))
    }
    func radialCircle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, center: CGPoint? = nil, radius: CGFloat? = nil, _ g: Gradient) {
        fill(circle(x, y, r), with: .radialGradient(g, center: center ?? CGPoint(x: x, y: y), startRadius: 0, endRadius: max(1, radius ?? r)))
    }
}

// MARK: - 长按启动

/// 原版 HoldStartButtonView：120×120，按住 650 毫秒启动；松手后进度每帧退 0.06。
struct HoldStartButton: View {
    var completed: () -> Void
    @State private var holdStart: Date?
    @State private var done = false
    @State private var pressed = false
    private final class Box { var progress: CGFloat = 0; var lastFrame = Date() }
    @State private var box = Box()
    @State private var breathStart = Date()
    private let holdMs: Double = 650

    var body: some View {
        TimelineView(.animation(paused: done)) { t in
            Canvas { c, size in
                let w = size.width, h = size.height, cx = w / 2, cy = h / 2, now = t.date
                if let s = holdStart, !done {
                    box.progress = min(1, max(0, now.timeIntervalSince(s) * 1000 / holdMs))
                    if box.progress >= 1 { Task { @MainActor in finish() } }
                } else if !done, box.progress > 0 {
                    // 原版每帧退 0.06（按 60 帧计）
                    let frames = max(1, now.timeIntervalSince(box.lastFrame) * 60)
                    box.progress = max(0, box.progress - 0.06 * frames)
                }
                box.lastFrame = now
                let progress = box.progress
                let breath = 0.5 + 0.5 * sin(now.timeIntervalSince(breathStart) * 1000 / 700)
                let btnR = min(w, h) * 0.30

                // 按钮背后呼吸的红色光晕
                let auraR = btnR * (1.55 + 0.16 * breath + 0.25 * progress)
                let auraA = min(220, max(0, 68 + Int(38 * breath) + Int(60 * progress)))
                c.radialCircle(cx, cy, auraR, grad([argb(auraA, 0xFF362E), argb(auraA / 3, 0xE82828), argb(0, 0xE82828)], [0, 0.5, 1]))

                // 底圈
                let ringR = btnR + 9
                c.stroke(circle(cx, cy, ringR), with: .color(argb(0x33, 0xFFFFFF)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                // 进度圈
                if progress > 0.005 {
                    var p = Path(); p.addArc(center: CGPoint(x: cx, y: cy), radius: ringR, startAngle: .degrees(-90), endAngle: .degrees(-90.0 + 360.0 * Double(progress)), clockwise: false)
                    c.stroke(p, with: .color(argb(255, 0xFF4638)), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
                }
                // 立体红色按钮
                c.radialCircle(cx, cy, btnR, center: CGPoint(x: cx - btnR * 0.28, y: cy - btnR * 0.28), radius: btnR * 1.38,
                               grad([argb(255, 0xFF6455), argb(255, 0xE82828), argb(255, 0xA41212)], [0, 0.54, 1]))
                c.stroke(circle(cx, cy, btnR - 4), with: .color(argb(0x45, 0xFFFFFF)), lineWidth: 1.2)
            }
        }
        .frame(width: 120, height: 120)
        .scaleEffect(pressed ? 0.91 : 1)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { _ in
                guard !done, holdStart == nil else { return }
                // 原版 ACTION_DOWN：从当前进度继续计时，playHoldPress + 轻震，缩到 0.91
                holdStart = Date().addingTimeInterval(-Double(box.progress) * holdMs / 1000)
                IntroSfx.playHoldPress(); IntroSfx.hapticHoldStart()
                withAnimation(.easeOut(duration: 0.11)) { pressed = true }
            }
            .onEnded { _ in
                guard !done else { return }
                holdStart = nil; box.lastFrame = Date()
                withAnimation(.spring(response: 0.18, dampingFraction: 0.6)) { pressed = false }
            })
    }
    private func finish() {
        guard !done else { return }
        done = true; holdStart = nil
        completed()
    }
}

/// 原版长按页：黑底，中间按钮，下面一行提示（14，sans-serif-medium，B8B8C2，字距 0.04）。
/// 按满后 playHoldComplete + 确认震动，整页 260 毫秒淡出并缩到 0.92，然后开始舞台时间线。
struct HoldToStart: View {
    var done: () -> Void
    @State private var leaving = false
    var body: some View {
        ZStack {
            Color.black
            VStack(spacing: 0) {
                HoldStartButton {
                    IntroSfx.playHoldComplete(); IntroSfx.hapticHoldDone()
                    withAnimation(.timingCurve(0.15, 0.85, 0.35, 1, duration: 0.26)) { leaving = true }
                    Task { try? await Task.sleep(for: .milliseconds(260)); done() }
                }
                Text(T("长按以启动")).font(.ui(size: 14, weight: .medium)).tracking(14 * 0.04).foregroundStyle(Color(hex: 0xB8B8C2)).padding(.top, 10)
            }
        }
        .opacity(leaving ? 0 : 1).scaleEffect(leaving ? 0.92 : 1)
        .ignoresSafeArea()
    }
}

// MARK: - Yume. 舞台

private struct FloatingPhoto {
    var bmpIdx: Int
    var x: CGFloat = 0, y: CGFloat = 0, baseY: CGFloat = 0, bobAmp: CGFloat = 0, bobFreq: CGFloat = 1, phase: CGFloat = 0
    var vx: CGFloat = 0, vy: CGFloat = 0, w: CGFloat = 0, h: CGFloat = 0, rot: CGFloat = 0, rotVel: CGFloat = 0, lifeAlpha: CGFloat = 0
}

/// 原版 IntroCanvasView 的全部状态。画面每帧由 Canvas 读写，和原版 onDraw 一样。
private final class StageState {
    static let photoCount = 16
    let yumeCuts: [CGFloat] = [0, 0.3236, 0.4819, 0.8056, 1]
    let glowPadFx: [CGFloat] = [0.4828, 0.9825, 0.4828, 0.8000]
    let glowPadFy: CGFloat = 0.3182

    var start: TimeInterval = 0, lastFrame: TimeInterval = 0
    var sfxLogo = false, sfxSuck = false, waveImpact = false, snowBurst = false, greeting = false
    var phase = 0, interactiveStart: TimeInterval = 0, launchStart: TimeInterval = 0
    var dotPosInit = false, dragX: CGFloat = 0, dragY: CGFloat = 0, dragOffX: CGFloat = 0, dragOffY: CGFloat = 0
    var dragging = false, wasInZone = false, edgeGlow: CGFloat = 0, hintAlpha: CGFloat = 0, curDotR: CGFloat = 0
    var launchX0: CGFloat = 0, launchY0: CGFloat = 0, launchR0: CGFloat = 0
    var prevDragX: CGFloat = 0, tilt: CGFloat = 0
    var floaters: [FloatingPhoto] = [], floatersInit = false, maskSize = CGSize.zero, nextBmp = 0
    var size = CGSize.zero

    init() { start = Self.now(); lastFrame = start }
    static func now() -> TimeInterval { Date.timeIntervalSinceReferenceDate }

    func inZone(_ x: CGFloat, _ y: CGFloat) -> Bool {
        let w = size.width, h = size.height
        guard w > 0, h > 0 else { return false }
        return abs(x - w * 0.5) <= w * 0.25 && y >= h * 0.74
    }

    func initFloaters(_ w: CGFloat, _ h: CGFloat) {
        floaters.removeAll()
        let count = min(8, Self.photoCount)
        nextBmp = count % Self.photoCount
        for i in 0..<count { var fp = FloatingPhoto(bmpIdx: i); spawn(&fp, w, h, initial: true, slot: i); floaters.append(fp) }
        floatersInit = true
    }

    func spawn(_ fp: inout FloatingPhoto, _ w: CGFloat, _ h: CGFloat, initial: Bool, slot: Int = 0) {
        func rnd() -> CGFloat { CGFloat.random(in: 0..<1) }
        let shortSide = min(w, h)
        let base = shortSide * (0.27 + rnd() * 0.08)
        fp.w = base * 1.18; fp.h = base * 0.96
        fp.rot = (rnd() - 0.5) * 12; fp.rotVel = (rnd() - 0.5) * 3.8; fp.lifeAlpha = 0
        // 4 条横向漂移的轨道：上面两条，下面两条，绕开中间
        let lane = initial ? slot % 4 : Int.random(in: 0..<4)
        let laneY: CGFloat
        switch lane {
        case 0: laneY = 0.13 + rnd() * 0.05
        case 1: laneY = 0.24 + rnd() * 0.04
        case 2: laneY = 0.76 + rnd() * 0.04
        default: laneY = 0.87 + rnd() * 0.05
        }
        fp.baseY = h * laneY
        fp.bobAmp = 7 + rnd() * 9; fp.bobFreq = 0.80 + rnd() * 0.65; fp.phase = rnd() * 2 * .pi
        let dir: CGFloat = lane % 2 == 0 ? 1 : -1
        fp.vx = dir * (46 + rnd() * 36); fp.vy = (rnd() - 0.5) * 5
        if initial { fp.x = w * (0.16 + CGFloat(slot / 4) * 0.64 + (rnd() - 0.5) * 0.16) }
        else { fp.x = dir > 0 ? -fp.w * 0.30 : w + fp.w * 0.30 }
        fp.y = fp.baseY + sin(fp.phase) * fp.bobAmp
    }
}

/// 原版 IntroCanvasView。时间线：0.06 秒标志和声，1.22 秒字母吸入，1.95 秒起红点可拖；
/// 拖到底部中央松手后红点飞起再落下（0.70 秒撞击声、震动、扬雪），波纹荡开，1.18 秒起样片漂过，1.65 秒出现问候。
struct YumeStage: View {
    var impact: () -> Void
    var done: () -> Void
    @State private var st = StageState()
    @State private var greetIn = false
    @State private var greetDot = false
    @State private var greetSettled = false
    @State private var hintPulse = false

    var body: some View {
        ZStack {
            TimelineView(.animation) { t in
                Canvas { c, size in draw(&c, size, t.date.timeIntervalSinceReferenceDate) }
            }
            .gesture(drag)
            greetingUI
        }
        .ignoresSafeArea()
    }

    // MARK: 拖动红点（原版 onTouchEvent，只在第 1 段生效）

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { v in
                guard st.phase == 1 else { return }
                let w = st.size.width, h = st.size.height, interactiveR = min(w, h) * 0.056
                if !st.dragging {
                    // 原版 ACTION_DOWN：离红点 grabR 以内才抓得住
                    guard v.translation == .zero || hypot(v.translation.width, v.translation.height) < 1 else { return }
                    let grabR = max(interactiveR * 2.9, 58)
                    guard hypot(v.startLocation.x - st.dragX, v.startLocation.y - st.dragY) <= grabR else { return }
                    st.dragging = true; st.dragOffX = st.dragX - v.startLocation.x; st.dragOffY = st.dragY - v.startLocation.y
                    IntroSfx.hapticTick()
                }
                let margin = max(interactiveR * 0.85, 14)
                st.dragX = min(max(v.location.x + st.dragOffX, margin), w - margin)
                st.dragY = min(max(v.location.y + st.dragOffY, margin), h - margin * 0.65)
                let z = st.inZone(st.dragX, st.dragY)
                if z && !st.wasInZone { IntroSfx.hapticTick() }
                st.wasInZone = z
            }
            .onEnded { _ in
                guard st.dragging else { return }
                st.dragging = false
                let z = st.inZone(st.dragX, st.dragY)
                st.wasInZone = false
                if z {
                    // 在底部中央的光里松手：红点飞起再落下
                    st.phase = 2; st.launchStart = StageState.now()
                    st.launchX0 = st.dragX; st.launchY0 = st.dragY
                    st.launchR0 = st.curDotR > 1 ? st.curDotR : min(st.size.width, st.size.height) * 0.056
                    IntroSfx.hapticTick()
                }
            }
    }

    // MARK: 问候（原版 triggerGreetingAndLanguageUi）

    private var greetingUI: some View {
        ZStack {
            (Text(T("你好，摄影师")) + Text("。").foregroundColor(argb(greetDot ? 255 : 0, 0xE82828)))
                .font(.ui(size: 26, weight: .bold)).foregroundStyle(.white).multilineTextAlignment(.center).lineSpacing(4).lineLimit(2)
                .shadow(color: Color(hex: 0xE0000000), radius: 7, x: 0, y: 2)
                .opacity(greetIn ? 1 : 0).offset(y: greetSettled ? 0 : greetIn ? 14 : 24)
            // 原版“用手指滑动清除积雪”提示，出现后 0.78 秒一次来回闪
            let v: CGFloat = hintPulse ? 1 : 0
            Text("❄  " + T("Dùng tay để xóa tuyết")).font(.ui(size: 12.5, weight: .bold)).tracking(12.5 * 0.03).foregroundStyle(.white)
                .shadow(color: argb(160 + Int(95 * v), 0x7CE8FF), radius: (5 + 10 * v) / 2)
                .padding(.horizontal, 16).padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 18).fill(argb(168 + Int(54 * v), 0x101A2C))
                    .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(argb(135 + Int(120 * v), v > 0.5 ? 0xB8F4FF : 0x74DCFF), lineWidth: 1.2 + 0.7 * v)))
                .scaleEffect(greetSettled ? 0.985 + 0.05 * v : 1).opacity(greetSettled ? 0.46 + 0.54 * v : 0).offset(y: greetSettled ? 0 : 10)
                .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 56).allowsHitTesting(false)
            Button { IntroSfx.hapticTick(); IntroSfx.hapticConfirm(); done() } label: {
                Text(T("Xong")).font(.ui(size: 15, weight: .bold)).foregroundStyle(.white).shadow(color: Color(hex: 0x784A0000), radius: 2.5, x: 0, y: 1.2)
                    .padding(.horizontal, 26).padding(.vertical, 12).background(NoelRedButtonBackground(radius: 24))
            }
            .pressable(0.96)
            .scaleEffect(greetSettled ? 1 : 0.88).opacity(greetSettled ? 1 : 0).allowsHitTesting(greetSettled)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(.trailing, 32).padding(.bottom, 22)
        }
        .padding(.horizontal, 24).padding(.vertical, 14)
    }

    @MainActor private func triggerGreeting() {
        withAnimation(.timingCurve(0.1, 0.7, 0.2, 1, duration: 0.52)) { greetIn = true }
        withAnimation(.easeOut(duration: 0.5).delay(0.34)) { greetDot = true }
        Task {
            try? await Task.sleep(for: .milliseconds(1120))
            withAnimation(.timingCurve(0.08, 0.75, 0.2, 1, duration: 0.46)) { greetSettled = true }
            try? await Task.sleep(for: .milliseconds(460))
            withAnimation(.timingCurve(0.15, 0.7, 0.3, 1, duration: 0.78).repeatForever(autoreverses: true)) { hintPulse = true }
        }
    }

    // MARK: 每帧绘制（原版 onDraw）

    private func draw(_ c: inout GraphicsContext, _ size: CGSize, _ now: TimeInterval) {
        let w = size.width, h = size.height
        guard w > 0, h > 0 else { return }
        st.size = size
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))
        let dt = CGFloat(min(max(now - st.lastFrame, 0.001), 0.05))
        st.lastFrame = now
        let t = CGFloat(now - st.start)
        let cx = w * 0.5, cy = h * 0.5, shortSide = min(w, h)

        // 手写 “Yume.” 字标，红点位置照原版
        let wm = c.resolve(Image("YumeWordmark").renderingMode(.template))
        let ratio = wm.size.height > 0 ? wm.size.width / wm.size.height : 2.04
        let wordH = shortSide * 0.215, wordW = wordH * ratio
        let dotR0 = max(wordH * 0.046, 4.2)
        let dotOffX = wordW * 0.0572
        let fullW = wordW + dotOffX + dotR0
        let wordLeft = cx - fullW * 0.5, wordTop = cy - wordH * 0.5
        let dotX0 = wordLeft + wordW + dotOffX, dotY0 = wordTop + wordH * 0.6474
        let interactiveR = shortSide * 0.056

        if t >= 0.06 && !st.sfxLogo { st.sfxLogo = true; Task { @MainActor in IntroSfx.playLogoBloom() } }
        if t >= 1.22 && !st.sfxSuck { st.sfxSuck = true; Task { @MainActor in IntroSfx.playLetterSuck() } }
        if st.phase == 0 && t >= 1.95 {
            st.phase = 1; st.interactiveStart = now; st.dragX = dotX0; st.dragY = dotY0; st.dotPosInit = true
        }

        // 第 0 段（0–1.95 秒）：字标淡入 → 变红发光 → 逐个字母吸进红点
        if st.phase == 0 {
            let fadeIn = ss(0.05, 0.78, t)
            let logoScale = 0.94 + 0.06 * fadeIn
            let redMix = ss(0.85, 1.24, t)
            let glowFadeOut = 1 - ss(1.24, 1.84, t)
            let ambientRed = redMix * glowFadeOut * fadeIn
            if ambientRed > 0.01 {
                let auraR = max(wordW * 1.18, wordH * 1.95) * (0.86 + 0.24 * redMix)
                c.radialRect(CGRect(x: 0, y: 0, width: w, height: h), center: CGPoint(x: cx, y: cy), radius: auraR,
                             grad([argb(a8(ambientRed * 112), 0xFF1C1C), argb(a8(ambientRed * 58), 0xE01010), argb(a8(ambientRed * 20), 0xA50808), argb(0, 0)], [0, 0.34, 0.68, 1]),
                             scale: CGSize(width: 1.32, height: 0.78))
            }
            let col = blend(0xFFFFFF, 0xFF2B2B, redMix)
            let wordCy = wordTop + wordH * 0.5
            let padX = wordW * 0.1778, padY = wordH * 0.3636
            if t < 1.22 {
                var l = c
                l.translateBy(x: cx, y: wordCy); l.scaleBy(x: logoScale, y: logoScale); l.translateBy(x: -cx, y: -wordCy)
                if redMix > 0.01 {
                    var gw = l.resolve(Image("YumeWordmarkGlow").renderingMode(.template))
                    gw.shading = .color(argb(255, 0xFF1E1E))
                    var g1 = l; g1.opacity = Double(a8(fadeIn * redMix * 235)) / 255
                    g1.draw(gw, in: CGRect(x: wordLeft - padX, y: wordTop - padY, width: wordW + 2 * padX, height: wordH + 2 * padY))
                    gw.shading = .color(argb(255, 0xFF6B5E))
                    var g2 = l; g2.opacity = Double(a8(fadeIn * redMix * 125)) / 255
                    let tx = padX * 0.88, ty = padY * 0.88
                    g2.draw(gw, in: CGRect(x: wordLeft - tx, y: wordTop - ty, width: wordW + 2 * tx, height: wordH + 2 * ty))
                }
                var m = wm; m.shading = .color(col)
                var lw = l; lw.opacity = Double(a8(fadeIn * 255)) / 255
                lw.draw(m, in: CGRect(x: wordLeft, y: wordTop, width: wordW, height: wordH))
            } else {
                // 1.22–1.95 秒：e → m → u → Y 依次被吸进红点，每个字母带着自己的红光
                for i in 0..<4 {
                    let f0 = st.yumeCuts[i], f1 = st.yumeCuts[i + 1]
                    let segLeft = wordLeft + wordW * f0, segW = wordW * (f1 - f0)
                    let lx0 = segLeft + segW * 0.5
                    let s0 = 1.22 + CGFloat(3 - i) * 0.085, s1 = s0 + 0.42
                    let sp = ss(s0, s1, t), pull = sp * sp
                    let a = fadeIn * (1 - ss(0.68, 1.0, sp))
                    guard a > 0.01 else { continue }
                    let px = lx0 + (dotX0 - lx0) * pull, py = wordCy + (dotY0 - wordCy) * pull
                    let sc = logoScale * (1 - 0.92 * pull)
                    var l = c
                    l.translateBy(x: px, y: py); l.scaleBy(x: sc, y: sc)
                    if redMix > 0.01 {
                        var lg = l.resolve(Image("YumeGlow\(i)").renderingMode(.template)); lg.shading = .color(argb(255, 0xFF2020))
                        let gHalfW = segW * (0.5 + st.glowPadFx[i]), gHalfH = wordH * (0.5 + st.glowPadFy)
                        var lgc = l; lgc.opacity = Double(a8(a * redMix * 225)) / 255
                        lgc.draw(lg, in: CGRect(x: -gHalfW, y: -gHalfH, width: 2 * gHalfW, height: 2 * gHalfH))
                    }
                    var seg = l
                    seg.clip(to: Path(CGRect(x: -segW * 0.5, y: -wordH * 0.5, width: segW, height: wordH)))
                    seg.opacity = Double(a8(a * 255)) / 255
                    var m = wm; m.shading = .color(col)
                    seg.draw(m, in: CGRect(x: -segW * 0.5 - wordW * f0, y: -wordH * 0.5, width: wordW, height: wordH))
                }
            }
            let absorbPulse = sin(ss(1.22, 1.88, t) * .pi)
            let rNow = dotR0 * (1 + 0.38 * absorbPulse)
            let glowNow = max(redMix * 0.55, ss(1.55, 1.95, t))
            glowingDot(c, dotX0, dotY0, rNow, fadeIn, glowNow)
        }

        // 第 1 段：红点滑到中央、变大，可以自由拖动
        if st.phase == 1 {
            let itSec = CGFloat(now - st.interactiveStart)
            let settle = ss(0, 0.48, itSec)
            if !st.dotPosInit { st.dragX = dotX0; st.dragY = dotY0; st.dotPosInit = true }
            if !st.dragging {
                if itSec < 0.48 { st.dragX = dotX0 + (cx - dotX0) * settle; st.dragY = dotY0 + (cy - dotY0) * settle }
                else { let f = min(1, dt * 8.5); st.dragX += (cx - st.dragX) * f; st.dragY += (cy - st.dragY) * f }
            }
            let proxX = 1 - ss(w * 0.16, w * 0.28, abs(st.dragX - cx))
            let proxY = ss(h * 0.58, h * 0.84, st.dragY)
            let targetGlow = st.dragging ? min(max(proxX * proxY, 0), 1) : 0
            st.edgeGlow += (targetGlow - st.edgeGlow) * min(1, dt * 12)
            let targetHint: CGFloat = (st.dragging || itSec < 0.34) ? 0 : 1
            st.hintAlpha += (targetHint - st.hintAlpha) * min(1, dt * 6.5)
            if st.edgeGlow > 0.01 { bottomEdgeGlow(c, cx, h, w, h, st.edgeGlow, itSec) }
            if st.hintAlpha > 0.01 { dragAffordance(c, st.dragX, st.dragY, interactiveR, st.hintAlpha * settle, itSec) }

            let breath = sin(itSec * 3.1)
            let zone = st.dragging && st.inZone(st.dragX, st.dragY)
            let zoneBoost: CGFloat = zone ? 1.12 + 0.04 * sin(itSec * 12) : st.dragging ? 1.07 : 1 + 0.035 * breath
            st.curDotR = (dotR0 + (interactiveR - dotR0) * settle) * zoneBoost
            let glowStr: CGFloat = zone ? 1.42 : st.dragging ? 1.22 : 1.02 + 0.16 * breath
            let velX = dt > 0.001 ? (st.dragX - st.prevDragX) / dt : 0
            st.prevDragX = st.dragX
            let targetTilt = min(max(velX / 900, -1), 1) * 20
            st.tilt += (targetTilt - st.tilt) * min(1, dt * 11)

            // 红点转一圈，变成发光的立体圣诞球
            let spinStart: CGFloat = 0.50, spinDur: CGFloat = 0.44
            let spinU = min(max((itSec - spinStart) / spinDur, 0), 1)
            if itSec < spinStart {
                glowingDot(c, st.dragX, st.dragY, st.curDotR, 1, glowStr)
            } else if spinU < 1 {
                let ease = 1 - pow(1 - spinU, 2.2)
                let sx = max(abs(cos(ease * .pi * 2)), 0.10)
                let pop = 1 + 0.14 * sin(ease * .pi)
                let flash = min(max(1 - abs(spinU - 0.5) * 4.2, 0), 1)
                if flash > 0.01 {
                    let fr = st.curDotR * (2.1 + 2.2 * spinU), fa = a8(flash * 215)
                    c.radialCircle(st.dragX, st.dragY, fr, grad([argb(fa, 0xFFE680), argb(fa * 2 / 3, 0xFF7B1A), argb(0, 0xE82828)], [0, 0.45, 1]))
                }
                var l = c
                l.translateBy(x: st.dragX, y: st.dragY); l.rotate(by: .degrees(Double(sin(ease * .pi * 2) * 14))); l.scaleBy(x: sx * pop, y: pop)
                if spinU < 0.5 { glowingDot(l, 0, 0, st.curDotR, 1, glowStr * 1.15) } else { ornament(l, 0, 0, st.curDotR, 1, glowStr * 1.15, itSec) }
            } else {
                var l = c
                l.translateBy(x: st.dragX, y: st.dragY); l.rotate(by: .degrees(Double(st.tilt + sin(itSec * 2.1) * 2.5)))
                ornament(l, 0, 0, st.curDotR, 1, glowStr, itSec)
            }
        }

        // 第 2 段：在底部中央松手后，飞到上方、停一下、落下荡开波纹，再出现问候
        if st.phase == 2 {
            let lt = CGFloat(now - st.launchStart)
            if lt >= 1.18 { drawGallery(&c, w, h, cx, cy, dt, lt) }

            let apexY = h * 0.18
            if lt < 0.76 {
                var dotX: CGFloat, dotY: CGFloat, dotR: CGFloat, dotA: CGFloat = 1
                if lt < 0.34 {
                    let u = min(max(lt / 0.34, 0), 1), e = 1 - pow(1 - u, 3)
                    dotX = st.launchX0 + (cx - st.launchX0) * e; dotY = st.launchY0 + (apexY - st.launchY0) * e
                    dotR = st.launchR0 * (1 - 0.18 * e)
                    for k in 1...3 {
                        let tu = max(u - CGFloat(k) * 0.065, 0), te = 1 - pow(1 - tu, 3)
                        glowingDot(c, st.launchX0 + (cx - st.launchX0) * te, st.launchY0 + (apexY - st.launchY0) * te, dotR * (1 - CGFloat(k) * 0.22), 0.30 / CGFloat(k), 0.85)
                    }
                } else if lt < 0.46 {
                    let u = min(max((lt - 0.34) / 0.12, 0), 1)
                    dotX = cx; dotY = apexY - 7 * sin(u * .pi); dotR = st.launchR0 * (0.82 + 0.08 * sin(u * .pi))
                } else {
                    let u = min(max((lt - 0.46) / 0.26, 0), 1), fall = u * u * u
                    dotX = cx; dotY = apexY + (h - apexY + st.launchR0 * 0.5) * fall
                    dotR = st.launchR0 * (0.82 - 0.16 * fall); dotA = 1 - ss(0.84, 1, u)
                }
                if dotA > 0.01 {
                    var l = c
                    l.translateBy(x: dotX, y: dotY)
                    let spin: CGFloat = lt < 0.34 ? (lt / 0.34) * 360 : lt < 0.46 ? sin(((lt - 0.34) / 0.12) * .pi) * 14 : 0
                    l.rotate(by: .degrees(Double(spin)))
                    ornament(l, 0, 0, dotR, dotA, 1.32, lt)
                }
            }
            if lt >= 0.70 && !st.waveImpact {
                st.waveImpact = true
                Task { @MainActor in IntroSfx.playDotDropImpact(); IntroSfx.hapticWave() }
            }
            if lt >= 0.70 && !st.snowBurst { st.snowBurst = true; let f = impact; Task { @MainActor in f() } }
            if lt >= 0.72 && lt <= 2.75 {
                let u = min(max((lt - 0.72) / 2.03, 0), 1)
                let env = ss(0, 0.09, u) * (1 - ss(0.45, 1.0, u))
                if env > 0.004 { festiveWave(c, cx, h, w, h, u, env) }
            }
            if lt >= 1.65 && !st.greeting { st.greeting = true; Task { @MainActor in triggerGreeting() } }
        }
    }

    private func blend(_ c0: UInt32, _ c1: UInt32, _ t: CGFloat) -> Color {
        let k = min(max(t, 0), 1)
        func ch(_ s: UInt32) -> Int { let a = Int(c0 >> s & 255), b = Int(c1 >> s & 255); return Int(CGFloat(a) + CGFloat(b - a) * k) }
        return argb(255, UInt32(ch(16) << 16 | ch(8) << 8 | ch(0)))
    }

    /// 8 张样片在上下四条轨道上漂过，中间用椭圆黑色渐变遮住（原版 lt ≥ 1.18 秒起）。
    private func drawGallery(_ c: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, _ cx: CGFloat, _ cy: CGFloat, _ dt: CGFloat, _ lt: CGFloat) {
        if !st.floatersInit || st.maskSize != CGSize(width: w, height: h) { st.initFloaters(w, h); st.maskSize = CGSize(width: w, height: h) }
        let reveal = ss(1.24, 2.15, lt)
        let safeRx = w * 0.36, safeRy = h * 0.30, edgePad: CGFloat = 14
        for idx in st.floaters.indices {
            var fp = st.floaters[idx]
            fp.x += fp.vx * dt; fp.baseY += fp.vy * dt; fp.phase += fp.bobFreq * dt
            fp.y = fp.baseY + sin(fp.phase) * fp.bobAmp
            fp.rot += fp.rotVel * dt
            if fp.rot > 12 || fp.rot < -12 { fp.rotVel = -fp.rotVel }
            fp.lifeAlpha = min(1, fp.lifeAlpha + dt * 1.35)
            let dx = (fp.x - cx) / safeRx, dy = (fp.y - cy) / safeRy, d2 = dx * dx + dy * dy
            if d2 < 1.22 && d2 > 0.001 { fp.baseY += (fp.y < cy ? -1 : 1) * (1.22 - d2) * 52 * dt }
            let distX = min(fp.x, w - fp.x), distY = min(fp.y, h - fp.y)
            let ax = ss(-fp.w * 0.32, edgePad + fp.w * 0.42, distX), ay = ss(-fp.h * 0.20, edgePad + fp.h * 0.35, distY)
            let a = reveal * fp.lifeAlpha * ax * ay * 0.84
            let outX = (fp.vx > 0 && fp.x > w + fp.w * 0.40) || (fp.vx < 0 && fp.x < -fp.w * 0.40)
            let outY = fp.y < -fp.h * 0.35 || fp.y > h + fp.h * 0.35
            if outX || outY {
                if StageState.photoCount > st.floaters.count { fp.bmpIdx = st.nextBmp % StageState.photoCount; st.nextBmp = (st.nextBmp + 1) % StageState.photoCount }
                st.spawn(&fp, w, h, initial: false)
                st.floaters[idx] = fp
                continue
            }
            st.floaters[idx] = fp
            if a > 0.01 {
                let img = c.resolve(Image("Intro\(fp.bmpIdx + 1)"))
                let bw = max(img.size.width, 1), bh = max(img.size.height, 1)
                var l = c
                l.translateBy(x: fp.x, y: fp.y); l.rotate(by: .degrees(Double(fp.rot)))
                l.clip(to: Path(roundedRect: CGRect(x: -fp.w / 2, y: -fp.h / 2, width: fp.w, height: fp.h), cornerRadius: 12))
                l.opacity = Double(a8(a * 255)) / 255
                let sc = max(fp.w / bw, fp.h / bh)
                l.draw(img, in: CGRect(x: -bw * sc / 2, y: -bh * sc / 2, width: bw * sc, height: bh * sc))
            }
        }
        let mr = max(w * 0.44, h * 0.60)
        c.radialRect(CGRect(x: 0, y: 0, width: w, height: h), center: CGPoint(x: cx, y: cy), radius: mr,
                     grad([argb(0xFF, 0), argb(0xFC, 0), argb(0xE8, 0), argb(0x99, 0), argb(0x38, 0), argb(0, 0)], [0, 0.38, 0.56, 0.74, 0.89, 1]),
                     scale: CGSize(width: 1.18, height: 0.86))
    }

    /// 原版 drawFreeDragAffordance：两圈外扩的波纹 + 四个方向的箭头。
    private func dragAffordance(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ alpha: CGFloat, _ tSec: CGFloat) {
        let a = min(max(alpha, 0), 1)
        guard a > 0.01 else { return }
        for k in 0...1 {
            let cycle = (tSec * 0.58 + CGFloat(k) * 0.5).truncatingRemainder(dividingBy: 1)
            let ringR = r * (1.35 + 1.45 * cycle)
            let ringA = a8(a * (1 - cycle) * (1 - cycle) * 115)
            if ringA > 2 { c.stroke(circle(x, y, ringR), with: .color(argb(ringA, 0xFF7B6B)), lineWidth: 1.4) }
        }
        let pulse = 0.5 + 0.5 * sin(tSec * 3.2)
        let dist = r * (1.85 + 0.34 * pulse), arm: CGFloat = 5.2
        var p = Path()
        for (dx, dy) in [(-1.0, 0.0), (0.0, -1.0), (1.0, 0.0), (0.0, 1.0)] as [(CGFloat, CGFloat)] {
            let tipX = x + dx * dist, tipY = y + dy * dist, px = -dy, py = dx
            p.move(to: CGPoint(x: tipX - dx * arm + px * arm * 0.85, y: tipY - dy * arm + py * arm * 0.85)); p.addLine(to: CGPoint(x: tipX, y: tipY))
            p.move(to: CGPoint(x: tipX - dx * arm - px * arm * 0.85, y: tipY - dy * arm - py * arm * 0.85)); p.addLine(to: CGPoint(x: tipX, y: tipY))
        }
        c.stroke(p, with: .color(argb(a8(a * (95 + 95 * pulse)), 0xFFFFFF)), style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
    }

    /// 原版 drawBottomEdgeActivationGlow：红点靠近底部中央时，底边亮起暖光。
    private func bottomEdgeGlow(_ c: GraphicsContext, _ cx: CGFloat, _ bottomY: CGFloat, _ w: CGFloat, _ h: CGFloat, _ glow: CGFloat, _ tSec: CGFloat) {
        let g = min(max(glow, 0), 1)
        let e = min(max(g * (0.92 + 0.08 * sin(tSec * 7.5)), 0), 1)
        let rx = w * (0.24 + 0.13 * g), ry = h * (0.17 + 0.14 * g)
        c.radialRect(CGRect(x: 0, y: bottomY - ry * 1.4, width: w, height: ry * 1.4), center: CGPoint(x: cx, y: bottomY), radius: ry,
                     grad([argb(a8(e * 220), 0xFFE27E), argb(a8(e * 145), 0xFF6B28), argb(a8(e * 62), 0xE82828), argb(0, 0xE82828)], [0, 0.35, 0.72, 1]),
                     scale: CGSize(width: rx / max(1, ry), height: 1), pivot: CGPoint(x: cx, y: bottomY))
        let barHalfW = w * (0.16 + 0.08 * g), barH: CGFloat = 4.5
        c.fill(Path(CGRect(x: cx - barHalfW, y: bottomY - barH, width: 2 * barHalfW, height: barH)),
               with: .linearGradient(grad([argb(0, 0xFFE27E), argb(a8(e * 235), 0xFFE599), argb(0, 0xFFE27E)], [0, 0.5, 1]), startPoint: CGPoint(x: cx - barHalfW, y: bottomY), endPoint: CGPoint(x: cx + barHalfW, y: bottomY)))
    }

    /// 原版 drawGlowingDot。
    private func glowingDot(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ alpha: CGFloat, _ glow: CGFloat) {
        let a = min(max(alpha, 0), 1)
        if glow > 0.01 {
            let gr = r * (2.6 + 1.4 * glow), ga = a8(a * glow * 140)
            c.radialCircle(x, y, gr, grad([argb(ga, 0xFF4236), argb(ga / 3, 0xE82828), argb(0, 0xE82828)], [0, 0.45, 1]))
        }
        let coreA = a8(a * 255)
        c.radialCircle(x, y, r, center: CGPoint(x: x - r * 0.28, y: y - r * 0.28), radius: r * 1.35, grad([argb(coreA, 0xFF6B5B), argb(coreA, 0xE82828), argb(coreA, 0xB01414)], [0, 0.52, 1]))
    }

    /// 原版 drawNoelOrnament3D：金色挂扣、红色球体、边缘暖光、金色腰带、六芒星和高光。
    private func ornament(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ alpha: CGFloat, _ glow: CGFloat, _ tSec: CGFloat) {
        let a = min(max(alpha, 0), 1)
        guard a > 0.01 else { return }
        if glow > 0.01 {
            let shimmer = 0.94 + 0.06 * sin(tSec * 5.2)
            let grOuter = r * (3.1 + 1.45 * glow) * shimmer, gaO = a8(a * glow * 145)
            c.radialCircle(x, y, grOuter, grad([argb(gaO, 0xFFD966), argb(gaO * 3 / 4, 0xFF7A1C), argb(gaO / 3, 0xE62222), argb(0, 0xE62222)], [0, 0.30, 0.64, 1]))
            let grInner = r * 1.75, gaI = a8(a * glow * 120)
            c.radialCircle(x, y, grInner, grad([argb(gaI, 0xFFE68A), argb(gaI / 2, 0xFF8C24), argb(0, 0xFF5A1F)], [0, 0.55, 1]))
        }
        let coreA = a8(a * 255)
        let capW = r * 0.44, capH = r * 0.28, capBotY = y - r * 0.88, capTopY = capBotY - capH
        c.stroke(circle(x, capTopY - r * 0.13, r * 0.14), with: .color(argb(coreA, 0xFFE38C)), lineWidth: max(1.4, r * 0.075))
        c.fill(Path(roundedRect: CGRect(x: x - capW * 0.5, y: capTopY, width: capW, height: capBotY + r * 0.06 - capTopY), cornerRadius: r * 0.08),
               with: .linearGradient(grad([argb(coreA, 0x9E6B18), argb(coreA, 0xFFE99A), argb(coreA, 0xD99A2B), argb(coreA, 0x7A4F0E)], [0, 0.34, 0.72, 1]),
                                     startPoint: CGPoint(x: x - capW * 0.5, y: capTopY), endPoint: CGPoint(x: x + capW * 0.5, y: capTopY)))
        c.radialCircle(x, y, r, center: CGPoint(x: x - r * 0.30, y: y - r * 0.32), radius: r * 1.42,
                       grad([argb(coreA, 0xFF9C7E), argb(coreA, 0xF02222), argb(coreA, 0xB80E16), argb(coreA, 0x5E040A)], [0, 0.28, 0.70, 1]))
        let rimA = a8(a * 120)
        c.radialCircle(x, y, r, center: CGPoint(x: x + r * 0.42, y: y + r * 0.42), radius: r * 0.85, grad([argb(rimA, 0xFFC14D), argb(rimA / 3, 0xFF6B1A), argb(0, 0xFF6B1A)], [0, 0.52, 1]))

        var l = c
        l.clip(to: circle(x, y, r * 0.985))
        // 腰带：椭圆 (x±1.05r, y−0.22r…y+0.36r) 上从 12° 画到 168°
        var band = Path()
        let ocx = x, ocy = y + r * 0.07, orx = r * 1.05, ory = r * 0.29
        for k in 0...48 { let ang = (12 + 156 * CGFloat(k) / 48) * .pi / 180; let pt = CGPoint(x: ocx + orx * cos(ang), y: ocy + ory * sin(ang)); if k == 0 { band.move(to: pt) } else { band.addLine(to: pt) } }
        l.stroke(band, with: .color(argb(a8(a * 175), 0xFFE38A)), lineWidth: max(1.1, r * 0.055))
        let starX = x + r * 0.14, starY = y + r * 0.16, starR = r * 0.20
        var star = Path()
        for k in 0..<6 { let ang = CGFloat(k) * .pi / 3 + tSec * 0.25; star.move(to: CGPoint(x: starX, y: starY)); star.addLine(to: CGPoint(x: starX + cos(ang) * starR, y: starY + sin(ang) * starR)) }
        l.stroke(star, with: .color(argb(a8(a * 210), 0xFFF0B3)), style: StrokeStyle(lineWidth: max(1, r * 0.042), lineCap: .round))
        var spec = l
        spec.translateBy(x: x - r * 0.32, y: y - r * 0.34); spec.rotate(by: .degrees(-34))
        let specA = a8(a * 225)
        spec.fill(Path(ellipseIn: CGRect(x: -r * 0.30, y: -r * 0.17, width: r * 0.60, height: r * 0.34)),
                  with: .radialGradient(grad([argb(specA, 0xFFFDF5), argb(specA / 3, 0xFFE6C2), argb(0, 0xFFE6C2)], [0, 0.55, 1]), center: .zero, startRadius: 0, endRadius: max(1, r * 0.34)))
    }

    /// 原版 drawNoelFestiveWave：从底边荡开的红、金、绿三色光波。
    private func festiveWave(_ c: GraphicsContext, _ cx: CGFloat, _ bottomY: CGFloat, _ w: CGFloat, _ h: CGFloat, _ u: CGFloat, _ env: CGFloat) {
        let spread = 1 - pow(1 - u, 2.15), diag = hypot(w, h), full = CGRect(x: 0, y: 0, width: w, height: h), o = CGPoint(x: cx, y: bottomY)
        c.radialRect(full, center: o, radius: diag * (0.28 + 1.02 * spread),
                     grad([argb(a8(env * 195), 0xFFF4C2), argb(a8(env * 140), 0xFFAE2B), argb(a8(env * 78), 0xD91620), argb(0, 0xB80D18)], [0, 0.30, 0.66, 1]),
                     scale: CGSize(width: 1.24, height: 1.06))
        let wPeak = a8(env * 135), wEdge = a8(env * 72)
        c.radialRect(full, center: o, radius: diag * (0.24 + 1.15 * spread),
                     grad([argb(0, 0xD91620), argb(0, 0xD91620), argb(wEdge, 0xE61E2A), argb(wPeak, 0xFFC23A), argb(wEdge, 0x1FA855), argb(0, 0x1FA855)], [0, 0.22, 0.44, 0.64, 0.84, 1]),
                     scale: CGSize(width: 1.32, height: 1.04))
        let lobeR = diag * (0.28 + 0.78 * spread), lobeA = a8(env * 102)
        let lobeOffX = w * (0.20 + 0.18 * spread), lobeY = bottomY - h * (0.08 + 0.36 * spread)
        let l1 = CGPoint(x: cx - lobeOffX, y: lobeY), l2 = CGPoint(x: cx + lobeOffX, y: lobeY)
        c.radialRect(full, center: l1, radius: lobeR, grad([argb(lobeA, 0x189E52), argb(lobeA / 2, 0x0F6B3A), argb(0, 0x0F6B3A)], [0, 0.5, 1]), scale: CGSize(width: 1.20, height: 0.94))
        c.radialRect(full, center: l2, radius: lobeR, grad([argb(lobeA, 0xFF332E), argb(lobeA / 2, 0xFFB830), argb(0, 0xFFB830)], [0, 0.5, 1]), scale: CGSize(width: 1.20, height: 0.94))
    }
}

/// 圣诞版立体红按钮的底（原版 NoelUiStyle.apply3dRedButton）。
struct NoelRedButtonBackground: View {
    var radius: CGFloat
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius).fill(LinearGradient(colors: [Color(hex: 0xFFFF5E4D), Color(hex: 0xFFE82420), Color(hex: 0xFFB00E14)], startPoint: .top, endPoint: .bottom))
                .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(Color(hex: 0x80FFD6D0), lineWidth: 1.25))
            GeometryReader { g in
                RoundedRectangle(cornerRadius: radius).fill(LinearGradient(colors: [Color(hex: 0x58FFFFFF), Color(hex: 0x18FFFFFF), Color(hex: 0x00FFFFFF)], startPoint: .top, endPoint: .bottom))
                    .frame(width: max(0, g.size.width - 3), height: max(0, g.size.height - 1.5 - 13)).offset(x: 1.5, y: 1.5)
            }
            RoundedRectangle(cornerRadius: max(0, radius - 1.5)).strokeBorder(Color(hex: 0x48FFFFFF), lineWidth: 1).padding(1.5)
        }
        .shadow(color: Color(hex: 0xFFFF3B30).opacity(0.45), radius: 10, y: 4)
    }
}
