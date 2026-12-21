import Foundation

public final class File: @unchecked Sendable { public let absolutePath: String
    public init(_ p: String) { absolutePath = p }
    public init(_ d: File, _ n: String) { absolutePath = d.absolutePath + "/" + n }
    public var name: String { (absolutePath as NSString).lastPathComponent }
    public func exists() -> Bool { FileManager.default.fileExists(atPath: absolutePath) }
    @discardableResult public func delete() -> Bool { (try? FileManager.default.removeItem(atPath: absolutePath)) != nil }
    public func length() -> Int64 { ((try? FileManager.default.attributesOfItem(atPath: absolutePath)[.size]) as? NSNumber)?.int64Value ?? 0 } }

public final class Rect { public var left: Int32, top: Int32, right: Int32, bottom: Int32
    public init(_ l: Int32, _ t: Int32, _ r: Int32, _ b: Int32) { left = l; top = t; right = r; bottom = b }
    public func width() -> Int32 { right - left }; public func height() -> Int32 { bottom - top } }
public final class PointF { var x: Float = 0, y: Float = 0 }
enum Color { static func red(_ c: Int32) -> Int32 { (c >> 16) & 255 }; static func green(_ c: Int32) -> Int32 { (c >> 8) & 255 }; static func blue(_ c: Int32) -> Int32 { c & 255 } }

/// 32 位 ARGB 图像，像素按 0xAARRGGBB 存放。
public final class Bitmap: @unchecked Sendable {
    public enum Config { case ARGB_8888, RGB_565 }
    public let width: Int32, height: Int32, isMutable: Bool
    public private(set) var px: IntArray
    public private(set) var isRecycled = false
    var config: Config { .ARGB_8888 }
    public init(_ w: Int32, _ h: Int32, _ m: Bool, _ p: IntArray) { width = w; height = h; isMutable = m; px = p }
    private static let empty = IntArray(0)
    public func recycle() { isRecycled = true; px = Self.empty }
    func getPixel(_ x: Int32, _ y: Int32) -> Int32 { px[y * width + x] }
    public func getPixels(_ d: IntArray, _ off: Int32, _ stride: Int32, _ x: Int32, _ y: Int32, _ w: Int32, _ h: Int32) { for r in 0..<Swift.max(0, h) { System.arraycopy(px, (y + r) * width + x, d, off + r * stride, w) } }
    public func setPixels(_ d: IntArray, _ off: Int32, _ stride: Int32, _ x: Int32, _ y: Int32, _ w: Int32, _ h: Int32) { for r in 0..<Swift.max(0, h) { System.arraycopy(d, off + r * stride, px, (y + r) * width + x, w) } }
    func copy(_ c: Config, _ m: Bool) -> Bitmap { Bitmap(width, height, m, px.copyOf()) }
    public static func createBitmap(_ w: Int32, _ h: Int32, _ c: Config = .ARGB_8888) -> Bitmap { Bitmap(w, h, true, IntArray(w * h)) }
    static func createBitmap(_ d: IntArray, _ w: Int32, _ h: Int32, _ c: Config) -> Bitmap { Bitmap(w, h, false, d.copyOf()) }
    public static func createBitmap(_ s: Bitmap, _ x: Int32, _ y: Int32, _ w: Int32, _ h: Int32) -> Bitmap { let o = createBitmap(w, h, .ARGB_8888); for r in 0..<h { System.arraycopy(s.px, (y + r) * s.width + x, o.px, r * w, w) }; return o }
    /// 只支持 90° 的整数倍旋转，参考项目也只用到这些。
    static func createBitmap(_ s: Bitmap, _ x: Int32, _ y: Int32, _ w: Int32, _ h: Int32, _ m: Matrix?, _ f: Bool) -> Bitmap {
        let deg = ((Int32(m?.degrees ?? 0) % 360) + 360) % 360
        if deg == 0 { return createBitmap(s, x, y, w, h) }
        let ow = deg == 180 ? w : h, oh = deg == 180 ? h : w, o = createBitmap(ow, oh, .ARGB_8888)
        for j in 0..<h { for i in 0..<w { let p = s.px[(y + j) * s.width + x + i]
            switch deg { case 90: o.px[i * ow + h - 1 - j] = p; case 180: o.px[(h - 1 - j) * ow + w - 1 - i] = p; default: o.px[(w - 1 - i) * ow + j] = p } } }
        return o }
    public static func createScaledBitmap(_ s: Bitmap, _ w: Int32, _ h: Int32, _ f: Bool) -> Bitmap {
        if w == s.width && h == s.height { return s }
        let o = createBitmap(w, h, .ARGB_8888), sx = Float(s.width) / Float(w), sy = Float(s.height) / Float(h)
        for y in 0..<h { let fy = ((Float(y) + 0.5) * sy - 0.5).coerceIn(0, Float(s.height) - 1), y0 = fy.toInt(), y1 = Swift.min(y0 + 1, s.height - 1), v = fy - Float(y0)
            for x in 0..<w { let fx = ((Float(x) + 0.5) * sx - 0.5).coerceIn(0, Float(s.width) - 1), x0 = fx.toInt(), x1 = Swift.min(x0 + 1, s.width - 1), u = fx - Float(x0)
                let a = s.px[y0 * s.width + x0], b = s.px[y0 * s.width + x1], c = s.px[y1 * s.width + x0], d = s.px[y1 * s.width + x1]; var q: Int32 = 0
                for sh: Int32 in [24, 16, 8, 0] { let p = Float(ushr(a, sh) & 255) * (1 - u) * (1 - v), p1 = Float(ushr(b, sh) & 255) * u * (1 - v), p2 = Float(ushr(c, sh) & 255) * (1 - u) * v, p3 = Float(ushr(d, sh) & 255) * u * v
                    q |= (p + p1 + p2 + p3 + 0.5).toInt().coerceIn(0, 255) &<< sh }
                o.px[y * w + x] = q } }
        return o }
}

