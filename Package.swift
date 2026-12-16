// swift-tools-version: 6.3

import PackageDescription

let package = Package(
    name: "kastan",
    platforms: [
        .macOS(.v12),
    ],
    products: [
        .library(name: "Kastan", targets: ["Kastan"]),
    ],
    targets: [
        .target(name: "Kastan"),
        .testTarget(name: "KastanTests", dependencies: ["Kastan"]),
        .testTarget(name: "KastanLiveTests", dependencies: ["Kastan"]),
    ],
    swiftLanguageModes: [.v6]
)
