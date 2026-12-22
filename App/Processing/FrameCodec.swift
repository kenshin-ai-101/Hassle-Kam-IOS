import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import LunaCore
import UniformTypeIdentifiers
import Vision

/// 系统图像与引擎像素格式（sRGB、BGRA）之间的转换。
enum FrameCodec {
    private static let info = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue

    /// 启动时调用一次：让引擎能读取帧文件，并用系统人脸检测代替 Android 的 FaceDetector。
    static func install() {
        FrameStore.install()
        FaceProvider.find = { b, n in
            guard let img = cgImage(b) else { return [] }
            let r = VNDetectFaceRectanglesRequest()
            try? VNImageRequestHandler(cgImage: img, options: [:]).perform([r])
            let w = Float(img.width), h = Float(img.height)
            // 参考项目使用两眼中点、两眼间距和置信度；由人脸框按常见比例换算
            return (r.results ?? []).prefix(n).map { f in
                let b = f.boundingBox
                return (Float(b.midX) * w, (1 - Float(b.minY + b.height * 0.62)) * h, Float(b.width) * w * 0.42, f.confidence)
            }
        }
    }

    /// 解码成引擎使用的帧文件，保持传感器方向。返回尺寸和需要顺时针旋转的角度。
    static func store(_ data: Data) throws -> (path: String, rotation: Int) {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { throw Failure.decode }
        let p = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [String: Any]
        let path = Scratch.file("bgra"), w = img.width, h = img.height
        var ok = false
        try FrameStore.write(to: path, width: w, height: h) { m in
            guard let c = CGContext(data: m, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: LookRenderer.srgb, bitmapInfo: info) else { return }
            c.interpolationQuality = .none
            c.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h)); ok = true
        }
        guard ok else { Scratch.remove([path]); throw Failure.decode }
        return (path, rotation(p?[kCGImagePropertyOrientation as String] as? Int ?? 1))
    }
    static func rotation(_ exif: Int) -> Int { switch exif { case 3: return 180; case 6: return 90; case 8: return 270; default: return 0 } }

    static func bitmap(_ img: CIImage, context: CIContext) -> Bitmap? {
        let e = img.extent, w = Int(e.width.rounded(.down)), h = Int(e.height.rounded(.down))
        guard w > 1, h > 1 else { return nil }
        return Bitmap(width: w, height: h) { context.render(img, toBitmap: $0, rowBytes: w * 4, bounds: CGRect(x: e.minX, y: e.minY, width: CGFloat(w), height: CGFloat(h)), format: .BGRA8, colorSpace: LookRenderer.srgb) }
    }
    static func image(_ b: Bitmap) -> CIImage {
        let s = b.size
        return CIImage(bitmapData: b.withPixels { Data($0) }, bytesPerRow: s.width * 4, size: CGSize(width: s.width, height: s.height), format: .BGRA8, colorSpace: LookRenderer.srgb)
    }
    /// 直接引用引擎的像素内存，不复制。引用期间图像对象会保留这张 Bitmap。
    static func cgImage(_ b: Bitmap) -> CGImage? {
        let s = b.size
        return b.withPixels { p in
            let keep = Unmanaged.passRetained(b).toOpaque()
            guard let d = CGDataProvider(dataInfo: keep, data: p.baseAddress!, size: p.count, releaseData: { i, _, _ in if let i { Unmanaged<Bitmap>.fromOpaque(i).release() } }) else { return nil }
            return CGImage(width: s.width, height: s.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: s.width * 4, space: LookRenderer.srgb,
                           bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), provider: d, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        }
    }

    /// 参考项目以质量 100 保存 JPEG。
    static func jpeg(_ img: CGImage, metadata: [String: Any]) -> Data? {
        let out = NSMutableData()
        guard let d = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        var m = metadata; m[kCGImageDestinationLossyCompressionQuality as String] = 1.0
        CGImageDestinationAddImage(d, img, m as CFDictionary)
        return CGImageDestinationFinalize(d) ? out as Data : nil
    }

    /// 保留拍摄信息，去掉与处理后图像不再相符的字段，写入合成后的等效曝光。
    static func metadata(_ src: [String: Any], width: Int, height: Int, facts: ShotFacts, livePhotoID: String?) -> [String: Any] {
        var m = src
        for k in [kCGImagePropertyMakerAppleDictionary, kCGImagePropertyPixelWidth, kCGImagePropertyPixelHeight, kCGImagePropertyColorModel, kCGImagePropertyProfileName, kCGImagePropertyDepth, kCGImagePropertyDNGDictionary] { m[k as String] = nil }
        m[kCGImagePropertyOrientation as String] = 1
        var t = m[kCGImagePropertyTIFFDictionary as String] as? [String: Any] ?? [:]
        t[kCGImagePropertyTIFFOrientation as String] = 1; t[kCGImagePropertyTIFFSoftware as String] = "Hassle Kam"
        m[kCGImagePropertyTIFFDictionary as String] = t
        var e = m[kCGImagePropertyExifDictionary as String] as? [String: Any] ?? [:]
        e[kCGImagePropertyExifPixelXDimension as String] = width; e[kCGImagePropertyExifPixelYDimension as String] = height
        e[kCGImagePropertyExifExposureTime as String] = facts.seconds
        e[kCGImagePropertyExifFocalLenIn35mmFilm as String] = Int((facts.focal35 * facts.zoom).rounded())
        m[kCGImagePropertyExifDictionary as String] = e
        // 实况照片靠这个字段与视频配对，"17" 是系统约定的键名
        if let id = livePhotoID { m[kCGImagePropertyMakerAppleDictionary as String] = ["17": id] }
        return m
    }
    enum Failure: LocalizedError { case decode, encode
        var errorDescription: String? { self == .decode ? tr("Không đọc được ảnh gốc") : T("照片编码失败") } }
}
