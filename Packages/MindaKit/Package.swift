// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "MindaKit",
    platforms: [.macOS("27.3")],
    products: [
        .executable(name: "minda-check", targets: ["MindaCheck"]),
        .library(name: "MindaKit", targets: ["MindaCore", "MindaFiles", "MindaGeometry", "MindaRender"]),
    ],
    dependencies: [
        .package(url: "https://github.com/weichsel/ZIPFoundation.git", exact: "0.9.21")
    ],
    targets: [
        .target(name: "MindaCore"),
        .target(name: "MindaGeometry", dependencies: ["MindaCore"]),
        .testTarget(name: "MindaGeometryTests", dependencies: ["MindaCore", "MindaGeometry"]),
        .target(name: "MindaFiles", dependencies: ["MindaCore", "ZIPFoundation"]),
        .target(name: "MindaRender", dependencies: ["MindaCore", "MindaGeometry"]),
        .testTarget(name: "MindaRenderTests", dependencies: ["MindaCore", "MindaGeometry", "MindaRender"]),
        .executableTarget(name: "MindaCheck", dependencies: ["MindaCore", "MindaFiles", "MindaRender"]),
        .testTarget(name: "MindaCoreTests", dependencies: ["MindaCore"]),
        .testTarget(name: "MindaFilesTests", dependencies: ["MindaFiles"]),
    ],
    swiftLanguageModes: [.v6]
)
