import Foundation

/// 场景特征：把一张小图概括成 30 个数，供神经网络判断光源和曝光。
public enum SceneFeatures {
    public static let count = 30

    public static func extract(_ img: PixelImage) -> [Float] {
        let n = img.width * img.height, step = max(1, n / 12_000), lin = Transfer.linearFromByte
        var L: [Float] = [], A: [Float] = [], B: [Float] = []
        L.reserveCapacity(n / step + 1); A.reserveCapacity(n / step + 1); B.reserveCapacity(n / step + 1)
        var clip = 0
        var i = 0
        while i < n {
            let r = img.data[i * 4], g = img.data[i * 4 + 1], b = img.data[i * 4 + 2]
            let o = Oklab.fromLinearP3(lin[Int(r)], lin[Int(g)], lin[Int(b)])
            L.append(o.0); A.append(o.1); B.append(o.2)
            if max(r, max(g, b)) >= 252 { clip += 1 }
            i += step
        }
        let N = Float(L.count), sorted = L.sorted()
        func q(_ p: Float) -> Float { sorted[min(sorted.count - 1, Int(p * Float(sorted.count)))] }
        let p05 = q(0.05), p50 = q(0.5), p90 = q(0.9), p97 = q(0.97)
        var f: [Float] = [p05, q(0.25), p50, q(0.75), p90, q(0.99), Float(clip) / N]

        // 不同明度、不同彩度的像素各自透露光源颜色：分组求平均 a/b
        func avg(_ keep: (Int) -> Bool) -> (Float, Float, Float) {
            var a: Float = 0, b: Float = 0, n: Float = 0
            for k in L.indices where keep(k) { a += A[k]; b += B[k]; n += 1 }
            return n > 0 ? (a / n * 10, b / n * 10, n / N) : (0, 0, 0)
        }
        let C = L.indices.map { (A[$0] * A[$0] + B[$0] * B[$0]).squareRoot() }
        let all = avg { _ in true }
        let soft = avg { C[$0] < 0.05 && L[$0] > 0.2 }
        let bright = avg { L[$0] >= p90 && L[$0] < 0.985 }
        let top = avg { L[$0] >= p97 && L[$0] < 0.985 }
        let dark = avg { L[$0] <= p50 && L[$0] > 0.08 }
        f += [all.0, all.1, soft.0, soft.1, soft.2, bright.0, bright.1, top.0, top.1, dark.0, dark.1]
        f.append(C.reduce(0, +) / N * 10)
        f.append((C.reduce(0) { $0 + $1 * $1 } / N).squareRoot() * 10)

        // 六个色相扇区的占比（按彩度加权），再加 a/b 的离散程度
        var hue = [Float](repeating: 0, count: 6), hs: Float = 1e-4
        var va: Float = 0, vb: Float = 0
        for k in L.indices {
            let h = atan2f(B[k], A[k]) / (2 * .pi) + 0.5
            hue[min(5, Int(h * 6))] += C[k]; hs += C[k]
            let da = A[k] - all.0 / 10, db = B[k] - all.1 / 10
            va += da * da; vb += db * db
        }
        f += hue.map { $0 / hs }
        f += [(va / N).squareRoot() * 10, (vb / N).squareRoot() * 10]
        f += [p97 - p05, p50 - p05]
        return f
    }
}

/// 场景判断网络：30 → 32 → 16 → 3 的小型多层感知机，约 1600 个参数，全部在本机运行。
/// 输出：需要的色温、色调校正，以及曝光校正（档）。
/// 训练数据是程序合成的场景，光源和曝光偏差都有准确真值；生成和训练脚本在 Tools/SceneNet。
public struct SceneJudgement: Codable, Equatable, Sendable {
    public var temperature: Float
    public var tint: Float
    public var exposure: Float
    public init(temperature: Float = 0, tint: Float = 0, exposure: Float = 0) { self.temperature = temperature; self.tint = tint; self.exposure = exposure }
}

public enum SceneNet {
    public static func judge(_ img: PixelImage) -> SceneJudgement { run(SceneFeatures.extract(img)) }

    static func run(_ f: [Float]) -> SceneJudgement {
        var x = zip(f, zip(SceneNetWeights.mean, SceneNetWeights.std)).map { clamp(($0 - $1.0) / $1.1, -5, 5) }
        for (k, layer) in SceneNetWeights.layers.enumerated() {
            let n = layer.bias.count, m = x.count
            var y = layer.bias
            for i in 0..<n { for j in 0..<m { y[i] += layer.weight[i * m + j] * x[j] } }
            x = k < SceneNetWeights.layers.count - 1 ? y.map(tanhf) : y
        }
        return SceneJudgement(temperature: clamp(x[0], -2, 2), tint: clamp(x[1], -1.5, 1.5), exposure: clamp(x[2], -1.2, 1.2))
    }
}
