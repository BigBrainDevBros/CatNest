// Sources/CatNest/AppUpdate.swift — Appupdate implementation.

#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#endif

/// 新版本提醒：AppDelegate 这边怎么接 Updater（Updater 本身在 Updater.swift）。
/// 发现新版本 → 菜单栏最上面出现"更新到 0.6.x"，第一次发现时还会弹一个气泡指着菜单栏告诉你。
/// Windows 版暂时没有自动更新，这里的函数什么都不做。
extension AppDelegate {

    /// 菜单最上面那一项的文字；没有新版本时 title 是 nil
    var updateMenuTitle: (title: String?, busy: Bool) {
        #if canImport(AppKit) && !WINSHIM
        guard let updater, let v = updater.latest?.version else { return (nil, false) }
        if updater.state == .downloading {
            return (L10n.tr("Downloading \(v)…", "正在下载 \(v)…", "正在下載 \(v)…"), true)
        }
        return (L10n.tr("Update to \(v) — new version!", "有新版本！更新到 \(v)", "有新版本！更新到 \(v)"), false)
        #else
        return (nil, false)
        #endif
    }

    func setupUpdater() {
        #if canImport(AppKit) && !WINSHIM
        let u = Updater()
        u.onChange = { [unowned self] in self.statusBar.refresh() }
        u.onFound = { [unowned self] release in self.announceUpdate(release) }
        u.beforeQuit = { [unowned self] in
            self.persist()
            self.store.flush()
        }
        u.onFailed = { [unowned self] release, reason in
            let open = self.confirm(
                title: L10n.tr("Update didn't finish", "更新没成功", "更新沒成功"),
                message: L10n.tr("\(reason). You can download \(release.version) from the release page instead. Your cats are fine.",
                                 "\(reason)。可以去发布页手动下载 \(release.version)，猫和存档都没事。",
                                 "\(reason)。可以去發布頁手動下載 \(release.version)，貓和存檔都沒事。"),
                ok: L10n.tr("Open Release Page", "打开发布页", "打開發布頁"),
                cancel: L10n.tr("Later", "以后再说", "以後再說"))
            if open { NSWorkspace.shared.open(release.pageURL) }
        }
        updater = u
        u.start(firstCheckAfter: options.debugUpdate ? 2 : 20)
        UsageStats.start()      // 匿名统计装了多少人（见 usagestats.swift，设置里可关）
        #endif
    }

    func installUpdate() {
        #if canImport(AppKit) && !WINSHIM
        updater?.install()
        #endif
    }

    #if canImport(AppKit) && !WINSHIM
    /// 每个新版本只提醒一次：气泡指着菜单栏的猫爪
    private func announceUpdate(_ release: UpdateRelease) {
        if options.debugUpdate {
            Log.debug("[更新测试] 自动安装 \(release.version)")
            updater?.install()
            return
        }
        let key = "CatNestAnnouncedUpdate"
        guard UserDefaults.standard.string(forKey: key) != release.version else { return }
        UserDefaults.standard.set(release.version, forKey: key)
        tutorial.showNote(
            title: L10n.tr("New version \(release.version)!", "有新版本 \(release.version) 啦", "有新版本 \(release.version) 囉"),
            body: L10n.tr("Click the paw in the menu bar and choose \"Update to \(release.version)\" at the top. It updates in one click, and your cats and save are kept.",
                          "点菜单栏的猫爪，选最上面的\"更新到 \(release.version)\"，一下就更新好。猫和存档都会保留。",
                          "點選單列的貓爪，選最上面的「更新到 \(release.version)」，一下就更新好。貓和存檔都會保留。"),
            target: .menuBar,
            button: L10n.tr("Got it", "知道了", "知道了"))
    }
    #endif
}
