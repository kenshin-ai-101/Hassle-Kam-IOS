import Foundation

/// .cube 三维色表。
public struct CubeLUT: Equatable, Sendable {
    public static let sizeRange = 2...65
    public static let maxBytes = 25 * 1024 * 1024
    public static let maxImportCount = 10

    public var title: String?
    public let size: Int
    /// RGBA，R 变化最快。
    public let rgba: [Float]
    public let domainMin: [Float]
    public let domainMax: [Float]

    public enum ParseError: Error, Equatable, LocalizedError {
        case tooLarge, oneDimensional, missingSize, badSize(Int), badLine(Int), wrongCount(expected: Int, got: Int), badDomain, notText

        public var errorDescription: String? {
            switch self {
            case .tooLarge: return "文件超过 25 MB"
            case .oneDimensional: return "这是一维色表，目前只支持三维色表（LUT_3D_SIZE）"
            case .missingSize: return "文件里没有 LUT_3D_SIZE，可能不是 .cube 色表"
            case .badSize(let n): return "不支持 \(n) 级的色表，可用范围是 2–65"
            case .badLine(let n): return "第 \(n) 行无法识别"
            case .wrongCount(let e, let g): return "数据不完整：应有 \(e) 行，实际 \(g) 行"
            case .badDomain: return "DOMAIN_MIN / DOMAIN_MAX 无效"
            case .notText: return "无法读取文件内容"
            }
        }
    }

    public init(size: Int, rgba: [Float], title: String? = nil, domainMin: [Float] = [0, 0, 0], domainMax: [Float] = [1, 1, 1]) {
        precondition(rgba.count == size * size * size * 4)
        self.size = size; self.rgba = rgba; self.title = title; self.domainMin = domainMin; self.domainMax = domainMax
    }

