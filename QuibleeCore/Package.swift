// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "QuibleeCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "QuibleeCore", targets: ["QuibleeCore"])
    ],
    targets: [
        .target(name: "QuibleeCore"),
        .testTarget(name: "QuibleeCoreTests", dependencies: ["QuibleeCore"])
    ]
)
