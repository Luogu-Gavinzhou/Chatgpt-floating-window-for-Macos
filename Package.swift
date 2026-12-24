// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ChatFloat",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "ChatFloat"),
        .testTarget(name: "ChatFloatTests", dependencies: ["ChatFloat"])
    ]
)
