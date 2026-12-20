import AVFoundation
import CoreImage
import HengjuanCore
import Observation
import SwiftUI
import UIKit

/// 定时曝光期间，照片一到就在这里对齐叠加，不囤积原图。
private actor StackSession {
    private var stacker: FrameStacker?
    private let mode: CaptureMode
    init(_ m: CaptureMode) { mode = m }
    func add(_ p: PixelImage) {
        if let s = stacker { s.add(p) } else { stacker = FrameStacker(first: p, mode: mode == .trail ? .trail : .average) }
    }
    func take() -> FrameStacker? { defer { stacker = nil }; return stacker }
}

@MainActor @Observable
final class CameraModel {
    enum Access { case unknown, granted, denied }
    enum Panel: Equatable { case styles, adjust, modes }
    struct Toast: Equatable { var text: String; var isError = false; var id = UUID() }
    struct Pano: Equatable { var progress: Double = 0; var direction: Double = 0; var tooFast = false }

    // MARK: 状态
    var access: Access = .unknown
    var settings = AppSettings.load() { didSet { if settings != oldValue { settings.save(); settingsChanged(from: oldValue) } } }
    let library = StyleLibrary()

    private(set) var stops: [ZoomStop] = []
    private(set) var stop: ZoomStop?
    private(set) var digital: CGFloat = 1       // 在当前焦段上继续放大
    private(set) var readout = Readout()
    private(set) var roll: Float = 0
    private(set) var pitch: Float = 0
    private(set) var scene: SceneStats?
    private(set) var advice: CompositionAdvice?
    private(set) var swatch: PixelImage?

    private(set) var isCapturing = false
    private(set) var developing = 0
    private(set) var timed: Double?             // 定时曝光进度 0…1
    private(set) var pano: Pano?
    private(set) var countdown: Double?
    private(set) var hasFirstExposure = false
    private(set) var last: Developed?
    private(set) var flash = false              // 快门反馈
    var toast: Toast?
    var panel: Panel? { didSet { if panel != .styles { swatch = nil } } }      // 下次打开时用新画面做缩略图
    enum Intro: Equatable { case first, updated, replay }
    enum Boot: Equatable { case off, standby, running(Date) }
    private(set) var intro: Intro?
    private(set) var boot: Boot = .off
    private(set) var holidayActive = false
    var update: ReleaseInfo?
    var showSettings = false
    var showReview = false
    var timerSeconds: Double = 0

    // 手动参数。nil 表示自动
    var ev: Float = 0 { didSet { engine.setBias(ev) } }
    var manualSeconds: Double? { didSet { pushExposure() } }
    var manualISO: Float? { didSet { pushExposure() } }
    var kelvin: Float? { didSet { engine.setWhiteBalance(kelvin: kelvin) } }
    var focus: Float? { didSet { engine.setManualFocus(focus); finder.update { [focus] in $0.peaking = focus != nil } } }
    private(set) var focusMark: CGPoint?

    @ObservationIgnored let engine = CameraEngine()
    @ObservationIgnored let finder: FinderRenderer
    @ObservationIgnored private let pipeline: PhotoPipeline
    @ObservationIgnored private let motion = MotionMonitor()
    @ObservationIgnored private var poll: Task<Void, Never>?
    @ObservationIgnored private var tail: Task<Void, Never>?
    @ObservationIgnored private var timerTask: Task<Void, Never>?
    @ObservationIgnored private var stopEarly = false
    @ObservationIgnored private var firstShot: CapturedShot?
    @ObservationIgnored private var lastSubject = Date.distantPast
    @ObservationIgnored private var markTask: Task<Void, Never>?
    @ObservationIgnored private var torchOn = false

    var format: FrameFormat { settings.body == .scroll ? .pano65x24 : settings.folioFormat }
    var mode: CaptureMode { settings.mode }
    var look: Look { get { settings.look } set { settings.look = newValue } }
    var limits: ExposurePlan.Limits { engine.exposureLimits() }
    var rawAvailable: Bool { engine.supportsRAW }
    var zoomLabel: String { LensMath.label((stop?.ratio ?? 1) * Double(digital)) }
    var focal35: Int { Int((Double(stop?.focal35 ?? 24) * Double(digital)).rounded()) }

