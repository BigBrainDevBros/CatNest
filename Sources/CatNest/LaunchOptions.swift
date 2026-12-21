// Sources/CatNest/LaunchOptions.swift — Launchoptions implementation.

import Foundation

/// 命令行启动参数
struct LaunchOptions {
    var previewStage: LifeStage?
    var debugLog = false
    var debugSleep = false
    var debugFast = false
    var debugPlay: ToyKind?
    var debugTutorial = false
    var debugTreat = false
    var debugKibble = false
    var debugWalk = false
    var debugShop = false
    var debugTree = false
    var debugCabinet = false
    var debugPanel = false
    var debugNeeds: [Double]?
    var debugRename = false
    var debugUpdate = false
    var debugStray = false
    var debugBreed = false
}

extension LaunchOptions {
    /// 读命令行参数。参数写错了就打印提示并返回 nil
    static func parse(_ arguments: [String]) -> LaunchOptions? {
        func value(after flag: String) -> String? {
            guard let i = arguments.firstIndex(of: flag), i + 1 < arguments.count else { return nil }
            return arguments[i + 1]
        }
        var options = LaunchOptions()
        if let v = value(after: "--preview-stage") {
            guard let stage = LifeStage(argument: v) else {
                print(L10n.tr("--preview-stage must be kitten / young / adult", "--preview-stage 只能是 kitten / young / adult"))
                return nil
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
        options.debugWalk = arguments.contains("--debug-walk")
        options.debugTutorial = arguments.contains("--debug-tutorial")
        options.debugPanel = arguments.contains("--debug-panel")
        options.debugBreed = arguments.contains("--debug-breed")
        options.debugStray = arguments.contains("--debug-stray")
        options.debugUpdate = arguments.contains("--debug-update")
        options.debugRename = arguments.contains("--debug-rename")
        if let v = value(after: "--debug-needs") {
            options.debugNeeds = v.split(separator: ",").compactMap { Double($0) }
        }
        if let v = value(after: "--debug-play") {
            guard let kind = ToyKind(rawValue: v) else {
                let choices = ToyKind.allCases.map(\.rawValue).joined(separator: " / ")
                print(L10n.tr("--debug-play options: \(choices)", "--debug-play 可选：\(choices)"))
                return nil
            }
            options.debugPlay = kind
        }
        return options
    }
}
