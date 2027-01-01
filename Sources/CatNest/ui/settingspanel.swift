// Sources/CatNest/settingspanel.swift — Settingspanel implementation.

#if canImport(AppKit) && !WINSHIM
import AppKit
import ServiceManagement
import UniformTypeIdentifiers

struct SettingsState {
    var language: AppLanguage
    var sizePercent: Int
    var launchAtLogin: Bool
    var hideInFullscreen: Bool
    var workflow: WorkflowConfig
    var frontmostBundleID: String?
    var soundEnabled: Bool
    var soundVolume: Double
    var petCallsEnabled: Bool
}

@MainActor
final class SettingsPanelController: NSWindowController {
    var stateProvider: (@MainActor () -> SettingsState)?
    var onChangeLanguage: (@MainActor (AppLanguage) -> Void)?
    var onScaleStep: (@MainActor (Int) -> Void)?
    var onToggleLaunchAtLogin: (@MainActor (Bool) -> Void)?
    var onToggleFullscreen: (@MainActor (Bool) -> Void)?
    var onUpdateWorkflow: (@MainActor (WorkflowConfig) -> Void)?
    var onToggleSound: (@MainActor (Bool) -> Void)?
    var onChangeVolume: (@MainActor (Double) -> Void)?
    var onTogglePetCalls: (@MainActor (Bool) -> Void)?
    var onTestSound: (@MainActor () -> Void)?
    var onExportJSON: (@MainActor () -> Data?)?
    var onImportJSON: (@MainActor (Data) -> Bool)?
    var onCopySaveCode: (@MainActor () -> String?)?
    var onImportSaveCode: (@MainActor (String) -> Bool)?
    var onRelaunch: (@MainActor () -> Void)?

