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
    var bornAt = 0.0                // 出生 / 领养时的"陪伴时钟"读数（秒）；年龄 = 现在的读数 - 它
    var feedCount = 0
    var lastFedAt: Date?
    var inCage = false              // （以前有猫笼时用的，现在不用了，留着是为了老存档能读）
    var breedReadyAt = 0.0          // 陪伴时钟走到这个读数之后才能再生小猫
    var parents: [String]?          // 爸爸妈妈的名字（领养来的没有）
    var parentIDs: [String]? = nil  // 爸爸妈妈的 id（0.7.2 起才记；名字可能重名，id 不会）
    var traits: [Trait]?            // 两个性格（老存档没有，第一次读到时随机补上）
    var favToy: String?             // 最爱的玩具（ToyKind 的名字）
    var favPlays: Int?              // 玩过几次最爱的玩具；满 3 次你就"发现"了
    var kids: Int?                  // 生过几个孩子
    var renamed: Bool?              // 改过名了（第一次免费，之后要用改名卡）。用可选值，老存档没有这一项也能读
    var quirk: Quirk? = nil
    var affinities: [String: Double]? = nil
    var equippedAccessory: Accessory? = nil
    var accessoryBefore: Accessory? = nil       // 穿上圣诞服之前戴的饰品，脱下来时戴回去
}

/// 存档内容。`Codable` 让它可以自动和 JSON 互相转换。
struct SaveData: Codable {
    var version: Int
    var name: String
    var coat: Coat
    var companionSeconds: Double    // 累计陪伴秒数
    var adoptedAt: Date             // 领养日期
    var feedCount: Int
    var lastFedAt: Date?            // 问号 = 可以没有（还没喂过）
    var userHidden: Bool            // 用户手动隐藏了猫
    var toys: [ToyState]?           // 每个玩具在柜子里还是地上、放在哪（老存档没有这一项）
    var needs: Needs?               // （旧版单猫时期的状态，现在每只猫的状态在 cats 里）
    var cats: [CatRecord]?          // 所有的猫。第一只就是最早领养的那只
    var scale: Double?              // 像素格大小（pt），3 = 100%
    var bowlFood: Double?           // 喂食碗里还剩多少（0...1）
    var water: Double?              // 饮水机里还剩多少（0...1）
    var treats: Int?                // 今天还剩几根猫条
    var treatDay: String?           // 上次补猫条是哪一天（"2026-12-01"）
    var fish: Int?                  // 小鱼干
    var fishClock: Double?          // 上次按陪伴时长发小鱼干时，陪伴时钟的读数
    var unlockedToys: [String]?     // 已经解锁的玩具（老存档没有这一项 = 全部解锁）
    var diary: [DiaryEntry]?        // 猫日记（只留最近 80 条）
    var departed: [DepartedCat]?    // （以前"去喵星"系统用的，已经删掉了；留着只为了老存档能读）
    var departCheckAt: Double?      // （同上，不再使用）
    var tutorialDone: Bool?         // 新手教程看过了没有。老存档没有这一项（nil），当作看过
    var language: String?           // 手动语言设置（"auto" / "en" / "zh-Hans" / "zh-Hant"）
    // 商店里买的东西（老存档没有这几项 = 都没买）
    var feederLevel: Int? = nil     // 自动喂食器几级（0 = 普通的碗）
    var feederStock: Double? = nil  // 喂食器粮仓里还有几碗
    var tankLevel: Int? = nil       // 饮水机的水箱升了几级
    var treePieces: Int? = nil      // 猫爬架搭了几块
    var treeOffset: Double? = nil   // 猫爬架离柜子多远（你拖过的话）
    var redeemedPromos: [String]? = nil
    var hideInFullscreen: Bool? = nil
    var dailyBonusDay: String? = nil
    var dogs: [DogRecord]? = nil    // 小狗（老存档没有 = 没养狗）
    var workflowConfig: WorkflowConfig? = nil
    var calmModeManual: Bool? = nil     // 安静模式（见 AppCalm.swift）；nil = 关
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
    var strayNextAt: Double? = nil  // 陪伴时钟走到这里，下一只流浪猫来串门
    var strayFriend: CatRecord? = nil   // 在你家吃过饭的流浪猫：下次多半还是它来
    var lastSeasonKey: String? = nil    // 上次领过季节小鱼干问候的季节标识
    var dogHouse: DogHouseState? = nil  // 狗窝（nil = 还没买）
    var givenAway: [GivenPet]? = nil    // 送给别人的宠物，会定期回来看你
    var starter: StarterPet? = nil      // 开局选的动物（老存档没有 = 猫）
    var snakes: [SnakeRecord]? = nil    // 蛇（见 Snake.swift）
    var aquarium: AquariumState? = nil  // 鱼缸和里面的水生动物（见 Aquarium.swift）
    var tigers: [TigerRecord]? = nil    // 小老虎（见 Tiger.swift）
    var critters: [CritterRecord]? = nil   // 小鸟和仓鼠（见 Critter.swift）
    var renameCards: Int? = nil         // 手里的改名卡（见 AppRenameCard.swift）；nil = 没有
    var petHomes: [String: PetHomeState]? = nil   // 送的小家放在哪、升到几级（键是 PetHomeKind，见 PetHome.swift）
    var tucked: [String]? = nil         // 单独藏起来的宠物和物件（见 DeskThing.swift）
    var petCalls: Bool? = nil           // 宠物叫声（见 AppPetCalls.swift）；nil = 开
    var holidayGift: String? = nil      // 领过哪一次节日礼物（见 AppGift.swift）
    var ownedDecor: [String]? = nil     // 买过的小屋摆设（见 RoomDecor.swift）
    var hiddenDecor: [String]? = nil    // 买了但先收起来的摆设
    var sitters: [String: Date]? = nil  // 请了保姆的宠物（键是宠物 id），照顾到什么时候（见 AppPetSitter.swift）