    public init(data: Data) throws {
        guard data.count <= Self.maxBytes else { throw ParseError.tooLarge }
        var title: String?, size: Int?, lo: [Float] = [0, 0, 0], hi: [Float] = [1, 1, 1]
        var out: [Float] = []
        var lineNo = 0

        try data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) throws in
            let b = raw.bindMemory(to: UInt8.self)
            var pos = 0
            if b.count >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF { pos = 3 }
            while pos < b.count {
                var end = pos
                while end < b.count && b[end] != 10 && b[end] != 13 { end += 1 }
                lineNo += 1
                var s = pos, e = end
                while s < e && (b[s] == 32 || b[s] == 9) { s += 1 }
                while e > s && (b[e - 1] == 32 || b[e - 1] == 9) { e -= 1 }
                // \r\n 只算一行
                pos = end + 1
                if end + 1 < b.count && b[end] == 13 && b[end + 1] == 10 { pos = end + 2 }
                if s == e || b[s] == 35 { continue }   // 空行、注释

                let c = b[s]
                if (c >= 48 && c <= 57) || c == 45 || c == 43 || c == 46 {
                    guard size != nil else { throw ParseError.missingSize }
                    var v: (Float, Float, Float) = (0, 0, 0)
                    var p = s
                    for k in 0..<3 {
                        guard let f = Self.number(b, &p, e) else { throw ParseError.badLine(lineNo) }
                        if k == 0 { v.0 = f } else if k == 1 { v.1 = f } else { v.2 = f }
                    }
                    out.append(v.0); out.append(v.1); out.append(v.2); out.append(1)
                } else {
                    guard let text = String(bytes: UnsafeBufferPointer(rebasing: b[s..<e]), encoding: .utf8) else {
                        throw lineNo < 3 ? ParseError.notText : ParseError.badLine(lineNo)
                    }
                    let parts = text.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
                    switch parts[0].uppercased() {
                    case "TITLE":
                        title = text.dropFirst(5).trimmingCharacters(in: CharacterSet(charactersIn: " \t\""))
                    case "LUT_3D_SIZE":
                        guard parts.count > 1, let n = Int(parts[1]) else { throw ParseError.badLine(lineNo) }
                        guard Self.sizeRange.contains(n) else { throw ParseError.badSize(n) }
                        size = n; out.reserveCapacity(n * n * n * 4)
                    case "LUT_1D_SIZE": throw ParseError.oneDimensional
                    case "DOMAIN_MIN", "DOMAIN_MAX":
                        let v = parts.dropFirst().prefix(3).compactMap(Float.init)
                        guard v.count == 3 else { throw ParseError.badDomain }
                        if parts[0].uppercased() == "DOMAIN_MIN" { lo = v } else { hi = v }
                    case "LUT_3D_INPUT_RANGE":
                        let v = parts.dropFirst().prefix(2).compactMap(Float.init)
                        guard v.count == 2 else { throw ParseError.badDomain }
                        lo = [v[0], v[0], v[0]]; hi = [v[1], v[1], v[1]]
                    default: break   // 各家软件的私有关键字，忽略即可
                    }
                }
            }
        }
        guard let n = size else { throw ParseError.missingSize }
        guard out.count == n * n * n * 4 else { throw ParseError.wrongCount(expected: n * n * n, got: out.count / 4) }
        for k in 0..<3 where !(hi[k] > lo[k]) { throw ParseError.badDomain }
        self.init(size: n, rgba: out, title: (title?.isEmpty ?? true) ? nil : title, domainMin: lo, domainMax: hi)
    }

    /// 65 级色表有 80 多万个数，逐个走 String 转换太慢，这里直接从字节解析。
    private static func number(_ b: UnsafeBufferPointer<UInt8>, _ p: inout Int, _ end: Int) -> Float? {
        while p < end && (b[p] == 32 || b[p] == 9 || b[p] == 44) { p += 1 }
        guard p < end else { return nil }
        var neg = false
        if b[p] == 45 { neg = true; p += 1 } else if b[p] == 43 { p += 1 }
        var m = 0.0, digits = 0, exp = 0
        while p < end, b[p] >= 48, b[p] <= 57 { m = m * 10 + Double(b[p] - 48); digits += 1; p += 1 }
        if p < end, b[p] == 46 {
            p += 1
            while p < end, b[p] >= 48, b[p] <= 57 {
                if digits < 17 { m = m * 10 + Double(b[p] - 48); exp -= 1 }
                digits += 1; p += 1
            }
        }
        guard digits > 0 else { return nil }
        if p < end, b[p] == 101 || b[p] == 69 {
            p += 1
            var en = false, ev = 0, ed = 0
            if p < end, b[p] == 45 { en = true; p += 1 } else if p < end, b[p] == 43 { p += 1 }
            while p < end, b[p] >= 48, b[p] <= 57 { ev = min(ev * 10 + Int(b[p] - 48), 999); ed += 1; p += 1 }
            guard ed > 0 else { return nil }
            exp += en ? -ev : ev
        }
        guard p == end || b[p] == 32 || b[p] == 9 || b[p] == 44 else { return nil }   // nan、inf、1.2.3 等一律视为坏行
        let v = Float(m * pow(10, Double(exp)))
        return v.isFinite ? (neg ? -v : v) : nil
    }

    /// 三线性取样。
    public func sample(_ r: Float, _ g: Float, _ b: Float) -> (Float, Float, Float) {
        let n = Float(size - 1)
        func t(_ v: Float, _ k: Int) -> (Int, Int, Float) {
            let x = clamp((v - domainMin[k]) / (domainMax[k] - domainMin[k]), 0, 1) * n
            let i = min(Int(x), size - 2)
            return (i, i + 1, x - Float(i))
        }
        let (r0, r1, fr) = t(r, 0), (g0, g1, fg) = t(g, 1), (b0, b1, fb) = t(b, 2)
        func at(_ r: Int, _ g: Int, _ b: Int, _ c: Int) -> Float { rgba[((b * size + g) * size + r) * 4 + c] }
        func ch(_ c: Int) -> Float {
            let x0 = lerp(lerp(at(r0, g0, b0, c), at(r1, g0, b0, c), fr), lerp(at(r0, g1, b0, c), at(r1, g1, b0, c), fr), fg)
            let x1 = lerp(lerp(at(r0, g0, b1, c), at(r1, g0, b1, c), fr), lerp(at(r0, g1, b1, c), at(r1, g1, b1, c), fr), fg)
            return lerp(x0, x1, fb)
        }
        return (ch(0), ch(1), ch(2))
    }

    /// 归一到 0…1 输入域，并按强度与原色混合，得到可直接交给 CIColorCube 的数据。
    public func normalized(amount: Float, size n: Int? = nil) -> (size: Int, rgba: [Float]) {
        let m = n ?? size, s = Float(m - 1), k = clamp(amount, 0, 1)
        if m == size && k == 1 && domainMin == [0, 0, 0] && domainMax == [1, 1, 1] { return (size, rgba) }
        var out = [Float](repeating: 1, count: m * m * m * 4)
        out.withUnsafeMutableBufferPointer { buf in
            let d = SharedPointer(buf.baseAddress!)
            parallelRows(m, minRows: 2) { slices in
                for b in slices { for g in 0..<m { for r in 0..<m {
                    let x = (Float(r) / s, Float(g) / s, Float(b) / s)
                    let c = sample(x.0, x.1, x.2)
                    let i = ((b * m + g) * m + r) * 4
                    d[i] = lerp(x.0, c.0, k); d[i + 1] = lerp(x.1, c.1, k); d[i + 2] = lerp(x.2, c.2, k)
                } } }
            }
        }
        return (m, out)
    }
}
