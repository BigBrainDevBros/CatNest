import Foundation

/// 命令行启动参数
struct LaunchOptions {
    var previewStage: LifeStage?    // --preview-stage：临时看看长大后的样子（不改存档，对所有猫生效）
    var debugLog = false            // --debug：打印状态切换
    var debugSleep = false          // --debug-sleep：落地就睡觉（测 CPU 用）
    var debugFast = false           // --debug-fast：行为加速，方便测试
    var debugPlay: ToyKind?         // --debug-play <玩具>：落地后马上去玩这个玩具
    var debugTutorial = false       // --debug-tutorial：不管是不是第一次，都弹出新手教程
    var debugTreat = false          // --debug-treat：自动演示喂猫条
    var debugKibble = false         // --debug-kibble：自动演示手喂猫粮
    var debugWalk = false           // --debug-walk：没有狗就送一只，3 秒后带它去散步，自动扔球、捡小鱼干
    var debugShop = false           // --debug-shop：临时多给 2000 条小鱼干，把商店里每样东西都买一遍（测试用）
    var debugTree = false           // --debug-tree：临时搭满猫爬架（不存档），自动演示猫在上面的动作
    var debugDogHouse = false       // --debug-doghouse：临时送一个 3 级狗窝（不用买，也不存档）
    var debugAquarium = false       // --debug-aquarium：临时送一个大鱼缸，每种水生动物各一只（不存档）
    var debugCabinet = false        // --debug-cabinet：自动演示开柜子、拖玩具
    var debugPanel = false          // --debug-panel：启动 3 秒后自动弹出信息面板
    var debugNeeds: [Double]?       // --debug-needs 饱食,精力,心情,亲密度：临时指定状态（测试用）
    var debugRename = false         // --debug-rename：启动 3 秒后弹出改名输入框
    var debugUpdate = false         // --debug-update：马上检查更新，有新版就自动装（测试一键更新用）
    var debugStray = false          // --debug-stray：3 秒后来一只流浪猫，待 90 秒就走（加 --debug-breed：10 秒后它直接生小猫）
    var debugGiveaway = false       // --debug-giveaway：送走的宠物 20 秒后就回来（启动后也是），待 60 秒就走
    var debugBreed = false          // --debug-breed：凑够两只猫（配合 --preview-stage adult --debug-fast 测繁殖）
    var debugDogActs = false        // --debug-dog-acts：狗把每个动作轮流做几秒，方便用眼睛检查（见 DogActs.swift）
    var debugSnake = false          // --debug-snake：每种蛇临时来一条（不存档，见 AppSnake.swift）
    var debugStudy = false          // --debug-study：一打开就挂学习木牌并开始，学 40 秒、休息 20 秒
    var debugMissYou = false        // --debug-missyou："好久没见"的通知 15 秒后就弹（不用等 24 小时）
    var debugStarter = false        // --debug-starter：用一个只在内存里的新存档，弹出"选第一只动物"（不碰真存档）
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
        options.debugDogHouse = arguments.contains("--debug-doghouse")
        options.debugAquarium = arguments.contains("--debug-aquarium")
        options.debugShop = arguments.contains("--debug-shop")
        options.debugWalk = arguments.contains("--debug-walk")
        options.debugTutorial = arguments.contains("--debug-tutorial")
        options.debugPanel = arguments.contains("--debug-panel")
        options.debugBreed = arguments.contains("--debug-breed")
        options.debugStray = arguments.contains("--debug-stray")
        options.debugGiveaway = arguments.contains("--debug-giveaway")
        options.debugDogActs = arguments.contains(DogDebug.flag)
        options.debugSnake = arguments.contains("--debug-snake")
        options.debugUpdate = arguments.contains("--debug-update")
        options.debugRename = arguments.contains("--debug-rename")
        options.debugStudy = arguments.contains("--debug-study")
        options.debugMissYou = arguments.contains("--debug-missyou")
        options.debugStarter = arguments.contains("--debug-starter")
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
