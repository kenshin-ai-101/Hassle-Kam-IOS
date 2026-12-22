import CoreImage
import Foundation
import ImageIO
import LunaCore
import UIKit

/// 一次快门要处理的全部内容。
struct DevelopJob: @unchecked Sendable {
    var request: DevelopRequest
    var settings: Settings
    var metadata: [String: Any] = [:]
    var dng: Data?
    var original: Data?
    var liveMovie: URL?
    var pano: (frames: [(path: String, yaw: Double, pitch: Double, roll: Double)], fov: Double)?
    /// 双重曝光的第一张：只处理，不存图，也不加框。
    var isDoubleBase = false
    var date = Date()
    var files: [String] { request.frames + request.hdrFrames + request.raw + (request.doubleBase.map { [$0.path] } ?? []) + (pano?.frames.map(\.path) ?? []) }
}

struct Developed: @unchecked Sendable { var image: UIImage, caption: Caption, note: String?, date: Date
    /// 未加框的成片和方向，供看图页单独存带框版本。
    var basePath: String?, rotation = 0 }

/// 引擎处理 → 转正、加框 → 编码 → 存入照片图库。
final class PhotoLab: @unchecked Sendable {
    private let renderer: LookRenderer
    init(renderer: LookRenderer) { self.renderer = renderer }

    /// 参考项目取色板和滤镜时使用的强度、调色都在 LookState 里，这里只负责流程。
    func run(_ j: DevelopJob, progress: @escaping @Sendable (Int) -> Void) async throws -> Developed {
        defer { Scratch.remove(j.files) }
        let s = j.settings
        let r: DevelopResult
        if let p = j.pano {
            let f = j.request.facts
            let b = try Developer.panorama(frames: p.frames, iso: f.iso, rotation: f.rotation, look: s.look, horizontalFOV: p.fov, star: s.star, seconds: f.seconds, progress: progress)
            r = DevelopResult(bitmap: b, facts: f, suffix: "_PANO", note: nil, rawUsed: false)
        } else { r = try Developer.develop(j.request, format: s.format, progress: progress) }
        guard let base = FrameCodec.cgImage(r.bitmap) else { throw FrameCodec.Failure.encode }
        let rot = j.pano == nil ? r.facts.rotation : 0, cap = Caption(device: s.device, body: s.isX2D ? "X2D II" : "XPAN", facts: r.facts)

        if j.isDoubleBase {
            let path = Scratch.file("bgra"); try FrameStore.write(r.bitmap, to: path)
            return Developed(image: UIImage(cgImage: try shrink(base, rot, 1600)), caption: cap, note: r.note, date: j.date, basePath: path, rotation: rot)
        }
        let logo = s.hqLogo && (s.mode.isHQ || s.mode.isNight), style = s.autoFrame ? s.watermark : nil
        guard let img = Watermark.compose(base, rotation: rot, caption: cap, style: style, brand: s.brandText, lunaLogo: logo) else { throw FrameCodec.Failure.encode }
        let id = j.liveMovie == nil ? nil : UUID().uuidString
        var movie: URL?
        if let m = j.liveMovie, let id {
            let l = s.look, scene = SceneReading(r.bitmap, iso: r.facts.iso), q = renderer
            movie = try? await LivePhotoWriter.process(m, id: id, format: s.format, render: { q.render($0, look: l, scene: scene, preview: false) }, context: q.context)
            try? FileManager.default.removeItem(at: m)
        }
        guard let data = FrameCodec.jpeg(img, metadata: FrameCodec.metadata(j.metadata, width: img.width, height: img.height, facts: r.facts, livePhotoID: movie == nil ? nil : id)) else { throw FrameCodec.Failure.encode }
        var items = [PhotoSaver.Item(photo: data, raw: j.dng, liveMovie: movie, date: j.date)]
        if s.keepOriginal, let o = j.original { items.append(.init(photo: o, raw: nil, liveMovie: nil, date: j.date)) }
        try await PhotoSaver.save(items)
        let note = j.liveMovie != nil && movie == nil ? tr("Live Art không có trong ảnh này: {0}", T("视频处理失败")) : r.note
        // 看图页“保存相框照片”需要无框底图；已带框时不需要
        var keep: String?
        if style == nil { let p = Scratch.file("bgra"); if (try? FrameStore.write(r.bitmap, to: p)) != nil { keep = p } }
        return Developed(image: UIImage(cgImage: try shrink(img, 0, 2000)), caption: cap, note: note, date: j.date, basePath: keep, rotation: rot)
    }

    /// 看图页的“保存相框照片”。
    func saveFramed(_ d: Developed, settings s: Settings) async throws {
        guard let p = d.basePath, let (w, h) = ImageDecoding.size(p), let b = ImageDecoding.region(p, Rect(0, 0, w, h), 1), let img = FrameCodec.cgImage(b),
              let o = Watermark.compose(img, rotation: d.rotation, caption: d.caption, style: s.watermark, brand: s.brandText, lunaLogo: false), let data = FrameCodec.jpeg(o, metadata: [:]) else { throw FrameCodec.Failure.encode }
        try await PhotoSaver.save([.init(photo: data, raw: nil, liveMovie: nil, date: d.date)])
    }

    private func shrink(_ i: CGImage, _ rot: Int, _ side: Int) throws -> CGImage {
        let turn = rot == 90 || rot == 270, W = turn ? i.height : i.width, H = turn ? i.width : i.height, k = min(1, CGFloat(side) / CGFloat(max(W, H)))
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true; f.preferredRange = .standard
        let size = CGSize(width: (CGFloat(W) * k).rounded(), height: (CGFloat(H) * k).rounded())
        guard let o = UIGraphicsImageRenderer(size: size, format: f).image(actions: { c in
            let g = c.cgContext; g.interpolationQuality = .high; g.translateBy(x: size.width / 2, y: size.height / 2); g.rotate(by: CGFloat(rot) * .pi / 180); g.scaleBy(x: k, y: -k)
            g.draw(i, in: CGRect(x: -CGFloat(i.width) / 2, y: -CGFloat(i.height) / 2, width: CGFloat(i.width), height: CGFloat(i.height)))
        }).cgImage else { throw FrameCodec.Failure.encode }
        return o
    }
}
