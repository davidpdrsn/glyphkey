// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Glyphkey",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "GlyphkeyCore"),
        .executableTarget(name: "Glyphkey", dependencies: ["GlyphkeyCore"]),
        .testTarget(name: "GlyphkeyCoreTests", dependencies: ["GlyphkeyCore"]),
    ]
)
