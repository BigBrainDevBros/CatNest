import Foundation

/// 性格。每只猫有两个，出生时定下来，会改变它做各种事的"概率"。
enum Trait: String, Codable, CaseIterable {
    case glutton    // 贪吃：更早去吃饭，听到加粮跑得快
    case sleepy     // 爱睡：睡得多，哈欠多
    case playful    // 爱玩：更常去玩玩具
    case clingy     // 粘人：爱到鼠标旁边陪你，爱找别的猫蹭
    case timid      // 胆小：被拎起来放下后会躲起来，不太敢跳窗口
    case lively     // 好动：爱疯跑、转圈、蹦
    case curious    // 好奇：喜欢探索新窗口和观察你的操作
    case independent // 独立：喜欢高处独处，偶尔主动粘人
    case zen        // 佛系：心态平和，喜欢伸懒腰和晒太阳
    case collector  // 收集癖：喜欢把最爱的玩具叼到身边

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
    case petted                     // 被摸了（已经按 15 秒限过频）
    case played(ToyKind)            // 开心地玩完了一个玩具
    case ateTreat
    case handFed                    // 吃了你从碗里抓出来、亲手喂的猫粮
    case bondUp(Int)                // 亲密度升到几级
    case gift(ToyKind)              // 叼玩具送给你
    case nuzzled(String)            // 和另一只猫蹭蹭
    case zoomies
    case sleptOnWindow
    case greeted                    // 你回来时跑来迎接
    case hid                        // 胆小的猫被放下后躲起来了
    case typedAlong                 // 陪你打字
    case keptCompany                // 你发呆时过来陪着
    case treeTop                    // 爬到了猫爬架最顶上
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
    var hours: Double               // 它陪了你多少小时
    var leftAt: Date
}
