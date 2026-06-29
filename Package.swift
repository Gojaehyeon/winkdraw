// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "WinkDraw",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "WinkDraw",
            path: "Sources/WinkDraw"
        )
    ]
)
