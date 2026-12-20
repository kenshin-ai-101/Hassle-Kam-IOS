// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "HengjuanCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "HengjuanCore", targets: ["HengjuanCore"])],
    targets: [
        // 影像算法全部是逐像素循环。Debug 下不优化会慢几十倍，真机调试时无法使用，所以强制 -O。
        .target(name: "HengjuanCore", swiftSettings: [.unsafeFlags(["-O"], .when(configuration: .debug))]),
        .testTarget(name: "HengjuanCoreTests", dependencies: ["HengjuanCore"]),
    ]
)