    enum CodingKeys: String, CodingKey {
        case version, name, coat, companionSeconds, adoptedAt, feedCount, lastFedAt, userHidden, toys, needs, cats, scale, bowlFood, water, treats, treatDay, language, tutorialDone
        case fish, fishClock, unlockedToys, diary, departed, departCheckAt
        case feederLevel, feederStock, tankLevel, treePieces, treeOffset, redeemedPromos, hideInFullscreen, dailyBonusDay, dogs
        case workflowConfig, calmModeManual, ghostMode, immortalMode, soundEnabled, soundVolume, launchAtLogin, ownerHabits
        case unlockedAccessories, unlockedThemes, activeTheme, unlockedBadges, wishDay, completedWishes
        case strayNextAt, strayFriend, lastSeasonKey
        case dogHouse, givenAway
        case starter, snakes, aquarium
        case petHomes, tigers, renameCards, critters
        case petCalls, tucked, holidayGift, ownedDecor, hiddenDecor, sitters
    }

    /// 以前的存档才有、现在不再写的字段。网页版的存档里也还有 tidyMode。
    /// （以前的 neatFocus"学习时整洁"不用读：现在学习计时总会整理）
    private enum OldKeys: String, CodingKey { case tidyMode }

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
        // 整理模式合并进了安静模式：以前开着整理模式的，现在就是开着安静模式
        let old = try decoder.container(keyedBy: OldKeys.self)
        if try old.decodeIfPresent(Bool.self, forKey: .tidyMode) == true { calmModeManual = true }
        ghostMode = try c.decodeIfPresent(Bool.self, forKey: .ghostMode)
        immortalMode = try c.decodeIfPresent(Bool.self, forKey: .immortalMode)
        soundEnabled = try c.decodeIfPresent(Bool.self, forKey: .soundEnabled)
        soundVolume = try c.decodeIfPresent(Double.self, forKey: .soundVolume)
        launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin)
        ownerHabits = try c.decodeIfPresent(OwnerHabits.self, forKey: .ownerHabits)
        unlockedAccessories = try c.decodeIfPresent([String].self, forKey: .unlockedAccessories)
        unlockedThemes = try c.decodeIfPresent([String].self, forKey: .unlockedThemes)
        activeTheme = (try? c.decodeIfPresent(RoomTheme.self, forKey: .activeTheme)) ?? nil    // 不认识的主题（以后版本的）：用默认的
        unlockedBadges = try c.decodeIfPresent([String].self, forKey: .unlockedBadges)
        wishDay = try c.decodeIfPresent(String.self, forKey: .wishDay)
        completedWishes = try c.decodeIfPresent([String].self, forKey: .completedWishes)
        strayNextAt = try c.decodeIfPresent(Double.self, forKey: .strayNextAt)
        strayFriend = try c.decodeIfPresent(CatRecord.self, forKey: .strayFriend)
        lastSeasonKey = try c.decodeIfPresent(String.self, forKey: .lastSeasonKey)
        dogHouse = try c.decodeIfPresent(DogHouseState.self, forKey: .dogHouse)
        givenAway = try c.decodeIfPresent([GivenPet].self, forKey: .givenAway)
        starter = try c.decodeIfPresent(StarterPet.self, forKey: .starter)
        snakes = try c.decodeIfPresent([SnakeRecord].self, forKey: .snakes)
        aquarium = try c.decodeIfPresent(AquariumState.self, forKey: .aquarium)
        petHomes = try c.decodeIfPresent([String: PetHomeState].self, forKey: .petHomes)
        tigers = try c.decodeIfPresent([TigerRecord].self, forKey: .tigers)
        critters = try c.decodeIfPresent([CritterRecord].self, forKey: .critters)
        renameCards = try c.decodeIfPresent(Int.self, forKey: .renameCards)
        tucked = try c.decodeIfPresent([String].self, forKey: .tucked)
        petCalls = try c.decodeIfPresent(Bool.self, forKey: .petCalls)
        holidayGift = try c.decodeIfPresent(String.self, forKey: .holidayGift)
        ownedDecor = try c.decodeIfPresent([String].self, forKey: .ownedDecor)
        hiddenDecor = try c.decodeIfPresent([String].self, forKey: .hiddenDecor)
        sitters = try c.decodeIfPresent([String: Date].self, forKey: .sitters)
    }
}