    init() {
        let r = LookRenderer()
        finder = FinderRenderer(renderer: r)
        pipeline = PhotoPipeline(renderer: r)
        engine.onFrame = { [finder] in finder.consume($0) }
        finder.onAnalysis = { [weak self] px in self?.analyze(px) }
        let seen = UserDefaults.standard.string(forKey: "introVersion")
        intro = seen == nil ? .first : seen != AppInfo.version ? .updated : nil
        if settings.body == .folio, !UserDefaults.standard.bool(forKey: "folioBooted") { boot = .standby }
        syncFinder()
    }

    // MARK: 生命周期

    func launch() async {
        refreshHoliday()
        // 开卷动画期间不启动相机，也不弹权限请求
        if intro != nil { return }
        if access != .granted {
            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized: access = .granted
            case .notDetermined: access = await AVCaptureDevice.requestAccess(for: .video) ? .granted : .denied
            default: access = .denied
            }
        }
        guard access == .granted else { return }
        if stops.isEmpty { stops = engine.discover(); stop = stops.first { $0.ratio == 1 } ?? stops.first }
        guard let stop else { say(CameraError.noCamera.localizedDescription, error: true); return }
        do {
            try await engine.start(stop: stop, resolution: resolution, live: mode == .live)
            restoreControls()
        } catch { say(error.localizedDescription, error: true) }
        motion.start()
        startPolling()
        checkUpdate()
        if let id = SharedStore.pendingStyleID { SharedStore.pendingStyleID = nil; if let s = library.style(id) { select(s) } }
    }

    // MARK: 开卷、开机与更新

    func finishIntro(body: CameraBody?) {
        UserDefaults.standard.set(AppInfo.version, forKey: "introVersion")
        intro = nil
        if let b = body { setBody(b) }
        Task { await launch() }
    }
    func replayIntro() { showSettings = false; panel = nil; intro = .replay }
    /// 飘雪跟随手机倾斜。开卷动画时相机还没启动，需要单独打开传感器。
    var tilt: Float { motion.roll }
    func startMotion() { motion.start() }

    func refreshHoliday() { let on = settings.holiday.isActive(on: Date()); if on != holidayActive { holidayActive = on } }

    /// 册页第一次打开要长按快门“开机”，之后长按快门可以重播。
    func powerOn() {
        guard settings.body == .folio, !isCapturing, countdown == nil else { return }
        if case .running = boot { return }
        boot = .running(Date())
        Haptics.shutter(settings.haptics); Sounds.play(.boot, enabled: settings.sounds)
        Task {
            try? await Task.sleep(for: .seconds(BootView.duration))
            boot = .off
            UserDefaults.standard.set(true, forKey: "folioBooted")
        }
    }
    func resetBoot() { UserDefaults.standard.set(false, forKey: "folioBooted"); if settings.body == .folio { boot = .standby } }

    private func checkUpdate() {
        guard settings.autoUpdateCheck else { return }
        Task { if case .available(let r) = await UpdateChecker.shared.check(manual: false) { update = r } }
    }

    func suspend() {
        stopEarly = true
        timerTask?.cancel(); timerTask = nil; countdown = nil
        poll?.cancel(); poll = nil
        motion.stop()
        engine.stop()
    }

    func open(_ url: URL) {
        guard let l = DeepLink.parse(url) else { return }
        if let b = l.body.flatMap(CameraBody.init) { setBody(b) }
        if let m = l.mode.flatMap(CaptureMode.init) { setMode(m) }
    }

    func setInterfaceFlipped(_ f: Bool) { motion.flipped = f; engine.setPreviewFlipped(f) }

    private func startPolling() {
        poll?.cancel()
        poll = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let r = self.engine.readout()
                if r != self.readout { self.readout = r }
                let a = (self.motion.roll * 5).rounded() / 5, b = (self.motion.pitch * 5).rounded() / 5
                if a != self.roll { self.roll = a }
                if b != self.pitch { self.pitch = b }
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    private func settingsChanged(from old: AppSettings) {
        if resolution != Self.resolution(old) { engine.setResolution(resolution) }
        if settings.holiday != old.holiday { refreshHoliday() }
        if (settings.mode == .live) != (old.mode == .live) { engine.setLive(settings.mode == .live) }
        if settings.flash != old.flash { updateTorch() }
        if settings.assistant != old.assistant, !settings.assistant { advice = nil }
        if settings.mode != old.mode || settings.body != old.body || settings.folioFormat != old.folioFormat { cancelDouble() }
        if settings.look.style.id != old.look.style.id { SharedStore.currentStyleID = settings.look.style.id }
        syncFinder()
    }

    private static func resolution(_ s: AppSettings) -> CameraEngine.Resolution { s.mode == .ultra ? .mp48 : s.resolution }
    private var resolution: CameraEngine.Resolution { Self.resolution(settings) }

    private func syncFinder() {
        let l = settings.look, lut = library.lut(l.lutID), f = format, ap = settings.aperture
        finder.update { $0.look = l; $0.lut = lut; $0.format = f; $0.aperture = ap; if ap == .off { $0.lights = [] } }
    }

    private func updateTorch() {
        let on = settings.flash == .torch
        if on != torchOn { torchOn = on; engine.setTorch(on) }
    }

    func say(_ t: String, error: Bool = false) {
        let n = Toast(text: t, isError: error)
        toast = n
        Task { try? await Task.sleep(for: .seconds(error ? 4 : 2)); if toast?.id == n.id { toast = nil } }
    }

    // MARK: 操作

    func setBody(_ b: CameraBody) {
        guard b != settings.body, !isCapturing else { return }
        settings.body = b
        boot = b == .folio && !UserDefaults.standard.bool(forKey: "folioBooted") ? .standby : .off
        if !settings.mode.isAvailable(on: b) { settings.mode = .standard }
    }
    func setMode(_ m: CaptureMode) {
        guard !isCapturing else { return }
        guard m.isAvailable(on: settings.body) else { say("\(m.title)只能在长卷机身上使用"); return }
        if m == .live, !engine.supportsLive { say("这颗镜头不支持实况照片"); return }
        if m == .rawClean, !engine.supportsRAW, (stop?.factor ?? 1) == 1, digital == 1 { say("这颗镜头不提供 RAW 数据"); return }
        settings.mode = m
    }
    func select(_ s: FilmStyle) {
        var l = look
        l.style = s; l.strength = 1; l.palette = PalettePoint()
        look = l
        Haptics.tick(settings.haptics)
    }
    func selectLUT(_ id: String?) {
        if let id, library.lut(id) == nil { say("这个 LUT 文件已损坏，请删除后重新导入", error: true); return }
        look.lutID = id; look.lutAmount = 1
    }

    func choose(_ s: ZoomStop) {
        guard s != stop, !isCapturing else { return }
        stop = s; digital = 1
        Haptics.tick(settings.haptics)
        Task {
            do { try await engine.start(stop: s, resolution: resolution, live: mode == .live); restoreControls() }
            catch { say(error.localizedDescription, error: true) }
        }
    }
    /// 换镜头后新设备是全自动状态，把用户锁定的参数重新写进去。
    private func restoreControls() {
        engine.setBias(ev)
        if manualSeconds != nil || manualISO != nil { pushExposure() }
        if kelvin != nil { engine.setWhiteBalance(kelvin: kelvin) }
        if focus != nil { engine.setManualFocus(focus) }
        torchOn = false; updateTorch()
    }

    func setDigital(_ z: CGFloat) {
        guard let s = stop, !isCapturing else { return }
        digital = clamp(z, 1, 6 / max(1, s.factor))
        engine.setZoom(s.factor * digital)
    }

    /// 快门和 ISO 任一设为手动，另一个就以当前测光值为起点一起锁定，这是系统接口的限制。
    private func pushExposure() {
        guard manualSeconds != nil || manualISO != nil else { engine.setAutoExposure(); engine.setBias(ev); return }
        engine.setManualExposure(seconds: manualSeconds ?? readout.seconds, iso: manualISO ?? readout.iso)
    }

    /// p：取景框内的归一化坐标。
    func tapFocus(_ p: CGPoint) {
        guard !isCapturing else { return }
        if focus != nil { focus = nil }
        // 画幅只裁掉了 4:3 的上下，换算回整幅坐标
        let visible = min(1, (4.0 / 3.0) / format.ratio)
        engine.focus(at: CGPoint(x: p.x, y: (1 - visible) / 2 + p.y * visible), meter: manualSeconds == nil && manualISO == nil)
        focusMark = p
        Haptics.tick(settings.haptics)
        markTask?.cancel()
        markTask = Task { try? await Task.sleep(for: .seconds(1.4)); if !Task.isCancelled { focusMark = nil } }
    }

    func cancelDouble() {
        firstShot = nil; hasFirstExposure = false
        finder.update { $0.ghost = nil }
    }

    // MARK: 快门

    func shutter() {
        if boot == .standby {
            if UIAccessibility.isVoiceOverRunning { powerOn() } else { say("长按快门开机") }
            return
        }
        if boot != .off || intro != nil { return }
        if countdown != nil { timerTask?.cancel(); timerTask = nil; countdown = nil; return }
        if timed != nil || pano != nil { stopEarly = true; return }
        guard access == .granted, !isCapturing || mode == .fast else { return }
        if timerSeconds >= 0.5 { startCountdown() } else { Task { await fire() } }
    }

    private func startCountdown() {
        let end = Date().addingTimeInterval(timerSeconds)
        timerTask = Task {
            var lastWhole = Int(timerSeconds.rounded(.up)) + 1
            while true {
                let left = end.timeIntervalSinceNow
                if left <= 0 { break }
                countdown = left
                let w = Int(left.rounded(.up))
                if w != lastWhole { lastWhole = w; Haptics.tick(settings.haptics) }
                try? await Task.sleep(for: .milliseconds(50))
                if Task.isCancelled { return }
            }
            countdown = nil; timerTask = nil
            await fire()
        }
    }

    private func snapshot() -> Recipe {
        Recipe(look: look, lut: library.lut(look.lutID), scene: scene, format: format, frame: settings.frame, aperture: settings.aperture,
               focal35: focal35, device: settings.deviceName.isEmpty ? DeviceInfo.name : settings.deviceName, keepOriginal: settings.keepOriginal, jpeg: settings.jpeg)
    }

    private func fire() async {
        let m = mode
        isCapturing = true; stopEarly = false
        defer { isCapturing = false; timed = nil; pano = nil }
        Haptics.shutter(settings.haptics)
        let r = snapshot(), pipeline = self.pipeline
        do {
            switch m {
            case .standard, .fast, .live:
                blink()
                let s = try await engine.capture(.single(speed: m == .fast, flash: settings.flash == .on, raw: settings.saveRAW && m.allowsRAW, live: m == .live))
                if settings.saveRAW, m.allowsRAW, s.raw == nil { say(digital > 1 || (stop?.factor ?? 1) > 1 ? "变焦时无法保存 RAW，已只存照片" : "这颗镜头不支持 RAW，已只存照片") }
                develop { try await pipeline.develop(s, r) }
            case .hdr:
                blink()
                let evs = HDRMerge.plan(clipped: scene?.clipped ?? 0.05, maxFrames: engine.maxBracket)
                let s = try await engine.capture(.bracket(evs))
                develop { try await pipeline.developHDR(s, ev: evs, r) }
            case .clean:
                try await captureClean(r)
            case .rawClean:
                blink()
                let per = max(1, min(3, engine.maxBracket)), rounds = max(1, Int((6.0 / Double(per)).rounded(.up)))
                var shots: [CapturedShot] = []
                for _ in 0..<rounds { shots.append(try await engine.capture(.rawBracket(per))) }
                let all = shots
                develop { try await pipeline.developRaw(all, r) }
            case .ultra:
                blink()
                // 传感器有 4800 万原生像素时直接用，细节好过从 1200 万重建；否则连拍 6 张做超分
                var shots: [CapturedShot] = []
                if engine.supportsNative48 { shots.append(try await engine.capture(.native)) }
                else { while shots.reduce(0, { $0 + $1.processed.count }) < 6 { shots.append(try await engine.capture(.bracket([Float](repeating: 0, count: max(1, min(3, engine.maxBracket)))))) } }
                let all = shots
                develop { try await pipeline.developUltra(all, r) }
            case .night, .trail:
                try await captureTimed(m, r)
            case .double:
                blink()
                let s = try await engine.capture(.single(speed: false, flash: settings.flash == .on, raw: false, live: false))
                if let a = firstShot { cancelDouble(); develop { try await pipeline.developDouble(a, s, r) } }
                else {
                    firstShot = s; hasFirstExposure = true
                    let g = await Task.detached { pipeline.ghost(s, r) }.value
                    if firstShot != nil { finder.update { $0.ghost = g } }
                    say("第一张已记录，再拍一张")
                }
            case .pano:
                try await capturePano(r)
            }
        } catch { say(error.localizedDescription, error: true) }
    }

    private func blink() {
        flash = true
        Task { try? await Task.sleep(for: .milliseconds(90)); flash = false }
    }

    private func captureClean(_ r: Recipe) async throws {
        blink()
        let per = max(1, engine.maxBracket), rounds = max(1, Int((6.0 / Double(per)).rounded(.up)))
        var shots: [CapturedShot] = []
        for _ in 0..<rounds { shots.append(try await engine.capture(.bracket([Float](repeating: 0, count: per)))) }
        let all = shots, pipeline = self.pipeline
        develop {
            let stack = StackSession(.clean)
            for d in all.flatMap(\.processed) { if let p = pipeline.pixels(d, r.format) { await stack.add(p) } }
            guard let s = await stack.take() else { throw PipelineError.decode }
            return try await pipeline.developStack(s, mode: .clean, metadata: all[0].metadata, r)
        }
    }

    private func captureTimed(_ m: CaptureMode, _ r: Recipe) async throws {
        let total = settings.timedSeconds, ro = readout, steady = motion.isSteady
        let manual = manualSeconds != nil || manualISO != nil
        let plan: ExposurePlan? = manual ? nil : m == .night
            ? .night(total: total, meteredSeconds: ro.seconds, meteredISO: ro.iso, steady: steady, limits: limits)
            : .trail(total: total, meteredSeconds: ro.seconds, meteredISO: ro.iso, limits: limits)
        if m == .trail, !steady { say("光轨需要把手机架稳，否则背景会糊") }
        timed = 0
        // 手持时等按键引起的抖动过去，第一帧是对齐基准，必须清晰
        if !steady { try? await Task.sleep(for: .milliseconds(250)) }
        if let p = plan { await engine.lockExposure(seconds: p.seconds, iso: p.iso) }
        defer {
            if !manual { engine.setAutoExposure(); engine.setBias(ev) }
            if focus == nil { engine.unlockFocus() }
        }

        let stack = StackSession(m), pipeline = self.pipeline, t0 = Date()
        var jobs: [Task<Void, Never>] = [], meta: [String: Any] = [:], count = 0, failures = 0
        while true {
            let e = Date().timeIntervalSince(t0)
            timed = min(1, e / total)
            if (e >= total || stopEarly) && count >= 2 { break }
            if e > total + 10 { break }
            do {
                let s = try await engine.capture(.stackFrame)
                if count == 0 { meta = s.metadata }
                count += 1
                let d = s.processed[0]
                jobs.append(Task.detached(priority: .userInitiated) { if let p = pipeline.pixels(d, r.format) { await stack.add(p) } })
                if jobs.count > 2 { await jobs.removeFirst().value }      // 处理跟不上时放慢拍摄，避免内存堆积
            } catch { failures += 1; if failures > 3 || count == 0 { throw error } }
        }
        let rest = jobs, md = meta
        develop {
            for j in rest { await j.value }
            guard let s = await stack.take() else { throw PipelineError.decode }
            return try await pipeline.developStack(s, mode: m, metadata: md, r)
        }
    }

    private func capturePano(_ r: Recipe) async throws {
        let width: CGFloat = 2400
        let half = engine.horizontalFOV() * .pi / 360
        let halfZ = atan(tan(half) / Double((stop?.factor ?? 1) * digital))
        let focal = Float(Double(width) / 2 / tan(halfZ)), step = halfZ * 2 * 0.30
        // 拼出 65:24 所需的转角，另加一成余量
        let need = max(step, (Double(width) * 0.75 * 0.9 * 65 / 24 / Double(focal) - halfZ * 2) * 1.1)
        let ro = readout
        await engine.lockExposure(seconds: min(ro.seconds, 1.0 / 60), iso: Float(Double(ro.iso) * max(1, ro.seconds * 60)))
        defer {
            if manualSeconds == nil && manualISO == nil { engine.setAutoExposure(); engine.setBias(ev) } else { pushExposure() }
            if focus == nil { engine.unlockFocus() }
        }
        motion.resetYaw()
        pano = Pano()
        let pipeline = self.pipeline
        var jobs: [Task<PixelImage?, Never>] = [], yaws: [Double] = [], meta: [String: Any] = [:], moved = Date()
        while !stopEarly {
            let y = motion.yaw
            pano = Pano(progress: min(1, abs(y) / need), direction: y == 0 ? 0 : (y > 0 ? 1 : -1), tooFast: abs(motion.yawSpeed) > 0.7)
            if yaws.isEmpty || abs(y - yaws.last!) >= step {
                let before = motion.yaw
                let s = try await engine.capture(.stackFrame, levelCapture: false)
                yaws.append((before + motion.yaw) / 2)
                if meta.isEmpty { meta = s.metadata }
                let d = s.processed[0]
                jobs.append(Task.detached(priority: .userInitiated) { pipeline.pixels(d, .classic4x3, longSide: width) })
                moved = Date()
                Haptics.tick(settings.haptics)
                if abs(yaws.last!) >= need || jobs.count >= 12 { break }
            }
            if Date().timeIntervalSince(moved) > 8 { break }
            try await Task.sleep(for: .milliseconds(15))
        }
        let all = jobs, ys = yaws.map(Float.init), md = meta
        develop {
            var f: [PixelImage] = [], y: [Float] = []
            for (i, j) in all.enumerated() { if let p = await j.value { f.append(p); y.append(ys[i]) } }
            return try await pipeline.developPanorama(f, focal: focal, yaw: y, metadata: md, r)
        }
    }

    /// 成片任务排队逐个处理，防止连拍时同时展开多张大图。退到后台也会尽量做完。
    private func develop(_ work: @escaping @Sendable () async throws -> Developed) {
        developing += 1
        let previous = tail
        let bg = UIApplication.shared.beginBackgroundTask()
        tail = Task {
            await previous?.value
            do {
                let d = try await Task.detached(priority: .userInitiated, operation: work).value
                last = d
            } catch { say(error.localizedDescription, error: true) }
            developing -= 1
            UIApplication.shared.endBackgroundTask(bg)
        }
    }

    // MARK: 画面分析（后台队列回调）

    nonisolated private func analyze(_ px: PixelImage) {
        let s = SceneStats(image: px)
        Task { @MainActor in
            // 平滑后再用，否则“随景”风格会随画面细微变化闪烁
            scene = scene.map { $0.blended(with: s, 0.25) } ?? s
            let cur = scene, ap = settings.aperture, wantSubject = settings.assistant && !isCapturing && Date().timeIntervalSince(lastSubject) > 0.8
            if wantSubject { lastSubject = Date() }
            if panel == .styles { swatch = px }
            finder.update { $0.scene = cur }
            let roll = self.roll, fmt = format, room = Float(6 / max(1, (stop?.factor ?? 1) * digital))
            guard ap != .off || wantSubject else { return }
            let (lights, adv) = await Task.detached(priority: .utility) { () -> ([Starburst.Light], CompositionAdvice?) in
                let l = ap == .off ? [] : Starburst.detect(px)
                guard wantSubject else { return (l, nil) }
                return (l, .make(.init(subject: SceneAnalyzer.subject(in: px), horizonDegrees: roll, scene: s, format: fmt, maxZoomFactor: min(room, 2.5))))
            }.value
            if ap != .off { finder.update { $0.lights = lights } }
            if let adv, settings.assistant { advice = adv }
        }
    }
}

