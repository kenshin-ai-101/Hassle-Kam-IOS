import CoreImage
import LunaCore
import Metal
import QuartzCore
import SwiftUI
import UIKit

/// 取景器渲染。每帧：裁画幅和数码变焦 → 滤镜色表 → 光圈星芒 → 双重曝光叠影 → 画进 CAMetalLayer。
final class FinderRenderer: @unchecked Sendable {
    struct State {
        var look = LookState()
        var format: FrameFormat = .pano65x24
        var zoom: CGFloat = 1
        var star = 0
        var frozen = false
        var iso = 100
        var seconds = 0.01
    }
    private let renderer: LookRenderer
    private let commandQueue: MTLCommandQueue?
    private let lock = NSLock()
    private var state = State(), layer: CAMetalLayer?, size = CGSize.zero, burst: CIImage?, scene: SceneReading?
    private var busy = false, lastHDR = 0.0, lastScene = 0.0, lastStar = 0.0
    private let analysisQueue = DispatchQueue(label: "hasslekam.analysis", qos: .utility)
    private var sources: [Starburst.Source] = []      // 只在 analysisQueue 上访问

    /// 每 0.45 秒给出一次 HDR 判断。在后台队列回调。
    var onHDR: ((HDRReading) -> Void)?

    init(renderer: LookRenderer) { self.renderer = renderer; commandQueue = renderer.device?.makeCommandQueue() }

    func update(_ f: (inout State) -> Void) { lock.withLock { f(&state); if state.star == 0 { burst = nil } } }
    func attach(_ l: CAMetalLayer, size s: CGSize) { lock.withLock { layer = l; size = s } }
    private var lastBase: CIImage?

    /// 当前画面（已裁画幅，未加滤镜）的小图，供构图分析和弱光测光使用。
    func snapshot(maxSide: Int) -> Bitmap? { lock.withLock { lastBase }.flatMap { small($0, maxSide) } }
    private func small(_ img: CIImage, _ side: Int) -> Bitmap? {
        let k = min(1, CGFloat(side) / max(img.extent.width, img.extent.height))
        return FrameCodec.bitmap(img.transformed(by: CGAffineTransform(scaleX: k, y: k)), context: renderer.context)
    }

    func consume(_ buffer: CVPixelBuffer) {
        let (s, target, layer, over, reading) = lock.withLock { (state, size, self.layer, burst, scene) }
        guard !s.frozen, let layer, target.width > 1, target.height > 1, let commandQueue else { return }
        let full = CIImage(cvPixelBuffer: buffer)
        let crop = CropRect.centered(imageWidth: Int(full.extent.width), imageHeight: Int(full.extent.height), format: s.format)
        let z = max(1, s.zoom), w = CGFloat(crop.width) / z, h = CGFloat(crop.height) / z
        let rect = CGRect(x: full.extent.midX - w / 2, y: full.extent.midY - h / 2, width: w, height: h)
        let base = full.cropped(to: rect).transformed(by: CGAffineTransform(translationX: -rect.minX, y: -rect.minY))
        lock.withLock { lastBase = base }
        analyze(base, s)

        let k = max(target.width / w, target.height / h)
        var img = renderer.render(base.transformed(by: CGAffineTransform(scaleX: k, y: k)), look: s.look, scene: reading, preview: true)
        if let over, s.star > 0 { img = renderer.screen(over.transformed(by: CGAffineTransform(scaleX: target.width / over.extent.width, y: target.height / over.extent.height)), over: img) }

        guard let drawable = layer.nextDrawable(), let cb = commandQueue.makeCommandBuffer() else { return }
        let dest = CIRenderDestination(width: Int(target.width), height: Int(target.height), pixelFormat: layer.pixelFormat, commandBuffer: cb) { drawable.texture }
        dest.colorSpace = LookRenderer.srgb
        _ = try? renderer.context.startTask(toRender: img, from: CGRect(origin: .zero, size: target), to: dest, at: .zero)
        cb.present(drawable)
        cb.commit()
    }

    private func analyze(_ img: CIImage, _ s: State) {
        let now = CACurrentMediaTime()
        let (hdr, ai, star) = (onHDR != nil && now - lastHDR > 0.45, s.look.isAI && now - lastScene > 0.4, s.star > 0 && now - lastStar > 0.12)
        guard hdr || ai || star, lock.withLock({ if busy { return false }; busy = true; return true }) else { return }
        if hdr { lastHDR = now }; if ai { lastScene = now }; if star { lastStar = now }
        // 视频帧缓冲会被系统回收复用，所以在当前队列同步取出像素，只把后续计算放到后台
        let a = hdr || ai ? small(img, 128) : nil, b = star ? small(img, 160) : nil
        analysisQueue.async { [weak self] in
            guard let self else { return }
            if let a, hdr { onHDR?(HDRReading.read(a, iso: s.iso)) }
            if let a, ai { let r = SceneReading(a, iso: s.iso); lock.withLock { if self.scene.map({ !r.isClose(to: $0) }) ?? true { self.scene = r } } }
            if let b {
                sources = Starburst.detect(b, iso: s.iso, seconds: s.seconds, previous: sources)
                let w = 640, o = sources.isEmpty ? nil : FrameCodec.image(Starburst.overlay(sources, stop: s.star, width: w, height: Int(Double(w) / s.format.ratio)))
                lock.withLock { self.burst = self.state.star > 0 ? o : nil }
            }
            lock.withLock { self.busy = false }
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
            l.colorspace = LookRenderer.srgb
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
