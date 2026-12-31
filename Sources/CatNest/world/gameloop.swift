#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif
#if canImport(QuartzCore)
import QuartzCore
#endif

/// 总循环：整个 App 只有这一个计时器，每一帧依次更新玩具、每只猫，然后把它们画出来。
/// （以前是猫自己带着计时器，有了多只猫之后就得把循环拿出来。）
@MainActor
final class GameLoop: NSObject {
    let room: Playroom
    private(set) var cats: [CatController] = []

    var hiddenByUser = false { didSet { refresh() } }
    var pausedForDisplaySleep = false { didSet { refresh() } }
    var pausedForFullscreen = false { didSet { refresh() } }
    var pausedForWorkflow = false { didSet { refresh() } }
    /// 全屏小屋正在进出场，或者开着但你在别的空间
    var pausedForRoom = false { didSet { if pausedForRoom != oldValue { refresh() } } }
    /// 宠物和东西现在都不显示
    var hidesEverything: Bool { hiddenByUser || pausedForFullscreen || pausedForWorkflow || pausedForRoom }
    /// 现在为什么安静（见 AppCalm.swift），nil = 没在安静
    var calm: CalmReason? { didSet { refreshTimer() } }
    var calmMode: Bool { calm != nil }
    var isRunning: Bool { started && !pausedForDisplaySleep && !hidesEverything }
    private var started = false

    /// 陪伴时钟现在的读数（秒），用来判断猫爸猫妈"休息够了没有"
    var clockNow: (@MainActor () -> Double)?
    /// 生小猫了：(妈妈, 爸爸)
    var onBirth: (@MainActor (CatController, CatController) -> Void)?
    /// 两只猫是不是近亲（由 AppDelegate 根据存档判断）。近亲不生小猫
    var areRelated: (@MainActor (CatController, CatController) -> Bool)?
    /// 这两只猫一起生过几只小猫（由 AppDelegate 根据存档数）。每一对最多 2 只
    var kittensTogether: (@MainActor (CatController, CatController) -> Int)?

    private var timer: Timer?
    private var timerFPS: Double = 0
    private var lastTick: CFTimeInterval = 0
    private var napToken: NSObjectProtocol?

    init(room: Playroom) {
        self.room = room
        super.init()
        room.loop = self
        #if canImport(AppKit) && !WINSHIM
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(powerStateChanged),
            name: Notification.Name.NSProcessInfoPowerStateDidChange,
            object: nil
        )
        #endif
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    #if canImport(AppKit) && !WINSHIM
    @objc private func powerStateChanged() {
        Task { @MainActor [weak self] in
            self?.refreshTimer()
        }
    }
    #endif

    /// 电脑开了"低电量模式"吗（Windows 上先当作没开）
    private var lowPowerMode: Bool {
        #if canImport(AppKit) && !WINSHIM
        ProcessInfo.processInfo.isLowPowerModeEnabled
        #else
        false
        #endif
    }

    func add(_ cat: CatController) {
        cats.append(cat)
        cat.loop = self
        cat.room = room
        if started {
            cat.start()
            requestFrame()
        }
    }

    /// 把一只猫从循环里拿掉
    func remove(_ cat: CatController) {
        cats.removeAll { $0 === cat }
        requestFrame()
    }

    func start() {
        started = true
        lastTick = CACurrentMediaTime()
        cats.forEach { $0.start() }
        refresh()
    }

    /// 状态变了：立刻跑一帧，并重新决定帧率
    func requestFrame() {
        if isRunning { tick() }
    }

    private func tick() {
        let now = CACurrentMediaTime()
        let dt = CGFloat(min(max(now - lastTick, 0), 0.25))   // 卡顿后别一下子瞬移
        lastTick = now
        if isRunning && !NSScreen.screens.isEmpty {
            room.step(now: now, dt: dt)                 // 先动玩具，再动猫（猫要看玩具在哪）
            cats.forEach { if !$0.isTucked { $0.step(now: now, dt: dt) } }       // 藏起来的原地休息
            room.render(now: now)
            cats.forEach { $0.render(now: now) }
        }
        refreshTimer(now)
    }

    /// 显示 / 隐藏变了：把所有窗口摆对，再决定帧率
    private func refresh() {
        guard started else { return }
        let now = CACurrentMediaTime()
        lastTick = now
        room.hidden = hidesEverything
        room.render(now: now)
        cats.forEach { $0.render(now: now) }
        refreshTimer(now)
    }

    /// 帧率取所有猫和玩具里要求最高的；隐藏时 0（完全不占 CPU）
    func refreshTimer(_ now: CFTimeInterval = CACurrentMediaTime()) {
        var fps = 0.0
        if isRunning {
            fps = max(2, room.wantsFPS)             // 至少 2 帧：状态值要一直走，睡觉时更省电
            for cat in cats where !cat.isTucked { fps = max(fps, cat.desiredFPS(now)) }
            // 安静模式不再压帧率：猫会自己变懒（多睡、少走），真在走路、被拖着的时候照样流畅。
            // 以前压到 4 帧，开着 Teams 之类就一直一卡一卡的。
            let dragging = cats.contains(where: { $0.activity == .dragged }) || room.hasActiveDrag
            if lowPowerMode && !dragging {
                fps = min(fps, 15)
            }
        }
        updateNapPrevention(active: fps >= 20)
        guard fps != timerFPS else { return }
        timer?.invalidate()
        timer = nil
        timerFPS = fps
        Log.debug(String(format: "帧率 → %.0f fps", fps))
        guard fps > 0 else { return }
        // tolerance：允许系统稍微合并唤醒，省电
        timer = makeTimer(1 / fps, tolerance: 0.1 / fps) { [unowned self] in self.tick() }
    }

    /// 动画时告诉 macOS 别让我们"App Nap"（被节流），睡觉/隐藏时就放开
    private func updateNapPrevention(active: Bool) {
        #if canImport(AppKit) && !WINSHIM
        if active, napToken == nil {
            napToken = ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep, reason: "CatNest 动画")
        } else if !active, let token = napToken {
            ProcessInfo.processInfo.endActivity(token)
            napToken = nil
        }
        #endif
    }
}