    private let tabs = NSTabView()
    private let langPop = NSPopUpButton()
    private let sizeLabel = NSTextField(labelWithString: "100%")
    private let loginCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let fullscreenCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let statsCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)

    private let meetCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let presentCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let gameCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let quietHoursCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let quietStartPop = NSPopUpButton()
    private let quietEndPop = NSPopUpButton()
    private let actionPop = NSPopUpButton()
    private let frontAppLabel = NSTextField(labelWithString: "")
    private let rulesPop = NSPopUpButton()
    private let removeRuleBtn = NSButton(title: "", target: nil, action: nil)

    private let petCallsCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let soundCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let volumeSlider = NSSlider(value: 0.35, minValue: 0.05, maxValue: 1.0, target: nil, action: nil)

    init() {
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 470, height: 360),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        win.title = L10n.tr("CatNest Settings", "CatNest 设置", "CatNest 設定")
        win.isReleasedWhenClosed = false
        win.collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace]
        super.init(window: win)
        buildUI()
    }

    required init?(coder: NSCoder) { fatalError("Unsupported") }

    func showPanel() {
        reload()
        NSApp.activate(ignoringOtherApps: true)
        window?.center()
        window?.makeKeyAndOrderFront(nil)
    }

    func reload() {
        guard let s = stateProvider?() else { return }
        window?.title = L10n.tr("CatNest Settings", "CatNest 设置", "CatNest 設定")

        langPop.removeAllItems()
        for lang in AppLanguage.allCases {
            langPop.addItem(withTitle: lang.menuTitle)
            langPop.lastItem?.representedObject = lang.rawValue
            if lang == s.language { langPop.select(langPop.lastItem) }
        }
        sizeLabel.stringValue = "\(s.sizePercent)%"
        loginCheck.state = s.launchAtLogin ? .on : .off
        fullscreenCheck.state = s.hideInFullscreen ? .on : .off
        statsCheck.state = UsageStats.enabled ? .on : .off

        meetCheck.state = s.workflow.autoQuietMeetings ? .on : .off
        presentCheck.state = s.workflow.autoQuietPresentations ? .on : .off
        gameCheck.state = s.workflow.autoQuietGaming ? .on : .off
        quietHoursCheck.state = s.workflow.quietHoursEnabled ? .on : .off
        quietStartPop.selectItem(at: max(0, min(23, s.workflow.quietStartHour)))
        quietEndPop.selectItem(at: max(0, min(23, s.workflow.quietEndHour)))
        quietStartPop.isEnabled = s.workflow.quietHoursEnabled
        quietEndPop.isEnabled = s.workflow.quietHoursEnabled
        actionPop.selectItem(at: s.workflow.quietAction == .hidden ? 1 : 0)
        frontAppLabel.stringValue = s.frontmostBundleID.map {
            L10n.tr("Frontmost: \($0)", "当前前台：\($0)", "目前前景：\($0)")
        } ?? L10n.tr("No frontmost app detected", "未检测到前台应用", "未偵測到前景應用")

        rulesPop.removeAllItems()
        let sortedRules = s.workflow.appRules.keys.sorted()
        if sortedRules.isEmpty {
            rulesPop.addItem(withTitle: L10n.tr("No custom app rules", "暂无自定义应用规则", "暫無自訂應用規則"))
            rulesPop.isEnabled = false
            removeRuleBtn.isEnabled = false
        } else {
            for bid in sortedRules {
                let mode = s.workflow.appRules[bid]?.displayName ?? ""
                rulesPop.addItem(withTitle: "\(bid) (\(mode))")
                rulesPop.lastItem?.representedObject = bid
            }
            rulesPop.isEnabled = true
            removeRuleBtn.isEnabled = true
        }

        petCallsCheck.state = s.petCallsEnabled ? .on : .off
        soundCheck.state = s.soundEnabled ? .on : .off
        volumeSlider.doubleValue = s.soundVolume
        volumeSlider.isEnabled = s.soundEnabled || s.petCallsEnabled
    }

    private func buildUI() {
        guard let content = window?.contentView else { return }
        tabs.frame = NSRect(x: 16, y: 16, width: 438, height: 328)
        tabs.autoresizingMask = [.width, .height]
        content.addSubview(tabs)

        tabs.addTabViewItem(makeTab(label: L10n.tr("General", "通用", "一般"), view: makeGeneralView()))
        tabs.addTabViewItem(makeTab(label: L10n.tr("Focus", "专注", "專注"), view: makeWorkflowView()))
        tabs.addTabViewItem(makeTab(label: L10n.tr("Audio", "声音", "聲音"), view: makeAudioView()))
        tabs.addTabViewItem(makeTab(label: L10n.tr("Data", "存档", "存檔"), view: makeDataView()))
    }

    private func makeTab(label: String, view: NSView) -> NSTabViewItem {
        let item = NSTabViewItem(identifier: label)
        item.label = label
        item.view = view
        return item
    }

    private func makeGeneralView() -> NSView {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 410, height: 270))

        let langLbl = NSTextField(labelWithString: L10n.tr("Language:", "语言：", "語言："))
        langLbl.frame = NSRect(x: 20, y: 222, width: 110, height: 22)
        langPop.frame = NSRect(x: 135, y: 218, width: 190, height: 26)
        langPop.target = self
        langPop.action = #selector(langChanged)

        let sizeLbl = NSTextField(labelWithString: L10n.tr("Pet Size:", "宠物大小：", "寵物大小："))
        sizeLbl.frame = NSRect(x: 20, y: 180, width: 110, height: 22)
        let minusBtn = NSButton(title: "−", target: self, action: #selector(scaleDown))
        minusBtn.toolTip = L10n.tr("Decrease Pet Size", "缩小宠物", "縮小寵物")
        minusBtn.setAccessibilityLabel(minusBtn.toolTip)
        minusBtn.frame = NSRect(x: 135, y: 176, width: 36, height: 26)
        sizeLabel.frame = NSRect(x: 178, y: 180, width: 54, height: 22)
        sizeLabel.alignment = .center
        let plusBtn = NSButton(title: "+", target: self, action: #selector(scaleUp))
        plusBtn.toolTip = L10n.tr("Increase Pet Size", "放大宠物", "放大寵物")
        plusBtn.setAccessibilityLabel(plusBtn.toolTip)
        plusBtn.frame = NSRect(x: 236, y: 176, width: 36, height: 26)

        loginCheck.title = L10n.tr("Launch CatNest at Login", "开机自动启动 CatNest", "開機自動啟動 CatNest")
        loginCheck.frame = NSRect(x: 20, y: 134, width: 360, height: 22)
        loginCheck.target = self
        loginCheck.action = #selector(loginToggled)

        fullscreenCheck.title = L10n.tr("Hide in Fullscreen Apps", "全屏应用时自动隐藏", "全螢幕應用時自動隱藏")
        fullscreenCheck.frame = NSRect(x: 20, y: 102, width: 360, height: 22)
        fullscreenCheck.target = self
        fullscreenCheck.action = #selector(fullscreenToggled)

        statsCheck.title = L10n.tr("Send Anonymous Install Count (Once a Day)", "发送匿名安装统计（每天一次）", "傳送匿名安裝統計（每天一次）")
        statsCheck.toolTip = L10n.tr(
            "Sends only a random ID, the CatNest version and \"mac\". No names, no save data. Helps us know how many people use CatNest.",
            "只发送一个随机 ID、CatNest 版本号和 \"mac\"，不含名字和存档内容。用来知道有多少人在用 CatNest。",
            "只傳送一個隨機 ID、CatNest 版本號和 \"mac\"，不含名字和存檔內容。用來知道有多少人在用 CatNest。")
        statsCheck.frame = NSRect(x: 20, y: 70, width: 360, height: 22)
        statsCheck.target = self
        statsCheck.action = #selector(statsToggled)

        [langLbl, langPop, sizeLbl, minusBtn, sizeLabel, plusBtn, loginCheck, fullscreenCheck, statsCheck].forEach {
            v.addSubview($0)
        }
        return v
    }

    private func makeWorkflowView() -> NSView {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 410, height: 270))

        meetCheck.title = L10n.tr("Quiet during meetings & screen recording", "开会 / 录屏时自动安静", "開會 / 錄影時自動安靜")
        meetCheck.frame = NSRect(x: 20, y: 230, width: 370, height: 22)
        meetCheck.target = self
        meetCheck.action = #selector(workflowChanged)

        presentCheck.title = L10n.tr("Quiet during Keynote / PowerPoint fullscreen", "全屏演示幻灯片时自动安静", "全螢幕簡報時自動安靜")
        presentCheck.frame = NSRect(x: 20, y: 202, width: 370, height: 22)
        presentCheck.target = self
        presentCheck.action = #selector(workflowChanged)

        gameCheck.title = L10n.tr("Quiet during fullscreen games or apps", "全屏游戏或全屏窗口时自动安静", "全螢幕遊戲或視窗時自動安靜")
        gameCheck.frame = NSRect(x: 20, y: 174, width: 370, height: 22)
        gameCheck.target = self
        gameCheck.action = #selector(workflowChanged)

        quietHoursCheck.title = L10n.tr("Quiet Hours:", "夜间免打扰：", "夜間免打擾：")
        quietHoursCheck.frame = NSRect(x: 20, y: 142, width: 118, height: 22)
        quietHoursCheck.target = self
        quietHoursCheck.action = #selector(workflowChanged)

        let hours = (0..<24).map { String(format: "%02d:00", $0) }
        quietStartPop.addItems(withTitles: hours)
        quietStartPop.frame = NSRect(x: 142, y: 138, width: 82, height: 26)
        quietStartPop.target = self
        quietStartPop.action = #selector(workflowChanged)

        let toLbl = NSTextField(labelWithString: "–")
        toLbl.frame = NSRect(x: 228, y: 142, width: 14, height: 22)
        toLbl.alignment = .center

        quietEndPop.addItems(withTitles: hours)
        quietEndPop.frame = NSRect(x: 244, y: 138, width: 82, height: 26)
        quietEndPop.target = self
        quietEndPop.action = #selector(workflowChanged)

        let actLbl = NSTextField(labelWithString: L10n.tr("Quiet Action:", "安静方式：", "安靜方式："))
        actLbl.frame = NSRect(x: 20, y: 104, width: 110, height: 22)
        actionPop.frame = NSRect(x: 135, y: 100, width: 200, height: 26)
        actionPop.addItems(withTitles: [
            L10n.tr("Calm Corner (Loaf & Sleep)", "安静角落（趴着睡觉）", "安靜角落（趴著睡覺）"),
            L10n.tr("Auto-Hide Pets", "自动隐藏宠物", "自動隱藏寵物")
        ])
        actionPop.target = self
        actionPop.action = #selector(workflowChanged)

        frontAppLabel.frame = NSRect(x: 20, y: 66, width: 242, height: 20)
        frontAppLabel.font = NSFont.systemFont(ofSize: 11)
        frontAppLabel.textColor = .secondaryLabelColor
        frontAppLabel.lineBreakMode = .byTruncatingMiddle
        let ruleBtn = NSButton(title: L10n.tr("Calm For App", "为此应用安静", "為此應用安靜"), target: self, action: #selector(addFrontRule))
        ruleBtn.frame = NSRect(x: 268, y: 60, width: 128, height: 26)

        rulesPop.frame = NSRect(x: 20, y: 22, width: 242, height: 26)
        removeRuleBtn.title = L10n.tr("Remove Rule", "移除规则", "移除規則")
        removeRuleBtn.target = self
        removeRuleBtn.action = #selector(removeSelectedRule)
        removeRuleBtn.frame = NSRect(x: 268, y: 22, width: 128, height: 26)

        [meetCheck, presentCheck, gameCheck, quietHoursCheck, quietStartPop, toLbl, quietEndPop,
         actLbl, actionPop, frontAppLabel, ruleBtn, rulesPop, removeRuleBtn].forEach {
            v.addSubview($0)
        }
        return v
    }

    private func makeAudioView() -> NSView {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 410, height: 270))

        petCallsCheck.title = L10n.tr("Enable Pet Calls (Meows, Barks & Chirps)", "开启宠物叫声（提醒饿了、渴了、想玩）", "開啟寵物叫聲（提醒餓了、渴了、想玩）")
        petCallsCheck.frame = NSRect(x: 20, y: 214, width: 375, height: 22)
        petCallsCheck.target = self
        petCallsCheck.action = #selector(petCallsToggled)

        soundCheck.title = L10n.tr("Enable Soft Synthesized Sound Cues", "开启轻柔合成提示音", "開啟輕柔合成提示音")
        soundCheck.frame = NSRect(x: 20, y: 180, width: 375, height: 22)
        soundCheck.target = self
        soundCheck.action = #selector(soundToggled)

        let volLbl = NSTextField(labelWithString: L10n.tr("Volume:", "音量：", "音量："))
        volLbl.frame = NSRect(x: 20, y: 138, width: 80, height: 22)
        volumeSlider.frame = NSRect(x: 105, y: 138, width: 230, height: 22)
        volumeSlider.target = self
        volumeSlider.action = #selector(volumeChanged)

        let testBtn = NSButton(title: L10n.tr("Test Chime", "试听提示音", "試聽提示音"), target: self, action: #selector(testSoundClicked))
        testBtn.frame = NSRect(x: 20, y: 94, width: 130, height: 28)

        [petCallsCheck, soundCheck, volLbl, volumeSlider, testBtn].forEach { v.addSubview($0) }
        return v
    }

    private func makeDataView() -> NSView {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 410, height: 270))

        let exportBtn = NSButton(title: L10n.tr("Export JSON Backup…", "导出 JSON 备份…", "匯出 JSON 備份…"), target: self, action: #selector(exportClicked))
        exportBtn.frame = NSRect(x: 20, y: 204, width: 182, height: 28)

        let importBtn = NSButton(title: L10n.tr("Import JSON Backup…", "导入 JSON 备份…", "匯入 JSON 備份…"), target: self, action: #selector(importClicked))
        importBtn.frame = NSRect(x: 212, y: 204, width: 182, height: 28)

        let copyCodeBtn = NSButton(title: L10n.tr("Copy Portable Save Code", "复制便携存档码", "複製便攜存檔碼"), target: self, action: #selector(copyCodeClicked))
        copyCodeBtn.frame = NSRect(x: 20, y: 156, width: 182, height: 28)

        let importCodeBtn = NSButton(title: L10n.tr("Import Save Code…", "导入存档码…", "匯入存檔碼…"), target: self, action: #selector(importCodeClicked))
        importCodeBtn.frame = NSRect(x: 212, y: 156, width: 182, height: 28)

        let note = NSTextField(wrappingLabelWithString: L10n.tr(
            "All data stays locally in ~/Library/Application Support/CatNest/. Portable save codes include a SHA-256 integrity checksum.",
            "所有数据均保存在本地 ~/Library/Application Support/CatNest/，便携存档码附带 SHA-256 校验。",
            "所有資料均保存在本地 ~/Library/Application Support/CatNest/，便攜存檔碼附帶 SHA-256 校驗。"
        ))
        note.frame = NSRect(x: 20, y: 74, width: 374, height: 54)
        note.font = NSFont.systemFont(ofSize: 11)
        note.textColor = .secondaryLabelColor

        [exportBtn, importBtn, copyCodeBtn, importCodeBtn, note].forEach { v.addSubview($0) }
        return v
    }

    @objc private func langChanged() {
        guard let raw = langPop.selectedItem?.representedObject as? String, let lang = AppLanguage(rawValue: raw) else { return }
        onChangeLanguage?(lang)
        reload()
    }

    @objc private func scaleDown() { onScaleStep?(-1) }
    @objc private func scaleUp() { onScaleStep?(1) }
    @objc private func loginToggled() { onToggleLaunchAtLogin?(loginCheck.state == .on) }
    @objc private func fullscreenToggled() { onToggleFullscreen?(fullscreenCheck.state == .on) }
    @objc private func statsToggled() { UsageStats.enabled = statsCheck.state == .on }

    @objc private func workflowChanged() {
        var wf = stateProvider?().workflow ?? WorkflowConfig()
        wf.autoQuietMeetings = meetCheck.state == .on
        wf.autoQuietPresentations = presentCheck.state == .on
        wf.autoQuietGaming = gameCheck.state == .on
        wf.quietHoursEnabled = quietHoursCheck.state == .on
        wf.quietStartHour = max(0, min(23, quietStartPop.indexOfSelectedItem))
        wf.quietEndHour = max(0, min(23, quietEndPop.indexOfSelectedItem))
        wf.quietAction = actionPop.indexOfSelectedItem == 1 ? .hidden : .calm
        quietStartPop.isEnabled = wf.quietHoursEnabled
        quietEndPop.isEnabled = wf.quietHoursEnabled
        onUpdateWorkflow?(wf)
    }

    @objc private func addFrontRule() {
        guard let s = stateProvider?(), let bid = s.frontmostBundleID else { return }
        var wf = s.workflow
        wf.appRules[bid] = .calm
        onUpdateWorkflow?(wf)
        reload()
    }

    @objc private func removeSelectedRule() {
        guard let s = stateProvider?(),
              let bid = rulesPop.selectedItem?.representedObject as? String else { return }
        var wf = s.workflow
        wf.appRules.removeValue(forKey: bid)
        onUpdateWorkflow?(wf)
        reload()
    }

    @objc private func petCallsToggled() {
        let on = petCallsCheck.state == .on
        volumeSlider.isEnabled = on || soundCheck.state == .on
        onTogglePetCalls?(on)
    }

    @objc private func soundToggled() {
        let on = soundCheck.state == .on
        volumeSlider.isEnabled = on || petCallsCheck.state == .on
        onToggleSound?(on)
    }

    @objc private func volumeChanged() { onChangeVolume?(volumeSlider.doubleValue) }
    @objc private func testSoundClicked() { onTestSound?() }

    @objc private func exportClicked() {
        guard let data = onExportJSON?() else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "catnest-backup.json"
        if panel.runModal() == .OK, let url = panel.url {
            try? data.write(to: url, options: .atomic)
        }
    }

    @objc private func importClicked() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url, let data = try? Data(contentsOf: url) else { return }
        let ok = onImportJSON?(data) ?? false
        showImportResult(ok)
    }

    @objc private func copyCodeClicked() {
        guard let code = onCopySaveCode?() else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(code, forType: .string)
        let alert = NSAlert()
        alert.messageText = L10n.tr("Save Code Copied", "存档码已复制", "存檔碼已複製")
        alert.informativeText = L10n.tr("Paste it on another Mac to restore your household.", "可在另一台 Mac 上导入以恢复你的存档。", "可在另一台 Mac 上匯入以恢復你的存檔。")
        alert.runModal()
    }

    @objc private func importCodeClicked() {
        let alert = NSAlert()
        alert.messageText = L10n.tr("Import Portable Save Code", "导入便携存档码", "匯入便攜存檔碼")
        alert.informativeText = L10n.tr("Paste a CN1:... save code below.", "请在下方粘贴 CN1:... 存档码。", "請在下方貼上 CN1:... 存檔碼。")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 24))
        alert.accessoryView = field
        alert.addButton(withTitle: L10n.tr("Import", "导入", "匯入"))
        alert.addButton(withTitle: L10n.tr("Cancel", "取消", "取消"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let ok = onImportSaveCode?(field.stringValue) ?? false
        showImportResult(ok)
    }

    private func showImportResult(_ ok: Bool) {
        let alert = NSAlert()
        if ok {
            alert.messageText = L10n.tr("Save Imported", "存档导入成功", "存檔匯入成功")
            alert.informativeText = L10n.tr(
                "Restart CatNest now to load the imported household. Your imported save is protected from being overwritten.",
                "立即重启 CatNest 即可加载导入的完整存档（已锁定当前存档防止被覆盖）。",
                "立即重啟 CatNest 即可載入匯入的完整存檔（已鎖定目前存檔防止被覆蓋）。"
            )
            alert.addButton(withTitle: L10n.tr("Restart Now", "立即重启", "立即重啟"))
            alert.addButton(withTitle: L10n.tr("Later", "稍后", "稍後"))
            if alert.runModal() == .alertFirstButtonReturn {
                onRelaunch?()
            }
        } else {
            alert.messageText = L10n.tr("Import Failed", "导入失败", "匯入失敗")
            alert.informativeText = L10n.tr("The file or save code was invalid or corrupted.", "文件或存档码无效或已损坏。", "檔案或存檔碼無效或已損壞。")
            alert.runModal()
        }
    }
}
#endif
