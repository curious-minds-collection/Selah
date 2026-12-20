// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SelahCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "SelahCore", targets: ["SelahCore"])],
    targets: [
        .target(name: "SelahCore"),
        .testTarget(name: "SelahCoreTests", dependencies: ["SelahCore"]),
    ]
)
