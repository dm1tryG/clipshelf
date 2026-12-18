// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ClipKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "ClipKit", targets: ["ClipKit"]),
        .executable(name: "ClipShelf", targets: ["ClipShelf"]),
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.0.0"),
    ],
    targets: [
        .target(
            name: "ClipKit",
            dependencies: [.product(name: "GRDB", package: "GRDB.swift")]
        ),
        .executableTarget(
            name: "ClipShelf",
            dependencies: ["ClipKit"]
        ),
        .testTarget(
            name: "ClipKitTests",
            dependencies: ["ClipKit"]
        ),
        .testTarget(
            name: "ClipShelfTests",
            dependencies: ["ClipShelf", "ClipKit", .product(name: "GRDB", package: "GRDB.swift")]
        ),
    ]
)
