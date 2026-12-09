import Foundation

/// 菜单里要显示的信息（由 AppDelegate 提供）
struct MenuInfo {
    var title: String
    var coatLine: String
    var companionLine: String
    var growthLine: String
    var fedLine: String
    var isHidden: Bool
    // 下面这些是信息面板用的
    var name = ""
    var stageName = ""
    var coatSummary = ""
    var companionText = ""
    var growthProgress = 0.0            // 0...1，离下一个成长阶段的进度
    var feedCount = 0
    var cabinetOpen = false
    var fullness = 0.0
    var energy = 0.0
    var mood = 0.0
    var bondLevel = 0
    var bondLine = ""
    var sexSymbol = ""
    var canAdopt = false
    var isStray = false             // 面板上这只是来串门的流浪猫（"领养"按钮变成"收养它"）
    var isVisitor = false           // 面板上这只是送走后回来做客的猫（"领养"按钮变成"接回家"）
    var canGiveAway = false         // 能不能送给新家
    var giveAwayTitle = ""          // 面板最下面那个"送给新家"按钮上的字
    var canRename = false
    var hydration = 0.0
    var foodLevel = 0.0             // 碗里还剩多少
    var waterLevel = 0.0            // 饮水机里还剩多少
    var sizePercent = 100
    var fish = 0                    // 小鱼干
    var nextToyPrice: Int?          // 下一个玩具要多少小鱼干（全解锁了就是 nil）
    var traitLine = ""              // "性格：贪吃、粘人 · 最爱：毛线球"
    var diaryLines: [String] = []   // 猫日记，最新的在前
    var treatsMissing = 0           // 猫条架上还差几根才满
    var treatsCost = 0              // 补满要多少小鱼干
    var catCount = 1
    var hideInFullscreen = false        // 全屏时把猫藏起来
    var calmMode = false
    var ghostMode = false
    var focusRemainingLabel: String? = nil
    var workflowLabel: String? = nil
    var walkDogTitle: String?       // "带豆豆去散步"（没养狗、或者正在散步 = nil）
    var updateTitle: String? = nil  // "更新到 0.6.4"（没有新版本 = nil，菜单里就不显示）
    var updateBusy = false          // 正在下载新版本
    // 一只猫都没有的时候（开局选了狗、蛇、鱼缸）：面板和菜单显示"全家"，不显示猫的数值
    var isHousehold = false
    var householdNote = ""          // 面板中间那段话（比如"流浪猫偶尔会来串门……"）
    var playActions: [MenuAction] = []     // "一起玩"子菜单（激光笔、集合、拍照……见 AppInteractions.swift）
    var topActions: [MenuAction] = []      // 放在菜单里的开关（全屏小屋、选第一只动物）
}

/// 菜单里一个能点的小功能。Mac 菜单栏和 Windows 托盘都用它，所以不用两边各写一遍
struct MenuAction {
    var title: String
    var checked = false
    var enabled = true
    var symbol: String? = nil       // Mac 菜单上的小图标（SF Symbols 的名字）；Windows 不用
    var run: @MainActor () -> Void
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