/// 图片解码由宿主提供：App 用 ImageIO，测试用原始像素文件。
public enum ImageDecoding: Sendable { nonisolated(unsafe) public static var size: (String) -> (Int32, Int32)? = { _ in nil }
    nonisolated(unsafe) public static var region: (String, Rect, Int32) -> Bitmap? = { _, _, _ in nil } }
enum BitmapFactory { final class Options { var inPreferredConfig: Bitmap.Config?, inSampleSize: Int32 = 1, inMutable = false, inJustDecodeBounds = false, outWidth: Int32 = 0, outHeight: Int32 = 0 }
    static func decodeFile(_ p: String, _ o: Options? = nil) -> Bitmap? { guard let (w, h) = ImageDecoding.size(p) else { return nil }
        o?.outWidth = w; o?.outHeight = h; if o?.inJustDecodeBounds == true { return nil }; return ImageDecoding.region(p, Rect(0, 0, w, h), o?.inSampleSize ?? 1) } }
final class BitmapRegionDecoder { let width: Int32, height: Int32; private let p: String
    private init(_ p: String, _ s: (Int32, Int32)) { self.p = p; width = s.0; height = s.1 }
    static func newInstance(_ p: String, _ s: Bool) throws -> BitmapRegionDecoder { guard let z = ImageDecoding.size(p) else { throw LunaError("无法读取图片") }; return BitmapRegionDecoder(p, z) }
    func decodeRegion(_ r: Rect, _ o: BitmapFactory.Options?) -> Bitmap? { ImageDecoding.region(p, r, o?.inSampleSize ?? 1) }
    func recycle() {} }

/// 二维仿射变换，后乘语义。
final class Matrix { var a: Float = 1, b: Float = 0, c: Float = 0, d: Float = 1, tx: Float = 0, ty: Float = 0, degrees: Float = 0
    func reset() { a = 1; b = 0; c = 0; d = 1; tx = 0; ty = 0; degrees = 0 }
    func postTranslate(_ x: Float, _ y: Float) { tx += x; ty += y }
    func postScale(_ x: Float, _ y: Float) { a *= x; c *= x; tx *= x; b *= y; d *= y; ty *= y }
    func postRotate(_ g: Float) { degrees += g; let r = Double(g) * .pi / 180, s = Float(Foundation.sin(r)), k = Float(Foundation.cos(r))
        (a, b) = (k * a - s * b, s * a + k * b); (c, d) = (k * c - s * d, s * c + k * d); (tx, ty) = (k * tx - s * ty, s * tx + k * ty) } }
