// swift-tools-version:6.0
// Package.swift: manifest for the shared data-contract library used by both backend and frontend.
import PackageDescription

let package = Package(
    name: "SharedModels",
    platforms: [
        .macOS(.v14),
        .iOS(.v17)
    ],
    products: [
        .library(name: "SharedModels", targets: ["SharedModels"])
    ],
    targets: [
        .target(name: "SharedModels"),
        .testTarget(name: "SharedModelsTests", dependencies: ["SharedModels"])
    ]
)
