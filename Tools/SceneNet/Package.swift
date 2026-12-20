// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SceneNetData",
    dependencies: [.package(path: "../../Packages/HengjuanCore")],
    targets: [.executableTarget(name: "SceneNetData", dependencies: ["HengjuanCore"])]
)
