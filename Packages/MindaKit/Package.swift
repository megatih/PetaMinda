// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "MindaKit",
    platforms: [.macOS("27.3")],
    products: [
        .executable(name: "minda-check", targets: ["MindaCheck"]),
        .library(
            name: "MindaKit",
            targets: ["MindaCore", "MindaFiles", "MindaGeometry", "MindaRender", "MindaExamples"]),
    ],
    dependencies: [
        .package(url: "https://github.com/weichsel/ZIPFoundation.git", exact: "0.9.21")
    ],
    targets: [
        .target(name: "MindaCore"),
        .target(name: "MindaGeometry", dependencies: ["MindaCore"]),
        .testTarget(name: "MindaGeometryTests", dependencies: ["MindaCore", "MindaGeometry"]),
        .target(name: "OfficeIdentifiers"),
        .target(
            name: "MindaFiles",
            dependencies: ["OfficeIdentifiers", "MindaCore", "MindaGeometry", "MindaRender", "ZIPFoundation"]),
        .target(
            name: "MindaRender", dependencies: ["MindaCore", "MindaGeometry"],
            resources: [.embedInCode("Shaders/Space.metal")]),
        .testTarget(name: "MindaRenderTests", dependencies: ["MindaCore", "MindaGeometry", "MindaRender"]),
        .target(
            name: "MindaExamples", dependencies: ["MindaCore", "MindaGeometry", "MindaRender"],
            resources: [.copy("Originals")]),
        .testTarget(
            name: "MindaExamplesTests",
            dependencies: ["MindaExamples", "MindaCore", "MindaGeometry", "MindaRender", "MindaFiles"]),
        .executableTarget(
            name: "MindaCheck",
            dependencies: ["MindaCore", "MindaFiles", "MindaGeometry", "MindaRender", "MindaExamples"]),
        .testTarget(name: "MindaCoreTests", dependencies: ["MindaCore"]),
        .testTarget(name: "MindaFilesTests", dependencies: ["MindaFiles", "MindaGeometry"]),
    ],
    swiftLanguageModes: [.v6]
)
