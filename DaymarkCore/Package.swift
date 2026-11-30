// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DaymarkCore",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [
        .library(name: "DaymarkCore", targets: ["DaymarkCore"]),
    ],
    targets: [
        .target(name: "DaymarkCore"),
        .testTarget(name: "DaymarkCoreTests", dependencies: ["DaymarkCore"]),
    ]
)
