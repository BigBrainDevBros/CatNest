// swift-tools-version:5.9
// ↑ 这一行必须是第一行：告诉 SwiftPM 用哪个版本的规则来读这个文件。

import PackageDescription

let package = Package(
    name: "CatNest",
    platforms: [.macOS(.v13)],          // 最低支持 macOS 13 Ventura，方便发给朋友
    targets: [
        // 一个可执行程序。源代码都在 Sources/CatNest 里。
        // Mac 上用 AppKit；Windows 上用 WinKit*.swift（仿 AppKit）+ WinBackend.swift（调用 Win32）。
        .executableTarget(
            name: "CatNest",
            path: "Sources/CatNest",
            linkerSettings: [
                // Windows 上要链接的系统库：窗口、画图、托盘
                .linkedLibrary("User32", .when(platforms: [.windows])),
                .linkedLibrary("Gdi32", .when(platforms: [.windows])),
                .linkedLibrary("Shell32", .when(platforms: [.windows])),
            ]
        )
    ]
)
