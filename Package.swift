// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CodexMenu",
    defaultLocalization: "en",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "CodexMenu", targets: ["CodexMenu"])],
    targets: [
        .target(name: "CodexMenuCore", resources: [.process("Localizations")]),
        .executableTarget(name: "CodexMenu", dependencies: ["CodexMenuCore"]),
        .executableTarget(name: "CodexMenuCoreTests", dependencies: ["CodexMenuCore"], path: "Tests/CodexMenuCoreTests")
    ]
)
