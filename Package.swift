// swift-tools-version: 5.5
import PackageDescription

let package = Package(
    name: "CodexBar",
    platforms: [.macOS(.v12)],
    targets: [.executableTarget(name: "CodexBar", path: "Sources/CodexBar")]
)
