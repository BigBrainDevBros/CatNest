// swift-tools-version:5.9
// ↑ 这一行必须是第一行：告诉 SwiftPM 用哪个版本的规则来读这个文件。

import PackageDescription

let package = Package(
    name: "CatNest",
    platforms: [.macOS(.v13)],
    targets: [
        // 核心库：Mac 上用 AppKit；Windows 上用 WinKit*.swift（仿 AppKit）+ WinBackend.swift（调用 Win32）。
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
