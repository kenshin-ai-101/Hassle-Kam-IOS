import Foundation

/// 解码后的照片以未压缩格式放在临时文件里，再用内存映射读取：多帧合成会反复读同一张图的不同区域，
/// 每次都解码 HEIC 太慢，全部放进内存又放不下。文件 = 宽、高（各 4 字节）+ BGRA 像素。
public enum FrameStore {
    public static func install() {
        ImageDecoding.size = { p in
            guard let h = FileHandle(forReadingAtPath: p), let d = try? h.read(upToCount: 8), d.count == 8 else { return nil }
            return d.withUnsafeBytes { ($0.loadUnaligned(as: Int32.self), $0.loadUnaligned(fromByteOffset: 4, as: Int32.self)) }
        }
        ImageDecoding.region = { p, r, s in
            guard let d = try? Data(contentsOf: URL(fileURLWithPath: p), options: .alwaysMapped), d.count > 8 else { return nil }
            return d.withUnsafeBytes { q -> Bitmap? in
                let W = Int(q.loadUnaligned(as: Int32.self)), H = Int(q.loadUnaligned(fromByteOffset: 4, as: Int32.self))
                guard r.left >= 0, r.top >= 0, Int(r.right) <= W, Int(r.bottom) <= H, d.count >= 8 + W * H * 4 else { return nil }
                let src = q.baseAddress! + 8, step = Int(max(1, s)), w = Int(r.width()) / step, h = Int(r.height()) / step
                let o = Bitmap.createBitmap(Int32(w), Int32(h)), dst = UnsafeMutableRawPointer(o.px.base), x0 = Int(r.left), y0 = Int(r.top)
                if step == 1 { for y in 0..<h { memcpy(dst + y * w * 4, src + ((y0 + y) * W + x0) * 4, w * 4) }; return o }
                let b = src.assumingMemoryBound(to: UInt8.self), t = dst.assumingMemoryBound(to: UInt8.self), half = step * step / 2, n = step * step
                for y in 0..<h { for x in 0..<w {
                    var c0 = half, c1 = half, c2 = half, c3 = half
                    for j in 0..<step { var i = ((y0 + y * step + j) * W + x0 + x * step) * 4; for _ in 0..<step { c0 += Int(b[i]); c1 += Int(b[i + 1]); c2 += Int(b[i + 2]); c3 += Int(b[i + 3]); i += 4 } }
                    let k = (y * w + x) * 4
                    t[k] = UInt8(c0 / n); t[k + 1] = UInt8(c1 / n); t[k + 2] = UInt8(c2 / n); t[k + 3] = UInt8(c3 / n)
                } }
                return o
            }
        }
    }
    /// 写入一张图。`fill` 把 BGRA 像素写进给定的内存，每行 w × 4 字节。
    public static func write(to path: String, width w: Int, height h: Int, fill: (UnsafeMutableRawPointer) -> Void) throws {
        let fd = open(path, O_RDWR | O_CREAT | O_TRUNC, 0o600), n = 8 + w * h * 4
        guard fd >= 0 else { throw LunaError("无法写入临时文件") }
        defer { close(fd) }
        guard ftruncate(fd, off_t(n)) == 0, let m = mmap(nil, n, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0), m != MAP_FAILED else { throw LunaError("存储空间不足，无法写入临时文件") }
        defer { munmap(m, n) }
        m.storeBytes(of: Int32(w), as: Int32.self); m.storeBytes(of: Int32(h), toByteOffset: 4, as: Int32.self)
        fill(m + 8)
    }
    public static func write(_ b: Bitmap, to path: String) throws { let n = Int(b.width) * Int(b.height) * 4; try write(to: path, width: Int(b.width), height: Int(b.height)) { memcpy($0, b.px.base, n) } }
}

extension Bitmap {
    /// 由 BGRA 像素建图。
    public convenience init(width w: Int, height h: Int, fill: (UnsafeMutableRawPointer) -> Void) { let p = IntArray(Int32(w * h)); fill(UnsafeMutableRawPointer(p.base)); self.init(Int32(w), Int32(h), true, p) }
    public var size: (width: Int, height: Int) { (Int(width), Int(height)) }
    public func withPixels<R>(_ f: (UnsafeRawBufferPointer) -> R) -> R { f(UnsafeRawBufferPointer(start: px.base, count: Int(px.size) * 4)) }
}

public struct ShotFacts: Sendable { public var seconds: Double, iso: Int, aperture: Double, focal35: Double, zoom: Double, rotation: Int
    public init(seconds: Double, iso: Int, aperture: Double, focal35: Double, zoom: Double, rotation: Int) { self.seconds = seconds; self.iso = iso; self.aperture = aperture; self.focal35 = focal35; self.zoom = zoom; self.rotation = rotation }
    var meta: ShotMeta { ShotMeta(exposureNs: exposureNs(seconds), iso: Int32(iso), aperture: Float(aperture), focalMm: 0, eq35: Float(focal35), zoom: Float(zoom), rotation: Int32(rotation)) } }

