// swift-tools-version:5.9
// ↑ 这一行必须是第一行：告诉 SwiftPM 用哪个版本的规则来读这个文件。

import PackageDescription

let package = Package(
    name: "CatNest",
    platforms: [.macOS(.v13)],          // 最低支持 macOS 13 Ventura，方便发给朋友
    targets: [
        // 一个可执行程序。源代码都在 Sources/CatNest 里。
        .executableTarget(
            name: "CatNest",
            path: "Sources/CatNest"
        )
    ]
)
