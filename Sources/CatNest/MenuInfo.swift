// Sources/CatNest/MenuInfo.swift — Menuinfo implementation.

import Foundation

/// 菜单里要显示的信息（由 AppDelegate 提供）
struct MenuInfo {
    var title: String
    var coatLine: String
    var companionLine: String
    var growthLine: String
    var fedLine: String
    var isHidden: Bool
    var name = ""
    var stageName = ""
    var coatSummary = ""
    var companionText = ""
    var growthProgress = 0.0
    var feedCount = 0
    var cabinetOpen = false
    var fullness = 0.0
    var energy = 0.0
    var mood = 0.0
    var bondLevel = 0
    var bondLine = ""
    var sexSymbol = ""
    var canAdopt = false
    var isStray = false
    var canRename = false
    var hydration = 0.0
    var foodLevel = 0.0
    var waterLevel = 0.0
    var sizePercent = 100
    var fish = 0
    var nextToyPrice: Int?
    var traitLine = ""
    var diaryLines: [String] = []
    var treatsMissing = 0
    var treatsCost = 0
    var catCount = 1
    var hideInFullscreen = false
    var calmMode = false
    var ghostMode = false
    var focusRemainingLabel: String? = nil
    var workflowLabel: String? = nil
    var walkDogTitle: String?
    var updateTitle: String? = nil
    var updateBusy = false
}

/// 把秒数变成"3 小时 12 分钟"或"3h 12m"这样的文字
enum Format {
    static func duration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let h = total / 3600, m = (total % 3600) / 60
        if h > 0 {
            return L10n.tr("\(h)h \(m)m", "\(h) 小时 \(m) 分钟", "\(h) 小時 \(m) 分鐘")
        }
        if m > 0 {
            return L10n.tr("\(m)m", "\(m) 分钟", "\(m) 分鐘")
        }
        return L10n.tr("< 1m", "不到 1 分钟", "不到 1 分鐘")
    }

    static func ago(_ date: Date) -> String {
        let s = max(0, Int(Date().timeIntervalSince(date)))
        if s < 60 { return L10n.tr("Just now", "刚刚", "剛剛") }
        if s < 3600 { return L10n.tr("\(s / 60)m ago", "\(s / 60) 分钟前", "\(s / 60) 分鐘前") }
        if s < 86400 { return L10n.tr("\(s / 3600)h ago", "\(s / 3600) 小时前", "\(s / 3600) 小時前") }
        return L10n.tr("\(s / 86400)d ago", "\(s / 86400) 天前", "\(s / 86400) 天前")
    }
}
