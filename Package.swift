// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "NothingBuds",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "NothingBuds",
            path: "Sources/NothingBuds"
        )
    ]
)
