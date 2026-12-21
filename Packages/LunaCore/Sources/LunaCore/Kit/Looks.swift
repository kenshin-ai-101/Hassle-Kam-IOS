import Foundation

public struct AdjustState: Codable, Equatable, Hashable, Sendable { public var contrast = 0, temp = 0, tint = 0, sat = 0, sharp = 0
    public init() {}
    var core: Adjust { Adjust(contrast: Int32(contrast), temp: Int32(temp), tint: Int32(tint), sat: Int32(sat), sharp: Int32(sharp)) } }

/// 当前色彩选择：滤镜或 LUT、强度、调色盘（Tone × Color）和手动微调。
public struct LookState: Codable, Equatable, Hashable, Sendable {
    public var filter = 0, lutID: String?, strength = 100, tone = 0, color = 0, adjust = AdjustState()
    /// 用户自存滤镜的内容；非空时替代 filter。
    public var base: [LookState] = []
    public init() {}
    private var root: XpanFilter {
        if let b = base.first { return b.filterValue }
        if let id = lutID, LutStore.get(id) != nil { return XpanFilter(name: "LUT", lutId: id) }
        return XpanFilter.all[Int32(clamp(filter, 0, Int(XpanFilter.all.size) - 1))] }
    var palette: PaletteSel { PaletteSel(tone: Int32(tone), color: Int32(color)) }
    /// 与参考项目 curFilter() 相同的组合次序。
    var filterValue: XpanFilter { root.scaled(Float(strength) / 100 * palette.colorCharacter).adjusted(adjust.core).withPalette(palette) }
    public var isAI: Bool { filterValue.aiMode != LunaAi.MODE_NONE }
    public var isIdentity: Bool { filterValue.isIdentity } }

public struct PresetState: Codable, Identifiable, Equatable, Sendable { public var id: String, name: String, look: LookState
    public init(id: String = UUID().uuidString, name: String, look: LookState) { self.id = id; self.name = name; self.look = look } }

public enum Filters {
    public static let names: [String] = Array(XpanFilter.all).map(\.name)
    private static let captions: [String: String] = ["Original": "Gốc", "Hassle Cinema": "Điện ảnh sâu", "Vibrant": "Rực rỡ thông minh", "Real Color": "Màu chân thực", "Natural": "Tự nhiên", "Portrait": "Chân dung", "Landscape": "Phong cảnh",
        "XPan Chrome": "Chrome", "Golden Hour": "Hoàng hôn", "Mono": "Đen trắng", "Fuji Film": "Fuji", "Leica M9": "Leica", "Vivo Zeiss": "Trong trẻo", "Portra 400": "Da đào, mềm", "Ektar 100": "Rực, mịn", "Velvia 50": "Slide đậm",
        "Tri-X 400": "Đen trắng, hạt", "CineStill 800T": "Đèn đêm, quầng đỏ", "Vivo FILM": "Cine Film"]
    public static func caption(_ i: Int) -> String { tr(captions[names[i]] ?? "") }
    public static func index(named n: String) -> Int? { names.firstIndex { $0.caseInsensitiveCompare(n) == .orderedSame } }
    /// 每个滤镜的代表色（暖、冷各一），与参考项目 filterAccent 相同。
    public static func swatch(_ l: LookState) -> [(Double, Double, Double)] {
        func c(_ v: UInt32) -> (Double, Double, Double) { (Double(v >> 16 & 255) / 255, Double(v >> 8 & 255) / 255, Double(v & 255) / 255) }
        let f = l.filterValue
        switch f.aiMode {
        case LunaAi.MODE_NONE: break
        case LunaAi.MODE_CINEMA: return [c(0xC89B62), c(0x3E5668)]
        case LunaAi.MODE_VIBRANT: return [c(0xFF7E47), c(0x2998FF)]
        default: return [c(0xE6DCD0), c(0x6E9EC9)]
        }
        let m = Array(f.previewMatrix().array)
        func ap(_ r: Float, _ g: Float, _ b: Float) -> (Double, Double, Double) {
            func row(_ i: Int) -> Double { let x = m[i] * r + m[i + 1] * g, y = m[i + 2] * b + m[i + 4]; return Double(clamp(x + y, 0, 255)) / 255 }
            return (row(0), row(5), row(10))
        }
        return [ap(250, 196, 120), ap(96, 144, 214)]
    }

