// swift-tools-version: 5.9
import PackageDescription

// Swift Package for Vibe Widget.
// Build/run from the terminal:  swift run
// Or open Package.swift in Xcode and press Run.
let package = Package(
    name: "VibeWidget",
    platforms: [
        .macOS(.v13)
    ],
    targets: [
        .executableTarget(
            name: "VibeWidget",
            path: "Sources/VibeWidget"
        )
    ]
)
