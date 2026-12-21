// swift-tools-version:5.9
import PackageDescription

// 参考项目转换来的逐像素算法在未优化时会慢几十倍，所以调试版也按 -O 编译。
let package = Package(
    name: "LunaCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "LunaCore", targets: ["LunaCore"])],
    targets: [
        .target(name: "LunaCore", swiftSettings: [.unsafeFlags(["-O", "-suppress-warnings"])]),
        .testTarget(name: "LunaCoreTests", dependencies: ["LunaCore"], resources: [.copy("Golden")]),
    ]
)
