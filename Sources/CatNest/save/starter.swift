import Foundation

/// 开局选的第一只动物（全新存档时选一次，只能选一个）
enum StarterPet: String, Codable, CaseIterable {
    case cat, dog, snake, aquarium, tiger

    /// 选择卡片上的大字
    var displayName: String {
        switch self {
        case .cat: return L10n.tr("Cat", "小猫", "小貓")
        case .dog: return L10n.tr("Puppy", "小狗", "小狗")
        case .snake: return L10n.tr("Snake", "小蛇", "小蛇")
        case .aquarium: return L10n.tr("Fish Tank", "鱼缸", "魚缸")
        case .tiger: return L10n.tr("Tiger Cub", "小老虎", "小老虎")
        }
    }

    /// 选择卡片上的一句温柔介绍
    var blurb: String {
        switch self {
        case .cat:
            return L10n.tr("Naps, plays with toys and hops onto your windows. Grows up with you.",
                           "会打盹、玩玩具，还会跳上你的窗口，和你一起长大。",
                           "會打盹、玩玩具，還會跳上你的視窗，和你一起長大。")
        case .dog:
            return L10n.tr("Wags its tail, loves walks and can learn little tricks.",
                           "爱摇尾巴、爱散步，还能学会小把戏。",
                           "愛搖尾巴、愛散步，還能學會小把戲。")
        case .snake:
            return L10n.tr("Calm and curious. Loves warm, quiet corners.",
                           "安静又好奇，喜欢暖暖的、安静的角落。",
                           "安靜又好奇，喜歡暖暖的、安靜的角落。")
        case .aquarium:
            return L10n.tr("A little tank with two goldfish. Soothing to watch.",
                           "一个小鱼缸，住着两条小金鱼，看着就很放松。",
                           "一個小魚缸，住著兩條小金魚，看著就很放鬆。")
        case .tiger:
            return L10n.tr("A big, sleepy cat at heart. Loves naps and pouncing on toys.",
                           "看着威风，其实是只爱睡觉、爱扑玩具的大猫咪。",
                           "看著威風，其實是隻愛睡覺、愛撲玩具的大貓咪。")
        }
    }
}

/// 选之前先"摇"好每一种的样子和名字：卡片上看到的，就是真正领回家的那一只
struct StarterRoll {
    var catName: String
    var catCoat: Coat
    var catSex: Sex
    var dogName: String
    var dogLook: DogLook
    var snake: SnakeRecord
    var fishNames: [String]
    var tigerName = "Tora"

    /// 卡片上写的名字
    func petName(_ pet: StarterPet) -> String {
        switch pet {
        case .cat: return catName
        case .dog: return dogName
        case .snake: return snake.name
        case .aquarium: return fishNames.joined(separator: L10n.isEnglish ? " & " : "和")
        case .tiger: return tigerName
        }
    }

    /// 摇一份。pickName 每调用一次给一个没用过的名字
    static func random(pickName: () -> String) -> StarterRoll {
        let cat = pickName(), dog = pickName(), snake = pickName()
        let fishA = pickName(), fishB = pickName(), tiger = pickName()
        return StarterRoll(catName: cat, catCoat: .random(), catSex: Bool.random() ? .female : .male,
                           dogName: dog, dogLook: .random(), snake: SnakeRecord.random(name: snake),
                           fishNames: [fishA, fishB], tigerName: tiger)
    }
}

/// 开局选好以后，把选中的动物写进存档。纯计算，不碰窗口，方便写测试
enum StarterSetup {
    /// clock = 陪伴时钟现在的读数（猫的年龄从这里开始算）
    static func apply(_ pet: StarterPet, roll: StarterRoll, to save: inout SaveData, clock: Double) {
        save.starter = pet
        switch pet {
        case .cat:
            var r = CatRecord(name: roll.catName, coat: roll.catCoat, sex: roll.catSex)
            r.bornAt = clock
            save.cats = [r]
            save.name = r.name                  // 外层这几项是给旧版本看的
            save.coat = r.coat
        case .dog:
            save.cats = []                      // 空列表（不是 nil）：告诉以后的自己"这家开局没有猫"
            save.dogs = [DogRecord(name: roll.dogName, look: roll.dogLook)]
        case .snake:
            save.cats = []
            save.snakes = [roll.snake]
        case .aquarium:
            save.cats = []
            save.aquarium = AquariumState.starter(names: roll.fishNames)
        case .tiger:
            save.cats = []
            save.tigers = [TigerRecord(name: roll.tigerName)]
        }
    }

    /// 要不要把老存档外层的那只猫搬进 cats 列表：只有 cats 这一项完全没有（nil）的老存档才搬。
    /// 空列表 = 这家现在就是没有猫（开局选了别的动物、或者猫送走了），不能凭空变出一只
    static func shouldMigrateLegacyCat(_ save: SaveData, awaitingStarter: Bool) -> Bool {
        save.cats == nil && !awaitingStarter
    }

    /// 家里一共有几只"自己的"宠物（不算来串门的、回来做客的）。鱼缸里每条鱼都算一只
    static func residentCount(cats: Int, dogs: Int, snakes: Int, fish: Int, tigers: Int = 0) -> Int {
        cats + dogs + snakes + fish + tigers
    }
}
