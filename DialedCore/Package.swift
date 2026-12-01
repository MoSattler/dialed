// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DialedCore",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [
        .library(name: "DialedCore", targets: ["DialedCore"]),
    ],
    targets: [
        .target(name: "DialedCore"),
        .testTarget(name: "DialedCoreTests", dependencies: ["DialedCore"]),
    ]
)
