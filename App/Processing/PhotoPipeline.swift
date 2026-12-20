import CoreImage
import Foundation
import HengjuanCore
import ImageIO
import os
import UIKit
import UniformTypeIdentifiers
import WidgetKit

/// 拍摄瞬间的全部设置快照。处理在后台进行，期间用户改动界面不影响已拍的照片。
struct Recipe {
    var look = Look()
    var lut: CubeLUT?
    var scene: SceneStats?
    var format: FrameFormat = .pano65x24
    var frame: FrameStyle = .none
    var aperture: Starburst.Aperture = .off
    var focal35 = 24
    var device = "iPhone"
    var keepOriginal = false
    var jpeg = false
}

struct Developed {
    var thumbnail: UIImage
    var info: ShotInfo
    var framed: Data
}

enum PipelineError: LocalizedError {
    case decode, encode
    var errorDescription: String? { self == .decode ? "照片数据无法读取" : "照片编码失败" }
}

/// 成片管线：合成（可选）→ 裁切 → 调色 → 星芒 → 相框 → 编码 → 存入相册。
final class PhotoPipeline: @unchecked Sendable {
    let renderer: LookRenderer
    init(renderer: LookRenderer) { self.renderer = renderer }

    // MARK: 入口

    func develop(_ shot: CapturedShot, _ r: Recipe) async throws -> Developed {
        guard let d = shot.processed.first, let img = ImageBridge.decode(d) else { throw PipelineError.decode }
        let id = shot.liveMovie != nil ? UUID().uuidString : nil
        var movie: URL?
        if let src = shot.liveMovie, let id {
            let renderer = self.renderer
            // 视频帧去掉颗粒：逐帧相同的颗粒看起来像镜头上的灰
            var look = r.look; look.style.recipe.grain = 0; look.adjust.grain = 0
            movie = try? await LivePhotoWriter.process(src, id: id, format: r.format, render: {
                renderer.render($0, look: look, scene: r.scene, lut: r.lut, preview: true)
            }, context: renderer.context)
            try? FileManager.default.removeItem(at: src)
        }
        // 实况照片的静帧必须与视频同画幅，不能加外框
        return try await finish(ImageBridge.crop(img, to: r.format), shot.metadata, r, original: d, raw: shot.raw, livePhotoID: movie != nil ? id : nil, movie: movie)
    }

    func developHDR(_ shot: CapturedShot, ev: [Float], _ r: Recipe) async throws -> Developed {
        let frames = shot.processed.compactMap { pixels($0, r.format) }
        guard let first = frames.first else { throw PipelineError.decode }
        // 个别帧没拿到就按普通照片处理，不让用户丢掉这一张
        guard frames.count == ev.count, frames.count > 1 else { return try await finish(ImageBridge.image(first), shot.metadata, r) }
        let lin = HDRMerge.merge(frames, ev: ev)
        let out = Denoise.apply(ToneMapper.hdr(for: lin).render(lin), chroma: 0.4)
        return try await finish(ImageBridge.image(out), shot.metadata, r)
    }

    func developStack(_ stack: FrameStacker, mode: CaptureMode, metadata: [String: Any], _ r: Recipe) async throws -> Developed {
        let n = Float(stack.count), lin = stack.finish()
        let out: PixelImage
        switch mode {
        case .night: out = Denoise.apply(ToneMapper.night(for: lin).render(lin), chroma: 1, luma: clamp(1.3 / n.squareRoot(), 0.25, 0.8))
        case .clean: out = Denoise.apply(lin.encoded(), chroma: 0.5)
        default: out = lin.encoded()
        }
        return try await finish(ImageBridge.image(out), metadata, r)
    }

    /// RAW 合成。传感器数据没有方向信息，所以全程在传感器方向上处理，最后再按成片的方向标记转正。
    func developRaw(_ shots: [CapturedShot], _ r: Recipe) async throws -> Developed {
        let frames = shots.flatMap(\.bayer)
        guard let first = frames.first, let d = shots.first?.processed.first, let ref0 = CIImage(data: d) else { throw PipelineError.decode }
        let c = CropRect.centered(imageWidth: first.width, imageHeight: first.height, format: r.format)
        func cut(_ f: BayerFrame) -> BayerFrame { f.cropped(x: c.x / 2 * 2, y: c.y / 2 * 2, width: c.width, height: c.height) }
        guard let ref = ImageBridge.pixels(ImageBridge.crop(ref0, to: r.format), context: renderer.context) else { throw PipelineError.decode }
        let stack = RawStacker(first: cut(first))
        for f in frames.dropFirst() where f.width == first.width && f.height == first.height && f.pattern == first.pattern { stack.add(cut(f)) }
        let out = Denoise.apply(stack.finish(reference: ref), chroma: 0.5)
        let o = (shots[0].metadata[kCGImagePropertyOrientation as String] as? NSNumber).flatMap { CGImagePropertyOrientation(rawValue: $0.uint32Value) } ?? .up
        var img = ImageBridge.image(out).oriented(o)
        img = img.transformed(by: CGAffineTransform(translationX: -img.extent.minX, y: -img.extent.minY))
        return try await finish(img, shots[0].metadata, r, raw: shots[0].raw)
    }

