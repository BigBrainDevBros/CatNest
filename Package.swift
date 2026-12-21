// swift-tools-version:5.9
// Package.swift — Package implementation.

import PackageDescription

let package = Package(
    name: "CatNest",
    platforms: [.macOS(.v13)],
    targets: [
        .target(
            name: "CatNestLib",
            path: "Sources/CatNest",
            linkerSettings: [
                .linkedLibrary("User32", .when(platforms: [.windows])),
                .linkedLibrary("Gdi32", .when(platforms: [.windows])),
                .linkedLibrary("Shell32", .when(platforms: [.windows])),
            ]
        ),
        .executableTarget(
            name: "CatNest",
            dependencies: ["CatNestLib"],
            path: "Sources/catnestmain"
        ),
        .testTarget(
            name: "CatNestTests",
            dependencies: ["CatNestLib"],
            path: "tests/catnesttests"
        )
    ]
)
