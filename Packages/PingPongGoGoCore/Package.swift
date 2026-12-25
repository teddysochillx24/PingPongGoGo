// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PingPongGoGoCore",
    platforms: [
        .iOS(.v16),
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "PingPongGoGoCore",
            targets: ["PingPongGoGoCore"]
        )
    ],
    targets: [
        .target(
            name: "PingPongGoGoCore",
            path: "Sources/PingPongGoGoCore"
        ),
        .testTarget(
            name: "PingPongGoGoCoreTests",
            dependencies: ["PingPongGoGoCore"],
            path: "Tests/PingPongGoGoCoreTests"
        )
    ]
)