enum DeviceInfo {
    /// 系统只提供内部型号代码。设置里可以改成想显示的名字。
    static let name: String = {
        var u = utsname(); uname(&u)
        let id = withUnsafeBytes(of: &u.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        return known[id] ?? "iPhone"
    }()
    private static let known: [String: String] = [
        "iPhone14,2": "iPhone 13 Pro", "iPhone14,3": "iPhone 13 Pro Max", "iPhone14,4": "iPhone 13 mini", "iPhone14,5": "iPhone 13",
        "iPhone14,7": "iPhone 14", "iPhone14,8": "iPhone 14 Plus", "iPhone15,2": "iPhone 14 Pro", "iPhone15,3": "iPhone 14 Pro Max",
        "iPhone15,4": "iPhone 15", "iPhone15,5": "iPhone 15 Plus", "iPhone16,1": "iPhone 15 Pro", "iPhone16,2": "iPhone 15 Pro Max",
        "iPhone17,1": "iPhone 16 Pro", "iPhone17,2": "iPhone 16 Pro Max", "iPhone17,3": "iPhone 16", "iPhone17,4": "iPhone 16 Plus",
    ]
}

@MainActor
enum Haptics {
    private static let light = UISelectionFeedbackGenerator(), heavy = UIImpactFeedbackGenerator(style: .rigid)
    static func tick(_ on: Bool) { if on { light.selectionChanged() } }
    static func shutter(_ on: Bool) { if on { heavy.impactOccurred() } }
}