/// 曝光秒数转纳秒。无效、NaN、无穷大都退回 -1，避免 `Int64` 转换直接 trap。
func exposureNs(_ seconds: Double) -> Int64 {
    guard seconds.isFinite, seconds > 0 else { return -1 }
    let ns = seconds * 1e9
    guard ns.isFinite, ns < Double(Int64.max) else { return -1 }
    return Int64(ns)
}

/// 传感器数据的说明。各数组按参考项目 RawHq.Meta 的约定：增益顺序 R、Gr、Gb、B，矩阵为相机 → 线性 sRGB。
public struct RawFacts: Sendable { public var cfa: Int, black: [Float], white: Int, width: Int, height: Int
    /// 中性灰在相机空间的读数（DNG AsShotNeutral）。
    public var neutral: [Float]
    /// DNG ForwardMatrix：白平衡后的相机空间 → XYZ D50，按行。
    public var forward: [Float]?
    /// DNG ColorMatrix：XYZ → 相机空间，按行。没有 ForwardMatrix 时使用。
    public var colorMatrix: [Float]?
    public init(cfa: Int, black: [Float], white: Int, width: Int, height: Int, neutral: [Float], forward: [Float]?, colorMatrix: [Float]?) { self.cfa = cfa; self.black = black; self.white = white; self.width = width; self.height = height; self.neutral = neutral; self.forward = forward; self.colorMatrix = colorMatrix }

    static let d50ToSRGB: [Float] = [3.1338561, -1.6168667, -0.4906146, -0.9787684, 1.9161415, 0.0334540, 0.0719453, -0.2289914, 1.4052427]
    static func mul(_ a: [Float], _ b: [Float]) -> [Float] {
        var o = [Float](repeating: 0, count: 9)
        for r in 0..<3 { for c in 0..<3 { for k in 0..<3 { o[r * 3 + c] += a[r * 3 + k] * b[k * 3 + c] } } }
        return o
    }
    static func inverse(_ m: [Float]) -> [Float]? {
        func co(_ a: Int, _ b: Int, _ p: Int, _ q: Int) -> Float { let x = m[a] * m[b], y = m[p] * m[q]; return x - y }
        let c: [Float] = [co(4, 8, 5, 7), co(2, 7, 1, 8), co(1, 5, 2, 4), co(5, 6, 3, 8), co(0, 8, 2, 6), co(2, 3, 0, 5), co(3, 7, 4, 6), co(1, 6, 0, 7), co(0, 4, 1, 3)]
        let d = m[0] * c[0] + m[1] * c[3] + m[2] * c[6]; return abs(d) > 1e-9 ? c.map { $0 / d } : nil }

    var meta: RawHq.Meta? {
        guard (0...3).contains(cfa), black.count == 4, neutral.count == 3, neutral.allSatisfy({ $0 > 0 && $0.isFinite }), Float(white) > black.max()! + 100 else { return nil }
        let toSRGB: [Float]
        if let f = forward, f.count == 9 { toSRGB = Self.mul(Self.d50ToSRGB, f) } else if let c = colorMatrix, c.count == 9 {
            // 先把 XYZ → 相机 的矩阵换到“白平衡后的相机空间”，求逆即得相机 → XYZ；每行随后归一，保证灰色不偏
            let rgbToXYZ: [Float] = [0.4124564, 0.3575761, 0.1804375, 0.2126729, 0.7151522, 0.0721750, 0.0193339, 0.1191920, 0.9503041]
            guard let i = Self.inverse(Array(RawHq.normalizeCcmRows(FloatArray(Self.mul(c, rgbToXYZ))))) else { return nil }; toSRGB = i
        } else { return nil }
        var g: [Float] = [neutral[1] / neutral[0], 1, 1, neutral[1] / neutral[2]]; let lo = g.min()!; g = g.map { $0 / lo }
        return RawHq.Meta(cfa: Int32(cfa), black: FloatArray(black), white: Int32(white), gains: FloatArray(g), ccm: RawHq.normalizeCcmRows(FloatArray(toSRGB)), shadeCols: 0, shadeRows: 0, shade: nil) } }

