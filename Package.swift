// swift-tools-version: 5.9
import PackageDescription

// Swift Package for FetchClone (Milestone M1).
// Build/run from the terminal:  swift run
// Or open Package.swift in Xcode and press Run.
let package = Package(
    name: "FetchClone",
    platforms: [
        .macOS(.v13)
    ],
    targets: [
        .executableTarget(
            name: "FetchClone",
            path: "Sources/FetchClone"
        )
    ]
)
