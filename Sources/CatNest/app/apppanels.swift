// Sources/CatNest/AppPanels.swift — Apppanels implementation.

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
                    hideInFullscreen: self.save.hideInFullscreen ?? false,
                    workflow: self.save.workflowConfig ?? WorkflowConfig(),
                    frontmostBundleID: self.workflowFrontmostBundleID,
                    soundEnabled: self.save.soundEnabled ?? false,
                    soundVolume: self.save.soundVolume ?? 0.35,
                    petCallsEnabled: self.petCallsOn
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
            panel.onTogglePetCalls = { [unowned self] enabled in
                if self.petCallsOn != enabled {
                    self.togglePetCalls()
                }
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
                self.pendingImportRestart = true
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
                self.pendingImportRestart = true
                self.save = imported
                self.store.save(imported)
                self.store.flush()
                return true
            }
            panel.onRelaunch = { [unowned self] in
                self.relaunchApp()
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
                let current = self.panelCat
                let currentRec = current.flatMap { self.record(of: $0) }
                let aquaCount = self.save.aquarium?.creatures.count ?? 0
                return CollectionSnapshot(
                    fish: self.save.fish ?? 0,
                    unlockedBadges: Set((self.save.unlockedBadges ?? []).compactMap(BadgeID.init(rawValue:))),
                    unlockedAccessories: Set((self.save.unlockedAccessories ?? []).compactMap(Accessory.init(rawValue:))),
                    unlockedThemes: Set((self.save.unlockedThemes ?? []).compactMap(RoomTheme.init(rawValue:))),
                    activeTheme: self.save.activeTheme ?? .classicWood,
                    unlockedToys: self.room.unlockedKinds,
                    cats: self.records,
                    dogs: self.dogRecords,
                    snakes: self.save.snakes ?? [],
                    tigers: self.save.tigers ?? [],
                    critters: self.save.critters ?? [],
                    aquariumCount: aquaCount,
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
                guard !acc.isLimited, have >= acc.price else { return }
                self.addFish(-acc.price)
                var list = Set(self.save.unlockedAccessories ?? [])
                list.insert(acc.rawValue)
                self.save.unlockedAccessories = Array(list)
                if let cat = self.panelCat {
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
                self.updateRecord(of: cat) {
                    if $0.equippedAccessory != .santaSuit || acc != .santaSuit { $0.accessoryBefore = acc == .santaSuit ? $0.equippedAccessory : nil }
                    $0.equippedAccessory = acc
                }
                self.infoPanel.refreshIfVisible()
                self.persist()
            }
            panel.onBuyOrSelectTheme = { [unowned self] theme in self.buyOrSelectTheme(theme) }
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
