// Sources/CatNest/progression.swift — Progression implementation.

import Foundation

enum BadgeID: String, Codable, CaseIterable {
    case firstPurr
    case windowAcrobat
    case toyCollector
    case fullTree
    case hundredHours
    case bestFriends
    case firstLitter
    case treatLover
    case accessoryFan
    case themeDesigner
    case multiScreen
    case catpediaMaster
    case crossSpeciesPals
    case trickMaster
    case fluffyPup
    case packLeader

    var title: String {
        switch self {
        case .firstPurr: return L10n.tr("First Purr", "初次呼噜", "初次呼嚕")
        case .windowAcrobat: return L10n.tr("Window Acrobat", "窗口飞檐", "視窗飛簷")
        case .toyCollector: return L10n.tr("Toy Collector", "玩具收藏家", "玩具收藏家")
        case .fullTree: return L10n.tr("Tree Architect", "爬架建筑师", "爬架建築師")
        case .hundredHours: return L10n.tr("100 Hours Together", "百小时相伴", "百小時相伴")
        case .bestFriends: return L10n.tr("Best Friends", "莫逆之交", "莫逆之交")
        case .firstLitter: return L10n.tr("First Litter", "猫丁兴旺", "貓丁興旺")
        case .treatLover: return L10n.tr("Treat Connoisseur", "猫条鉴赏家", "貓條鑑賞家")
        case .accessoryFan: return L10n.tr("Stylist", "小小造型师", "小小造型師")
        case .themeDesigner: return L10n.tr("Interior Designer", "软装设计师", "軟裝設計師")
        case .multiScreen: return L10n.tr("Screen Explorer", "跨屏探险家", "跨屏探險家")
        case .catpediaMaster: return L10n.tr("Catpedia Scholar", "猫猫图鉴通", "貓貓圖鑑通")
        case .crossSpeciesPals: return L10n.tr("Cross-Species Pals", "猫狗一家亲", "貓狗一家親")
        case .trickMaster: return L10n.tr("Trick Master", "训犬大师", "訓犬大師")
        case .fluffyPup: return L10n.tr("Fluffy & Pampered", "蓬松小甜心", "蓬鬆小甜心")
        case .packLeader: return L10n.tr("Pack Harmony", "汪汪小分队", "汪汪小分隊")
        }
    }

    var rewardFish: Int {
        switch self {
        case .hundredHours, .toyCollector, .fullTree, .catpediaMaster: return 50
        case .trickMaster: return 40
        case .crossSpeciesPals, .packLeader: return 30
        case .fluffyPup: return 25
        default: return 20
        }
    }
}

enum WishKind: String, Codable, CaseIterable {
    case petCat
    case playToy
    case feedTreat
    case refillBowl
    case pamperPet

    var title: String {
        switch self {
        case .petCat: return L10n.tr("Pet a cat today", "今天摸摸猫咪", "今天摸摸貓咪")
        case .playToy: return L10n.tr("Play with a toy", "陪猫咪玩一次玩具", "陪貓咪玩一次玩具")
        case .feedTreat: return L10n.tr("Share a cat treat", "喂一根猫条", "餵一根貓條")
        case .refillBowl: return L10n.tr("Top up food or water", "加满猫粮或饮水", "加滿貓糧或飲水")
        case .pamperPet: return L10n.tr("Pamper a pup or cat", "照顾小狗或陪猫咪互动", "照顧小狗或陪貓咪互動")
        }
    }

    var rewardFish: Int { 15 }
}

enum DailyWishPlanner {
    static let allCompletedBonusFish = 25

    /// Deterministic 64-bit FNV-1a hash so daily wishes stay consistent across launches and platforms.
    static func stableHash(_ text: String) -> UInt64 {
        var hash: UInt64 = 14695981039346656037
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1099511628211
        }
        return hash
    }

    static func wishes(forDay day: String) -> [WishKind] {
        let all = WishKind.allCases
        let count = UInt64(all.count)
        let seed = stableHash(day)
        let firstIdx = Int(seed % count)
        var secondIdx = Int(((seed / count) + 1) % count)
        if secondIdx == firstIdx {
            secondIdx = (firstIdx + 1) % all.count
        }
        return [all[firstIdx], all[secondIdx]]
    }
}
