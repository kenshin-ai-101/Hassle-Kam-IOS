import CoreGraphics
import Foundation
import HengjuanCore
import Vision

/// 构图助手的“眼睛”：先找人脸，没有人脸再找视觉显著区域。全部在本机完成。
enum SceneAnalyzer {
    static func subject(in px: PixelImage) -> SubjectBox? {
        guard let p = CGDataProvider(data: Data(px.data) as CFData),
              let img = CGImage(width: px.width, height: px.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: px.width * 4,
                                space: LookRenderer.p3, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                                provider: p, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else { return nil }
        let faces = VNDetectFaceRectanglesRequest(), sal = VNGenerateAttentionBasedSaliencyImageRequest()
        let h = VNImageRequestHandler(cgImage: img)
        try? h.perform([faces])
        if let f = faces.results?.max(by: { $0.boundingBox.width < $1.boundingBox.width }), f.boundingBox.width > 0.02 { return box(f.boundingBox, face: true) }
        try? h.perform([sal])
        guard let o = sal.results?.first?.salientObjects?.max(by: { $0.confidence < $1.confidence }) else { return nil }
        return box(o.boundingBox, face: false)
    }
    private static func box(_ r: CGRect, face: Bool) -> SubjectBox {
        SubjectBox(x: Float(r.minX), y: Float(1 - r.maxY), width: Float(r.width), height: Float(r.height), isFace: face)
    }
}
