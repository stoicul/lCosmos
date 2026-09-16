// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LocalCosmos",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "LocalCosmos",
            targets: ["LocalCosmos"]
        )
    ],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "LocalCosmos",
            dependencies: [],
            path: "Sources/LocalCosmos"
        ),
        .testTarget(
            name: "LocalCosmosTests",
            dependencies: ["LocalCosmos"],
            path: "Tests/LocalCosmosTests"
        )
    ]
)
