// Sources/CatNest/Journal.swift — Journal implementation.

import Foundation

/// 性格。每只猫有两个，出生时定下来，会改变它做各种事的"概率"。
enum Trait: String, Codable, CaseIterable {
    case glutton
    case sleepy
    case playful
    case clingy
    case timid
    case lively
    case curious
    case independent
    case zen
    case collector

    var displayName: String {
        switch self {
        case .glutton: return L10n.tr("Glutton", "贪吃", "貪吃")
        case .sleepy: return L10n.tr("Sleepy", "爱睡", "愛睡")
        case .playful: return L10n.tr("Playful", "爱玩", "愛玩")
        case .clingy: return L10n.tr("Clingy", "粘人", "黏人")
        case .timid: return L10n.tr("Timid", "胆小", "膽小")
        case .lively: return L10n.tr("Lively", "好动", "好動")
        case .curious: return L10n.tr("Curious", "好奇", "好奇")
        case .independent: return L10n.tr("Independent", "独立", "獨立")
        case .zen: return L10n.tr("Zen", "佛系", "佛系")
        case .collector: return L10n.tr("Collector", "收集癖", "收集癖")
        }
    }

    /// 随机两个不一样的性格
    static func randomPair() -> [Trait] { Array(allCases.shuffled().prefix(2)) }

    /// 小猫的性格：从爸妈那里各有机会遗传一个，另一个随机
    static func inherit(_ a: [Trait], _ b: [Trait]) -> [Trait] {
        var result: [Trait] = []
        if let fromParent = (a + b).randomElement() { result.append(fromParent) }
        for t in allCases.shuffled() where result.count < 2 && !result.contains(t) { result.append(t) }
        return result
    }
}

/// 猫身上发生的、值得记一笔的事。猫只管"喊一声"，记日记、发小鱼干由 AppDelegate 处理。
enum CatEvent {
    case petted
    case played(ToyKind)
    case ateTreat
    case handFed
    case bondUp(Int)
    case gift(ToyKind)
    case nuzzled(String)
    case zoomies
    case sleptOnWindow
    case greeted
    case hid
    case typedAlong
    case keptCompany
    case treeTop
}

/// 日记里的一条
struct DiaryEntry: Codable {
    var at: Date
    var text: String
}

/// 去了喵星的猫。"去喵星"已经删掉了，这个类型只是让老存档还能读
struct DepartedCat: Codable {
    var name: String
    var sex: Sex
    var coat: Coat
    var hours: Double
    var leftAt: Date
}
