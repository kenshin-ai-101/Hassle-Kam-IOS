import Foundation
import Photos

enum PhotoSaver {
    enum Failure: LocalizedError {
        case denied, failed(String)
        var errorDescription: String? {
            switch self {
            case .denied: return "没有保存照片的权限。请到“设置 › Hassle Kam › 照片”里允许添加照片"
            case .failed(let s): return "保存失败：\(s)"
            }
        }
    }

    struct Item {
        var photo: Data
        var raw: Data?
        var liveMovie: URL?
        var date: Date
    }

    static func authorize() async -> Bool {
        let s = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        return s == .authorized || s == .limited
    }

    static func save(_ items: [Item]) async throws {
        guard await authorize() else { throw Failure.denied }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                for i in items {
                    let r = PHAssetCreationRequest.forAsset()
                    r.creationDate = i.date
                    r.addResource(with: .photo, data: i.photo, options: nil)
                    if let raw = i.raw { r.addResource(with: .alternatePhoto, data: raw, options: nil) }
                    if let m = i.liveMovie {
                        let o = PHAssetResourceCreationOptions(); o.shouldMoveFile = true
                        r.addResource(with: .pairedVideo, fileURL: m, options: o)
                    }
                }
            }
        } catch { throw Failure.failed(error.localizedDescription) }
    }
}
