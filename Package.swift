// swift-tools-version: 5.9
// SPDX-FileCopyrightText: 2026 Luogu-Gavinzhou
// SPDX-License-Identifier: MIT

import PackageDescription

let package = Package(
    name: "ChatFloat",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "ChatFloat"),
        .testTarget(name: "ChatFloatTests", dependencies: ["ChatFloat"])
    ]
)
