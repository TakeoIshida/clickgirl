// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SenkiGungiCore",
    platforms: [.iOS(.v15), .macOS(.v12)],
    products: [.library(name: "SenkiGungiCore", targets: ["SenkiGungiCore"])],
    targets: [
        .target(name: "SenkiGungiCore"),
        .testTarget(name: "SenkiGungiCoreTests", dependencies: ["SenkiGungiCore"])
    ]
)