enum PorterDuff { enum Mode { case SCREEN } }
struct PorterDuffXfermode { init(_ m: PorterDuff.Mode) {} }
struct LightingColorFilter { let mul: Int32; init(_ m: Int32, _ a: Int32) { mul = m } }
final class Paint { static let ANTI_ALIAS_FLAG: Int32 = 1, FILTER_BITMAP_FLAG: Int32 = 2; var xfermode: PorterDuffXfermode?, colorFilter: LightingColorFilter?, alpha: Int32 = 255; init(_ f: Int32) {} }
/// 双线性取样绘制，支持普通覆盖与滤色混合，用于二次曝光对齐和星芒贴图。
final class Canvas { private let t: Bitmap; private var top: Float = 0, bottom: Float; init(_ b: Bitmap) { t = b; bottom = Float(b.height) }
    func save() -> Int32 { 0 }
    func restoreToCount(_ i: Int32) { top = 0; bottom = Float(t.height) }
    func clipRect(_ l: Float, _ tp: Float, _ r: Float, _ b: Float) { top = tp; bottom = b }
    func drawBitmap(_ s: Bitmap, _ m: Matrix, _ p: Paint?) {
        let det = m.a * m.d - m.b * m.c; guard det != 0 else { return }
        let sw = Float(s.width), sh = Float(s.height), xs = [m.tx, m.a * sw + m.tx, m.c * sh + m.tx, m.a * sw + m.c * sh + m.tx], ys = [m.ty, m.b * sw + m.ty, m.d * sh + m.ty, m.b * sw + m.d * sh + m.ty]
        let x0 = Swift.max(0, xs.min()!.toInt()), x1 = Swift.min(t.width, xs.max()!.toInt() + 2), y0 = Swift.max(top.toInt(), ys.min()!.toInt()), y1 = Swift.min(Swift.min(t.height, kceil(bottom).toInt()), ys.max()!.toInt() + 2)
        guard x0 < x1, y0 < y1 else { return }
        let screen = p?.xfermode != nil, mul = p?.colorFilter?.mul ?? 0xFFFFFF, al = Float(p?.alpha ?? 255) / 255, sp = s.px, tp = t.px, W = t.width
        let kr = Float((mul >> 16) & 255) / 255, kg = Float((mul >> 8) & 255) / 255, kb = Float(mul & 255) / 255
        IntStream.range(y0, y1).parallel().forEach { y in for x in x0..<x1 {
            let ux = Float(x) + 0.5 - m.tx, uy = Float(y) + 0.5 - m.ty, fx = (m.d * ux - m.c * uy) / det - 0.5, fy = (m.a * uy - m.b * ux) / det - 0.5
            if fx < -0.5 || fy < -0.5 || fx > sw - 0.5 || fy > sh - 0.5 { continue }
            let cx = fx.coerceIn(0, sw - 1), cy = fy.coerceIn(0, sh - 1), ix = cx.toInt(), iy = cy.toInt(), jx = Swift.min(ix + 1, s.width - 1), jy = Swift.min(iy + 1, s.height - 1), u = cx - Float(ix), v = cy - Float(iy)
            var A: Float = 0, R: Float = 0, G: Float = 0, B: Float = 0
            for (q, w) in [(sp[iy * s.width + ix], (1 - u) * (1 - v)), (sp[iy * s.width + jx], u * (1 - v)), (sp[jy * s.width + ix], (1 - u) * v), (sp[jy * s.width + jx], u * v)] { let aa = Float(ushr(q, 24)) * w / 255; A += aa; R += aa * Float((q >> 16) & 255); G += aa * Float((q >> 8) & 255); B += aa * Float(q & 255) }
            A *= al; R *= al * kr; G *= al * kg; B *= al * kb; if A <= 0.002 { continue }
            let o = y * W + x, d = tp[o], dr = Float((d >> 16) & 255), dg = Float((d >> 8) & 255), db = Float(d & 255)
            let r = screen ? R + dr - R * dr / 255 : R + dr * (1 - A), g = screen ? G + dg - G * dg / 255 : G + dg * (1 - A), b = screen ? B + db - B * db / 255 : B + db * (1 - A)
            tp[o] = -16777216 | ((r + 0.5).toInt().coerceIn(0, 255) << 16) | ((g + 0.5).toInt().coerceIn(0, 255) << 8) | (b + 0.5).toInt().coerceIn(0, 255)
        } }
    } }

