// swift-tools-version:6.0
// Package.swift: manifest for the SwiftUI frontend executable.
import PackageDescription

let package = Package(
    name: "frontend",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "frontend", targets: ["frontend"])
    ],
    dependencies: [
        .package(path: "../SharedModels")
    ],
    targets: [
        .executableTarget(
            name: "frontend",
            dependencies: [
                .product(name: "SharedModels", package: "SharedModels")
            ]
        ),
        .testTarget(
            name: "frontendTests",
            dependencies: ["frontend"]
        )
    ]
)
