#if canImport(AppKit) && !WINSHIM
import AppKit

/// 程序入口。`@main` 标记的类型里的 static func main() 就是程序开始运行的地方。
/// `@MainActor` 表示这些代码在主线程运行 —— 所有界面代码都必须在主线程。
@main
@MainActor
enum CatNestApp {
    static func main() {
        let arguments = CommandLine.arguments

        func value(after flag: String) -> String? {
            guard let i = arguments.firstIndex(of: flag), i + 1 < arguments.count else { return nil }
            return arguments[i + 1]
        }

        // 开发工具：导出图片后直接退出
        if let path = value(after: "--sprite-sheet") {
            DevTools.exportSpriteSheet(to: path)
            return
        }
        if let path = value(after: "--tutorial-preview") {
            DevTools.exportTutorialPreview(to: path)
            return
        }
        if let path = value(after: "--panel-preview") {
            DevTools.exportPanelPreview(to: path)
            return
        }
        if let path = value(after: "--leg-compare") {
            DevTools.exportLegComparison(to: path)
            return
        }
        if let path = value(after: "--station-sheet") {
            DevTools.exportStations(to: path)
            return
        }
        if let path = value(after: "--tree-sheet") {
            DevTools.exportTreeSheet(to: path)
            return
        }
        if let path = value(after: "--shop-preview") {
            DevTools.exportShopPreview(to: path)
            return
        }
        if let path = value(after: "--walk-preview") {
            let secs = Double(value(after: "--walk-seconds") ?? "") ?? 6
            WalkView.exportPreview(look: DogLook(breed: .pomeranian, color: 0), seconds: secs, to: path)
            return
        }
        if let path = value(after: "--dog-sheet") {
            DevTools.exportDogSheet(to: path)
            return
        }
        if let path = value(after: "--toy-sheet") {
            DevTools.exportToySheet(to: path)
            return
        }
        if let path = value(after: "--iconset") {
            DevTools.exportIconset(to: path)
            return
        }

        guard let options = LaunchOptions.parse(arguments) else { exit(1) }

        // 启动 AppKit。app.delegate 是弱引用，所以要用 withExtendedLifetime 保证 delegate 一直活着。
        let app = NSApplication.shared
        let delegate = AppDelegate(options: options)
        app.delegate = delegate
        withExtendedLifetime(delegate) {
            app.run()
        }
    }
}
#endif
