// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SakinaKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "SakinaKit", targets: ["SakinaKit"]),
        .library(name: "ReopenKit", targets: ["ReopenKit"])
    ],
    dependencies: [
        .package(url: "https://github.com/batoulapps/adhan-swift", from: "1.5.0")
    ],
    targets: [
        .target(
            name: "SakinaKit",
            dependencies: [.product(name: "Adhan", package: "adhan-swift")],
            resources: [.process("Resources")]
        ),
        .target(name: "ReopenKit"),
        .testTarget(name: "ReopenKitTests", dependencies: ["ReopenKit"]),
        .testTarget(
            name: "SakinaKitTests",
            dependencies: ["SakinaKit", .product(name: "Adhan", package: "adhan-swift")],
            resources: [.copy("Fixtures")]
        )
    ]
)
