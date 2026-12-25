// Sources/CatNest/AmbientSeason.swift — Ambientseason implementation.

import Foundation

/// Zero-network local-calendar seasonal greetings and cozy Fish Treat bonuses.
enum DeskSeason: String, Codable, CaseIterable, Equatable {
    case spring
    case summer
    case autumn
    case winter

    static let seasonalBonusFish: Int = 10

    static func from(month: Int) -> DeskSeason {
        switch month {
        case 3...5: return .spring
        case 6...8: return .summer
        case 9...11: return .autumn
        default: return .winter
        }
    }

    static func currentKey(date: Date = Date(), calendar: Calendar = .current) -> (season: DeskSeason, key: String) {
        let comps = calendar.dateComponents([.year, .month], from: date)
        let year = comps.year ?? 2026
        let month = comps.month ?? 1
        let season = from(month: month)
        return (season, "\(year)-\(season.rawValue)")
    }

    var displayName: String {
        switch self {
        case .spring: return L10n.tr("Spring", "春季", "春季")
        case .summer: return L10n.tr("Summer", "夏季", "夏季")
        case .autumn: return L10n.tr("Autumn", "秋季", "秋季")
        case .winter: return L10n.tr("Winter", "冬季", "冬季")
        }
    }

    var diaryGreeting: String {
        switch self {
        case .spring:
            return L10n.tr("Spring breeze arrived — your cats found 10 bonus fish treats",
                           "春风拂面，猫咪们在窗边发现了 10 条季节小鱼干",
                           "春風拂面，貓咪們在窗邊發現了 10 條季節小魚乾")
        case .summer:
            return L10n.tr("Warm summer sunbeams — your cats found 10 bonus fish treats",
                           "夏日暖阳洒满桌面，猫咪们找到了 10 条季节小鱼干",
                           "夏日暖陽灑滿桌面，貓咪們找到了 10 條季節小魚乾")
        case .autumn:
            return L10n.tr("Crisp autumn leaves — your cats found 10 bonus fish treats",
                           "秋叶飘落，猫咪们为你收集了 10 条季节小鱼干",
                           "秋葉飄落，貓咪們為你收集了 10 條季節小魚乾")
        case .winter:
            return L10n.tr("Cozy winter window — your cats found 10 bonus fish treats",
                           "冬日暖窗边，猫咪们送上了 10 条季节小鱼干",
                           "冬日暖窗邊，貓咪們送上了 10 條季節小魚乾")
        }
    }
}