/// 4×5 颜色矩阵，算法与 Android 的同名类一致。
public final class ColorMatrix { public let array: FloatArray
    init(_ a: FloatArray) { array = a.copyOf() }
    convenience init() { self.init(FloatArray([1,0,0,0,0, 0,1,0,0,0, 0,0,1,0,0, 0,0,0,1,0])) }
    func set(_ s: FloatArray) { System.arraycopy(s, 0, array, 0, 20) }
    func setSaturation(_ s: Float) { array.fill(0); let i = 1 - s, R = 0.213 * i, G = 0.715 * i, B = 0.072 * i
        array[0] = R + s; array[1] = G; array[2] = B; array[5] = R; array[6] = G + s; array[7] = B; array[10] = R; array[11] = G; array[12] = B + s; array[18] = 1 }
    func postConcat(_ p: ColorMatrix) { let a = p.array, b = array.copyOf(); var k: Int32 = 0
        for j: Int32 in [0, 5, 10, 15] { for i: Int32 in 0..<4 { let s = a[j] * b[i] + a[j + 1] * b[i + 5]; array[k] = s + a[j + 2] * b[i + 10] + a[j + 3] * b[i + 15]; k += 1 }
            let s = a[j] * b[4] + a[j + 1] * b[9]; array[k] = s + a[j + 2] * b[14] + a[j + 3] * b[19] + a[j + 4]; k += 1 } } }

/// 人脸检测由宿主提供（App 用 Vision），返回 (中点 x, 中点 y, 眼距, 置信度)，单位为像素。
public enum FaceProvider { nonisolated(unsafe) public static var find: (Bitmap, Int) -> [(Float, Float, Float, Float)] = { _, _ in [] } }
final class FaceDetector { let n: Int32; init(_ w: Int32, _ h: Int32, _ n: Int32) { self.n = n }
    final class Face { let v: (Float, Float, Float, Float); init(_ v: (Float, Float, Float, Float)) { self.v = v }; func confidence() -> Float { v.3 }; func eyesDistance() -> Float { v.2 }; func getMidPoint(_ p: PointF) { p.x = v.0; p.y = v.1 } }
    func findFaces(_ b: Bitmap, _ f: KArray<Face?>) -> Int32 { let r = FaceProvider.find(b, Int(n)).prefix(Int(n)); for (i, x) in r.enumerated() { f[Int32(i)] = Face(x) }; return Int32(r.count) } }

/// 只读映射的 16 位原始数据文件。
final class RandomAccessFile { let d: NSData; init(_ f: File, _ m: String) throws { d = try NSData(contentsOfFile: f.absolutePath, options: .alwaysMapped) }
    func length() -> Int64 { Int64(d.length) }; func close() {} ; func use<R>(_ f: (RandomAccessFile) throws -> R) rethrows -> R { try f(self) }
    func shorts() -> ShortBuffer { ShortBuffer(d) } }
final class ShortBuffer { private let d: NSData; private let p: UnsafePointer<Int16>; private let n: Int32; private var pos: Int32 = 0
    init(_ d: NSData) { self.d = d; p = d.bytes.assumingMemoryBound(to: Int16.self); n = Int32(d.length / 2) }
    func duplicate() -> ShortBuffer { ShortBuffer(d) }
    @discardableResult func position(_ i: Int32) -> ShortBuffer { pos = i; return self }
    func limit() -> Int32 { n }; func remaining() -> Int32 { n - pos }; func capacity() -> Int32 { n }
    func get(_ i: Int32) -> Int16 { p[Int(i)] }
    @discardableResult func get(_ a: ShortArray, _ o: Int32, _ c: Int32) -> ShortBuffer { precondition(pos + c <= n); memcpy(a.base + Int(o), p + Int(pos), Int(c) * 2); pos += c; return self }
    @discardableResult func get(_ a: ShortArray) -> ShortBuffer { get(a, 0, a.size) } }
