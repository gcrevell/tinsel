// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "TinselKit",
    platforms: [.iOS("27.0"), .macOS("27.0")],
    products: [.library(name: "TinselKit", targets: ["TinselKit"])],
    targets: [
        .target(name: "TinselKit"),
        .testTarget(name: "TinselKitTests", dependencies: ["TinselKit"], exclude: ["Fixtures"]),
    ]
)
