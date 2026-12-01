import AppKit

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
    var canRename = false
    var hydration = 0.0
    var foodLevel = 0.0             // 碗里还剩多少
    var waterLevel = 0.0            // 饮水机里还剩多少
    var sizePercent = 100
}

/// 菜单栏上的猫爪图标 + 下拉菜单
@MainActor
final class StatusBarController: NSObject, NSMenuDelegate {
    let menu = NSMenu()
    private let statusItem: NSStatusItem
    private let titleItem = NSMenuItem()
    private let coatItem = NSMenuItem()
    private let companionItem = NSMenuItem()
    private let growthItem = NSMenuItem()
    private let fedItem = NSMenuItem()
    private let toggleItem = NSMenuItem()

    // 闭包回调：菜单本身不知道怎么喂猫，交给 AppDelegate 处理
    var infoProvider: (@MainActor () -> MenuInfo)?
    var onFeed: (@MainActor () -> Void)?
    var onToggleHidden: (@MainActor () -> Void)?

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        if let button = statusItem.button {
            if let image = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "CatNest") {
                image.isTemplate = true          // 模板图：自动适配浅色/深色菜单栏
                button.image = image
            } else {
                button.title = "🐾"
            }
            button.toolTip = "CatNest"
        }

        menu.autoenablesItems = false
        for item in [titleItem, coatItem, companionItem, growthItem, fedItem] {
            item.isEnabled = false                // 只显示信息，不能点
            menu.addItem(item)
        }
        menu.addItem(.separator())

        let feed = NSMenuItem(title: "加满猫粮和水", action: #selector(feedClicked), keyEquivalent: "")
        feed.image = NSImage(systemSymbolName: "fork.knife", accessibilityDescription: nil)
        feed.target = self
        menu.addItem(feed)

        toggleItem.action = #selector(toggleClicked)
        toggleItem.target = self
        menu.addItem(toggleItem)

        menu.addItem(.separator())
        let quit = NSMenuItem(title: "退出 CatNest", action: #selector(quitClicked), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        menu.delegate = self
        statusItem.menu = menu
    }

    /// 菜单每次打开前，系统都会调用这个方法 —— 在这里刷新陪伴时长
    func menuNeedsUpdate(_ menu: NSMenu) {
        refresh()
    }

    func refresh() {
        guard let info = infoProvider?() else { return }
        titleItem.attributedTitle = NSAttributedString(
            string: info.title,
            attributes: [.font: NSFont.boldSystemFont(ofSize: NSFont.systemFontSize)])
        coatItem.title = info.coatLine
        companionItem.title = info.companionLine
        growthItem.title = info.growthLine
        fedItem.title = info.fedLine
        toggleItem.title = info.isHidden ? "显示猫咪" : "隐藏猫咪"
        toggleItem.image = NSImage(systemSymbolName: info.isHidden ? "eye" : "eye.slash",
                                   accessibilityDescription: nil)
    }

    @objc private func feedClicked() { onFeed?() }
    @objc private func toggleClicked() { onToggleHidden?() }
    @objc private func quitClicked() { NSApp.terminate(nil) }
}

/// 把秒数变成"3 小时 12 分钟"这样的文字
enum Format {
    static func duration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds)
        let h = total / 3600, m = (total % 3600) / 60
        if h > 0 { return "\(h) 小时 \(m) 分钟" }
        if m > 0 { return "\(m) 分钟" }
        return "不到 1 分钟"
    }

    static func ago(_ date: Date) -> String {
        let s = Int(Date().timeIntervalSince(date))
        if s < 60 { return "刚刚" }
        if s < 3600 { return "\(s / 60) 分钟前" }
        if s < 86400 { return "\(s / 3600) 小时前" }
        return "\(s / 86400) 天前"
    }
}
