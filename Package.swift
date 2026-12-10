// swift-tools-version:5.9
// Engine, rules, storage and text catalogue, built on macOS for fast tests.
// The app itself is built from iMarble.xcodeproj.
import PackageDescription

let package = Package(
    name: "MarbleCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "MarbleCore", targets: ["MarbleCore"]),
    ],
    targets: [
        .target(
            name: "MarbleCore",
            path: "iMarble",
            sources: ["Engine", "Storage", "Localization"]
        ),
        .testTarget(
            name: "MarbleCoreTests",
            dependencies: ["MarbleCore"],
            path: "iMarbleTests"
        ),
    ]
)
