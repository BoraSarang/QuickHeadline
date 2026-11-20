// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "QuickNihongoCore",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "QuickNihongoCore", targets: ["QuickNihongoCore"])
    ],
    targets: [
        .target(name: "QuickNihongoCore"),
        .testTarget(name: "QuickNihongoCoreTests", dependencies: ["QuickNihongoCore"])
    ],
    swiftLanguageModes: [.v5]
)
