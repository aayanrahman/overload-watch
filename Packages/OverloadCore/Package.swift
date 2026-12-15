// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "OverloadCore",
    platforms: [
        .iOS(.v18),
        .watchOS(.v11),
        .macOS(.v15),
    ],
    products: [
        .library(
            name: "OverloadCore",
            targets: ["OverloadCore"]
        ),
    ],
    targets: [
        .target(
            name: "OverloadCore",
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency"),
            ]
        ),
        .testTarget(
            name: "OverloadCoreTests",
            dependencies: ["OverloadCore"],
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency"),
            ]
        ),
    ]
)
