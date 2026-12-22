import AVFoundation
import CoreImage
import LunaCore

/// 把实况照片的视频重新裁切、调色，并写入与静帧配对所需的元数据。
/// 用导出会话会丢掉“静帧时刻”这条元数据轨，所以这里逐样本读写。
enum LivePhotoWriter {
    enum Failure: Error { case unreadable, writer(String) }

    static func process(_ src: URL, id: String, format: FrameFormat, render: @escaping (CIImage) -> CIImage, context: CIContext) async throws -> URL {
        let asset = AVURLAsset(url: src)
        guard let track = try await asset.loadTracks(withMediaType: .video).first else { throw Failure.unreadable }
        let (natural, transform, fps) = try await track.load(.naturalSize, .preferredTransform, .nominalFrameRate)
        let duration = try await asset.load(.duration)

        let upright = CGRect(origin: .zero, size: natural).applying(transform)
        let crop = CropRect.centered(imageWidth: Int(abs(upright.width)), imageHeight: Int(abs(upright.height)), format: format)
        let size = CGSize(width: crop.width, height: crop.height)

        let out = FileManager.default.temporaryDirectory.appendingPathComponent("paired-\(UUID().uuidString).mov")
        let writer = try AVAssetWriter(outputURL: out, fileType: .mov)
        let idItem = AVMutableMetadataItem()
        idItem.keySpace = .quickTimeMetadata
        idItem.key = "com.apple.quicktime.content.identifier" as NSString
        idItem.value = id as NSString
        idItem.dataType = "com.apple.metadata.datatype.UTF-8"
        writer.metadata = [idItem]

        let reader = try AVAssetReader(asset: asset)
        let rOut = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        rOut.alwaysCopiesSampleData = false
        guard reader.canAdd(rOut) else { throw Failure.unreadable }
        reader.add(rOut)

        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: crop.width, AVVideoHeightKey: crop.height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: max(6_000_000, crop.width * crop.height * 6)],
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: crop.width, kCVPixelBufferHeightKey as String: crop.height,
            kCVPixelBufferMetalCompatibilityKey as String: true,
        ])
        writer.add(input)

        // 静帧时刻轨：没有它，系统不会把两份文件识别为一张实况照片
        let spec: [String: Any] = [
            kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier as String: "mdta/com.apple.quicktime.still-image-time",
            kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as String: kCMMetadataBaseDataType_SInt8 as String,
        ]
        var desc: CMFormatDescription?
        CMMetadataFormatDescriptionCreateWithMetadataSpecifications(allocator: kCFAllocatorDefault, metadataType: kCMMetadataFormatType_Boxed, metadataSpecifications: [spec] as CFArray, formatDescriptionOut: &desc)
        let metaInput = AVAssetWriterInput(mediaType: .metadata, outputSettings: nil, sourceFormatHint: desc)
        let metaAdaptor = AVAssetWriterInputMetadataAdaptor(assetWriterInput: metaInput)
        writer.add(metaInput)

        guard reader.startReading(), writer.startWriting() else { throw Failure.writer(writer.error?.localizedDescription ?? T("无法开始写入")) }
        writer.startSession(atSourceTime: .zero)

        let still = AVMutableMetadataItem()
        still.keySpace = .quickTimeMetadata
        still.key = "com.apple.quicktime.still-image-time" as NSString
        still.value = 0 as NSNumber
        still.dataType = kCMMetadataBaseDataType_SInt8 as String
        let mid = CMTimeMultiplyByFloat64(duration, multiplier: 0.5)
        metaAdaptor.append(AVTimedMetadataGroup(items: [still], timeRange: CMTimeRange(start: mid, duration: CMTime(value: 1, timescale: CMTimeScale(max(fps, 24))))))
        metaInput.markAsFinished()

        while let sample = rOut.copyNextSampleBuffer() {
            while !input.isReadyForMoreMediaData {
                if writer.status == .failed { throw Failure.writer(writer.error?.localizedDescription ?? T("写入中断")) }
                try await Task.sleep(for: .milliseconds(4))
            }
            guard let px = CMSampleBufferGetImageBuffer(sample), let pool = adaptor.pixelBufferPool else { continue }
            var dst: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &dst)
            guard let dst else { continue }
            var img = orient(CIImage(cvPixelBuffer: px), transform)
            img = img.cropped(to: CGRect(x: crop.x, y: crop.y, width: crop.width, height: crop.height))
                .transformed(by: CGAffineTransform(translationX: -CGFloat(crop.x), y: -CGFloat(crop.y)))
            context.render(render(img), to: dst, bounds: CGRect(origin: .zero, size: size), colorSpace: LookRenderer.srgb)
            adaptor.append(dst, withPresentationTime: CMSampleBufferGetPresentationTimeStamp(sample))
        }
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else { throw Failure.writer(writer.error?.localizedDescription ?? T("写入失败")) }
        return out
    }

    /// 视频轨的方向矩阵以左上为原点，Core Image 以左下为原点，按旋转角换算后再把原点归零。
    private static func orient(_ img: CIImage, _ t: CGAffineTransform) -> CIImage {
        let o: CGImagePropertyOrientation
        switch Int((atan2(t.b, t.a) * 180 / .pi).rounded()) {
        case 90: o = .right
        case 180, -180: o = .down
        case -90, 270: o = .left
        default: o = .up
        }
        let r = img.oriented(o)
        return r.transformed(by: CGAffineTransform(translationX: -r.extent.minX, y: -r.extent.minY))
    }
}
