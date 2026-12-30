// swift-tools-version: 6.4
import PackageDescription

// script/bench-map.sh supplies these links under build. No test hooks in the app.
let app: [Target.Dependency] = [.product(name: "MindaKit", package: "MindaKit")]
let settings: [SwiftSetting] = [.defaultIsolation(MainActor.self)]
let package = Package(
    name: "MapResponse", platforms: [.macOS("27.3")],
    dependencies: [.package(path: "../../Packages/MindaKit")],
    targets: [
        .executableTarget(
            name: "PetaMinda", dependencies: app, path: "PetaMinda",
            exclude: ["Assets.xcassets", "PetaMinda.icon", "PrivacyInfo.xcprivacy"], swiftSettings: settings + [.define("MAP_BENCHMARK")]),
        .testTarget(
            name: "Benchmarks", dependencies: [.target(name: "PetaMinda")] + app,
            path: "Benchmarks", swiftSettings: settings),
    ],
    swiftLanguageModes: [.v6]
)
