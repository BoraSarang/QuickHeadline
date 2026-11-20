// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "QuickHeadlineCore",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "QuickHeadlineCore", targets: ["QuickHeadlineCore"])
    ],
    targets: [
        .target(name: "QuickHeadlineCore"),
        .testTarget(name: "QuickHeadlineCoreTests", dependencies: ["QuickHeadlineCore"])
    ],
    swiftLanguageModes: [.v5]
)
