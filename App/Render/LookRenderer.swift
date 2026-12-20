import CoreImage
import CoreImage.CIFilterBuiltins
import HengjuanCore
import Metal

/// 预览和成片共用的调色链：导入 LUT → 风格色表 → 锐化 → 光晕 → 颗粒。
final class LookRenderer: @unchecked Sendable {
    static let p3 = CGColorSpace(name: CGColorSpace.displayP3)!
    static let srgb = CGColorSpace(name: CGColorSpace.sRGB)!

    let device: MTLDevice?
    let context: CIContext
    private let lock = NSLock()
    private var recipeCache: [(key: ColorRecipe, size: Int, data: Data)] = []
    private var lutCache: [(id: String, amount: Float, size: Int, data: Data)] = []

    init() {
        device = MTLCreateSystemDefaultDevice()
        let o: [CIContextOption: Any] = [.workingColorSpace: CGColorSpace(name: CGColorSpace.extendedLinearDisplayP3)!, .cacheIntermediates: false]
        context = device.map { CIContext(mtlDevice: $0, options: o) } ?? CIContext(options: o)
    }

    private static let grain: CIImage = {
        let n = 512, g = FilmGrain.tile(size: n)
        return CIImage(bitmapData: Data(g), bytesPerRow: n, size: CGSize(width: n, height: n), format: .L8, colorSpace: nil)
    }()

    private func cube(_ r: ColorRecipe, _ size: Int) -> Data {
        // 颗粒等空间参数不影响色表，去掉后缓存命中率更高
        var k = r; k.grain = 0; k.halation = 0; k.sharpness = 0
        if let hit = lock.withLock({ recipeCache.first { $0.size == size && $0.key == k } }) { return hit.data }
        let d = ColorEngine(k).bakeCube(size: size).withUnsafeBytes { Data($0) }
        lock.withLock { recipeCache.append((k, size, d)); if recipeCache.count > 6 { recipeCache.removeFirst() } }
        return d
    }

    private func cube(_ l: CubeLUT, id: String, amount: Float) -> (Int, Data) {
        if let hit = lock.withLock({ lutCache.first { $0.id == id && $0.amount == amount } }) { return (hit.size, hit.data) }
        let n = l.normalized(amount: amount)
        let d = n.rgba.withUnsafeBytes { Data($0) }
        lock.withLock { lutCache.append((id, amount, n.size, d)); if lutCache.count > 3 { lutCache.removeFirst() } }
        return (n.size, d)
    }

    private func apply(_ img: CIImage, cube d: Data, size: Int, space: CGColorSpace) -> CIImage {
        let f = CIFilter.colorCubeWithColorSpace()
        f.inputImage = img
        f.cubeDimension = Float(size)
        f.cubeData = d
        f.colorSpace = space
        return f.outputImage ?? img
    }

    func render(_ input: CIImage, look: Look, scene: SceneStats?, lut: CubeLUT?, preview: Bool) -> CIImage {
        var img = input
        let ext = input.extent
        if let l = lut, let id = look.lutID, look.lutAmount > 0 {
            let c = cube(l, id: id, amount: look.lutAmount)
            img = apply(img, cube: c.1, size: c.0, space: Self.srgb)
        }
        let r = look.recipe(scene: scene)
        if !r.isNeutralColor {
            let n = preview ? 40 : 64
            img = apply(img, cube: cube(r, n), size: n, space: Self.p3)
        }
        let w = max(ext.width, ext.height)
        if r.sharpness > 0, !preview {
            let f = CIFilter.sharpenLuminance()
            f.inputImage = img.clampedToExtent(); f.sharpness = 0.7 * r.sharpness; f.radius = Float(w / 2400)
            img = f.outputImage?.cropped(to: ext) ?? img
        }
        if r.halation > 0.01 { img = halation(img, r.halation, w).cropped(to: ext) }
        if r.grain > 0.01 { img = grain(img, r.grain, w).cropped(to: ext) }
        return img
    }

