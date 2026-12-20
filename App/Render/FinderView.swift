import AVFoundation
import CoreImage
import HengjuanCore
import Metal
import QuartzCore
import SwiftUI
import UIKit

/// 取景器渲染。每帧：裁画幅 → 调色 → 直接画进 CAMetalLayer，全程在视频队列上，不占主线程。
final class FinderRenderer: @unchecked Sendable {
    struct State {
        var look = Look()
        var lut: CubeLUT?
        var scene: SceneStats?
        var format: FrameFormat = .pano65x24
        var aperture: Starburst.Aperture = .off
        var lights: [Starburst.Light] = []
        var ghost: CIImage?                   // 双重曝光的第一张
        var frozen = false
        var peaking = false
    }
    private let renderer: LookRenderer
    private let commandQueue: MTLCommandQueue?
    private let lock = NSLock()
    private var state = State()
    private weak var layer: CAMetalLayer?
    private var size = CGSize.zero
    private var analyzing = false
    private var lastAnalysis = CACurrentMediaTime()
    private let analysisQueue = DispatchQueue(label: "hengjuan.analysis", qos: .utility)

    /// 每约 0.25 秒给出一张裁好画幅、未调色的小图。在后台队列回调。
    var onAnalysis: ((PixelImage) -> Void)?

    init(renderer: LookRenderer) { self.renderer = renderer; commandQueue = renderer.device?.makeCommandQueue() }

    func update(_ f: (inout State) -> Void) { lock.withLock { f(&state) } }
    func attach(_ l: CAMetalLayer, size s: CGSize) { lock.withLock { layer = l; size = s } }

    func consume(_ buffer: CVPixelBuffer) {
        let (s, target, layer) = lock.withLock { (state, size, self.layer) }
        guard !s.frozen, let layer, target.width > 1, target.height > 1, let commandQueue else { return }
        let full = CIImage(cvPixelBuffer: buffer)
        let crop = CropRect.centered(imageWidth: Int(full.extent.width), imageHeight: Int(full.extent.height), format: s.format)
        let rect = CGRect(x: crop.x, y: crop.y, width: crop.width, height: crop.height)
        let base = full.cropped(to: rect).transformed(by: CGAffineTransform(translationX: -rect.minX, y: -rect.minY))
        analyze(base)

        let k = max(target.width / rect.width, target.height / rect.height)
        var img = base.transformed(by: CGAffineTransform(scaleX: k, y: k))
        img = renderer.render(img, look: s.look, scene: s.scene, lut: s.lut, preview: true)
        if s.aperture != .off { img = renderer.starburst(img, lights: s.lights, aperture: s.aperture) }
        if let g = s.ghost {
            let gk = max(target.width / g.extent.width, target.height / g.extent.height)
            let m = CIFilter.colorMatrix()
            m.inputImage = g.transformed(by: CGAffineTransform(scaleX: gk, y: gk)); m.aVector = CIVector(x: 0, y: 0, z: 0, w: 0.45)
            if let o = m.outputImage { img = o.composited(over: img) }
        }
        if s.peaking, let e = Self.peaking(img) { img = e.composited(over: img) }

        guard let drawable = layer.nextDrawable(), let cb = commandQueue.makeCommandBuffer() else { return }
        let dest = CIRenderDestination(width: Int(target.width), height: Int(target.height), pixelFormat: layer.pixelFormat, commandBuffer: cb) { drawable.texture }
        dest.colorSpace = LookRenderer.p3
        _ = try? renderer.context.startTask(toRender: img, from: CGRect(origin: .zero, size: target), to: dest, at: .zero)
        cb.present(drawable)
        cb.commit()
    }

    /// 手动对焦时把清晰的边缘标成青色。
    private static func peaking(_ img: CIImage) -> CIImage? {
        let e = CIFilter.edges(); e.inputImage = img.clampedToExtent(); e.intensity = 5
        let m = CIFilter.colorMatrix()
        m.inputImage = e.outputImage
        let z = CIVector(x: 0, y: 0, z: 0, w: 0)
        m.rVector = z; m.gVector = z; m.bVector = z
        m.aVector = CIVector(x: 1.2, y: 1.2, z: 1.2, w: 0)
        m.biasVector = CIVector(x: 0.25, y: 0.95, z: 0.75, w: -0.9)
        let c = CIFilter.colorClamp(); c.inputImage = m.outputImage
        return c.outputImage?.cropped(to: img.extent)
    }

    private func analyze(_ img: CIImage) {
        let now = CACurrentMediaTime()
        let go = lock.withLock { () -> Bool in
            guard onAnalysis != nil, !analyzing, now - lastAnalysis > 0.25 else { return false }
            analyzing = true; lastAnalysis = now
            return true
        }
        guard go else { return }
        let k = min(1, 480 / max(img.extent.width, img.extent.height))
        let small = img.transformed(by: CGAffineTransform(scaleX: k, y: k))
        // 视频帧缓冲会被系统回收复用，所以在当前队列同步取出像素，只把后续计算放到后台
        let px = ImageBridge.pixels(small, context: renderer.context)
        analysisQueue.async { [weak self] in
            guard let self else { return }
            if let px { self.onAnalysis?(px) }
            self.lock.withLock { self.analyzing = false }
        }
    }
}

final class FinderUIView: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    var renderer: FinderRenderer? { didSet { setNeedsLayout() } }
    override func layoutSubviews() {
        super.layoutSubviews()
        guard let l = layer as? CAMetalLayer, bounds.width > 1 else { return }
        let s = traitCollection.displayScale
        let px = CGSize(width: (bounds.width * s).rounded(), height: (bounds.height * s).rounded())
        if l.device == nil {
            l.device = MTLCreateSystemDefaultDevice()
            l.pixelFormat = .bgra8Unorm
            l.framebufferOnly = false        // Core Image 需要以计算着色器写入
            l.colorspace = LookRenderer.p3
            l.isOpaque = true
        }
        if l.drawableSize != px { l.drawableSize = px }
        renderer?.attach(l, size: px)
    }
}

struct FinderView: UIViewRepresentable {
    let renderer: FinderRenderer
    func makeUIView(context: Context) -> FinderUIView {
        let v = FinderUIView(); v.backgroundColor = .black; v.renderer = renderer; v.isUserInteractionEnabled = false
        return v
    }
    func updateUIView(_ v: FinderUIView, context: Context) {}
}