/// 弱光合成与长曝光：边拍边叠加，帧文件用完即删。
public final class FrameStack: @unchecked Sendable { let night: LunaNight.Session?, long: LongExp.Session?
    public init(longExposure: Bool, zoom: Double, rotation: Int) { night = longExposure ? nil : LunaNight.Session(zoom: Float(zoom), rotation: Int32(rotation)); long = longExposure ? LongExp.Session(zoom: Float(zoom), rotation: Int32(rotation)) : nil }
    public func add(_ path: String) { night?.add(File(path)); long?.add(File(path)) }
    public func cancel() { night?.abort(); long?.abort() }
    public func preview(maxEdge: Int) -> Bitmap? { long?.preview(Int32(maxEdge)) }
    public var pending: Int { Int(night?.inFlight.get() ?? long?.inFlight.get() ?? 0) } }

public struct DevelopRequest { public enum Kind: Sendable { /// device：系统自带多帧处理的单张，对应参考项目的 Extensions。
    case single, device, fast, burst, hq, up, upDevice, hdr, hqHdr, stack, trail }
    public var kind: Kind, frames: [String], facts: ShotFacts, look = LookState(), evStops = 0.0, star = 0
    public var hdrFrames: [String] = [], hdrEVs: [Float] = [], hdrTone: Float = 0.82, hdrAlgorithm = 0
    public var raw: [String] = [], rawFacts: RawFacts?, shastaEV = 0.0, stack: FrameStack?
    public var doubleBase: (path: String, rotation: Int)?
    public init(kind: Kind, frames: [String], facts: ShotFacts) { self.kind = kind; self.frames = frames; self.facts = facts } }

public struct DevelopResult { public var bitmap: Bitmap, facts: ShotFacts, suffix: String, note: String?, rawUsed: Bool
    public init(bitmap: Bitmap, facts: ShotFacts, suffix: String, note: String?, rawUsed: Bool) { self.bitmap = bitmap; self.facts = facts; self.suffix = suffix; self.note = note; self.rawUsed = rawUsed } }

public enum Developer {
    private static let gate = NSLock()
    /// 画幅由机身决定，同一时间只能处理一张。
    public static func develop(_ q: DevelopRequest, format: FrameFormat, progress: @escaping (Int) -> Void) throws -> DevelopResult {
        gate.lock(); defer { gate.unlock() }
        setFormat(format)
        let k = q.kind, multi = k == .burst || k == .hq || k == .up || k == .hdr || k == .hqHdr || k == .trail
        var raw: RawHq.Input?
        if !q.raw.isEmpty, let f = q.rawFacts, let m = f.meta { raw = RawHq.Input(files: KList(q.raw.map { File($0) }), w: Int32(f.width), h: Int32(f.height), meta: m, shastaEvDelta: Float(q.shastaEV)) }
        let first = q.frames.first ?? ""
        let s = Shot(jpeg: File(first), meta: q.facts.meta, extra: KList(q.frames.dropFirst().map { File($0) }), wantFuse: multi || raw != nil, trail: k == .trail, night: q.stack?.night, rawIn: raw, longExp: q.stack?.long)
        s.up = k == .up || k == .upDevice; s.upDeviceIsp = k == .upDevice; s.burst = k == .burst; s.fastMode = k == .fast; s.normalRaw1x = k == .burst && raw != nil; s.extUsed = k == .device
        s.evStops = Float(q.evStops); s.starStop = Int32(q.star); s.paletteSel = q.look.palette
        if !q.hdrFrames.isEmpty { s.hdrBracket = true; s.hdrEvs = FloatArray(q.hdrEVs); s.hdrToneStrength = q.hdrTone; s.hdrExtra = KList(q.hdrFrames.map { File($0) }) }
        let d = try LunaPipeline.process(shot: s, filter: q.look.filterValue, prefs: PipelineOptions(hdrAlgo: Int32(q.hdrAlgorithm), appIsp: true, palette: q.look.palette)) { progress(Int($0)) }
        var b = d.bitmap
        if let o = q.doubleBase { b = try DoubleExp.blend(b, File(o.path), Int32(o.rotation), d.meta.rotation) }
        var f = q.facts; f.seconds = Double(d.meta.exposureNs) / 1e9
        return DevelopResult(bitmap: b, facts: f, suffix: d.suffix, note: d.note, rawUsed: d.rawUsed)
    }
    static func setFormat(_ f: FrameFormat) { Body.x2d = f != .pano65x24; Body.x2d169 = f == .cine16x9 }

    public static func panorama(frames: [(path: String, yaw: Double, pitch: Double, roll: Double)], iso: Int, rotation: Int, look: LookState, horizontalFOV: Double, star: Int, seconds: Double, progress: @escaping (Int) -> Void) throws -> Bitmap {
        gate.lock(); defer { gate.unlock() }
        setFormat(.pano65x24)
        let l = KList(frames.map { XpanPanorama.PanoFrame(file: File($0.path), yawDeg: Float($0.yaw), pitchDeg: Float($0.pitch), rollDeg: Float($0.roll)) })
        var b = try XpanPanorama.stitch(frames: l, iso: Int32(iso), rotation: Int32(rotation), filter: look.filterValue, hFovDeg: Float(horizontalFOV)) { progress(Int($0)) }
        if star > 0 { b = StarburstEngine.applyToBitmap(bmp: b, stop: Int32(star), iso: Int32(iso), exposureNs: exposureNs(seconds)) }
        return b }
}

