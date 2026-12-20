import CoreImage
import Foundation
import HengjuanCore
import ImageIO
import UniformTypeIdentifiers

enum ImageBridge {
    /// CIImage → 8 位 RGBA（Display P3）。
    static func pixels(_ img: CIImage, context: CIContext) -> PixelImage? {
        let e = img.extent.integral
        let w = Int(e.width), h = Int(e.height)
        guard w > 0, h > 0, w < 20_000, h < 20_000 else { return nil }
        var d = [UInt8](repeating: 255, count: w * h * 4)
        d.withUnsafeMutableBytes { context.render(img, toBitmap: $0.baseAddress!, rowBytes: w * 4, bounds: e, format: .RGBA8, colorSpace: LookRenderer.p3) }
        for i in stride(from: 3, to: d.count, by: 4) { d[i] = 255 }
        return PixelImage(width: w, height: h, data: d)
    }

    static func image(_ p: PixelImage) -> CIImage {
        CIImage(bitmapData: Data(p.data), bytesPerRow: p.width * 4, size: CGSize(width: p.width, height: p.height), format: .RGBA8, colorSpace: LookRenderer.p3)
    }

    /// 解码照片并摆正方向，原点归零。
    static func decode(_ data: Data) -> CIImage? {
        guard let i = CIImage(data: data, options: [.applyOrientationProperty: true]) else { return nil }
        return i.transformed(by: CGAffineTransform(translationX: -i.extent.minX, y: -i.extent.minY))
    }

    static func crop(_ img: CIImage, to f: FrameFormat) -> CIImage {
        let c = CropRect.centered(imageWidth: Int(img.extent.width), imageHeight: Int(img.extent.height), format: f)
        return img.cropped(to: CGRect(x: c.x, y: c.y, width: c.width, height: c.height))
            .transformed(by: CGAffineTransform(translationX: -CGFloat(c.x), y: -CGFloat(c.y)))
    }

    static func resized(_ img: CIImage, longSide: CGFloat) -> CIImage {
        let k = longSide / max(img.extent.width, img.extent.height)
        guard k < 1 else { return img }
        let t = img.transformed(by: CGAffineTransform(scaleX: k, y: k), highQualityDownsample: true)
        return t.cropped(to: CGRect(x: 0, y: 0, width: (t.extent.width).rounded(.down), height: (t.extent.height).rounded(.down)))
    }

    static func cgImage(_ img: CIImage, context: CIContext) -> CGImage? {
        context.createCGImage(img, from: img.extent.integral, format: .RGBA8, colorSpace: LookRenderer.p3)
    }

    static func encode(_ img: CGImage, type: UTType, quality: Double, metadata: [String: Any]) -> Data? {
        let out = NSMutableData()
        guard let dst = CGImageDestinationCreateWithData(out, type.identifier as CFString, 1, nil) else { return nil }
        var m = metadata
        m[kCGImageDestinationLossyCompressionQuality as String] = quality
        CGImageDestinationAddImage(dst, img, m as CFDictionary)
        return CGImageDestinationFinalize(dst) ? out as Data : nil
    }

    /// 保留拍摄信息，去掉与处理后图像不再相符的字段。
    static func metadata(from src: [String: Any], width: Int, height: Int, livePhotoID: String? = nil) -> [String: Any] {
        var m = src
        for k in [kCGImagePropertyMakerAppleDictionary, kCGImagePropertyPixelWidth, kCGImagePropertyPixelHeight, kCGImagePropertyColorModel,
                  kCGImagePropertyProfileName, kCGImagePropertyDepth] { m[k as String] = nil }
        m[kCGImagePropertyOrientation as String] = 1
        var tiff = m[kCGImagePropertyTIFFDictionary as String] as? [String: Any] ?? [:]
        tiff[kCGImagePropertyTIFFOrientation as String] = 1
        tiff[kCGImagePropertyTIFFSoftware as String] = "横卷"
        m[kCGImagePropertyTIFFDictionary as String] = tiff
        var exif = m[kCGImagePropertyExifDictionary as String] as? [String: Any] ?? [:]
        exif[kCGImagePropertyExifPixelXDimension as String] = width
        exif[kCGImagePropertyExifPixelYDimension as String] = height
        m[kCGImagePropertyExifDictionary as String] = exif
        // 实况照片靠这个字段与视频配对，"17" 是系统约定的键名
        if let id = livePhotoID { m[kCGImagePropertyMakerAppleDictionary as String] = ["17": id] }
        return m
    }
}