    static func apply(_ l: LookState, to a: IntArray, stats: LunaAi.SceneStats?) -> IntArray {
        let f = l.filterValue, o = a.copyOf()
        if f.aiMode != LunaAi.MODE_NONE {
            let t = LunaAi.buildAdaptiveLut3D(f.aiMode, stats ?? Self.neutralStats), amt = f.aiAmt
            let c = amt.coerceIn(0, 1.5), mix = abs(c - 1) > 0.01
            for i in o.indices { let p = o[i]; o[i] = LunaAi.evalPixel(Float((p >> 16) & 255), Float((p >> 8) & 255), Float(p & 255), t, 17 * 17 * 3, 17 * 3, nil, 0, 0, 0, c, mix) }
            if let p = f.palette?.processor() { p(o, 0, o.size) }
        } else if let fn = f.finalOverlayProcessor(evStops: 0, paletteFallback: nil, isRaw: false) { fn(o, 0, o.size) }
        return o }
    static let neutralStats = LunaAi.SceneStats(p05: 0.06, p50: 0.45, p95: 0.90, darkFrac: 0.2, brightFrac: 0.04, warmNorm: 0, tintNorm: 0, isoNorm: 0, protectSkin: 0)
    /// 预览用三维色表，RGBA 浮点，红色变化最快，供 CIColorCube 使用。
    public static func previewCube(_ l: LookState, scene: SceneReading?, size n: Int) -> [Float] {
        let a = IntArray(Int32(n * n * n)), k = 255 / Float(n - 1); var i: Int32 = 0
        for b in 0..<n { for g in 0..<n { for r in 0..<n { a[i] = -16777216 | Int32(Float(r) * k + 0.5) << 16 | Int32(Float(g) * k + 0.5) << 8 | Int32(Float(b) * k + 0.5); i += 1 } } }
        let o = apply(l, to: a, stats: scene?.stats)
        var d = [Float](repeating: 1, count: n * n * n * 4)
        for j in 0..<(n * n * n) { let p = o[Int32(j)]; d[j * 4] = Float((p >> 16) & 255) / 255; d[j * 4 + 1] = Float((p >> 8) & 255) / 255; d[j * 4 + 2] = Float(p & 255) / 255 }
        return d }
}

/// 取景画面的光线统计，供 AI 色彩预览使用。
public struct SceneReading: Sendable { let stats: LunaAi.SceneStats
    public init(_ b: Bitmap, iso: Int) { stats = LunaAi.analyzeBitmap(b, Int32(iso)) }
    /// 画面略有变化时不必重建色表。
    public func isClose(to o: SceneReading) -> Bool { abs(stats.p50 - o.stats.p50) < 0.04 && abs(stats.p95 - o.stats.p95) < 0.04 && abs(stats.warmNorm - o.stats.warmNorm) < 0.05 && abs(stats.isoNorm - o.stats.isoNorm) < 0.1 && stats.protectSkin == o.stats.protectSkin } }

/// 导入的 .cube 文件。
public enum LutLibrary {
    public static let maxBytes = 25 * 1024 * 1024, maxPerImport = 10, maxSize = 65
    public static func load(id: String, data: Data) throws { LutStore.put(id, try parse(data)) }
    public static func has(_ id: String) -> Bool { LutStore.get(id) != nil }
    /// 解析规则与参考项目 Lut3D.parse 相同。返回 LUT 和文件内标题。
    static func parse(_ d: Data) throws -> Lut3D {
        guard let text = String(data: d, encoding: .utf8) ?? String(data: d, encoding: .isoLatin1) else { throw LunaError(tr("Không phải file LUT .cube")) }
        var n = 0, lo: Float = 0, hi: Float = 1, v: [Float] = []
        for raw in text.split(whereSeparator: \.isNewline) {
            let p = raw.drop { $0 == "\u{FEFF}" || $0.isWhitespace }.split(whereSeparator: \.isWhitespace)
            guard let h = p.first, let c0 = h.first, c0 != "#" else { continue }
            if c0.isLetter {
                switch h.uppercased() {
                case "LUT_3D_SIZE":
                    n = p.count > 1 ? Int(p[1]) ?? 0 : 0
                    guard (2...65).contains(n) else { throw LunaError(tr("Kích thước LUT không hợp lệ ({0})", n)) }
                    v = []; v.reserveCapacity(n * n * n * 3)
                case "LUT_1D_SIZE": throw LunaError(tr("Chỉ hỗ trợ LUT 3D (LUT_3D_SIZE), không hỗ trợ LUT 1D"))
                case "DOMAIN_MIN": lo = p.count > 1 ? Float(p[1]) ?? 0 : 0
                case "DOMAIN_MAX": hi = p.count > 1 ? Float(p[1]) ?? 1 : 1
                default: break
                }
                continue
            }
            guard n > 0 else { throw LunaError(tr("Thiếu dòng LUT_3D_SIZE")) }
            guard p.count >= 3 else { continue }
            if v.count + 3 > n * n * n * 3 { throw LunaError(tr("LUT có nhiều dữ liệu hơn khai báo")) }
            for k in 0..<3 { guard let x = Float(p[k]) else { throw LunaError(tr("File LUT có số không hợp lệ")) }; v.append(x.isFinite ? x : 0) }
        }
        guard n > 0 else { throw LunaError(tr("Không phải file LUT .cube")) }
        guard v.count == n * n * n * 3 else { throw LunaError(tr("LUT thiếu dữ liệu ({0}/{1} điểm)", v.count / 3, n * n * n)) }
        let a = lo.isFinite ? lo : 0
        return Lut3D(size: Int32(n), data: FloatArray(v), dMin: a, dMax: hi.isFinite && hi > a + 1e-6 ? hi : a + 1)
    }
}