/// 负责读写 ~/Library/Application Support/CatNest/save.json
final class SaveStore {
    let folder: URL
    let fileURL: URL
    /// true = 只放在内存里，不写文件（--debug-starter 的临时存档；全新存档在选好第一只动物之前也是这样）
    var isScratch = false

    /// folder：测试时可以指定一个临时文件夹；平时不传，用系统的"应用支持"文件夹
    init(folder custom: URL? = nil) {
        if let custom {
            folder = custom
            fileURL = custom.appendingPathComponent("save.json")
            return
        }
        #if os(Windows)
        // Windows：放在 %APPDATA%\CatNest\（就是 C:\Users\你\AppData\Roaming）
        let support = ProcessInfo.processInfo.environment["APPDATA"].map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        #else
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        #endif
        folder = support.appendingPathComponent("CatNest", isDirectory: true)
        fileURL = folder.appendingPathComponent("save.json")
    }

    func load() -> SaveData? {
        guard let bytes = try? Data(contentsOf: fileURL) else { return nil }   // 没有存档 = 第一次运行
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            return try decoder.decode(SaveData.self, from: bytes)
        } catch {
            // 存档坏了：改名备份，绝不直接覆盖掉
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
    private var lastWrittenBytes: Data?

    func save(_ data: SaveData) {
        guard !isScratch else { return }            // 临时存档：什么都不写，真存档不会被盖掉
        let folder = self.folder
        let fileURL = self.fileURL
        ioQueue.async {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]   // 人类可读，方便你直接打开改
            encoder.dateEncodingStrategy = .iso8601
            do {
                let encoded = try encoder.encode(data)
                if encoded == self.lastWrittenBytes { return }
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                // .atomic：先写临时文件再替换，写到一半断电也不会把存档写坏
                try encoded.write(to: fileURL, options: .atomic)
                self.lastWrittenBytes = encoded
            } catch {
                NSLog("CatNest: 保存失败：%@", String(describing: error))
            }
        }
    }
}
