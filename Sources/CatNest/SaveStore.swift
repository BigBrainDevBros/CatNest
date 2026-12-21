// Sources/CatNest/SaveStore.swift — Savestore implementation.

import Foundation

enum Sex: String, Codable {
    case female, male
    var symbol: String { self == .female ? "♀" : "♂" }
    var other: Sex { self == .female ? .male : .female }
}

/// 一只猫的存档记录
struct CatRecord: Codable {
    var id = UUID()
    var name: String
    var coat: Coat
    var sex: Sex
    var needs = Needs()
    var bornAt = 0.0
    var feedCount = 0
    var lastFedAt: Date?
    var inCage = false
    var breedReadyAt = 0.0
    var parents: [String]?
    var parentIDs: [String]? = nil
    var traits: [Trait]?
    var favToy: String?
    var favPlays: Int?
    var kids: Int?
    var renamed: Bool?
    var quirk: Quirk? = nil
    var affinities: [String: Double]? = nil
    var equippedAccessory: Accessory? = nil
}

/// 存档内容。`Codable` 让它可以自动和 JSON 互相转换。
struct SaveData: Codable {
    var version: Int
    var name: String
    var coat: Coat
    var companionSeconds: Double
    var adoptedAt: Date
    var feedCount: Int
    var lastFedAt: Date?
    var userHidden: Bool
    var toys: [ToyState]?
    var needs: Needs?
    var cats: [CatRecord]?
    var scale: Double?
    var bowlFood: Double?
    var water: Double?
    var treats: Int?
    var treatDay: String?
    var fish: Int?
    var fishClock: Double?
    var unlockedToys: [String]?
    var diary: [DiaryEntry]?
    var departed: [DepartedCat]?
    var departCheckAt: Double?
    var tutorialDone: Bool?
    var language: String?
    var feederLevel: Int? = nil
    var feederStock: Double? = nil
    var tankLevel: Int? = nil
    var treePieces: Int? = nil
    var treeOffset: Double? = nil
    var redeemedPromos: [String]? = nil
    var hideInFullscreen: Bool? = nil
    var dailyBonusDay: String? = nil
    var dogs: [DogRecord]? = nil
    var workflowConfig: WorkflowConfig? = nil
    var calmModeManual: Bool? = nil
    var ghostMode: Bool? = nil
    var immortalMode: Bool? = nil
    var soundEnabled: Bool? = nil
    var soundVolume: Double? = nil
    var launchAtLogin: Bool? = nil
    var ownerHabits: OwnerHabits? = nil
    var unlockedAccessories: [String]? = nil
    var unlockedThemes: [String]? = nil
    var activeTheme: RoomTheme? = nil
    var unlockedBadges: [String]? = nil
    var wishDay: String? = nil
    var completedWishes: [String]? = nil
    var strayNextAt: Double? = nil
    var strayFriend: CatRecord? = nil
    var lastSeasonKey: String? = nil

    enum CodingKeys: String, CodingKey {
        case version, name, coat, companionSeconds, adoptedAt, feedCount, lastFedAt, userHidden, toys, needs, cats, scale, bowlFood, water, treats, treatDay, language, tutorialDone
        case fish, fishClock, unlockedToys, diary, departed, departCheckAt
        case feederLevel, feederStock, tankLevel, treePieces, treeOffset, redeemedPromos, hideInFullscreen, dailyBonusDay, dogs
        case workflowConfig, calmModeManual, ghostMode, immortalMode, soundEnabled, soundVolume, launchAtLogin, ownerHabits
        case unlockedAccessories, unlockedThemes, activeTheme, unlockedBadges, wishDay, completedWishes
        case strayNextAt, strayFriend, lastSeasonKey
    }

