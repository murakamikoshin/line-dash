// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "LineDashCore",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "LineDashCore", targets: ["LineDashCore"])],
    targets: [
        .target(name: "LineDashCore"),
        .testTarget(name: "LineDashCoreTests", dependencies: ["LineDashCore"], resources: [.copy("Fixtures")]),
    ]
)
