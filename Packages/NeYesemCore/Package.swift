// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "NeYesemCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "NeYesemCore", targets: ["NeYesemCore"])
    ],
    targets: [
        .target(
            name: "NeYesemCore",
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "NeYesemCoreTests",
            dependencies: ["NeYesemCore"]
        )
    ]
)
