import CoreImage
import CoreImage.CIFilterBuiltins
import LunaCore
import Metal

/// 取景预览和实况视频的调色。静帧不走这里，直接用参考项目的逐像素算法处理。
final class LookRenderer: @unchecked Sendable {
    static let srgb = CGColorSpace(name: CGColorSpace.sRGB)!
    let device: MTLDevice?
    let context: CIContext
    private let lock = NSLock()
    private var cache: [(look: LookState, scene: SceneReading?, data: Data)] = []
    private static let size = 33

    init() {
        device = MTLCreateSystemDefaultDevice()
        let o: [CIContextOption: Any] = [.cacheIntermediates: false]
        context = device.map { CIContext(mtlDevice: $0, options: o) } ?? CIContext(options: o)
    }

    private func cube(_ l: LookState, _ s: SceneReading?) -> Data {
        let scene = l.isAI ? s : nil
        func same(_ a: SceneReading?) -> Bool { a == nil && scene == nil || a.flatMap { x in scene.map { x.isClose(to: $0) } } ?? false }
        if let hit = lock.withLock({ cache.first { $0.look == l && same($0.scene) } }) { return hit.data }
        let d = Filters.previewCube(l, scene: scene, size: Self.size).withUnsafeBytes { Data($0) }
        lock.withLock { cache.append((l, scene, d)); if cache.count > 4 { cache.removeFirst() } }
        return d
    }

    func render(_ input: CIImage, look: LookState, scene: SceneReading?, preview: Bool) -> CIImage {
        guard !look.isIdentity else { return input }
        let f = CIFilter.colorCubeWithColorSpace()
        f.inputImage = input; f.cubeDimension = Float(Self.size); f.cubeData = cube(look, scene); f.colorSpace = Self.srgb
        return f.outputImage ?? input
    }
    func screen(_ a: CIImage, over b: CIImage) -> CIImage {
        let f = CIFilter.screenBlendMode(); f.inputImage = a; f.backgroundImage = b
        return f.outputImage?.cropped(to: b.extent) ?? b
    }
}
