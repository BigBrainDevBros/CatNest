// Sources/CatNest/settingspanel.swift — Settingspanel implementation.

#if canImport(AppKit) && !WINSHIM
import AppKit
import ServiceManagement
import UniformTypeIdentifiers

struct SettingsState {
    var language: AppLanguage
    var sizePercent: Int
    var launchAtLogin: Bool
    var immortalMode: Bool
    var hideInFullscreen: Bool
    var workflow: WorkflowConfig
    var frontmostBundleID: String?
    var soundEnabled: Bool
    var soundVolume: Double
}

@MainActor
final class SettingsPanelController: NSWindowController {
    var stateProvider: (@MainActor () -> SettingsState)?
    var onChangeLanguage: (@MainActor (AppLanguage) -> Void)?
    var onScaleStep: (@MainActor (Int) -> Void)?
    var onToggleLaunchAtLogin: (@MainActor (Bool) -> Void)?
    var onToggleImmortal: (@MainActor (Bool) -> Void)?
    var onToggleFullscreen: (@MainActor (Bool) -> Void)?
    var onUpdateWorkflow: (@MainActor (WorkflowConfig) -> Void)?
    var onToggleSound: (@MainActor (Bool) -> Void)?
    var onChangeVolume: (@MainActor (Double) -> Void)?
    var onTestSound: (@MainActor () -> Void)?
    var onExportJSON: (@MainActor () -> Data?)?
    var onImportJSON: (@MainActor (Data) -> Bool)?
    var onCopySaveCode: (@MainActor () -> String?)?
    var onImportSaveCode: (@MainActor (String) -> Bool)?

