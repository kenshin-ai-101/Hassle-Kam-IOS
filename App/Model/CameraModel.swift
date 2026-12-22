import AVFoundation
import LunaCore
import Observation
import SwiftUI
import UIKit

@MainActor @Observable
final class CameraModel {
    enum Access { case unknown, granted, denied }
    enum Panel: Equatable { case filters, edit }
    enum Sheet: String, Identifiable { case capture, other, nightArt, effects, frames, settings, review, community, news; var id: String { rawValue } }
    enum Intro: Equatable { case first, updated, replay }
    enum Boot: Equatable { case off, standby, running(Date) }
    struct Toast: Equatable {
        var text: String
        var id = UUID()
    }
    /// wanted：用户选的扫动方向，1 向右、-1 向左。
    struct Pano: Equatable { enum Phase: Equatable { case idle, sweeping, stitching(Int) }; var phase = Phase.idle, wanted = 1, direction = 0, progress = 0.0, pitch = 0.0, frames = 0 }
    struct Stack: Equatable {
        var long: Bool
        var started = Date()
        var total: Double
        var frames = 0
        var stopping = false
    }
    struct Guide: Equatable { enum Phase: Equatable { case scanning(String), orient(portrait: Bool), guiding, locked, optimal }
        var phase: Phase
        var advice: FrameAdvice? = nil
        var dx = 0.0
        var dy = 0.0
        var zoomText = ""
        var poseText = ""
        var poseOK = false
        var poseIcon = ""
        var filterApplied = false
    }

    // MARK: 状态
    var access: Access = .unknown
    var settings = Settings.load() { didSet { if settings != oldValue { settings.save(); changed(from: oldValue) } } }
    let library = Library()
    private(set) var stops: [ZoomStop] = []
    private(set) var stop: ZoomStop?
    private(set) var zoom: Double = 1               // 在当前焦段上继续放大
    private(set) var readout = Readout()
    private(set) var roll: Float = 0
    private(set) var pitch: Float = 0
    private(set) var hdrActive = false
    private(set) var hdrReading: HDRReading?
    private(set) var isCapturing = false
    private(set) var fx = 0          // 快门动画序号
    private(set) var started: Date?
    private(set) var developing = 0
    private(set) var percent = 0
    private(set) var doneFlash = false
    private(set) var stack: Stack?
    var pano = Pano()
    private(set) var guide: Guide?
    /// 音量键提示弹窗。startScan：关掉后开始 LUNA.FR 分析；closing：正在播放收起动画。
    struct VolHint: Equatable { var startScan = false, closing = false }
    private(set) var volHint: VolHint?
    private(set) var countdown: Double?
    private(set) var doubleOverlay: UIImage?
    private(set) var last: Developed?
    /// 每出一张新片加 1，缩略图跟着弹一下（原版 l00）。
    private(set) var thumbTick = 0
    private(set) var remaining = 0
    private(set) var splash: String?
    private(set) var focusMark: CGPoint?
    private(set) var intro: Intro?
    private(set) var boot: Boot = .off
    private(set) var importing = false
    /// 换镜头时的转场动画（设置里选“变焦模糊”或“快门帘”）。
    private(set) var lensFx = 0
    /// LUNA.FR 自动对焦期间不响对焦声（参考项目 lfSuppressFocusSoundUntilMs）。
    private var quietFocusUntil = Date.distantPast
    var lutMode = false
    /// X2D 滤镜卡下方的列表是否展开。点滤镜/LUT 只亮出卡片，再点卡片才展开或收回。
    var filterListOpen = false
    var toast: Toast?
    var panel: Panel?
    var sheet: Sheet?
    var showModes = false
    var showStops = false
    var update: ReleaseInfo?
    var timerSeconds: Double = 0
    /// 编辑面板里点了“保存为滤镜”，滤镜面板打开后弹出命名框。
    var requestSave = false

    @ObservationIgnored let engine = CameraEngine()
    @ObservationIgnored let finder: FinderRenderer
    @ObservationIgnored private let lab: PhotoLab
    @ObservationIgnored let motion = MotionMonitor()
    @ObservationIgnored private var poll: Task<Void, Never>?
    @ObservationIgnored private var tail: Task<Void, Never>?
    @ObservationIgnored private var timerTask: Task<Void, Never>?
    @ObservationIgnored private var guideTask: Task<Void, Never>?
    @ObservationIgnored private var markTask: Task<Void, Never>?
    @ObservationIgnored private var stopEarly = false
    @ObservationIgnored private var hits = 0
    @ObservationIgnored private var misses = 0
    @ObservationIgnored private var wasFocusing = false
    @ObservationIgnored private var torch = false
    @ObservationIgnored private var doubleBase: (path: String, rotation: Int)?
    @ObservationIgnored private var sweep = (yaw: 0.0, pitch: 0.0, roll: 0.0, abort: String?.none)
    @ObservationIgnored private var guideState = (pan: 0.0, tilt: 0.0, h: 1.0, v: 0.6, hold: 0.0, pitch0: Float(0), ratio: 1.0, offset: 0, recon: false, previous: LookState?.none)

    var format: FrameFormat { settings.format }
    var isX2D: Bool { settings.isX2D }
    var mode: CaptureMode { settings.mode }
    var ratio: Double { (stop?.ratio ?? 1) * zoom }
    var focal35: Double { Double(stop?.focal35 ?? 24) * zoom }
    var manual: Bool { settings.cam.isManualExposure }
    /// 当前物理镜头能否出 Bayer。数码变焦档不是另一颗镜头，RAW 拍摄时会回到该镜头的 1×。
    var rawAvailable: Bool { engine.supportsRAW }
    var limits: ExposureLimits { engine.exposureLimits() }
    var lutName: String? { settings.look.lutID.flatMap { id in library.luts.first { $0.id == id }?.name } }
    var filterName: String { lutName ?? settings.presetID.flatMap { id in library.presets.first { $0.id == id }?.name } ?? Filters.names[min(settings.look.filter, Filters.names.count - 1)] }

    init() {
        FrameCodec.install()
        let r = LookRenderer()
        finder = FinderRenderer(renderer: r); lab = PhotoLab(renderer: r)
        library.prepare(settings.look.lutID)
        engine.onFrame = { [finder] in finder.consume($0) }
        finder.onHDR = { [weak self] h in Task { @MainActor in self?.scanned(h) } }
        intro = settings.introVersion.isEmpty ? .first : settings.introVersion != AppInfo.version ? .updated : nil
        if isX2D, !settings.x2dBooted { boot = .standby }
        // 原版拨盘默认 EV。这次对齐后只拉回一次，之后仍尊重用户自己的切换。
        if !UserDefaults.standard.bool(forKey: "dialFocus.evDefault.v2") {
            settings.dialFocus = false
            UserDefaults.standard.set(true, forKey: "dialFocus.evDefault.v2")
        }
        // 原版相机参数默认自动曝光、EV 0。把调试拨盘留下的补偿拉回一次。
        if !UserDefaults.standard.bool(forKey: "cam.evDefault") {
            settings.cam.ev = 0
            settings.cam.seconds = nil
            settings.cam.iso = nil
            UserDefaults.standard.set(true, forKey: "cam.evDefault")
        }
        setLunaLanguage(settings.language)
        syncFinder()
    }