// MARK: 取景时的分析

public struct HDRReading: Sendable { public var needed: Bool, probability: Float, shortEV: Float, midEV: Float, tone: Float, scene: Int
    public static func read(_ b: Bitmap, iso: Int) -> HDRReading { let p = LunaHdrEngine.diagnosePreview(b, Int32(iso), 0, 1.8); return HDRReading(needed: p.needHdr, probability: p.prob, shortEV: p.shortEv, midEV: p.midEv, tone: p.toneStrength, scene: Int(p.sceneType)) } }

/// 光圈模拟：找光源、画星芒。
public enum Starburst {
    public struct Source: Sendable, Equatable { public var x, y, radius, strength: Float; public var r, g, b: Int }
    public static let labels = ["f/1.48", "f/1.8", "f/2.8", "f/4"]
    public static func detect(_ b: Bitmap, iso: Int, seconds: Double, previous: [Source]) -> [Source] {
        let t = previous.isEmpty ? nil : FloatArray(previous.flatMap { [$0.x, $0.y] })
        return Array(StarburstEngine.detectSources(src: b, maxSources: 16, iso: Int32(iso), exposureNs: exposureNs(seconds), prevTracks: t)).map { Source(x: $0.nx, y: $0.ny, radius: $0.radiusNorm, strength: $0.strength, r: Int($0.r), g: Int($0.g), b: Int($0.b)) } }
    /// 画在黑底上的星芒层，用滤色方式叠到画面上。
    public static func overlay(_ s: [Source], stop: Int, width: Int, height: Int) -> Bitmap {
        let b = Bitmap.createBitmap(Int32(width), Int32(height)); b.px.fill(-16777216)
        let l = KList(s.map { StarburstEngine.LightSource(nx: $0.x, ny: $0.y, radiusNorm: $0.radius, strength: $0.strength, r: Int32($0.r), g: Int32($0.g), b: Int32($0.b)) })
        StarburstEngine.drawStarbursts(c: Canvas(b), w: Float(width), h: Float(height), sources: l, fromStop: Int32(stop), toStop: Int32(stop), morphT: 1)
        return b }
}

/// LUNA.FR 构图建议。
public struct FrameAdvice: Sendable, Equatable, Identifiable { public var id: Int; public var x, y, scale, zoom: Float; public var caption, filter, scene, pose: String; public var roll: Float; public var optimal, zoomOut: Bool; public var rollMode, elevation, recon: Int }
public struct OrientationAdvice: Sendable, Equatable { public var portrait: Bool, confidence: Float, reason: String }
public enum LunaFrame {
    public static func analyze(_ b: Bitmap, format: FrameFormat, zoom: Double, maxZoom: Double, focal35: Double, offset: Int, roll: Double, pitch: Double, uprightCW: Int, allowRecon: Bool, tele: Double?, geminiKey: String = "") -> [FrameAdvice] {
        let l = Array(LunaFrameEngine.analyze(bmp: b, currentZoom: Float(zoom), maxZoom: Float(maxZoom), currentEq35Mm: Float(focal35), geminiApiKey: geminiKey, langCode: lunaLanguage, candidateOffset: Int32(offset), rollDeg: Float(roll), pitchDeg: Float(pitch), uprightCwDeg: Int32(uprightCW), allowRecon: allowRecon, hasTele: tele != nil, teleBaseEqMm: Float(tele ?? 0)))
        return l.enumerated().map { i, p in FrameAdvice(id: i, x: p.normCx, y: p.normCy, scale: p.cropScale, zoom: p.zoomMul, caption: p.caption, filter: p.suggestedFilterName, scene: p.envLabel, pose: p.poseHint, roll: p.targetRollDeg, optimal: p.alreadyOptimal, zoomOut: p.needsZoomOut, rollMode: Int(p.rollMode), elevation: Int(p.elevMode), recon: Int(p.reconMode)) } }
    public static func orientation(_ b: Bitmap, pitch: Double, uprightCW: Int) -> OrientationAdvice { let o = LunaFrameEngine.analyzeOrientation(src: b, pitchDeg: Float(pitch), uprightCwDeg: Int32(uprightCW)); return OrientationAdvice(portrait: o.recommendPortrait, confidence: o.confidence, reason: o.reason) } }
