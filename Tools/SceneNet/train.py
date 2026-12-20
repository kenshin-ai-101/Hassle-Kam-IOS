"""训练场景判断网络，并生成 SceneNetWeights.swift。只依赖 numpy。

    swift run -c release SceneNetData 120000 1 train.bin
    swift run -c release SceneNetData 12000 2 test.bin
    python3 train.py train.bin test.bin ../../Packages/HengjuanCore/Sources/HengjuanCore/SceneNetWeights.swift
"""
import sys
import numpy as np

F, T = 30, 3
load = lambda p: np.fromfile(p, np.float32).reshape(-1, F + T).astype(np.float32)
tr, te = load(sys.argv[1]), load(sys.argv[2])
X, Y, Xt, Yt = tr[:, :F], tr[:, F:], te[:, :F], te[:, F:]
mean, std = X.mean(0), X.std(0) + 1e-4
norm = lambda x: np.clip((x - mean) / std, -5, 5)
X, Xt = norm(X), norm(Xt)

rng = np.random.default_rng(0)
sizes = [F, 32, 16, T]
P = []
for a, b in zip(sizes, sizes[1:]):
    P += [(rng.normal(size=(b, a)) / np.sqrt(a)).astype(np.float32), np.zeros(b, np.float32)]
M, V = [np.zeros_like(p) for p in P], [np.zeros_like(p) for p in P]
scale = np.array([1.0, 2.0, 1.0], np.float32)      # 色调数值小但更扎眼，权重加倍


def forward(x):
    h = [x]
    for k in range(3):
        z = h[-1] @ P[2 * k].T + P[2 * k + 1]
        h.append(np.tanh(z) if k < 2 else z)
    return h


steps, batch = 24000, 512
for s in range(1, steps + 1):
    i = rng.integers(0, len(X), batch)
    h = forward(X[i])
    e = (h[-1] - Y[i]) * scale
    g = (e / np.sqrt(1 + (e / 0.6) ** 2)) * scale / batch      # 伪 Huber，歧义样本不主导训练
    G = []
    for k in (2, 1, 0):
        G = [g.T @ h[k] + 1e-5 * P[2 * k], g.sum(0)] + G
        if k:
            g = (g @ P[2 * k]) * (1 - h[k] ** 2)
    lr = 4e-3 * 0.5 * (1 + np.cos(np.pi * s / steps)) + 2e-5
    for j, (p, q) in enumerate(zip(P, G)):
        M[j] = 0.9 * M[j] + 0.1 * q
        V[j] = 0.999 * V[j] + 0.001 * q * q
        p -= (lr * M[j] / (1 - 0.9 ** s) / (np.sqrt(V[j] / (1 - 0.999 ** s)) + 1e-8)).astype(np.float32)

mae = lambda p: np.abs(p - Yt).mean(0)
print("测试集平均绝对误差（色温, 色调, 曝光）")
print("  不校正:", mae(np.zeros_like(Yt)).round(3))
print("  网络:  ", mae(forward(Xt)[-1]).round(3))

arr = lambda a: "[" + ", ".join(f"{v:.5g}" for v in np.ravel(a)) + "]"
with open(sys.argv[3], "w") as f:
    f.write("// 由 Tools/SceneNet/train.py 生成，请勿手改。\n\nenum SceneNetWeights {\n")
    f.write("    struct Layer: Sendable { let weight: [Float]; let bias: [Float] }\n")
    f.write(f"    static let mean: [Float] = {arr(mean)}\n    static let std: [Float] = {arr(std)}\n    static let layers: [Layer] = [\n")
    for k in range(3):
        f.write(f"        Layer(weight: {arr(P[2 * k])},\n              bias: {arr(P[2 * k + 1])}),\n")
    f.write("    ]\n}\n")
