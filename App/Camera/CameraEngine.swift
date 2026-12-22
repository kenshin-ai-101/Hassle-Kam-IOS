import AVFoundation
import LunaCore
import UIKit

/// 一个焦段按钮：某颗物理镜头，加上可能的数码倍率。
struct ZoomStop: Identifiable, Hashable {
    var deviceID: String
    var factor: CGFloat       // 该镜头上的 videoZoomFactor
    var ratio: Double         // 相对主摄
    var focal35: Int
    var id: String { "\(deviceID)@\(factor)" }
    var label: String { LensMath.label(ratio) }
}

struct Readout: Equatable {
    var seconds: Double = 0
    var iso: Float = 0
    var aperture: Float = 0
    var lensPosition: Float = 0
    var offset: Float = 0
    var isFocusing = false
}

enum CameraError: LocalizedError {
    case noCamera, cannotConfigure, captureFailed(String), busy
    var errorDescription: String? {
        switch self {
        case .noCamera: return T("没有找到可用的后置相机")
        case .cannotConfigure: return T("相机启动失败，请重开 App 再试")
        case .captureFailed(let s): return T("拍摄没有成功：{0}", s)
        case .busy: return T("上一张还没拍完")
        }
    }
}

/// 对 AVFoundation 的封装。所有会话与设备操作都在 `queue` 上串行执行。
/// 始终使用单颗物理镜头：系统的多摄虚拟镜头不支持手动快门、ISO 和 Bayer RAW。
final class CameraEngine: NSObject, @unchecked Sendable {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "hasslekam.camera", qos: .userInitiated)
    private let videoQueue = DispatchQueue(label: "hasslekam.video", qos: .userInteractive)
    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()

    private var input: AVCaptureDeviceInput?
    private var devices: [String: AVCaptureDevice] = [:]
    private var coordinator: AVCaptureDevice.RotationCoordinator?
    private var receivers: [Int64: PhotoReceiver] = [:]
    private var previewAngle: CGFloat = 0
    private var configured = false
    private let rawLock = NSLock()
    private var bayerReady = false

    /// 在 videoQueue 上回调。
    var onFrame: ((CVPixelBuffer) -> Void)?

    // MARK: 镜头

    func discover() -> [ZoomStop] {
        let found = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInUltraWideCamera, .builtInWideAngleCamera, .builtInTelephotoCamera],
            mediaType: .video, position: .back).devices
        devices = Dictionary(found.map { ($0.uniqueID, $0) }, uniquingKeysWith: { a, _ in a })
        guard let wide = found.first(where: { $0.deviceType == .builtInWideAngleCamera }) ?? found.first else { return [] }
        let wideFOV = Self.photoFOV(wide)
        var stops: [ZoomStop] = []
        for d in found {
            let fov = Self.photoFOV(d)
            let r = LensMath.displayRatio(fov: fov, wideFOV: wideFOV)
            let eq = LensMath.equivalentFocal(horizontalFOVDegrees: fov)
            stops.append(ZoomStop(deviceID: d.uniqueID, factor: 1, ratio: r, focal35: Int(eq.rounded())))
            // 4800 万像素主摄的中心裁切仍是原生像素，值得单独给一档
            if d === wide, d.formats.contains(where: { $0.secondaryNativeResolutionZoomFactors.contains(2) }) {
                stops.append(ZoomStop(deviceID: d.uniqueID, factor: 2, ratio: r * 2, focal35: Int((eq * 2).rounded())))
            }
            // 原版在主摄变焦上限足够时再给一档 5×，等效焦距约为主摄的 5 倍
            if d === wide, d.maxAvailableVideoZoomFactor >= 5, !stops.contains(where: { abs($0.ratio - r * 5) < 0.2 }) {
                stops.append(ZoomStop(deviceID: d.uniqueID, factor: 5, ratio: r * 5, focal35: Int((eq * 5).rounded())))
            }
        }
        return stops.sorted { $0.ratio < $1.ratio }
    }

    private static func photoFOV(_ d: AVCaptureDevice) -> Double {
        let f = d.formats.filter { $0.isHighestPhotoQualitySupported }.last ?? d.activeFormat
        return Double(f.videoFieldOfView)
    }

    // MARK: 会话

    func start(stop: ZoomStop, live: Bool) async throws {
        try await onQueue { [self] in
            if !configured { try configure(stop, live: live) } else { try switchInput(stop); photoOutput.isLivePhotoCaptureEnabled = live && photoOutput.isLivePhotoCaptureSupported }
            if photoOutput.isAppleProRAWSupported, !photoOutput.isAppleProRAWEnabled { photoOutput.isAppleProRAWEnabled = true }
            if !session.isRunning { session.startRunning() }
            refreshRaw()
        }
    }

    func stop() { queue.async { [self] in if session.isRunning { session.stopRunning() } } }

    private func configure(_ stop: ZoomStop, live: Bool) throws {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .photo
        guard session.canAddOutput(photoOutput) else { throw CameraError.cannotConfigure }
        try replaceInput(stop)
        session.addOutput(photoOutput)
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.setSampleBufferDelegate(self, queue: videoQueue)
        guard session.canAddOutput(videoOutput) else { throw CameraError.cannotConfigure }
        session.addOutput(videoOutput)
        photoOutput.maxPhotoQualityPrioritization = .quality
        if photoOutput.isAppleProRAWSupported { photoOutput.isAppleProRAWEnabled = true }
        photoOutput.isLivePhotoCaptureEnabled = live && photoOutput.isLivePhotoCaptureSupported
        if photoOutput.isResponsiveCaptureSupported { photoOutput.isResponsiveCaptureEnabled = true }
        configured = true
        afterInputChange(stop)
    }

    private func switchInput(_ stop: ZoomStop) throws {
        if input?.device.uniqueID != stop.deviceID {
            session.beginConfiguration()
            defer { session.commitConfiguration() }
            try replaceInput(stop)
            afterInputChange(stop)
        } else {
            afterInputChange(stop)
        }
    }

    private func replaceInput(_ stop: ZoomStop) throws {
        guard let d = devices[stop.deviceID] else { throw CameraError.noCamera }
        let new = try AVCaptureDeviceInput(device: d)
        let old = input
        if let old { session.removeInput(old) }
        guard session.canAddInput(new) else {
            if let old, session.canAddInput(old) { session.addInput(old) }
            throw CameraError.cannotConfigure
        }
        session.addInput(new)
        input = new
        coordinator = AVCaptureDevice.RotationCoordinator(device: d, previewLayer: nil)
    }

    private func afterInputChange(_ stop: ZoomStop) {
        guard let d = input?.device else { return }
        applyPhotoDimensions()
        applyPreviewAngle()
        withLock(d) {
            $0.videoZoomFactor = clamp(stop.factor, $0.minAvailableVideoZoomFactor, $0.maxAvailableVideoZoomFactor)
            if $0.isFocusModeSupported(.continuousAutoFocus) { $0.focusMode = .continuousAutoFocus }
            if $0.isExposureModeSupported(.continuousAutoExposure) { $0.exposureMode = .continuousAutoExposure }
            if $0.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) { $0.whiteBalanceMode = .continuousAutoWhiteBalance }
            $0.setExposureTargetBias(0)
        }
    }

    private func applyPhotoDimensions() {
        guard let d = input?.device else { return }
        // 输出必须开到该格式的最大尺寸，Bayer 才会出现在可用列表里。单张 JPEG 仍按下面的常规尺寸请求。
        let all = d.activeFormat.supportedMaxPhotoDimensions
        if let full = all.max(by: { Int($0.width) * Int($0.height) < Int($1.width) * Int($1.height) }) {
            photoOutput.maxPhotoDimensions = full
        }
    }

    private func refreshRaw() {
        let ok = photoOutput.availableRawPhotoPixelFormatTypes.contains { AVCapturePhotoOutput.isBayerRAWPixelFormat($0) }
        rawLock.lock(); bayerReady = ok; rawLock.unlock()
    }

    /// 参考项目按镜头的常规成片尺寸（约 1200 万像素）取帧，HQ 和 UP 的大图由合成得到。
    private static let pixels = 12_600_000
    private static func dimensions(_ d: AVCaptureDevice, upTo limit: Int) -> CMVideoDimensions {
        let all = d.activeFormat.supportedMaxPhotoDimensions.sorted { Int($0.width) * Int($0.height) < Int($1.width) * Int($1.height) }
        return all.last { Int($0.width) * Int($0.height) <= limit } ?? all.first ?? CMVideoDimensions(width: 4032, height: 3024)
    }

    func setLive(_ on: Bool) {
        queue.async { [self] in
            guard configured, photoOutput.isLivePhotoCaptureSupported, photoOutput.isLivePhotoCaptureEnabled != on else { return }
            session.beginConfiguration()
            photoOutput.isLivePhotoCaptureEnabled = on
            session.commitConfiguration()
        }
    }

    /// 界面在两种横屏之间翻转时调用。后摄传感器在“顶端朝左”的横屏下是正立的，另一侧需转 180°。
    func setPreviewFlipped(_ flipped: Bool) {
        queue.async { [self] in previewAngle = flipped ? 180 : 0; applyPreviewAngle() }
    }
    private func applyPreviewAngle() {
        if let c = videoOutput.connection(with: .video), c.isVideoRotationAngleSupported(previewAngle) { c.videoRotationAngle = previewAngle }
    }

    // MARK: 手动控制

    private func withLock(_ d: AVCaptureDevice, _ body: (AVCaptureDevice) -> Void) {
        guard (try? d.lockForConfiguration()) != nil else { return }
        body(d)
        d.unlockForConfiguration()
    }
    private func configureDevice(_ body: @escaping (AVCaptureDevice) -> Void) {
        queue.async { [self] in if let d = input?.device { withLock(d, body) } }
    }

    func setZoom(_ f: CGFloat) {
        configureDevice { $0.videoZoomFactor = clamp(f, $0.minAvailableVideoZoomFactor, min($0.maxAvailableVideoZoomFactor, 12)) }
    }
    func setBias(_ ev: Float) {
        configureDevice { $0.setExposureTargetBias(clamp(ev, $0.minExposureTargetBias, $0.maxExposureTargetBias)) }
    }
    func setAutoExposure() {
        configureDevice { if $0.isExposureModeSupported(.continuousAutoExposure) { $0.exposureMode = .continuousAutoExposure } }
    }
    func setManualExposure(seconds: Double, iso: Float) { configureDevice { Self.applyExposure($0, seconds, iso, nil) } }

    private static func applyExposure(_ d: AVCaptureDevice, _ seconds: Double, _ iso: Float, _ done: (@Sendable () -> Void)?) {
        guard d.isExposureModeSupported(.custom) else { done?(); return }
        let f = d.activeFormat
        let t = clamp(seconds, f.minExposureDuration.seconds, f.maxExposureDuration.seconds)
        d.setExposureModeCustom(duration: CMTime(seconds: t, preferredTimescale: 1_000_000_000), iso: clamp(iso, f.minISO, f.maxISO)) { _ in done?() }
    }
    /// 等待设备真正切到指定曝光再返回。
    func lockExposure(seconds: Double, iso: Float) async {
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            queue.async { [self] in
                guard let d = input?.device, (try? d.lockForConfiguration()) != nil else { c.resume(); return }
                if d.isFocusModeSupported(.locked), d.focusMode == .continuousAutoFocus { d.focusMode = .locked }
                Self.applyExposure(d, seconds, iso) { c.resume() }
                d.unlockForConfiguration()
            }
        }
    }
    func unlockFocus() { configureDevice { if $0.isFocusModeSupported(.continuousAutoFocus) { $0.focusMode = .continuousAutoFocus } } }

    func setWhiteBalance(kelvin: Float?) {
        configureDevice { d in
            guard let k = kelvin else {
                if d.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) { d.whiteBalanceMode = .continuousAutoWhiteBalance }
                return
            }
            guard d.isLockingWhiteBalanceWithCustomDeviceGainsSupported else { return }
            var g = d.deviceWhiteBalanceGains(for: .init(temperature: k, tint: 0))
            let m = d.maxWhiteBalanceGain
            g.redGain = clamp(g.redGain, 1, m); g.greenGain = clamp(g.greenGain, 1, m); g.blueGain = clamp(g.blueGain, 1, m)
            d.setWhiteBalanceModeLocked(with: g, completionHandler: nil)
        }
    }
    func setManualFocus(_ p: Float?) {
        configureDevice { d in
            if let p, d.isLockingFocusWithCustomLensPositionSupported { d.setFocusModeLocked(lensPosition: clamp(p, 0, 1), completionHandler: nil) }
            else if d.isFocusModeSupported(.continuousAutoFocus) { d.focusMode = .continuousAutoFocus }
        }
    }
    /// point 为预览整幅（未裁 65:24）里的归一化坐标，左上原点。
    func focus(at p: CGPoint, meter: Bool) {
        queue.async { [self] in
            guard let d = input?.device else { return }
            let q = previewAngle == 180 ? CGPoint(x: 1 - p.x, y: 1 - p.y) : p
            withLock(d) {
                if $0.isFocusPointOfInterestSupported, $0.isFocusModeSupported(.autoFocus) { $0.focusPointOfInterest = q; $0.focusMode = .autoFocus }
                if meter, $0.isExposurePointOfInterestSupported, $0.isExposureModeSupported(.continuousAutoExposure) {
                    $0.exposurePointOfInterest = q; $0.exposureMode = .continuousAutoExposure
                }
            }
        }
    }
    func setTorch(_ on: Bool) {
        configureDevice { if $0.hasTorch, $0.isTorchModeSupported(.on) { $0.torchMode = on ? .on : .off } }
    }

    func readout() -> Readout {
        guard let d = input?.device else { return Readout() }
        let sec = d.exposureDuration.seconds
        return Readout(seconds: sec.isFinite && sec > 0 ? sec : 0, iso: d.iso, aperture: d.lensAperture, lensPosition: d.lensPosition,
                       offset: d.exposureTargetOffset, isFocusing: d.isAdjustingFocus)
    }
    func exposureLimits() -> ExposureLimits {
        guard let f = input?.device.activeFormat else { return .init(minISO: 50, maxISO: 3200, minSeconds: 1e-4, maxSeconds: 0.3) }
        return .init(minISO: f.minISO, maxISO: f.maxISO, minSeconds: f.minExposureDuration.seconds, maxSeconds: f.maxExposureDuration.seconds)
    }
    func horizontalFOV() -> Double { Double(input?.device.activeFormat.videoFieldOfView ?? 65) }
    var maxBracket: Int { photoOutput.maxBracketedCapturePhotoCount }
    var hasFlash: Bool { input?.device.hasFlash ?? false }
    var supportsRAW: Bool { rawLock.lock(); defer { rawLock.unlock() }; return bayerReady }
    var supportsLive: Bool { photoOutput.isLivePhotoCaptureSupported }

    // MARK: 拍摄

    enum Shot {
        case single(speed: Bool, flash: AVCaptureDevice.FlashMode, raw: Bool, live: Bool)
        case bracket([Float])          // 相对测光的 EV
        case rawBracket([Float])       // 连续若干张 Bayer RAW，各带一张成片
        case processed                 // 系统完整处理的一帧（UP 的“机内处理图像”）
        case stackFrame                // 弱光、长曝光、全景的其中一帧
    }

    /// `levelCapture` 为真时按重力方向保存（竖持得到竖图），否则固定跟随界面方向。
    func capture(_ shot: Shot, levelCapture: Bool = true) async throws -> CapturedShot {
        try await withCheckedThrowingContinuation { (c: CheckedContinuation<CapturedShot, Error>) in
            queue.async { [self] in
                guard session.isRunning, let d = input?.device, let conn = photoOutput.connection(with: .video), conn.isActive else {
                    c.resume(throwing: CameraError.captureFailed(T("相机还没准备好"))); return
                }
                let angle = levelCapture ? (coordinator?.videoRotationAngleForHorizonLevelCapture ?? previewAngle) : previewAngle
                if conn.isVideoRotationAngleSupported(angle) { conn.videoRotationAngle = angle }
                if case .rawBracket = shot, !supportsRAW || d.videoZoomFactor != 1 {
                    c.resume(throwing: CameraError.captureFailed(supportsRAW ? T("RAW 合成不支持变焦，请先回到镜头原始焦段") : T("这颗镜头不提供 RAW 数据"))); return
                }
                let s = makeSettings(shot, d)
                let id = s.uniqueID
                var wantsBayer = false
                if case .rawBracket = shot { wantsBayer = true }
                let r = PhotoReceiver(keepBayer: wantsBayer) { [self] result in
                    queue.async { self.receivers[id] = nil }
                    c.resume(with: result)
                }
                receivers[id] = r
                photoOutput.capturePhoto(with: s, delegate: r)
            }
        }
    }

    private func makeSettings(_ shot: Shot, _ d: AVCaptureDevice) -> AVCapturePhotoSettings {
        let format: [String: Any] = [AVVideoCodecKey: photoOutput.availablePhotoCodecTypes.contains(.hevc) ? AVVideoCodecType.hevc : AVVideoCodecType.jpeg]
        let small = Self.dimensions(d, upTo: Self.pixels)
        let s: AVCapturePhotoSettings
        switch shot {
        case let .single(speed, flash, raw, live):
            // Bayer RAW 要求不变焦，否则系统会直接抛异常
            let bayer = raw && d.videoZoomFactor == 1 ? photoOutput.availableRawPhotoPixelFormatTypes.first { AVCapturePhotoOutput.isBayerRAWPixelFormat($0) } : nil
            if let bayer {
                s = AVCapturePhotoSettings(rawPixelFormatType: bayer, processedFormat: format)
                s.photoQualityPrioritization = .speed      // Bayer RAW 只允许速度优先
                s.maxPhotoDimensions = photoOutput.maxPhotoDimensions
            } else {
                s = AVCapturePhotoSettings(format: format)
                s.photoQualityPrioritization = speed ? .speed : .quality
                s.maxPhotoDimensions = small
                if live, photoOutput.isLivePhotoCaptureEnabled {
                    s.livePhotoMovieFileURL = FileManager.default.temporaryDirectory.appendingPathComponent("live-\(UUID().uuidString).mov")
                }
            }
            if photoOutput.supportedFlashModes.contains(flash) { s.flashMode = flash }
        case let .bracket(evs):
            let steps: [AVCaptureBracketedStillImageSettings]
            if d.exposureMode == .custom {
                let f = d.activeFormat
                steps = evs.map {
                    let t = clamp(d.exposureDuration.seconds * pow(2, Double($0)), f.minExposureDuration.seconds, f.maxExposureDuration.seconds)
                    return AVCaptureManualExposureBracketedStillImageSettings.manualExposureSettings(
                        exposureDuration: CMTime(seconds: t, preferredTimescale: 1_000_000_000), iso: d.iso)
                }
            } else {
                steps = evs.map {
                    AVCaptureAutoExposureBracketedStillImageSettings.autoExposureSettings(
                        exposureTargetBias: clamp(d.exposureTargetBias + $0, d.minExposureTargetBias, d.maxExposureTargetBias))
                }
            }
            let b = AVCapturePhotoBracketSettings(rawPixelFormatType: 0, processedFormat: format, bracketedSettings: steps)
            b.isLensStabilizationEnabled = photoOutput.isLensStabilizationDuringBracketedCaptureSupported
            b.photoQualityPrioritization = .speed
            b.maxPhotoDimensions = small
            s = b
        case let .rawBracket(evs):
            // 调用前已确认支持 Bayer RAW 且没有变焦
            let bayer = photoOutput.availableRawPhotoPixelFormatTypes.first { AVCapturePhotoOutput.isBayerRAWPixelFormat($0) } ?? 0
            let f = d.activeFormat
            let steps: [AVCaptureBracketedStillImageSettings] = evs.map { ev in
                if d.exposureMode == .custom {
                    let t = clamp(d.exposureDuration.seconds * pow(2, Double(ev)), f.minExposureDuration.seconds, f.maxExposureDuration.seconds)
                    return AVCaptureManualExposureBracketedStillImageSettings.manualExposureSettings(exposureDuration: CMTime(seconds: t, preferredTimescale: 1_000_000_000), iso: d.iso)
                }
                return AVCaptureAutoExposureBracketedStillImageSettings.autoExposureSettings(exposureTargetBias: clamp(d.exposureTargetBias + ev, d.minExposureTargetBias, d.maxExposureTargetBias))
            }
            let b = AVCapturePhotoBracketSettings(rawPixelFormatType: bayer, processedFormat: format, bracketedSettings: steps)
            b.isLensStabilizationEnabled = photoOutput.isLensStabilizationDuringBracketedCaptureSupported
            b.photoQualityPrioritization = .speed
            b.maxPhotoDimensions = photoOutput.maxPhotoDimensions
            s = b
        case .processed:
            s = AVCapturePhotoSettings(format: format)
            s.photoQualityPrioritization = .quality
            s.maxPhotoDimensions = small
        case .stackFrame:
            s = AVCapturePhotoSettings(format: format)
            s.photoQualityPrioritization = .speed
            s.maxPhotoDimensions = small
        }
        // App 自己播放快门声。系统允许时关掉自带的那一声（部分地区不允许）
        if #available(iOS 18.0, *), photoOutput.isShutterSoundSuppressionSupported { s.isShutterSoundSuppressionEnabled = true }
        return s
    }

    private func onQueue<T>(_ body: @escaping () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { c in queue.async { c.resume(with: Result { try body() }) } }
    }
}