    /// 名字库（142 个）。领养和出生时从里面随机挑一个还没用过的
    static let names = [
        "团子", "年糕", "芝麻", "豆包", "奶茶", "布丁", "可乐", "汤圆", "麻薯", "栗子", "煤球", "饭团",
        "馒头", "包子", "饺子", "烧麦", "春卷", "油条", "豆浆", "豆花", "豆腐", "粽子", "月饼", "元宵",
        "蛋挞", "蛋卷", "曲奇", "泡芙", "慕斯", "奶酪", "奶盖", "奶昔", "拿铁", "摩卡", "抹茶", "可可",
        "果冻", "果酱", "蜂蜜", "糖豆", "糖糖", "棉花糖", "巧克力", "太妃", "牛轧", "薄荷", "香草", "肉桂",
        "桃子", "橘子", "柚子", "柿子", "梨子", "杏子", "李子", "荔枝", "芒果", "椰子", "樱桃", "草莓",
        "蓝莓", "葡萄", "西瓜", "南瓜", "冬瓜", "土豆", "番薯", "芋头", "板栗", "花生", "核桃", "松子",
        "花卷", "米糕", "米粒", "小麦", "燕麦", "玉米", "毛豆", "红豆", "绿豆", "黑豆", "黄豆", "豌豆",
        "雪球", "雪糕", "冰棍", "云朵", "月亮", "星星", "太阳", "闪电", "小雨", "露珠", "彩虹", "极光",
        "墨墨", "灰灰", "橘橘", "花花", "斑斑", "点点", "圆圆", "胖胖", "球球", "毛毛", "咪咪", "喵喵",
        "大福", "福宝", "元宝", "金宝", "来福", "旺财", "如意", "平安", "小满", "立夏", "冬至", "腊八",
        "小鱼", "虾米", "蟹黄", "海苔", "鲣鱼", "三文", "金枪", "泡泡", "嘟嘟", "噜噜", "咕噜", "呼噜",
        "皮蛋", "卤蛋", "茶叶蛋", "咸鱼", "辣条", "薯条", "薯片", "爆米花", "跳跳糖", "棒棒糖",
    ]

    static let englishNames = [
        "Mochi", "Biscuit", "Sesame", "Bean", "Latte", "Pudding", "Cola", "Noodle",
        "Peanut", "Chestnut", "Coal", "Onigiri", "Muffin", "Dumpling", "Bagel", "Waffle",
        "Cookie", "Puff", "Mousse", "Cheese", "Cocoa", "Matcha", "Honey", "Toffee",
        "Mint", "Vanilla", "Cinnamon", "Peach", "Tangerine", "Yuzu", "Apricot", "Plum",
        "Mango", "Coconut", "Cherry", "Berry", "Blueberry", "Pumpkin", "Potato", "Taro",
        "Walnut", "Oat", "Corn", "Clover", "Snowball", "Cloud", "Luna", "Star",
        "Sunny", "Spark", "Rainbow", "Aurora", "Ink", "Ash", "Ginger", "Spots",
        "Pebble", "Miso", "Tofu", "Olive", "Pepper", "Maple", "Popcorn", "Lollipop"
    ]

    static var localizedNames: [String] {
        L10n.isEnglish ? englishNames : names
    }

    /// 第一次打开：领养一只随机的新猫
    static func newCat() -> SaveData {
        SaveData(version: 1, name: localizedNames.randomElement() ?? "Mochi", coat: .random(),
                 companionSeconds: 0, adoptedAt: Date(), feedCount: 0, lastFedAt: nil, userHidden: false, toys: nil, needs: nil, cats: nil, scale: nil, bowlFood: nil, water: nil, treats: nil, treatDay: nil, fish: 0, tutorialDone: false, language: nil)
    }
}

