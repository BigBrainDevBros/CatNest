#if canImport(AppKit) && !WINSHIM
import AppKit
#if canImport(ServiceManagement)
import ServiceManagement
#endif
#endif

/// Settings & Collection panel coordinators extracted from AppDelegate.swift for modularity.
extension AppDelegate {
    func openSettings() {
        #if canImport(AppKit) && !WINSHIM
        if settingsPanel == nil {
            let panel = SettingsPanelController()
            panel.stateProvider = { [unowned self] in
                SettingsState(
                    language: L10n.override,
                    sizePercent: CatCanvas.sizePercent,
                    launchAtLogin: self.save.launchAtLogin ?? false,
                    immortalMode: self.save.immortalMode ?? false,
                    hideInFullscreen: self.save.hideInFullscreen ?? false,
                    workflow: self.save.workflowConfig ?? WorkflowConfig(),
                    frontmostBundleID: self.workflowFrontmostBundleID,
                    soundEnabled: self.save.soundEnabled ?? false,
                    soundVolume: self.save.soundVolume ?? 0.35
                )
            }
            panel.onChangeLanguage = { [unowned self] lang in self.setLanguage(lang) }
            panel.onScaleStep = { [unowned self] step in self.changeScale(by: step) }
            panel.onToggleLaunchAtLogin = { [unowned self] enabled in
                self.save.launchAtLogin = enabled
                #if canImport(ServiceManagement) && !WINSHIM
                if #available(macOS 13.0, *) {
                    if enabled {
                        try? SMAppService.mainApp.register()
                    } else {
                        try? SMAppService.mainApp.unregister()
                    }
                }
                #endif
                self.persist()
            }
            panel.onToggleImmortal = { [unowned self] enabled in
                self.save.immortalMode = enabled
                self.persist()
            }
            panel.onToggleFullscreen = { [unowned self] enabled in
                self.save.hideInFullscreen = enabled
                self.checkFullscreen()
                self.statusBar.refresh()
                self.persist()
            }
            panel.onUpdateWorkflow = { [unowned self] wf in
                self.save.workflowConfig = wf
                self.evaluateWorkflow(hasFullscreen: !Desk.fullscreenFrames.isEmpty)
                self.statusBar.refresh()
                self.persist()
            }
            panel.onToggleSound = { [unowned self] enabled in
                self.save.soundEnabled = enabled
                self.audioCues.enabled = enabled
                self.persist()
            }
            panel.onChangeVolume = { [unowned self] vol in
                self.save.soundVolume = vol
                self.audioCues.volume = vol
                self.persist()
            }
            panel.onTestSound = { [unowned self] in
                self.audioCues.play(.chime, force: true)
            }
            panel.onExportJSON = { [unowned self] in
                self.persist()
                return try? SaveCodec.exportJSON(self.save)
            }
            panel.onImportJSON = { [unowned self] data in
                guard let imported = try? SaveCodec.importJSON(data) else { return false }
                self.save = imported
                self.store.save(imported)
                self.store.flush()
                return true
            }
            panel.onCopySaveCode = { [unowned self] in
                self.persist()
                return try? SaveCodec.encode(self.save)
            }
            panel.onImportSaveCode = { [unowned self] code in
                guard let imported = try? SaveCodec.decode(code) else { return false }
                self.save = imported
                self.store.save(imported)
                self.store.flush()
                return true
            }
            settingsPanel = panel
        }
        settingsPanel?.showPanel()
        #endif
    }

    func openCollection() {
        #if canImport(AppKit) && !WINSHIM
        if collectionPanel == nil {
            let panel = CollectionPanelController()
            panel.snapshotProvider = { [unowned self] in
                let today = Self.dayFormatter.string(from: Date())
                if self.save.wishDay != today {
                    self.save.wishDay = today
                    self.save.completedWishes = []
                }
                let wishes = DailyWishPlanner.wishes(forDay: today)
                let completed = Set((self.save.completedWishes ?? []).compactMap(WishKind.init(rawValue:)))
                let current = self.panelCat                     // 没有猫时是 nil
                let currentRec = current.flatMap { self.record(of: $0) }
                return CollectionSnapshot(
                    fish: self.save.fish ?? 0,
                    unlockedBadges: Set((self.save.unlockedBadges ?? []).compactMap(BadgeID.init(rawValue:))),
                    unlockedAccessories: Set((self.save.unlockedAccessories ?? []).compactMap(Accessory.init(rawValue:))),
                    unlockedThemes: Set((self.save.unlockedThemes ?? []).compactMap(RoomTheme.init(rawValue:))),
                    activeTheme: self.save.activeTheme ?? .classicWood,
                    unlockedToys: self.room.unlockedKinds,
                    cats: self.records,
                    departed: self.save.departed ?? [],
                    dailyWishes: wishes,
                    completedWishes: completed,
                    currentCatName: current?.name ?? "",
                    currentEmotion: current?.emotion.displayName ?? "",
                    equippedAccessory: currentRec?.equippedAccessory
                )
            }
            panel.onBuyAccessory = { [unowned self] acc in
                let have = self.save.fish ?? 0
                guard have >= acc.price else { return }
                self.addFish(-acc.price)
                var list = Set(self.save.unlockedAccessories ?? [])
                list.insert(acc.rawValue)
                self.save.unlockedAccessories = Array(list)
                if let cat = self.panelCat {                    // 没有猫：买下来先收着
                    cat.equippedAccessory = acc
                    self.updateRecord(of: cat) { $0.equippedAccessory = acc }
                }
                self.awardBadge(.accessoryFan)
                self.infoPanel.refreshIfVisible()
                self.persist()
            }
            panel.onEquipAccessory = { [unowned self] acc in
                guard let cat = self.panelCat else { return }
                cat.equippedAccessory = acc
                self.updateRecord(of: cat) { $0.equippedAccessory = acc }
                self.infoPanel.refreshIfVisible()
                self.persist()
            }
            panel.onBuyOrSelectTheme = { [unowned self] theme in
                var unlocked = Set(self.save.unlockedThemes ?? [])
                if theme.price > 0 && !unlocked.contains(theme.rawValue) {
                    let have = self.save.fish ?? 0
                    guard have >= theme.price else { return }
                    self.addFish(-theme.price)
                    unlocked.insert(theme.rawValue)
                    self.save.unlockedThemes = Array(unlocked)
                    self.awardBadge(.themeDesigner)
                }
                self.save.activeTheme = theme
                self.room.applyTheme(theme)
                self.fullscreenRoom?.apply(theme: theme)
                self.shopIconCache.removeAll()
                self.shop.refreshIfVisible()
                self.persist()
            }
            panel.onSavePostcard = { [unowned self] in
                guard let cat = self.panelCat, let img = cat.portrait() else { return }
                let savePanel = NSSavePanel()
                savePanel.nameFieldStringValue = "\(cat.name)-postcard.png"
                if savePanel.runModal() == .OK, let url = savePanel.url {
                    let rep = NSBitmapImageRep(cgImage: img)
                    if let png = rep.representation(using: .png, properties: [:]) {
                        try? png.write(to: url, options: .atomic)
                    }
                }
            }
            collectionPanel = panel
        }
        collectionPanel?.showPanel()
        #endif
    }
}