    /// 强光穿过片基后反射回来的红晕。
    private func halation(_ img: CIImage, _ k: Float, _ w: CGFloat) -> CIImage {
        let pick = CIFilter.colorMatrix()           // 线性工作空间里 (x - 0.6) × 2.5
        pick.inputImage = img
        pick.rVector = CIVector(x: 2.5, y: 0, z: 0, w: 0); pick.gVector = CIVector(x: 0, y: 2.5, z: 0, w: 0); pick.bVector = CIVector(x: 0, y: 0, z: 2.5, w: 0)
        pick.biasVector = CIVector(x: -1.5, y: -1.5, z: -1.5, w: 0)
        let cl = CIFilter.colorClamp()
        cl.inputImage = pick.outputImage; cl.minComponents = CIVector(x: 0, y: 0, z: 0, w: 1); cl.maxComponents = CIVector(x: 1, y: 1, z: 1, w: 1)
        let blur = CIFilter.gaussianBlur()
        blur.inputImage = cl.outputImage?.clampedToExtent(); blur.radius = Float(w * 0.0075)
        let tint = CIFilter.colorMatrix()
        let a = CGFloat(0.42 * k)
        tint.inputImage = blur.outputImage
        tint.rVector = CIVector(x: a, y: a * 0.3, z: a * 0.1, w: 0); tint.gVector = CIVector(x: a * 0.18, y: a * 0.06, z: 0, w: 0); tint.bVector = CIVector(x: a * 0.05, y: 0, z: 0, w: 0)
        tint.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        let mix = CIFilter.screenBlendMode()        // 滤色叠加：亮处不再增亮，红晕只出现在暗侧边缘
        mix.inputImage = tint.outputImage; mix.backgroundImage = img
        return mix.outputImage ?? img
    }

    private func grain(_ img: CIImage, _ k: Float, _ w: CGFloat) -> CIImage {
        let s = max(0.6, w / 3000)                  // 颗粒大小跟画幅走，预览与成片看起来一致
        let tile = CIFilter.affineTile()
        tile.inputImage = Self.grain; tile.transform = CGAffineTransform(scaleX: s, y: s)
        let m = CIFilter.colorMatrix()
        let a = CGFloat(0.75 * k), b = 0.5 - a / 2
        m.inputImage = tile.outputImage
        m.rVector = CIVector(x: a, y: 0, z: 0, w: 0); m.gVector = CIVector(x: a, y: 0, z: 0, w: 0); m.bVector = CIVector(x: a, y: 0, z: 0, w: 0)
        m.biasVector = CIVector(x: b, y: b, z: b, w: 0)
        let mix = CIFilter.softLightBlendMode()     // 0.5 为中性，中间调颗粒最明显，黑白两端自然收敛
        mix.inputImage = m.outputImage; mix.backgroundImage = img
        return mix.outputImage ?? img
    }

    // MARK: 星芒

    private var sprites: [Starburst.Aperture: CIImage] = [:]
    private func sprite(_ ap: Starburst.Aperture) -> CIImage {
        if let s = lock.withLock({ sprites[ap] }) { return s }
        let n = 1024
        let px = Starburst.sprite(ap, size: n).map { UInt8(clamp($0, 0, 1) * 255 + 0.5) }
        let img = CIImage(bitmapData: Data(px), bytesPerRow: n, size: CGSize(width: n, height: n), format: .L8, colorSpace: nil)
        lock.withLock { sprites[ap] = img }
        return img
    }

    func starburst(_ img: CIImage, lights: [Starburst.Light], aperture ap: Starburst.Aperture) -> CIImage {
        guard ap != .off, !lights.isEmpty else { return img }
        let e = img.extent, short = min(e.width, e.height), base = sprite(ap)
        var out = img
        for l in lights {
            let size = short * CGFloat(ap.reach) * 2 * CGFloat(0.55 + 0.45 * l.strength + l.radius * 6)
            let s = size / base.extent.width
            // CI 坐标原点在左下
            let c = CGPoint(x: e.minX + CGFloat(l.x) * e.width, y: e.maxY - CGFloat(l.y) * e.height)
            let m = CIFilter.colorMatrix()
            let k = CGFloat(l.strength)
            m.inputImage = base.transformed(by: CGAffineTransform(a: s, b: 0, c: 0, d: s, tx: c.x - size / 2, ty: c.y - size / 2))
            m.rVector = CIVector(x: k * CGFloat(l.color.x), y: 0, z: 0, w: 0); m.gVector = CIVector(x: k * CGFloat(l.color.y), y: 0, z: 0, w: 0)
            m.bVector = CIVector(x: k * CGFloat(l.color.z), y: 0, z: 0, w: 0)
            let mix = CIFilter.screenBlendMode()
            mix.inputImage = m.outputImage; mix.backgroundImage = out
            out = mix.outputImage?.cropped(to: e) ?? out
        }
        return out
    }
}
