// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "QuickHeadlineCore",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "QuickHeadlineCore", targets: ["QuickHeadlineCore"])
    ],
    targets: [
        .target(
            name: "QuickHeadlineCore",
            resources: [
                .copy("Resources/edge_tts_helper.py"),
                .copy("Resources/idioms.json")
            ]
        ),
        .testTarget(name: "QuickHeadlineCoreTests", dependencies: ["QuickHeadlineCore"])
    ],
    swiftLanguageModes: [.v5]
)