    private let tabs = NSTabView()
    private let langPop = NSPopUpButton()
    private let sizeLabel = NSTextField(labelWithString: "100%")
    private let loginCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let immortalCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let fullscreenCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let statsCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)

    private let meetCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let presentCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let gameCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let quietHoursCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let actionPop = NSPopUpButton()
    private let frontAppLabel = NSTextField(labelWithString: "")

    private let soundCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let volumeSlider = NSSlider(value: 0.35, minValue: 0.05, maxValue: 1.0, target: nil, action: nil)

    init() {
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 340),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        win.title = L10n.tr("CatNest Settings", "CatNest 设置", "CatNest 設定")
        win.isReleasedWhenClosed = false
        win.collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace]     // 小屋开着时也能直接打开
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
        immortalCheck.state = s.immortalMode ? .on : .off
        fullscreenCheck.state = s.hideInFullscreen ? .on : .off
        statsCheck.state = UsageStats.enabled ? .on : .off

        meetCheck.state = s.workflow.autoQuietMeetings ? .on : .off
        presentCheck.state = s.workflow.autoQuietPresentations ? .on : .off
        gameCheck.state = s.workflow.autoQuietGaming ? .on : .off
        quietHoursCheck.state = s.workflow.quietHoursEnabled ? .on : .off
        actionPop.selectItem(at: s.workflow.quietAction == .hidden ? 1 : 0)
        frontAppLabel.stringValue = s.frontmostBundleID.map {
            L10n.tr("Frontmost: \($0)", "当前前台：\($0)", "目前前景：\($0)")
        } ?? L10n.tr("No frontmost app detected", "未检测到前台应用", "未偵測到前景應用")

        soundCheck.state = s.soundEnabled ? .on : .off
        volumeSlider.doubleValue = s.soundVolume
        volumeSlider.isEnabled = s.soundEnabled
    }

    private func buildUI() {
        guard let content = window?.contentView else { return }
        tabs.frame = NSRect(x: 16, y: 16, width: 428, height: 308)
        tabs.autoresizingMask = [.width, .height]
        content.addSubview(tabs)

        tabs.addTabViewItem(makeTab(label: L10n.tr("General", "通用", "一般"), view: makeGeneralView()))
        tabs.addTabViewItem(makeTab(label: L10n.tr("Workflow", "专注", "專注"), view: makeWorkflowView()))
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
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 250))

        let langLbl = NSTextField(labelWithString: L10n.tr("Language:", "语言：", "語言："))
        langLbl.frame = NSRect(x: 20, y: 204, width: 110, height: 22)
        langPop.frame = NSRect(x: 135, y: 200, width: 180, height: 26)
        langPop.target = self
        langPop.action = #selector(langChanged)

        let sizeLbl = NSTextField(labelWithString: L10n.tr("Pet Size:", "猫咪大小：", "貓咪大小："))
        sizeLbl.frame = NSRect(x: 20, y: 164, width: 110, height: 22)
        let minusBtn = NSButton(title: "−", target: self, action: #selector(scaleDown))
        minusBtn.frame = NSRect(x: 135, y: 160, width: 36, height: 26)
        sizeLabel.frame = NSRect(x: 178, y: 164, width: 54, height: 22)
        sizeLabel.alignment = .center
        let plusBtn = NSButton(title: "+", target: self, action: #selector(scaleUp))
        plusBtn.frame = NSRect(x: 236, y: 160, width: 36, height: 26)

        loginCheck.title = L10n.tr("Launch CatNest at Login", "开机自动启动 CatNest", "開機自動啟動 CatNest")
        loginCheck.frame = NSRect(x: 20, y: 122, width: 340, height: 22)
        loginCheck.target = self
        loginCheck.action = #selector(loginToggled)

        fullscreenCheck.title = L10n.tr("Hide in Fullscreen Apps", "全屏应用时自动隐藏", "全螢幕應用時自動隱藏")
        fullscreenCheck.frame = NSRect(x: 20, y: 92, width: 340, height: 22)
        fullscreenCheck.target = self
        fullscreenCheck.action = #selector(fullscreenToggled)

        immortalCheck.title = L10n.tr("Stay Forever (Disable Planet Meow Departures)", "永久陪伴（关闭去喵星离开机制）", "永久陪伴（關閉去喵星離開機制）")
        immortalCheck.frame = NSRect(x: 20, y: 62, width: 360, height: 22)
        immortalCheck.target = self
        immortalCheck.action = #selector(immortalToggled)

        statsCheck.title = L10n.tr("Send Anonymous Install Count (Once a Day)", "发送匿名安装统计（每天一次）", "傳送匿名安裝統計（每天一次）")
        statsCheck.toolTip = L10n.tr(
            "Sends only a random ID, the CatNest version and \"mac\". No names, no save data. Helps us know how many people use CatNest.",
            "只发送一个随机 ID、CatNest 版本号和 \"mac\"，不含名字和存档内容。用来知道有多少人在用 CatNest。",
            "只傳送一個隨機 ID、CatNest 版本號和 \"mac\"，不含名字和存檔內容。用來知道有多少人在用 CatNest。")
        statsCheck.frame = NSRect(x: 20, y: 32, width: 360, height: 22)
        statsCheck.target = self
        statsCheck.action = #selector(statsToggled)

        [langLbl, langPop, sizeLbl, minusBtn, sizeLabel, plusBtn, loginCheck, fullscreenCheck, immortalCheck, statsCheck].forEach {
            v.addSubview($0)
        }
        return v
    }

    private func makeWorkflowView() -> NSView {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 250))

        meetCheck.title = L10n.tr("Quiet during meetings & screen recording", "开会 / 录屏时自动安静", "開會 / 錄影時自動安靜")
        meetCheck.frame = NSRect(x: 20, y: 204, width: 360, height: 22)
        meetCheck.target = self
        meetCheck.action = #selector(workflowChanged)

        presentCheck.title = L10n.tr("Quiet during Keynote / PowerPoint fullscreen", "全屏演示幻灯片时自动安静", "全螢幕簡報時自動安靜")
        presentCheck.frame = NSRect(x: 20, y: 174, width: 360, height: 22)
        presentCheck.target = self
        presentCheck.action = #selector(workflowChanged)

        gameCheck.title = L10n.tr("Quiet during fullscreen games or apps", "全屏游戏或全屏窗口时自动安静", "全螢幕遊戲或視窗時自動安靜")
        gameCheck.frame = NSRect(x: 20, y: 144, width: 360, height: 22)
        gameCheck.target = self
        gameCheck.action = #selector(workflowChanged)

        quietHoursCheck.title = L10n.tr("Quiet Hours (23:00 - 07:00)", "夜间免打扰（23:00 - 07:00）", "夜間免打擾（23:00 - 07:00）")
        quietHoursCheck.frame = NSRect(x: 20, y: 114, width: 360, height: 22)
        quietHoursCheck.target = self
        quietHoursCheck.action = #selector(workflowChanged)

        let actLbl = NSTextField(labelWithString: L10n.tr("Quiet Behavior:", "安静方式：", "安靜方式："))
        actLbl.frame = NSRect(x: 20, y: 76, width: 110, height: 22)
        actionPop.frame = NSRect(x: 135, y: 72, width: 180, height: 26)
        actionPop.addItems(withTitles: [
            L10n.tr("Calm Corner (Loaf & Sleep)", "安静角落（趴着睡觉）", "安靜角落（趴著睡覺）"),
            L10n.tr("Auto-Hide Cats", "自动隐藏猫咪", "自動隱藏貓咪")
        ])
        actionPop.target = self
        actionPop.action = #selector(workflowChanged)

        frontAppLabel.frame = NSRect(x: 20, y: 40, width: 250, height: 20)
        frontAppLabel.font = NSFont.systemFont(ofSize: 11)
        frontAppLabel.textColor = .secondaryLabelColor
        let ruleBtn = NSButton(title: L10n.tr("Calm For This App", "为当前应用开启安静", "為目前應用開啟安靜"), target: self, action: #selector(addFrontRule))
        ruleBtn.frame = NSRect(x: 270, y: 34, width: 130, height: 26)

        [meetCheck, presentCheck, gameCheck, quietHoursCheck, actLbl, actionPop, frontAppLabel, ruleBtn].forEach {
            v.addSubview($0)
        }
        return v
    }

    private func makeAudioView() -> NSView {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 250))

        soundCheck.title = L10n.tr("Enable Soft Synthesized Sound Cues (Off by Default)", "开启轻柔合成音效（默认关闭）", "開啟輕柔合成音效（預設關閉）")
        soundCheck.frame = NSRect(x: 20, y: 196, width: 370, height: 22)
        soundCheck.target = self
        soundCheck.action = #selector(soundToggled)

        let volLbl = NSTextField(labelWithString: L10n.tr("Volume:", "音量：", "音量："))
        volLbl.frame = NSRect(x: 20, y: 152, width: 80, height: 22)
        volumeSlider.frame = NSRect(x: 105, y: 152, width: 220, height: 22)
        volumeSlider.target = self
        volumeSlider.action = #selector(volumeChanged)

        let testBtn = NSButton(title: L10n.tr("Test Chime", "试听提示音", "試聽提示音"), target: self, action: #selector(testSoundClicked))
        testBtn.frame = NSRect(x: 20, y: 108, width: 130, height: 28)

        [soundCheck, volLbl, volumeSlider, testBtn].forEach { v.addSubview($0) }
        return v
    }

    private func makeDataView() -> NSView {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 250))

        let exportBtn = NSButton(title: L10n.tr("Export JSON Backup…", "导出 JSON 备份…", "匯出 JSON 備份…"), target: self, action: #selector(exportClicked))
        exportBtn.frame = NSRect(x: 20, y: 186, width: 180, height: 28)

        let importBtn = NSButton(title: L10n.tr("Import JSON Backup…", "导入 JSON 备份…", "匯入 JSON 備份…"), target: self, action: #selector(importClicked))
        importBtn.frame = NSRect(x: 210, y: 186, width: 180, height: 28)

        let copyCodeBtn = NSButton(title: L10n.tr("Copy Portable Save Code", "复制便携存档码", "複製便攜存檔碼"), target: self, action: #selector(copyCodeClicked))
        copyCodeBtn.frame = NSRect(x: 20, y: 138, width: 180, height: 28)

        let importCodeBtn = NSButton(title: L10n.tr("Import Save Code…", "导入存档码…", "匯入存檔碼…"), target: self, action: #selector(importCodeClicked))
        importCodeBtn.frame = NSRect(x: 210, y: 138, width: 180, height: 28)

        let note = NSTextField(wrappingLabelWithString: L10n.tr(
            "All data stays locally in ~/Library/Application Support/CatNest/. Portable save codes include a SHA-256 integrity checksum.",
            "所有数据均保存在本地 ~/Library/Application Support/CatNest/，便携存档码附带 SHA-256 校验。",
            "所有資料均保存在本地 ~/Library/Application Support/CatNest/，便攜存檔碼附帶 SHA-256 校驗。"
        ))
        note.frame = NSRect(x: 20, y: 58, width: 370, height: 54)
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
    @objc private func immortalToggled() { onToggleImmortal?(immortalCheck.state == .on) }
    @objc private func statsToggled() { UsageStats.enabled = statsCheck.state == .on }

    @objc private func workflowChanged() {
        var wf = stateProvider?().workflow ?? WorkflowConfig()
        wf.autoQuietMeetings = meetCheck.state == .on
        wf.autoQuietPresentations = presentCheck.state == .on
        wf.autoQuietGaming = gameCheck.state == .on
        wf.quietHoursEnabled = quietHoursCheck.state == .on
        wf.quietAction = actionPop.indexOfSelectedItem == 1 ? .hidden : .calm
        onUpdateWorkflow?(wf)
    }

    @objc private func addFrontRule() {
        guard let s = stateProvider?(), let bid = s.frontmostBundleID else { return }
        var wf = s.workflow
        wf.appRules[bid] = .calm
        onUpdateWorkflow?(wf)
        reload()
    }

    @objc private func soundToggled() {
        let on = soundCheck.state == .on
        volumeSlider.isEnabled = on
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
        alert.informativeText = L10n.tr("Paste it on another Mac to restore your household.", "可在另一台 Mac 上导入以恢复你的猫咪存档。", "可在另一台 Mac 上匯入以恢復你的貓咪存檔。")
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
        alert.messageText = ok
            ? L10n.tr("Save Imported", "存档导入成功", "存檔匯入成功")
            : L10n.tr("Import Failed", "导入失败", "匯入失敗")
        alert.informativeText = ok
            ? L10n.tr("Restart CatNest to load all imported household data.", "请重启 CatNest 以加载导入的完整存档。", "請重啟 CatNest 以載入匯入的完整存檔。")
            : L10n.tr("The file or save code was invalid or corrupted.", "文件或存档码无效或已损坏。", "檔案或存檔碼無效或已損壞。")
        alert.runModal()
    }
}
#endif