    // MARK: 生命周期

    func launch() async {
        motion.start()
        if intro != nil { return }         // 引导页期间不启动相机，也不弹权限请求
        if access != .granted {
            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized: access = .granted
            case .notDetermined: access = await AVCaptureDevice.requestAccess(for: .video) ? .granted : .denied
            default: access = .denied }
        }
        guard access == .granted else { return }
        if stops.isEmpty { stops = engine.discover(); stop = stops.first { $0.ratio == 1 } ?? stops.first }
        guard let stop else { say(CameraError.noCamera.localizedDescription); return }
        do { try await engine.start(stop: stop, live: mode == .liveArt); restoreControls() } catch { say(error.localizedDescription) }
        startPolling(); countRemaining(); restoreThumb()
        if let i = SharedStore.pendingFilter { SharedStore.pendingFilter = nil; selectFilter(i) }
        Task { if case .available(let r) = await UpdateChecker.shared.check(manual: false) { update = r } }
    }
    func suspend() {
        stopEarly = true; timerTask?.cancel(); timerTask = nil; countdown = nil; stopGuide()
        poll?.cancel(); poll = nil; motion.stop(); engine.stop()
    }
    /// 参考项目打开设置时会暂停相机。
    func pauseForSheet(_ on: Bool) { if on { engine.stop() } else if intro == nil, access == .granted, let stop { Task { try? await engine.start(stop: stop, live: mode == .liveArt); restoreControls() } } }
    func open(_ url: URL) {
        guard let l = DeepLink.parse(url) else { return }
        if let b = l.body.flatMap(CameraBody.init) { setBody(b) }
        if let m = l.mode.flatMap(CaptureMode.init), m != mode { if m == .normal { settings.mode = .normal } else { toggle(m) } }
        if let i = SharedStore.pendingFilter { SharedStore.pendingFilter = nil; selectFilter(i) }
    }
    func setInterfaceFlipped(_ f: Bool) { motion.flipped = f; engine.setPreviewFlipped(f) }

    private func startPolling() {
        poll?.cancel()
        poll = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let r = engine.readout()
                if r != readout { readout = r; finder.update { $0.iso = Int(r.iso); if r.seconds.isFinite, r.seconds > 0 { $0.seconds = r.seconds } } }
                if wasFocusing, !r.isFocusing, focusMark != nil, settings.focusSound, Date() >= quietFocusUntil { Sounds.play(.focus, settings, volume: 0.9) }
                wasFocusing = r.isFocusing
                let a = (motion.roll * 5).rounded() / 5, b = (motion.pitch * 5).rounded() / 5
                if a != roll { roll = a }
                if b != pitch { pitch = b }
                try? await Task.sleep(for: .milliseconds(90))
            }
        }
    }
    private func countRemaining() {
        // 原版按外部存储可用字节 / 12,582,912 估算还能拍多少张，上限 99999
        let free = (try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: [.volumeAvailableCapacityKey]).volumeAvailableCapacity) ?? 0
        remaining = min(99999, max(0, free / 12_582_912))
    }

    private func changed(from old: Settings) {
        if (mode == .liveArt) != (old.mode == .liveArt) { engine.setLive(mode == .liveArt) }
        if settings.flash != old.flash { syncTorch() }
        if settings.cam != old.cam { applyCam(old.cam) }
        if mode != .double || settings.body != old.body || settings.wide169 != old.wide169 { dropDouble() }
        if settings.look.filter != old.look.filter || settings.body != old.body { SharedStore.currentFilter = settings.look.filter; SharedStore.reload() }
        if settings.hdr != old.hdr { hits = 0; misses = 0; hdrActive = settings.hdr == 1 }
        if settings.language != old.language { setLunaLanguage(settings.language) }
        syncFinder()
    }
    private func syncFinder() {
        let l = settings.look, f = format, z = CGFloat(zoom), s = isX2D || settings.star > 0 ? settings.star : 0
        finder.update { $0.look = l; $0.format = f; $0.zoom = z; $0.star = s }
    }
    private func syncTorch() { let on = settings.flash == 2; if on != torch { torch = on; engine.setTorch(on) } }
    private func applyCam(_ old: CamParams?) {
        let c = settings.cam
        if c.isManualExposure { engine.setManualExposure(seconds: c.seconds ?? readout.seconds, iso: c.iso ?? readout.iso) } else { if old?.isManualExposure ?? true { engine.setAutoExposure() }; engine.setBias(c.ev) }
        if old?.wb != c.wb { engine.setWhiteBalance(kelvin: c.wb.flatMap { w in CamParams.whites.first { $0.id == w }?.kelvin }) }
        if old?.focus != c.focus { engine.setManualFocus(c.focus) }
    }
    /// 换镜头后新设备是全自动状态，把已设定的参数重新写进去。
    private func restoreControls() { applyCam(nil); torch = false; syncTorch(); syncFinder() }

    func say(_ t: String) {
        let n = Toast(text: t); toast = n
        Task { try? await Task.sleep(for: .seconds(t.count > 24 ? 3.2 : 2)); if toast?.id == n.id { toast = nil } }
    }
    private func show(_ t: String) { splash = t; Task { try? await Task.sleep(for: .seconds(1.5)); if splash == t { splash = nil } } }

    // MARK: 引导与开机

    func finishIntro(body: CameraBody?) {
        settings.introVersion = AppInfo.version; intro = nil
        if let body { setBody(body) }
        Task { await launch() }
        // 参考项目 onIntroComplete：引导结束 520 ms 后弹出音量键提示
        Task {
            try? await Task.sleep(for: .milliseconds(520))
            guard intro == nil, sheet != .settings, volHint == nil else { return }
            settings.lunaFrVolHintSeen = AppInfo.version
            volHint = VolHint()
        }
    }

    // MARK: 音量键提示弹窗（参考项目 AiButtonIntroModal）

    /// 点 LUNA.FR 待机按钮：本版本还没看过提示就先弹出，关掉后再开始分析（参考项目 lunaFrame.onStartScan）。
    func tapLunaIdle() {
        if settings.lunaFrVolHintSeen != AppInfo.version {
            settings.lunaFrVolHintSeen = AppInfo.version
            volHint = VolHint(startScan: true)
        } else { startGuide() }
    }
    /// 收起动画 220 ms 结束后才移除并执行后续（原版 dismiss 的 withEndAction）。
    func dismissVolHint(invokeCallback: Bool = true) {
        guard var h = volHint, !h.closing else { return }
        h.closing = true; volHint = h
        Task {
            try? await Task.sleep(for: .milliseconds(220))
            volHint = nil
            if invokeCallback, h.startScan { startGuide() }
        }
    }
    /// LUNA.FR 待机按钮是否显示（参考项目 syncLunaFrameUi：X2D 开机画面期间隐藏，分析中换成引导界面）。
    var showsLunaIdle: Bool { guide == nil && boot == .off && intro == nil }
    func replayIntro() {
        sheet = nil; panel = nil; engine.stop(); intro = .replay
    }
    func toggleFilters() {
        if panel == .filters, !lutMode { panel = nil; filterListOpen = false }
        else { lutMode = false; panel = .filters; filterListOpen = false }
    }
    func toggleLUTs() {
        if panel == .filters, lutMode { panel = nil; filterListOpen = false }
        else { lutMode = true; panel = .filters; filterListOpen = false }
    }
    func toggleFilterList() { guard panel == .filters else { return }; filterListOpen.toggle() }
    func collapseFilterList() { filterListOpen = false }
    var tilt: Float { motion.roll }
    func powerOn() {
        guard isX2D, boot == .standby else { return }
        boot = .running(Date()); Haptics.shutter()   // 原版开机动画没有声音
        Task { try? await Task.sleep(for: .seconds(BootScreen.duration)); boot = .off; settings.x2dBooted = true }
    }
    func resetBoot() { settings.x2dBooted = false; sheet = nil; if isX2D { boot = .standby } }

    // MARK: 机身与模式

    func setBody(_ b: CameraBody) {
        guard b != settings.body else { return }
        guard !isCapturing else { say(tr("Đang chụp, thử lại sau giây lát")); return }
        panel = nil; stopGuide()
        settings.body = b
        if b == .x2d, mode == .pano { settings.mode = .normal }
        boot = b == .x2d && !settings.x2dBooted ? .standby : .off
        Haptics.tick()
    }
    func toggle169() {
        guard !isCapturing else { say(tr("Đang chụp, thử lại sau giây lát")); return }
        settings.wide169.toggle(); if settings.wide169, mode == .up { settings.mode = .normal }
        stopGuide()
    }

    /// 打开或关闭一种模式。互斥关系和提示文字与参考项目各 toggle 函数相同。
    func toggle(_ m: CaptureMode) {
        guard !isCapturing else { say(tr("Đang chụp, thử lại sau giây lát")); return }
        let old = mode
        if m == old {
            settings.mode = .normal
            switch m {
            case .fast: say(tr("Đã tắt Chụp nhanh")); case .double: say(tr("Đã tắt phơi sáng kép")); case .pano: say(tr("Đã tắt Panorama XPAN")); default: break }
            return
        }
        if m == .hqRaw, !rawAvailable { say(tr("Ống kính đang chọn không có RAW")); return }
        if m == .hqRaw, let s = stop, s.factor != 1, let native = stops.first(where: { $0.deviceID == s.deviceID && $0.factor == 1 }) {
            choose(native)
            say(T("RAW 只能在这颗镜头的原始焦段拍摄，已切回去"))
        }
        if m == .pano, isX2D { say(tr("Panorama XPAN chỉ khả dụng ở chế độ XPAN")); return }
        if m == .up, isX2D, settings.wide169 { return }
        if m == .double, old != .normal { say(tr("Phơi sáng kép chỉ dùng ở chế độ ảnh thường: hãy tắt Chụp nhanh / HQ / Night ART / Live Art trước")); return }
        if m == .liveArt, !engine.supportsLive { say(T("这颗镜头不支持实况照片")); return }
        settings.mode = m; stopGuide()
        if m == .pano { pano = Pano() }
        switch m {
        case .hq, .hqRaw, .up:
            switch old { case .longExp: say(tr("Đã tắt phơi sáng lâu (HQ dùng bộ ghép riêng)")); case .night: say(tr("Đã tắt thiếu sáng (HQ dùng bộ ghép riêng)")); case .liveArt: say(tr("Đã tắt Live Art (HQ / RAW / UP không đi cùng Live Art)")); default: break }
            show(m == .up ? "ULTRA PIXEL" : "REAL DETAILS")
        case .fast: say(tr("Chụp nhanh bật: ưu tiên tốc độ tối đa · dùng ISP của máy"))
        case .longExp: show("LONG EXPOSURE"); say(tr("Đặt máy lên chân đế hoặc chỗ vững, bấm chụp rồi bấm lại để dừng"))
        case .night:
            switch old { case .longExp: say(tr("Đã tắt phơi sáng lâu (không đi cùng thiếu sáng)")); case .hq, .hqRaw, .up: say(tr("Đã tắt chế độ chất lượng cao (thiếu sáng dùng bộ ghép riêng)")); case .liveArt: say(tr("Đã tắt Live Art (không đi cùng Night ART)")); default: break }
        case .liveArt:
            let off: String? = old.isHQ ? "HQ / RAW / UP" : old == .night ? tr("Thiếu sáng") : old == .longExp ? tr("Phơi sáng lâu") : old == .fast ? tr("Chụp nhanh") : nil
            say(off.map { tr("Live Art bật · đã tắt {0}", $0) } ?? tr("Live Art: ảnh thường sẽ kèm ~3s chuyển động"))
        case .double: say(tr("Phơi sáng kép: chụp ảnh thứ nhất"))
        case .pano: say(tr("Panorama XPAN bật · full cảm biến 65:24 (thử nghiệm)"))
        case .normal: break }
        Haptics.tick()
    }
    /// X2D 机身模式按钮的列表。
    var modeList: [CaptureMode] { var l: [CaptureMode] = [.normal, .fast, .hq, .hqRaw, .up, .night, .liveArt, .double]; if settings.wide169 { l.removeAll { $0 == .up } }; return l }
    func pickMode(_ m: CaptureMode) {
        showModes = false
        if m == .night { sheet = .nightArt; return }
        if m == mode { return }
        if m == .normal { settings.mode = .normal } else { if m == .double { settings.mode = .normal }; toggle(m) }
    }
    func cycleNight() { let s = CapturePlan.nightSteps; settings.nightSeconds = s[((s.firstIndex(of: settings.nightSeconds) ?? 1) + 1) % s.count]; Haptics.tick() }
    func cycleFlash() {
        guard engine.hasFlash else { say(tr("Ống kính đang chọn không có đèn flash")); return }
        settings.flash = (settings.flash + 1) % 3
        say([tr("Flash: tắt"), tr("Flash: bật (đèn chớp khi chụp)"), tr("Flash: luôn bật (đèn sáng liên tục)")][settings.flash]); Haptics.tick()
    }
    /// 与参考项目相同：0 自动、1 开、2 关，按 自动 → 关 → 开 循环。
    func cycleHDR() { settings.hdr = settings.hdr == 0 ? 2 : settings.hdr == 2 ? 1 : 0; say([tr("LUNA. HDR: Tự động"), tr("LUNA. HDR: Bật"), tr("LUNA. HDR: Tắt")][settings.hdr]); Haptics.tick() }
    func cycleStar() { setStar((settings.star + 1) % 4) }
    func setStar(_ i: Int) { settings.star = i; Haptics.tick() }
    private func dropDouble() { if let d = doubleBase { Scratch.remove([d.path]) }; doubleBase = nil; doubleOverlay = nil }

    private func scanned(_ h: HDRReading) {
        hdrReading = h
        guard settings.hdr == 0 else { return }
        if h.needed { hits += 1; misses = 0; if hits >= 2 || h.probability >= 0.9 { hdrActive = true } } else { misses += 1; hits = 0; if misses >= 3 { hdrActive = false } }
    }

    // MARK: 色彩

    func selectFilter(_ i: Int) {
        guard Filters.names.indices.contains(i) else { return }
        var s = settings; s.look = LookState(); s.look.filter = i
        if s.presetID != nil { s.cam = CamParams() }
        s.presetID = nil; if Filters.names[i] == "Vivo FILM" { s.seenVivoFilm = true }
        settings = s; lutMode = false; Haptics.tick(); Sounds.filterTick(settings)
    }
    func selectPreset(_ p: Preset) {
        var s = settings; s.look = LookState(); s.look.base = [p.look]; s.look.tone = p.look.tone; s.look.color = p.look.color
        s.cam = p.cam; s.presetID = p.id; library.prepare(p.look.lutID); settings = s; lutMode = false; Haptics.tick(); Sounds.filterTick(settings)
    }
    func selectLUT(_ id: String?) {
        guard library.prepare(id) else { say(T("这个 LUT 文件已损坏，请删除后重新导入")); return }
        var s = settings; s.look = LookState(); s.look.lutID = id; if s.presetID != nil { s.cam = CamParams() }; s.presetID = nil; settings = s; Haptics.tick(); Sounds.filterTick(settings)
    }
    func importLUTs(_ u: [URL]) {
        guard !importing else { say(tr("Đang xử lý LUT, vui lòng chờ…")); return }
        importing = true
        Task { let r = await library.importLUTs(u); importing = false; lutMode = true; if let e = r.added.last { selectLUT(e.id) }
            say((r.added.isEmpty ? [] : [T("已导入 {0} 个 LUT", r.added.count)]).joined() + (r.failures.isEmpty ? "" : "\n" + r.failures.joined(separator: "\n"))) }
    }
    func deleteLUT(_ e: LUTEntry) { if settings.look.lutID == e.id { selectLUT(nil) }; library.removeLUT(e.id); say(tr("Đã xoá LUT \"{0}\"", e.name)) }
    func savePreset(_ n: String) {
        let p = Preset(name: n, look: settings.look, cam: settings.cam)
        library.presets.append(p); selectPreset(p); say(tr("Đã lưu bộ lọc \"{0}\". Giữ vào tên bộ lọc để đổi tên hoặc xoá.", n))
    }
    func overwrite(_ p: Preset) {
        guard settings.presetID == p.id, let i = library.presets.firstIndex(where: { $0.id == p.id }) else { say(tr("Hãy chọn bộ lọc này trước, chỉnh sửa rồi mới ghi đè.")); return }
        library.presets[i].look = settings.look; library.presets[i].cam = settings.cam; selectPreset(library.presets[i]); say(tr("Đã cập nhật bộ lọc \"{0}\"", p.name))
    }
    func deletePreset(_ p: Preset) { library.presets.removeAll { $0.id == p.id }; if settings.presetID == p.id { selectFilter(0) } }
    func resetEdit() { settings.cam = CamParams(); settings.look.adjust = AdjustState() }

    // MARK: 镜头、对焦

    func choose(_ s: ZoomStop, zoom z: Double = 1, fromGuide: Bool = false) {
        guard !isCapturing else { return }
        if !fromGuide { stopGuide() }
        if s == stop { setZoom(z); return }
        stop = s; zoom = z; lensFx += 1; Haptics.tick(); syncFinder()
        if settings.transition == 1, settings.sound {
            Sounds.play(.lensClose, settings)
            Task { try? await Task.sleep(for: .milliseconds(450)); Sounds.play(.lensOpen, settings, volume: 0.8) }
        }
        if mode == .hqRaw, s.factor != 1 { settings.mode = .hq; say(T("这个焦段不能出 RAW，已改回 LUNA. HQ")) }
        Task { do { try await engine.start(stop: s, live: mode == .liveArt); restoreControls() } catch { say(error.localizedDescription) } }
    }
    func setZoom(_ z: Double) { guard !isCapturing else { return }; zoom = clamp(z, 1, 8 / max(1, Double(stop?.factor ?? 1))); syncFinder() }
    /// p：取景框内的归一化坐标。
    func tapFocus(_ p: CGPoint) {
        guard !isCapturing, boot == .off else { return }
        if settings.cam.focus != nil { settings.cam.focus = nil }
        let visible = min(1, (4.0 / 3.0) / format.ratio), z = zoom
        let x = 0.5 + (p.x - 0.5) / z, y = 0.5 + (p.y - 0.5) * visible / z
        engine.focus(at: CGPoint(x: x, y: y), meter: !manual)
        focusMark = p; Haptics.tick(); markTask?.cancel()
        markTask = Task { try? await Task.sleep(for: .seconds(1.6)); if !Task.isCancelled { focusMark = nil } }
    }
    /// X2D 拨盘：曝光补偿或手动对焦。
    func dial(_ steps: Int) {
        if settings.dialFocus {
            // 向右拨对近处，向左拨到头回到自动对焦（与参考项目相同）
            let f = (settings.cam.focus ?? readout.lensPosition) - Float(steps) / 24
            settings.cam.focus = f > 1.001 ? nil : clamp(f, 0, 1)
        }
        else { settings.cam.ev = clamp(((settings.cam.ev * 3).rounded() + Float(steps)) / 3, -3, 3) }
        Haptics.tick(); Sounds.filterTick(settings)
    }
    func resetDial() { if settings.dialFocus { settings.cam.focus = nil } else { settings.cam.ev = 0 }; Haptics.tick(); Sounds.filterTick(settings) }

    // MARK: 快门

    func shutter() {
        guard intro == nil else { return }
        if boot == .standby { if UIAccessibility.isVoiceOverRunning { powerOn() }; return }
        guard boot == .off else { return }
        if countdown != nil { cancelTimer(); return }
        if stack != nil || pano.phase == .sweeping { stopEarly = true; stack?.stopping = true; return }
        guard access == .granted, !isCapturing else { return }
        // 原版胶片冲洗：处理完成前不能拍下一张；快门帘模式可以连拍
        if settings.captureFx == 0, developing > 0 { say(tr("Đang chụp, thử lại sau giây lát")); return }
        if settings.timer, timerSeconds >= 0.25 { startTimer() } else { Task { await fire() } }
    }
    func cancelTimer() { timerTask?.cancel(); timerTask = nil; countdown = nil; Sounds.stop(.timerRun) }
    private func startTimer() {
        let end = Date().addingTimeInterval(timerSeconds)
        if settings.sound { Sounds.play(.timerRun, settings, volume: 0.25, rate: 0.82, loop: true) }
        timerTask = Task {
            while true {
                let left = end.timeIntervalSinceNow; if left <= 0 { break }
                countdown = left
                try? await Task.sleep(for: .milliseconds(40)); if Task.isCancelled { return }
            }
            countdown = nil; timerTask = nil; timerSeconds = 0; Sounds.stop(.timerRun)
            await fire()
        }
    }

    private func job(_ q: DevelopRequest, _ s: CapturedShot?) -> DevelopJob {
        var j = DevelopJob(request: q, settings: settings); j.request.look = settings.look; j.request.star = settings.star; j.request.evStops = Double(settings.cam.ev)
        j.request.hdrAlgorithm = settings.hdrAlgorithm
        if let s { j.metadata = s.metadata; j.dng = settings.saveRAW || settings.mode == .hqRaw ? s.raw : nil; j.original = s.processed.first; j.liveMovie = s.liveMovie }
        return j
    }
    private func facts(_ m: [String: Any], rotation: Int, zoom z: Double? = nil) -> ShotFacts {
        let e = m[kCGImagePropertyExifDictionary as String] as? [String: Any] ?? [:]
        let iso = (e[kCGImagePropertyExifISOSpeedRatings as String] as? [NSNumber])?.first?.intValue ?? Int(readout.iso)
        return ShotFacts(seconds: (e[kCGImagePropertyExifExposureTime as String] as? NSNumber)?.doubleValue ?? readout.seconds, iso: max(1, iso), aperture: (e[kCGImagePropertyExifFNumber as String] as? NSNumber)?.doubleValue ?? Double(readout.aperture), focal35: Double(stop?.focal35 ?? 24), zoom: z ?? zoom, rotation: rotation)
    }

    private func fire() async {
        isCapturing = true; stopEarly = false; panel = nil; stopGuide()
        Haptics.shutter()
        let m = mode
        if m != .pano { finder.update { $0.frozen = !m.isNight }; fx += 1 }; started = Date()
        // 参考项目：HQ / UP / HQ RAW 用机械快门声，“快门帘”效果用帘幕声（X2D 有自己的一种），全景每拍一帧单独响一次
        if m.isHQ { Sounds.mechHQ(settings) } else if m != .pano { if settings.captureFx == 1 { Sounds.curtain(settings) } else { Sounds.shutter(settings) } }
        do {
            switch m {
            case .night, .longExp: try await captureStack(long: m == .longExp)
            case .pano: try await capturePano()
            default: try await captureFrames(m) }
        } catch { say(error.localizedDescription); if m == .pano { pano = Pano(wanted: pano.wanted) } }
        // 原版胶片冲洗：取景保持定格，等 LUNA 处理并保存完成后才恢复
        if settings.captureFx == 0 { await tail?.value }
        stack = nil; finder.update { $0.frozen = false }; isCapturing = false
    }

    private func captureFrames(_ m: CaptureMode) async throws {
        let s = settings, r = readout, iso = Int(r.iso), up = m == .up, raw = m == .hqRaw, flash = s.flash == 1
        let algo = flash || s.cam.isManualExposure ? (m == .normal ? 1 : s.normalAlgorithm) : s.normalAlgorithm
        // HDR 条件与参考项目相同：非快拍、非 RAW、无闪光、非手动曝光
        let hdr = hdrActive && m != .fast && !raw && !flash && !s.cam.isManualExposure && m != .liveArt ? hdrReading : nil
        var base = 1, kind0 = DevelopRequest.Kind.single, raw0 = raw
        switch m {
        case .fast: kind0 = .fast
        case .hq, .hqRaw, .up: base = CapturePlan.multiFrames(x2d: isX2D, up: up, raw: raw); kind0 = up ? (s.upDeviceISP ? .upDevice : .up) : .hq
        case .liveArt: break
        default:
            // 原版「自动 / Extensions」优先厂商静帧（MFNR + HDR）。iOS 没有 Camera2 Extensions，
            // 用质量优先的系统静帧顶上，再由 LUNA 上色。RAW 1× 和连拍只在用户选中时走。
            if algo == 2, rawAvailable { base = CapturePlan.normalFrames(x2d: isX2D, iso: iso); kind0 = .burst; raw0 = true }
            else if algo == 2 || algo == 3 { base = CapturePlan.normalFrames(x2d: isX2D, iso: iso); kind0 = .burst }
            else { kind0 = .device }
            if hdr != nil { base = CapturePlan.hdrBaseFrames(iso: iso); kind0 = .hdr; raw0 = false } }
        let kind = kind0, rawFrames = raw0
        let extra = hdr.map { [$0.midEV, $0.shortEV].filter { $0 < -0.05 } } ?? []
        var evs = [Float](repeating: 0, count: base); evs += extra
        let shasta = rawFrames && hdrActive && !s.cam.isManualExposure; if shasta { evs.append(-1.8) }

        var shots: [CapturedShot] = []
        if evs.count == 1 {
            let t: CameraEngine.Shot = .single(speed: m == .fast, flash: flash ? .on : .off, raw: s.saveRAW, live: m == .liveArt)
            shots = [try await engine.capture(t)]
        } else {
            // 多帧拍摄期间锁定曝光，避免相邻帧亮度跳变
            if !s.cam.isManualExposure { await engine.lockExposure(seconds: r.seconds, iso: r.iso) }
            defer { if !s.cam.isManualExposure { engine.setAutoExposure(); engine.setBias(s.cam.ev) }; if s.cam.focus == nil { engine.unlockFocus() } }
            if up, s.upDeviceISP { for _ in evs { shots.append(try await engine.capture(.processed)) } }
            else if rawFrames {
                // Bayer RAW 在 iOS 上只能速度优先，保留包围拍摄
                var left = evs[...]
                while !left.isEmpty {
                    let c = Array(left.prefix(max(1, engine.maxBracket))); left = left.dropFirst(c.count)
                    do { shots.append(try await engine.capture(.rawBracket(c))) } catch { if shots.isEmpty { throw error }; break }
                }
            } else {
                // 原版静帧是 TEMPLATE_STILL_CAPTURE、JPEG 95。同一曝光和 HDR 暗帧都一张张质量优先拍，不用速度包围。
                var locked = Float(0)
                for ev in evs {
                    if !s.cam.isManualExposure, abs(ev - locked) >= 0.05 {
                        await engine.lockExposure(seconds: r.seconds * pow(2, Double(ev)), iso: r.iso)
                        locked = ev
                    }
                    do { shots.append(try await engine.capture(.single(speed: false, flash: .off, raw: false, live: false))) } catch { if shots.isEmpty { throw error }; break }
                }
            }
        }
        if settings.captureFx == 1 { finder.update { $0.frozen = false } }
        var all = CapturedShot(); all.processed = shots.flatMap(\.processed); all.bayer = shots.flatMap(\.bayer); all.metadata = shots[0].metadata; all.raw = shots[0].raw; all.liveMovie = shots[0].liveMovie
        let role = m == .double ? (doubleBase == nil ? 1 : 2) : 0, second = role == 2 ? doubleBase : nil
        if role == 2 { doubleBase = nil; doubleOverlay = nil }
        let shot = all, f0 = facts(shot.metadata, rotation: 0), n = base, tone = hdr?.tone ?? 0.82
        let model = job(DevelopRequest(kind: kind, frames: [], facts: f0), shot)
        develop({ [lab] progress in
            var j = model; j.isDoubleBase = role == 1; j.request.doubleBase = second.map { ($0.path, $0.rotation) }
            var frames: [String] = [], rot = 0
            for d in shot.processed { let x = try FrameCodec.store(d); if frames.isEmpty { rot = x.rotation }; frames.append(x.path) }
            j.request.facts.rotation = rot
            if !extra.isEmpty {
                // 包围曝光可能少一两张：有暗帧才按 HDR 处理
                let b = Array(frames.prefix(n)), dark = Array(frames.dropFirst(n))
                j.request.frames = b; j.request.hdrFrames = dark; j.request.hdrEVs = [0] + extra.prefix(dark.count); j.request.hdrTone = tone
                if kind == .hq, !dark.isEmpty { j.request.kind = .hqHdr }
            } else if shasta, frames.count > n { j.request.frames = Array(frames.prefix(n)); Scratch.remove(Array(frames.dropFirst(n))) } else { j.request.frames = frames }
            if rawFrames, let f = shot.bayer.first?.facts { j.request.raw = shot.bayer.map(\.path); j.request.rawFacts = f; j.request.shastaEV = shasta && shot.bayer.count > n ? -1.8 : 0 }
            return try await lab.run(j, progress: progress)
        }, then: { [weak self] d in
            guard let self else { return false }
            if role == 1 {
                guard mode == .double, let p = d.basePath else { d.basePath.map { Scratch.remove([$0]) }; return false }
                doubleBase = (p, d.rotation); doubleOverlay = d.image; return false
            }
            return true
        })
    }

    /// 弱光合成与长曝光：连续拍摄，边拍边叠加。
    private func captureStack(long: Bool) async throws {
        let s = settings, r = readout, total = long ? Double(CapturePlan.longExposureMaxSeconds) : Double(s.nightSeconds), steady = motion.isSteady
        if !long, s.nightDevice {
            // 交给系统处理：iOS 不开放夜间模式接口，使用最高质量的单张
            let x = try await engine.capture(.single(speed: false, flash: .off, raw: false, live: false)), j0 = job(DevelopRequest(kind: .device, frames: [], facts: facts(x.metadata, rotation: 0)), x)
            develop({ [lab] p in var j = j0; let f = try FrameCodec.store(x.processed[0]); j.request.frames = [f.path]; j.request.facts.rotation = f.rotation; return try await lab.run(j, progress: p) }); return
        }
        if !s.cam.isManualExposure {
            let boost = long ? 1 : finder.snapshot(maxSide: 96).map(CapturePlan.nightBoost) ?? 4
            let e = long ? CapturePlan.longExposure(meteredSeconds: r.seconds, iso: Double(r.iso), limits: limits) : CapturePlan.night(meteredSeconds: r.seconds, iso: Double(r.iso), boost: boost, steady: steady, limits: limits)
            await engine.lockExposure(seconds: e.seconds, iso: e.iso)
        }
        defer { if !s.cam.isManualExposure { engine.setAutoExposure(); engine.setBias(s.cam.ev) }; if s.cam.focus == nil { engine.unlockFocus() } }
        if !long, !steady { try await Task.sleep(for: .milliseconds(300)) }
        stack = Stack(long: long, total: total)
        // 参考项目 nightFx.onSecond：曝光期间每秒一声轻“嗒”，结束时再响一次快门（音量 0.8、音调 0.9）
        let ticker = Task { [settings] in while !Task.isCancelled { try? await Task.sleep(for: .seconds(1)); if Task.isCancelled { break }; if settings.sound { Sounds.play(.tick, settings, volume: 0.45) } } }
        defer { ticker.cancel(); Sounds.shutter(settings, volume: 0.8, rate: 0.9) }
        let t0 = Date(); var stacker: FrameStack?, first: CapturedShot?, n = 0, bad = 0, rot = 0
        while n == 0 || (n < 240 && !stopEarly && Date().timeIntervalSince(t0) < total) {
            do {
                let x = try await engine.capture(.stackFrame), d = x.processed[0]
                let f = try await Task.detached(priority: .userInitiated) { try FrameCodec.store(d) }.value
                if stacker == nil { rot = f.rotation; first = x; stacker = FrameStack(longExposure: long, zoom: zoom, rotation: rot) }
                stacker?.add(f.path); n += 1; stack?.frames = n
                while (stacker?.pending ?? 0) > 3 { try await Task.sleep(for: .milliseconds(20)) }     // 处理跟不上时放慢拍摄，避免文件堆积
            } catch { bad += 1; if bad > 3 || n == 0 { stacker?.cancel(); throw error } }
        }
        guard let stacker, let first else { return }
        var q = DevelopRequest(kind: .stack, frames: [], facts: facts(first.metadata, rotation: rot)); q.stack = stacker
        var j = job(q, first); j.dng = nil
        let done = j; develop({ [lab] in try await lab.run(done, progress: $0) })
    }

    // MARK: 全景

    private func capturePano() async throws {
        let r = readout
        let half = atan(tan(engine.horizontalFOV() * .pi / 360) / (Double(stop?.factor ?? 1) * zoom)), fov = clamp(half * 360 / .pi, 28, 84), target = CapturePlan.panoSweep(horizontalFOV: fov)
        if !manual { await engine.lockExposure(seconds: r.seconds, iso: r.iso) }
        sweep = (0, 0, 0, nil)
        motion.onSweep { [weak self] y, p, o in Task { @MainActor in
            guard let self, self.pano.phase == .sweeping else { return }
            self.sweep.yaw += y; self.sweep.pitch += p; self.sweep.roll += o
            if abs(self.sweep.pitch) > 10.5 || abs(self.sweep.roll) > 12.5 { self.sweep.abort = tr("Đã dừng Panorama: máy bị lệch lên/xuống quá mức") }
            let d = Double(self.pano.direction); if d != 0, self.sweep.yaw * d < -6 { self.sweep.abort = tr("Đã dừng Panorama: đổi hướng đột ngột") }
            self.pano.progress = d == 0 ? 0 : clamp(self.sweep.yaw * d / target, 0, 1); self.pano.pitch = self.sweep.pitch } }
        defer { motion.onSweep(nil); if !manual { engine.setAutoExposure(); engine.setBias(settings.cam.ev) }; if settings.cam.focus == nil { engine.unlockFocus() } }
        pano.phase = .sweeping; pano.direction = pano.wanted; pano.progress = 0; pano.frames = 0
        var frames: [(path: String, yaw: Double, pitch: Double, roll: Double)] = [], first: CapturedShot?, rot = 0, idle = Date()
        while frames.count < CapturePlan.panoFrames, !stopEarly, sweep.abort == nil {
            if pano.progress >= Double(frames.count) / Double(CapturePlan.panoFrames - 1) {
                Sounds.shutter(settings, volume: 0.65, rate: 1.05)
                let a = sweep, x = try await engine.capture(.stackFrame, levelCapture: false), b = sweep, d = x.processed[0]
                let f = try await Task.detached(priority: .userInitiated) { try FrameCodec.store(d) }.value
                if first == nil { first = x; rot = f.rotation }
                frames.append((f.path, (a.yaw + b.yaw) / 2, (a.pitch + b.pitch) / 2, (a.roll + b.roll) / 2)); pano.frames = frames.count; idle = Date(); Haptics.tick()
            }
            if Date().timeIntervalSince(idle) > 12 { break }
            try await Task.sleep(for: .milliseconds(12))
        }
        if let a = sweep.abort { Scratch.remove(frames.map(\.path)); pano = Pano(wanted: pano.wanted); say(a); return }
        guard frames.count >= 2, let first else { Scratch.remove(frames.map(\.path)); pano = Pano(wanted: pano.wanted); return }
        pano.phase = .stitching(0)
        var j = job(DevelopRequest(kind: .single, frames: [], facts: facts(first.metadata, rotation: rot)), first); j.pano = (frames, fov); j.dng = nil; j.original = nil
        let done = j
        develop({ [lab] p in try await lab.run(done, progress: p) }, then: { [weak self] _ in self?.say(tr("Đã lưu Panorama XPAN siêu điểm ảnh")); return true }, finally: { [weak self] in if let self { self.pano = Pano(wanted: self.pano.wanted) } })
    }

    /// 成片任务排队逐个处理，防止同时展开多张大图。退到后台也会尽量做完。
    private func develop(_ work: @escaping @Sendable (@escaping @Sendable (Int) -> Void) async throws -> Developed, then: ((Developed) -> Bool)? = nil, finally: (() -> Void)? = nil) {
        developing += 1
        let previous = tail, bg = UIApplication.shared.beginBackgroundTask()
        tail = Task {
            await previous?.value; percent = 1
            let report: @Sendable (Int) -> Void = { p in Task { @MainActor [weak self] in guard let self else { return }; self.percent = max(1, min(99, p)); if case .stitching = self.pano.phase { self.pano.phase = .stitching(p) } } }
            do {
                let d = try await Task.detached(priority: .userInitiated) { try await work(report) }.value
                if then?(d) ?? true {
                    if let o = last?.basePath { Scratch.remove([o]) }
                    last = d; thumbTick += 1; publish(d); if let n = d.note { say(n) }
                }
            } catch { say(tr("Lỗi xử lý ảnh: {0}", error.localizedDescription)) }
            finally?(); developing -= 1; countRemaining(); if developing == 0 { started = nil }
            if developing == 0 { doneFlash = true; Task { try? await Task.sleep(for: .seconds(1)); doneFlash = false } }
            UIApplication.shared.endBackgroundTask(bg)
        }
    }
    private func publish(_ d: Developed) {
        guard let u = SharedStore.latestPhotoURL else { return }
        let k = min(1, 900 / max(d.image.size.width, d.image.size.height)), z = CGSize(width: d.image.size.width * k, height: d.image.size.height * k), f = UIGraphicsImageRendererFormat(); f.scale = 1
        let small = UIGraphicsImageRenderer(size: z, format: f).image { _ in d.image.draw(in: CGRect(origin: .zero, size: z)) }
        try? small.jpegData(compressionQuality: 0.85)?.write(to: u, options: .atomic)
        SharedStore.latest = .init(caption: "\(d.caption.focal)mm · \(d.caption.aperture) · ISO \(d.caption.iso)", body: settings.isX2D ? "X2D II" : "XPAN 65:24"); SharedStore.reload()
    }
    func saveFramed() { guard let d = last, d.basePath != nil else { return }; let s = settings; Task { do { try await Task.detached { [lab] in try await lab.saveFramed(d, settings: s) }.value; say(T("相框照片已保存")) } catch { say(error.localizedDescription) } } }
    /// 冷启动后从 App Group 的 latest.jpg 恢复缩略图，点开仍能看最近一张。
    private func restoreThumb() {
        guard last == nil, let u = SharedStore.latestPhotoURL, let img = UIImage(contentsOfFile: u.path) else { return }
        let cap = Caption(device: settings.device, body: isX2D ? "X2D II" : "XPAN", facts: ShotFacts(seconds: 0, iso: 0, aperture: 0, focal35: 0, zoom: 1, rotation: 0))
        last = Developed(image: img, caption: cap, note: nil, date: Date())
    }

    // MARK: LUNA.FR 构图引导

    func startGuide(skipOrientation: Bool = false, recon: Bool = false) {
        guard !isCapturing, boot == .off, mode != .pano, let stop else { return }
        guard let b = finder.snapshot(maxSide: 480) else { say(tr("Đang chuẩn bị khung ngắm, vui lòng thử lại")); return }
        if !recon { guideTask?.cancel(); motion.onSweep(nil); guideState.recon = false; if guide == nil { guideState.offset = 0; guideState.previous = nil } }
        guide = Guide(phase: .scanning(tr("Giữ thiết bị ổn định...")))
        if !recon, settings.sound { Sounds.play(.frameAI, settings, volume: 0.92) }
        quietFocusUntil = Date().addingTimeInterval(2)
        let off = guideState.offset, r0 = Double(roll), p0 = Double(pitch), f = format, z = zoom, eq = max(12, focal35), tele = stops.last.flatMap { $0.ratio >= 2 ? $0 : nil }
        let portrait = abs(r0) > 45, up = portrait ? (r0 > 0 ? 90 : 270) : 0, tilt = portrait ? r0 - (r0 > 0 ? 90 : -90) : r0
        let top = tele == nil ? min(1.48, max(ratio, stop.ratio * 4)) : max(tele!.ratio * 2.2, ratio), maxZ = tele == nil ? clamp(z * top / ratio, z, 4) : min(z * top / ratio, z * 7.5)
        let first = isX2D && !skipOrientation && off == 0, geminiKey = settings.geminiKey
        guideTask = Task {
            let t0 = Date()
            let (o, l) = await Task.detached(priority: .userInitiated) { () -> (OrientationAdvice?, [FrameAdvice]) in
                if first { let o = LunaFrame.orientation(b, pitch: p0, uprightCW: up); if o.confidence >= 0.68, o.portrait != portrait { return (o, []) } }
                return (nil, LunaFrame.analyze(b, format: f, zoom: z, maxZoom: maxZ, focal35: eq, offset: off, roll: tilt, pitch: p0, uprightCW: up, allowRecon: !recon, tele: tele.map { Double($0.focal35) }, geminiKey: geminiKey))
            }.value
            try? await Task.sleep(for: .seconds(max(0, (o == nil ? 0.78 : 0.42) - Date().timeIntervalSince(t0))))
            if Task.isCancelled { return }
            if let o { guide = Guide(phase: .orient(portrait: o.portrait)); return }
            guard var a = l.first else { guide = nil; return }
            if a.recon != 0, !recon, !guideState.recon {
                guideState.recon = true
                // 主体太大或信息不足：先退到 1× 或超广角再分析一次
                let wide = stops.first { $0.ratio < 0.85 }, main = stops.first { $0.ratio == 1 }
                let t = a.recon == 2 ? (stop.ratio > 1.15 ? main : wide) : (stop.ratio > 1.15 ? main : zoom > 1.05 ? stop : wide)
                if let t { guide?.phase = .scanning(t.ratio < 0.85 ? tr("Đang mở rộng góc để đọc thêm chi tiết...") : tr("Đang lùi về 1× để đọc thêm chi tiết...")); choose(t, fromGuide: true); try? await Task.sleep(for: .milliseconds(900)); if Task.isCancelled { return } }
                startGuide(skipOrientation: true, recon: true); return
            }
            if a.optimal { guide = Guide(phase: .optimal, advice: a); Sounds.play(.locked, settings, volume: 0.92); return }
            let lo = stops.first?.ratio ?? 1; guideState.ratio = clamp(ratio * Double(a.zoom), lo, top)
            if a.zoomOut, guideState.ratio >= ratio * 0.96 { a.caption = tr("Đã ở góc rộng nhất, hãy lùi nhẹ 1 bước") }
            let h = clamp(2 * atan(18 / eq), 0.18, 1.95), v = clamp(2 * atan(tan(h / 2) / clamp(f.ratio, 0.6, 3)), 0.10, 1.45)
            guideState.h = h; guideState.v = v; guideState.pan = (Double(a.x) - 0.5) * h; guideState.tilt = (Double(a.y) - 0.5) * v; guideState.hold = 0; guideState.pitch0 = pitch
            guide = Guide(phase: .guiding, advice: a, dx: clamp(guideState.pan / max(0.06, h * 0.42), -1, 1), dy: clamp(guideState.tilt / max(0.04, v * 0.42), -1, 1), zoomText: LensMath.label(guideState.ratio) + "×")
            motion.onSweep { [weak self] y, p, _ in Task { @MainActor in self?.track(y * .pi / 180, p * .pi / 180) } }
        }
    }
    private func track(_ yaw: Double, _ tilt: Double) {
        guard var g = guide, g.phase == .guiding, let a = g.advice else { return }
        let h = guideState.h, v = guideState.v
        guideState.pan = clamp(guideState.pan - yaw, -h * 0.85, h * 0.85); guideState.tilt = clamp(guideState.tilt - tilt, -v * 0.85, v * 0.85)
        g.dx = g.dx * 0.55 + clamp(guideState.pan / max(0.06, h * 0.42), -1, 1) * 0.45; g.dy = g.dy * 0.55 + clamp(guideState.tilt / max(0.04, v * 0.42), -1, 1) * 0.45
        let art = a.rollMode == 2 || a.rollMode == 3, rollOK = art ? abs(roll - a.roll) <= 3 : abs(roll) <= 2.2, p = pitch, p0 = guideState.pitch0
        let elevOK = a.elevation == 1 ? p >= 10 || p - p0 >= 9 : a.elevation == 2 ? p <= -18 || p0 - p >= 9 : a.elevation == 3 ? abs(p) <= 6.5 : true
        var parts: [String] = []
        if !rollOK { parts.append(a.rollMode == 2 ? tr("Nghiêng +{0}° góc nghệ thuật", Int(abs(a.roll))) : a.rollMode == 3 ? tr("Nghiêng -{0}° góc nghệ thuật", Int(abs(a.roll))) : tr(roll > 0 ? "Xoay phải {0}° cho thẳng" : "Xoay trái {0}° cho thẳng", max(2, Int(abs(roll))))) }
        if !elevOK { parts.append([tr("Hạ thấp máy, hướng lên nhẹ"), tr("Nâng cao máy, góc 45°"), tr("Giữ máy ngang tầm mắt")][clamp(a.elevation - 1, 0, 2)]) }
        g.poseOK = rollOK && elevOK; g.poseText = g.poseOK ? tr(art ? "Góc nghiêng nghệ thuật chuẩn" : "Góc máy chuẩn") : parts.joined(separator: " · ")
        g.poseIcon = g.poseOK ? "✓" : !rollOK ? (a.rollMode == 2 || (a.rollMode < 2 && roll > 0) ? "↻" : "↺") : a.elevation == 1 ? "↓" : a.elevation == 2 ? "↑" : "↔"
        guideState.hold = hypot(g.dx, g.dy) < 0.17 ? guideState.hold + 1.0 / 60 : 0
        if guideState.hold >= 0.21 { g.phase = .locked; guide = g; motion.onSweep(nil); Sounds.play(.locked, settings, volume: 0.92); Haptics.confirm(); reachZoom() } else { guide = g }
    }
    /// 对准后自动变焦到建议的倍率，必要时换镜头。
    private func reachZoom() {
        let t = guideState.ratio
        guard let s = stops.last(where: { $0.ratio <= t * 1.02 }) ?? stops.first else { return }
        choose(s, zoom: max(1, t / s.ratio), fromGuide: true)
    }
    func reframe() { guideState.offset += 1; startGuide(skipOrientation: true) }
    func applyGuideFilter() {
        guard let n = guide?.advice?.filter else { return }
        if guide?.filterApplied == true { if let p = guideState.previous { settings.look = p }; guide?.filterApplied = false; return }
        guideState.previous = settings.look
        if let i = Filters.index(named: n) { selectFilter(i); guide?.filterApplied = true; say(tr("Đã áp dụng bộ lọc") + ": " + Filters.names[i]) }
    }
    // MARK: 实体按键（参考项目 canHandleVolumeHardware、triggerLunaFrameVolumeButton 等）

    /// 看照片、开着设置、开机引导或 X2D 开机画面时，按键交还给系统。
    /// 音量键提示弹窗开着时按键也交给它处理（原版 onKeyDown 先判断 aiBtnIntro.isShowing）。
    var hardwareKeysActive: Bool { volHint != nil || (sheet == nil && intro == nil && boot == .off) }
    func volumeDown(long: Bool) {
        if volHint != nil { return }        // 弹窗期间音量减不起作用（原版 onKeyDown 直接吞掉）
        guard long else { shutter(); return }
        switch guide?.phase {
        case nil: startGuide()
        case .locked?, .guiding?, .optimal?: startGuide(skipOrientation: false, recon: false)
        case .scanning?, .orient?: Haptics.tick(); stopGuide()
        }
    }
    func volumeUp(long: Bool) {
        // 弹窗期间按音量加：记为已读、直接关掉（不开始分析），并切换光圈叶片
        if volHint != nil {
            guard volHint?.closing == false else { return }
            settings.lunaFrVolHintSeen = AppInfo.version; dismissVolHint(invokeCallback: false); Haptics.tick(); cycleStar(); return
        }
        if long { guard !isCapturing else { say(tr("Đang chụp, thử lại sau giây lát")); return }; setBody(settings.body == .x2d ? .xpan : .x2d) }
        else { Haptics.tick(); cycleStar() }
    }

    func stopGuide() { guideTask?.cancel(); guideTask = nil; motion.onSweep(nil); guide = nil }
}
