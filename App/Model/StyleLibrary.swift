import Foundation
import HengjuanCore
import Observation

/// 用户导入的 LUT 与自存的风格。
@MainActor @Observable
final class StyleLibrary {
    struct LUTEntry: Codable, Identifiable, Equatable { var id: String; var name: String }

    private(set) var luts: [LUTEntry] = []
    private(set) var custom: [FilmStyle] = []
    @ObservationIgnored private var cache: [String: CubeLUT] = [:]
    @ObservationIgnored private let dir: URL

    init() {
        dir = URL.applicationSupportDirectory.appendingPathComponent("Library", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        luts = read("luts.json") ?? []
        custom = read("styles.json") ?? []
    }

    private func read<T: Decodable>(_ n: String) -> T? { (try? Data(contentsOf: dir.appendingPathComponent(n))).flatMap { try? JSONDecoder().decode(T.self, from: $0) } }
    private func write<T: Encodable>(_ v: T, _ n: String) { try? JSONEncoder().encode(v).write(to: dir.appendingPathComponent(n), options: .atomic) }
    private func file(_ id: String) -> URL { dir.appendingPathComponent("\(id).cube") }

    func lut(_ id: String?) -> CubeLUT? {
        guard let id else { return nil }
        if let c = cache[id] { return c }
        guard let d = try? Data(contentsOf: file(id)), let l = try? CubeLUT(data: d) else { return nil }
        cache[id] = l
        return l
    }

    struct ImportReport { var added: [LUTEntry] = []; var failures: [String] = []
        var message: String {
            var s = added.isEmpty ? "没有导入成功" : "已导入 \(added.count) 个 LUT"
            if !failures.isEmpty { s += "\n" + failures.joined(separator: "\n") }
            return s
        }
    }

    /// 解析放在后台：65 级色表有 80 多万个数。
    func importLUTs(_ urls: [URL]) async -> ImportReport {
        var rep = ImportReport()
        for u in urls.prefix(CubeLUT.maxImportCount) {
            let name = u.deletingPathExtension().lastPathComponent
            let result = await Task.detached { () -> Result<(Data, CubeLUT), Error> in
                let scoped = u.startAccessingSecurityScopedResource()
                defer { if scoped { u.stopAccessingSecurityScopedResource() } }
                return Result {
                    if let n = try u.resourceValues(forKeys: [.fileSizeKey]).fileSize, n > CubeLUT.maxBytes { throw CubeLUT.ParseError.tooLarge }
                    let d = try Data(contentsOf: u)
                    return (d, try CubeLUT(data: d))
                }
            }.value
            switch result {
            case .success(let (d, l)):
                let e = LUTEntry(id: UUID().uuidString, name: name)
                do { try d.write(to: file(e.id), options: .atomic); cache[e.id] = l; luts.append(e); rep.added.append(e) }
                catch { rep.failures.append("\(name)：\(error.localizedDescription)") }
            case .failure(let e): rep.failures.append("\(name)：\(e.localizedDescription)")
            }
        }
        if urls.count > CubeLUT.maxImportCount { rep.failures.append("一次最多导入 \(CubeLUT.maxImportCount) 个，其余 \(urls.count - CubeLUT.maxImportCount) 个已跳过") }
        write(luts, "luts.json")
        return rep
    }
    func renameLUT(_ id: String, _ name: String) {
        guard let i = luts.firstIndex(where: { $0.id == id }), !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        luts[i].name = name; write(luts, "luts.json")
    }
    func deleteLUT(_ id: String) {
        luts.removeAll { $0.id == id }; cache[id] = nil
        try? FileManager.default.removeItem(at: file(id)); write(luts, "luts.json")
    }

    /// 把当前整套调色（风格、强度、调色盘、微调）压成一个新风格。
    func saveStyle(name: String, from look: Look) -> FilmStyle {
        let s = FilmStyle(id: "c-" + UUID().uuidString, name: name, note: "自存", kind: .custom, recipe: look.recipe())
        custom.append(s); write(custom, "styles.json")
        return s
    }
    func renameStyle(_ id: String, _ name: String) {
        guard let i = custom.firstIndex(where: { $0.id == id }), !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        custom[i].name = name; write(custom, "styles.json")
    }
    func deleteStyle(_ id: String) { custom.removeAll { $0.id == id }; write(custom, "styles.json") }
    func style(_ id: String) -> FilmStyle? { FilmStyle.builtIn(id: id) ?? custom.first { $0.id == id } }
}
