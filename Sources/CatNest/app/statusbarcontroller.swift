#if canImport(AppKit) && !WINSHIM
import AppKit

/// 菜单栏上的猫爪图标 + 下拉菜单。菜单里有什么由 AppMenu.swift 决定，这里只负责摆出来
@MainActor
final class StatusBarController: NSObject, NSMenuDelegate {
    let menu = NSMenu()
    private let statusItem: NSStatusItem

    /// 整个菜单（每次打开都重新要一遍，所以数字总是新的）
    var treeProvider: (@MainActor () -> [MenuAction])?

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
        menu.delegate = self
        statusItem.menu = menu
    }

    /// 菜单每次打开前，系统都会调用这个方法
    func menuNeedsUpdate(_ menu: NSMenu) {
        guard let tree = treeProvider?() else { return }
        Self.fill(menu, with: tree, target: self)
    }

    /// 菜单打开时才重建，所以平时什么都不用做（Windows 版要在这里更新托盘提示）
    func refresh() {}

    /// 菜单栏图标在屏幕上的位置（教程的气泡要指着它）
    var iconFrame: CGRect? { statusItem.button?.window?.frame }

    /// 在鼠标旁边弹出一个小菜单（右键物件）
    func popUp(_ actions: [MenuAction]) {
        let m = NSMenu()
        m.autoenablesItems = false
        Self.fill(m, with: actions, target: self)
        m.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }

    // MARK: - 把 MenuAction 变成 NSMenuItem

    /// NSMenuItem.representedObject 只能放对象，所以包一层
    private final class Box {
        let run: @MainActor () -> Void
        init(_ run: @escaping @MainActor () -> Void) { self.run = run }
    }

    private static func fill(_ menu: NSMenu, with actions: [MenuAction], target: StatusBarController) {
        menu.removeAllItems()
        for a in actions {
            if a.isSeparator {
                menu.addItem(.separator())
                continue
            }
            let item = NSMenuItem(title: a.title, action: nil, keyEquivalent: a.key)
            if a.bold {
                item.attributedTitle = NSAttributedString(
                    string: a.title, attributes: [.font: NSFont.boldSystemFont(ofSize: NSFont.systemFontSize)])
            }
            item.image = a.symbol.flatMap(image)
            item.state = a.checked ? .on : .off
            item.isEnabled = a.enabled
            if a.children.isEmpty {
                item.action = #selector(StatusBarController.clicked(_:))
                item.target = target
                item.representedObject = Box(a.run)
            } else {
                let sub = NSMenu()
                sub.autoenablesItems = false
                fill(sub, with: a.children, target: target)
                item.submenu = sub
            }
            menu.addItem(item)
        }
    }

    /// 找图标：这个系统上没有就试备用的名字
    static func image(_ name: String) -> NSImage? {
        for n in MenuIcon.candidates(name) {
            if let img = NSImage(systemSymbolName: n, accessibilityDescription: nil) { return img }
        }
        return nil
    }

    @objc private func clicked(_ sender: NSMenuItem) {
        (sender.representedObject as? Box)?.run()
    }
}
#endif