extension CameraEngine: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        if let b = CMSampleBufferGetImageBuffer(sampleBuffer) { onFrame?(b) }
    }
}

/// 一次快门得到的全部数据。
struct CapturedShot {
    var processed: [Data] = []
    var raw: Data?
    var metadata: [String: Any] = [:]
    var liveMovie: URL?
    /// 仅 rawBracket：与 processed 一一对应的传感器数据。
    var bayer: [BayerDump] = []
}

private final class PhotoReceiver: NSObject, AVCapturePhotoCaptureDelegate {
    private var shot = CapturedShot()
    private var failure: Error?
    private var done: ((Result<CapturedShot, Error>) -> Void)?
    private let keepBayer: Bool
    init(keepBayer: Bool, done: @escaping (Result<CapturedShot, Error>) -> Void) { self.keepBayer = keepBayer; self.done = done }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        if let error { failure = error; return }
        if keepBayer, photo.isRawPhoto, let px = photo.pixelBuffer, let f = BayerDump(pixelBuffer: px, metadata: photo.metadata) { shot.bayer.append(f) }
        if photo.isRawPhoto, shot.raw != nil { return }          // DNG 只留第一张，省去重复编码
        guard let data = photo.fileDataRepresentation() else { return }
        if photo.isRawPhoto { shot.raw = data } else {
            if shot.processed.isEmpty { shot.metadata = photo.metadata }
            shot.processed.append(data)
        }
    }
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingLivePhotoToMovieFileAt outputFileURL: URL, duration: CMTime,
                     photoDisplayTime: CMTime, resolvedSettings: AVCaptureResolvedPhotoSettings, error: Error?) {
        if error == nil { shot.liveMovie = outputFileURL }
    }
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings, error: Error?) {
        let cb = done
        done = nil
        // 包围曝光只丢一张仍可合成，所以只有一张都没拿到才算失败
        if shot.processed.isEmpty { cb?(.failure(CameraError.captureFailed((error ?? failure)?.localizedDescription ?? T("没有收到图像")))) }
        else { cb?(.success(shot)) }
    }
}

