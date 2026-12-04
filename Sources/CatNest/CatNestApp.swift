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
        if let path = value(after: "--toy-sheet") {
            DevTools.exportToySheet(to: path)
            return
        }
        if let path = value(after: "--iconset") {
            DevTools.exportIconset(to: path)
            return
        }

        var options = LaunchOptions()
        if let v = value(after: "--preview-stage") {
            guard let stage = LifeStage(argument: v) else {
                print(L10n.tr("--preview-stage must be kitten / young / adult", "--preview-stage 只能是 kitten / young / adult"))
                exit(1)
            }
            options.previewStage = stage
        }
        options.debugLog = arguments.contains("--debug")
        options.debugSleep = arguments.contains("--debug-sleep")
        options.debugFast = arguments.contains("--debug-fast")
        options.debugCabinet = arguments.contains("--debug-cabinet")
        options.debugTreat = arguments.contains("--debug-treat")
        options.debugKibble = arguments.contains("--debug-kibble")
        options.debugTree = arguments.contains("--debug-tree")
        options.debugShop = arguments.contains("--debug-shop")
        options.debugDepart = arguments.contains("--debug-depart")
        options.debugTutorial = arguments.contains("--debug-tutorial")
        options.debugPanel = arguments.contains("--debug-panel")
        options.debugBreed = arguments.contains("--debug-breed")
        options.debugRename = arguments.contains("--debug-rename")
        if let v = value(after: "--debug-needs") {
            options.debugNeeds = v.split(separator: ",").compactMap { Double($0) }
        }
        if let v = value(after: "--debug-play") {
            guard let kind = ToyKind(rawValue: v) else {
                let choices = ToyKind.allCases.map(\.rawValue).joined(separator: " / ")
                print(L10n.tr("--debug-play options: \(choices)", "--debug-play 可选：\(choices)"))
                exit(1)
            }
            options.debugPlay = kind
        }

        // 启动 AppKit。app.delegate 是弱引用，所以要用 withExtendedLifetime 保证 delegate 一直活着。
        let app = NSApplication.shared
        let delegate = AppDelegate(options: options)
        app.delegate = delegate
        withExtendedLifetime(delegate) {
            app.run()
        }
    }
}
