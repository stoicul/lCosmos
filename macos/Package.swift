// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "pCosmos",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "pCosmos",
            targets: ["pCosmos"]
        )
    ],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "pCosmos",
            dependencies: [],
            path: "Sources/pCosmos"
        ),
        .testTarget(
            name: "pCosmosTests",
            dependencies: ["pCosmos"],
            path: "Tests/pCosmosTests"
        )
    ]
)