/// 一帧传感器数据：写成参考项目 RAW 引擎读取的 16 位裸文件，附带换算所需的说明。
struct BayerDump {
    var path: String
    var facts: RawFacts

    /// 缓冲会被相机回收复用，必须在回调内拷贝。
    init?(pixelBuffer px: CVPixelBuffer, metadata: [String: Any]) {
        let cfa: Int
        switch CVPixelBufferGetPixelFormatType(px) {
        case kCVPixelFormatType_14Bayer_RGGB: cfa = 0
        case kCVPixelFormatType_14Bayer_GRBG: cfa = 1
        case kCVPixelFormatType_14Bayer_GBRG: cfa = 2
        case kCVPixelFormatType_14Bayer_BGGR: cfa = 3
        default: return nil
        }
        CVPixelBufferLockBaseAddress(px, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(px, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(px) else { return nil }
        let w = CVPixelBufferGetWidth(px) / 2 * 2, h = CVPixelBufferGetHeight(px) / 2 * 2, row = CVPixelBufferGetBytesPerRow(px)
        guard w > 0, h > 0 else { return nil }
        var d = Data(count: w * h * 2)
        d.withUnsafeMutableBytes { dst in for y in 0..<h { memcpy(dst.baseAddress! + y * w * 2, base + y * row, w * 2) } }

        let dng = metadata[kCGImagePropertyDNGDictionary as String] as? [String: Any] ?? [:]
        func list(_ k: CFString) -> [Float]? {
            if let n = dng[k as String] as? NSNumber { return [n.floatValue] }
            return (dng[k as String] as? [NSNumber])?.map(\.floatValue)
        }
        let black = list(kCGImagePropertyDNGBlackLevel) ?? [528], white = list(kCGImagePropertyDNGWhiteLevel)?.first ?? 16383
        guard let neutral = list(kCGImagePropertyDNGAsShotNeutral), neutral.count == 3 else { return nil }
        facts = RawFacts(cfa: cfa, black: black.count >= 4 ? Array(black.prefix(4)) : Array(repeating: black.first ?? 528, count: 4), white: Int(white), width: w, height: h,
                         neutral: neutral, forward: list(kCGImagePropertyDNGForwardMatrix2) ?? list(kCGImagePropertyDNGForwardMatrix1),
                         colorMatrix: list(kCGImagePropertyDNGColorMatrix2) ?? list(kCGImagePropertyDNGColorMatrix1))
        path = Scratch.file("raw")
        guard (try? d.write(to: URL(fileURLWithPath: path))) != nil else { return nil }
    }
}

/// 拍摄过程用的临时文件。
enum Scratch {
    private static let dir: String = {
        let d = NSTemporaryDirectory() + "shots"
        try? FileManager.default.removeItem(atPath: d)
        try? FileManager.default.createDirectory(atPath: d, withIntermediateDirectories: true)
        return d
    }()
    static func file(_ ext: String) -> String { "\(dir)/\(UUID().uuidString).\(ext)" }
    static func remove(_ p: [String]) { for f in p { try? FileManager.default.removeItem(atPath: f) } }
}