extension SaveData {
    /// 自己写解码：缺少的字段用默认值。以后给存档加新字段时，老存档照样能读。
    /// （写在 extension 里，Swift 自动生成的"逐个成员初始化方法"就不会消失。）
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? SaveData.localizedNames.randomElement() ?? "Mochi"
        coat = try c.decodeIfPresent(Coat.self, forKey: .coat) ?? .random()
        companionSeconds = try c.decodeIfPresent(Double.self, forKey: .companionSeconds) ?? 0
        adoptedAt = try c.decodeIfPresent(Date.self, forKey: .adoptedAt) ?? Date()
        feedCount = try c.decodeIfPresent(Int.self, forKey: .feedCount) ?? 0
        lastFedAt = try c.decodeIfPresent(Date.self, forKey: .lastFedAt)
        userHidden = try c.decodeIfPresent(Bool.self, forKey: .userHidden) ?? false
        toys = try c.decodeIfPresent([ToyState].self, forKey: .toys)
        needs = try c.decodeIfPresent(Needs.self, forKey: .needs)
        cats = try c.decodeIfPresent([CatRecord].self, forKey: .cats)
        scale = try c.decodeIfPresent(Double.self, forKey: .scale)
        bowlFood = try c.decodeIfPresent(Double.self, forKey: .bowlFood)
        water = try c.decodeIfPresent(Double.self, forKey: .water)
        treats = try c.decodeIfPresent(Int.self, forKey: .treats)
        treatDay = try c.decodeIfPresent(String.self, forKey: .treatDay)
        language = try c.decodeIfPresent(String.self, forKey: .language)
        tutorialDone = try c.decodeIfPresent(Bool.self, forKey: .tutorialDone)
        fish = try c.decodeIfPresent(Int.self, forKey: .fish)
        fishClock = try c.decodeIfPresent(Double.self, forKey: .fishClock)
        unlockedToys = try c.decodeIfPresent([String].self, forKey: .unlockedToys)
        diary = try c.decodeIfPresent([DiaryEntry].self, forKey: .diary)
        departed = try c.decodeIfPresent([DepartedCat].self, forKey: .departed)
        departCheckAt = try c.decodeIfPresent(Double.self, forKey: .departCheckAt)
        feederLevel = try c.decodeIfPresent(Int.self, forKey: .feederLevel)
        feederStock = try c.decodeIfPresent(Double.self, forKey: .feederStock)
        tankLevel = try c.decodeIfPresent(Int.self, forKey: .tankLevel)
        treePieces = try c.decodeIfPresent(Int.self, forKey: .treePieces)
        treeOffset = try c.decodeIfPresent(Double.self, forKey: .treeOffset)
        redeemedPromos = try c.decodeIfPresent([String].self, forKey: .redeemedPromos)
        hideInFullscreen = try c.decodeIfPresent(Bool.self, forKey: .hideInFullscreen)
        dailyBonusDay = try c.decodeIfPresent(String.self, forKey: .dailyBonusDay)
        dogs = try c.decodeIfPresent([DogRecord].self, forKey: .dogs)
        workflowConfig = try c.decodeIfPresent(WorkflowConfig.self, forKey: .workflowConfig)
        calmModeManual = try c.decodeIfPresent(Bool.self, forKey: .calmModeManual)
        ghostMode = try c.decodeIfPresent(Bool.self, forKey: .ghostMode)
        immortalMode = try c.decodeIfPresent(Bool.self, forKey: .immortalMode)
        soundEnabled = try c.decodeIfPresent(Bool.self, forKey: .soundEnabled)
        soundVolume = try c.decodeIfPresent(Double.self, forKey: .soundVolume)
        launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin)
        ownerHabits = try c.decodeIfPresent(OwnerHabits.self, forKey: .ownerHabits)
        unlockedAccessories = try c.decodeIfPresent([String].self, forKey: .unlockedAccessories)
        unlockedThemes = try c.decodeIfPresent([String].self, forKey: .unlockedThemes)
        activeTheme = try c.decodeIfPresent(RoomTheme.self, forKey: .activeTheme)
        unlockedBadges = try c.decodeIfPresent([String].self, forKey: .unlockedBadges)
        wishDay = try c.decodeIfPresent(String.self, forKey: .wishDay)
        completedWishes = try c.decodeIfPresent([String].self, forKey: .completedWishes)
        strayNextAt = try c.decodeIfPresent(Double.self, forKey: .strayNextAt)
        strayFriend = try c.decodeIfPresent(CatRecord.self, forKey: .strayFriend)
        lastSeasonKey = try c.decodeIfPresent(String.self, forKey: .lastSeasonKey)
    }
}

/// 负责读写 ~/Library/Application Support/CatNest/save.json
final class SaveStore {
    let folder: URL
    let fileURL: URL

    init() {
        #if os(Windows)
        let support = ProcessInfo.processInfo.environment["APPDATA"].map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        #else
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        #endif
        folder = support.appendingPathComponent("CatNest", isDirectory: true)
        fileURL = folder.appendingPathComponent("save.json")
    }

    func load() -> SaveData? {
        guard let bytes = try? Data(contentsOf: fileURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            return try decoder.decode(SaveData.self, from: bytes)
        } catch {
            let backup = folder.appendingPathComponent("save-broken-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: fileURL, to: backup)
            NSLog("CatNest: 存档读取失败，已备份到 %@：%@", backup.path, String(describing: error))
            return nil
        }
    }

    func flush() {
        ioQueue.sync {}
    }

    private let ioQueue = DispatchQueue(label: "com.catnest.savestore", qos: .utility)

    func save(_ data: SaveData) {
        let folder = self.folder
        let fileURL = self.fileURL
        ioQueue.async {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try encoder.encode(data).write(to: fileURL, options: .atomic)
            } catch {
                NSLog("CatNest: 保存失败：%@", String(describing: error))
            }
        }
    }
}