    /// 亿像素。固定存 JPEG：这么大的 HEIC 很多软件打不开。
    func developUltra(_ shots: [CapturedShot], _ r: Recipe) async throws -> Developed {
        var frames = shots.flatMap(\.processed).compactMap { pixels($0, r.format) }
        guard let first = frames.first else { throw PipelineError.decode }
        let s = UltraResolution.scale(width: max(first.width, first.height), height: min(first.width, first.height), format: r.format, memoryBudget: Int(os_proc_available_memory()))
        let out = UltraResolution.reconstruct(frames, scale: s)
        frames = []
        var big = r; big.jpeg = true
        return try await finish(ImageBridge.image(out), shots[0].metadata, big)
    }

    func developDouble(_ a: CapturedShot, _ b: CapturedShot, _ r: Recipe) async throws -> Developed {
        guard let x = a.processed.first.flatMap({ pixels($0, r.format) }), let y = b.processed.first.flatMap({ pixels($0, r.format) }) else { throw PipelineError.decode }
        return try await finish(ImageBridge.image(DoubleExposure.blend(x, y)), b.metadata, r)
    }

    func developPanorama(_ frames: [PixelImage], focal: Float, yaw: [Float], metadata: [String: Any], _ r: Recipe) async throws -> Developed {
        try await finish(ImageBridge.image(try Panorama.stitch(frames, focal: focal, yaw: yaw)), metadata, r)
    }

    // MARK: 取像素

    func pixels(_ d: Data, _ f: FrameFormat, longSide: CGFloat = .infinity) -> PixelImage? {
        guard let i = ImageBridge.decode(d) else { return nil }
        let c = ImageBridge.crop(i, to: f)
        return ImageBridge.pixels(longSide.isFinite ? ImageBridge.resized(c, longSide: longSide) : c, context: renderer.context)
    }

    func ghost(_ shot: CapturedShot, _ r: Recipe) -> CIImage? {
        guard let d = shot.processed.first, let i = ImageBridge.decode(d) else { return nil }
        let s = ImageBridge.resized(ImageBridge.crop(i, to: r.format), longSide: 1600)
        return ImageBridge.cgImage(s, context: renderer.context).map { CIImage(cgImage: $0) }
    }

    // MARK: 收尾

    private func finish(_ base: CIImage, _ meta: [String: Any], _ r: Recipe, original: Data? = nil, raw: Data? = nil, livePhotoID: String? = nil, movie: URL? = nil) async throws -> Developed {
        var img = renderer.render(base, look: r.look, scene: r.scene, lut: r.lut, preview: false)
        if r.aperture != .off, let small = ImageBridge.pixels(ImageBridge.resized(base, longSide: 1200), context: renderer.context) {
            img = renderer.starburst(img, lights: Starburst.detect(small), aperture: r.aperture)
        }
        guard let photo = ImageBridge.cgImage(img, context: renderer.context) else { throw PipelineError.encode }
        let info = Self.info(meta, r)
        let framed = movie == nil ? (r.frame.compose(photo, info: info) ?? photo) : photo
        let type: UTType = r.jpeg ? .jpeg : .heic
        let m = ImageBridge.metadata(from: meta, width: framed.width, height: framed.height, livePhotoID: livePhotoID)
        guard let data = ImageBridge.encode(framed, type: type, quality: 0.94, metadata: m) else { throw PipelineError.encode }

        var items = [PhotoSaver.Item(photo: data, raw: raw, liveMovie: movie, date: info.date)]
        if r.keepOriginal, let original { items.append(.init(photo: original, raw: nil, liveMovie: nil, date: info.date)) }
        try await PhotoSaver.save(items)

        let thumb = Self.thumbnail(framed, longSide: 1800)
        updateWidget(photo, info, r)
        return Developed(thumbnail: UIImage(cgImage: thumb), info: info, framed: data)
    }

    private static func info(_ meta: [String: Any], _ r: Recipe) -> ShotInfo {
        let e = meta[kCGImagePropertyExifDictionary as String] as? [String: Any] ?? [:]
        func num(_ k: CFString) -> Double? { (e[k as String] as? NSNumber)?.doubleValue }
        let iso = (e[kCGImagePropertyExifISOSpeedRatings as String] as? [NSNumber])?.first?.intValue ?? 0
        return ShotInfo(device: r.device, focal35: r.focal35, aperture: num(kCGImagePropertyExifFNumber) ?? 0, seconds: num(kCGImagePropertyExifExposureTime) ?? 0, iso: iso, date: Date())
    }

    static func thumbnail(_ img: CGImage, longSide: CGFloat) -> CGImage {
        let k = min(1, longSide / CGFloat(max(img.width, img.height)))
        let w = max(1, Int(CGFloat(img.width) * k)), h = max(1, Int(CGFloat(img.height) * k))
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: LookRenderer.p3, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return img }
        c.interpolationQuality = .high
        c.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        return c.makeImage() ?? img
    }

    private func updateWidget(_ photo: CGImage, _ info: ShotInfo, _ r: Recipe) {
        guard let url = SharedStore.latestPhotoURL else { return }
        // 小部件内存上限很低，只给一张小图
        if let d = ImageBridge.encode(Self.thumbnail(photo, longSide: 900), type: .jpeg, quality: 0.85, metadata: [:]) { try? d.write(to: url, options: .atomic) }
        SharedStore.latest = .init(caption: info.parameters, date: info.dateText, isScroll: r.format == .pano65x24)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
