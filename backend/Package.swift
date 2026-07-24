// swift-tools-version:6.0
// Package.swift: manifest for the Hummingbird backend executable.
import PackageDescription

let package = Package(
    name: "backend",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "backend", targets: ["backend"])
    ],
    dependencies: [
        .package(url: "https://github.com/hummingbird-project/hummingbird.git", from: "2.0.0"),
        .package(path: "../SharedModels")
    ],
    targets: [
        .executableTarget(
            name: "backend",
            dependencies: [
                .product(name: "Hummingbird", package: "hummingbird"),
                .product(name: "SharedModels", package: "SharedModels")
            ]
        ),
        .testTarget(
            name: "backendTests",
            dependencies: [
                "backend",
                .product(name: "HummingbirdTesting", package: "hummingbird")
            ]
        )
    ]
)
