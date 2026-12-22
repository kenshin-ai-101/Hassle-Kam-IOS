import Foundation
import Photos

enum PhotoSaver {
    enum Failure: LocalizedError {
        case denied, failed(String)
        var errorDescription: String? {
            switch self {
            case .denied: return T("没有保存照片的权限。请到“设置 › Hassle Kam › 照片”里允许添加照片")
            case .failed(let s): return T("保存失败：{0}", s)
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
            try await write(items, includeRAW: true)
        } catch {
            // RAW 用 Data 交给相册会得到 3300，整张一起失败。文件配对仍失败时至少留下 JPEG。
            if items.contains(where: { $0.raw != nil }) {
                do { try await write(items, includeRAW: false) } catch { throw Failure.failed(error.localizedDescription) }
            } else {
                throw Failure.failed(error.localizedDescription)
            }
        }
    }

    private static func write(_ items: [Item], includeRAW: Bool) async throws {
        var trash: [URL] = []
        defer { trash.forEach { try? FileManager.default.removeItem(at: $0) } }
        var resources: [(photo: Data, raw: URL?, movie: URL?, date: Date)] = []
        for i in items {
            var raw: URL?
            if includeRAW, let data = i.raw {
                let u = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".dng")
                try data.write(to: u, options: .atomic)
                trash.append(u)
                raw = u
            }
            resources.append((i.photo, raw, i.liveMovie, i.date))
        }
        let batch = resources
        try await PHPhotoLibrary.shared().performChanges {
            for i in batch {
                let r = PHAssetCreationRequest.forAsset()
                r.creationDate = i.date
                // JPEG 用 Data，RAW 必须用带 .dng 后缀的文件，否则相册返回 changeNotSupported（3300）
                r.addResource(with: .photo, data: i.photo, options: nil)
                if let raw = i.raw {
                    let o = PHAssetResourceCreationOptions(); o.shouldMoveFile = false
                    r.addResource(with: .alternatePhoto, fileURL: raw, options: o)
                }
                if let m = i.movie {
                    let o = PHAssetResourceCreationOptions(); o.shouldMoveFile = true
                    r.addResource(with: .pairedVideo, fileURL: m, options: o)
                }
            }
        }
    }
}
