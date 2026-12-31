import Foundation
#if canImport(AppKit) && !WINSHIM
import AppKit
#endif

/// 安静模式为什么开着。整个 App 只看这一个值（loop.calm），nil = 没在安静
enum CalmReason: Equatable {
    case byHand         // 你在菜单里打开的：一直到你关掉，重开 App 也还开着
    case timer          // 学习计时挂着（休息的 5 分钟除外）
    case automatic      // 开会、演示、全屏游戏、夜间免打扰、某个 App 的规则（设置 → 专注）

    /// 要不要整理桌面。自动安静只让宠物安静，不动你摆好的东西
    var tidies: Bool { self != .automatic }

    static func current(byHand: Bool, timer: StudyTimer?, automatic: Bool = false) -> CalmReason? {
        if let timer, timer.phase != .rest { return .timer }
        if byHand { return .byHand }
        return automatic ? .automatic : nil
    }
}

/// 安静模式：东西归位、宠物待在自己的地方、少走动、不出声；关掉以后放回原样。
/// 学习计时是它里面的一个选项：右上角挂下来一块木牌时钟，摇一摇开始，学 25 分钟、休息 5 分钟，一直循环。
/// 学完一轮大家庆祝一下，奖励小鱼干，休息时放松；你自己开着安静模式的话，休息时也保持安静。
extension AppDelegate {
    /// 你选的安静（手动或计时），不算自动的
    var chosenCalm: CalmReason? { .current(byHand: save.calmModeManual == true, timer: studyTimer) }

    /// 菜单里要不要打勾。计时在安静模式里面，所以休息时也算开着
    var isCalmModeOn: Bool { save.calmModeManual == true || studyTimer != nil }

    /// 菜单里的开关。关 = 全部关掉，计时也收起来
    func toggleCalmMode() {
        if isCalmModeOn {
            save.calmModeManual = nil
            removeStudyTimer()
        } else {
            save.calmModeManual = true
            if save.userHidden { setUserHidden(false) }     // 宠物藏着的话先放出来
        }
        calmChanged()
    }

    /// 开关或计时变了：重新算要不要安静，马上生效
    private func calmChanged() {
        evaluateWorkflow(hasFullscreen: !Desk.fullscreenFrames.isEmpty)
        statusBar.refresh()
        persist()
    }

    /// 手动或计时的安静才整理桌面，不然放回原样
    func syncNeatMode() {
        let want = loop.calm?.tidies == true
        guard !awaitingStarter, want != room.neatMode else { return }
        if want { room.enterNeatMode() } else { room.leaveNeatMode() }
        persist()
    }

    // MARK: - 学习计时

    func startStudyTimer() {
        guard studyTimer == nil else { return }
        if save.userHidden { setUserHidden(false) }         // 木牌要跟着宠物一起显示
        var timer = StudyTimer()
        if options.debugStudy {
            timer.studyLength = 40
            timer.restLength = 20
        }
        studyTimer = timer
        let clock = StudyClock(room: room)
        clock.faceProvider = { [unowned self] in self.studyTimer?.face(at: Date(), blink: false) ?? StudyFace() }
        clock.onShaken = { [unowned self] in self.beginStudying() }
        clock.onRightClick = { [unowned self] in self.toggleStudyPause() }
        clock.onGone = { [unowned self] in
            if self.studyTimer == nil { self.room.studyClock = nil }
        }
        room.studyClock?.leave()
        room.studyClock = clock
        room.requestFrame()
        Log.debug("学习计时：挂好木牌，等你摇一摇")
        calmChanged()
    }

    /// 只收起计时。之前自己开着安静模式的话，它继续开着
    func stopStudyTimer() {
        removeStudyTimer()
        calmChanged()
    }

    private func removeStudyTimer() {
        guard let last = studyTimer?.face(at: Date(), blink: false) else { return }
        studyTimer = nil
        room.studyClock?.faceProvider = { last }            // 收上去的时候还显示刚才的时间
        room.studyClock?.leave()
        Log.debug("学习计时：收起木牌")
    }

    /// 摇了木牌：开始学习
    func beginStudying() {
        guard studyTimer?.phase == .ready else { return }
        studyTimer?.start(at: Date())
        Log.debug("学习计时：开始学习")
        calmChanged()
    }

    func toggleStudyPause() {
        guard let timer = studyTimer, timer.phase != .ready else { return }
        if timer.isPaused { studyTimer?.resume(at: Date()) } else { studyTimer?.pause(at: Date()) }
        Log.debug(timer.isPaused ? "学习计时：继续" : "学习计时：暂停")
        calmChanged()
    }

    func skipStudyPhase() {
        guard studyTimer != nil else { return }
        studyTimer?.skip(at: Date())
        room.studyClock?.ring()
        calmChanged()
    }

    /// 每 1.5 秒看一下：时间到了没有
    func studyTick() {
        guard let finished = studyTimer?.advance(at: Date()) else { return }
        room.studyClock?.ring()
        if finished == .study {
            // 学完一轮：大家庆祝，奖励小鱼干
            cats.forEach { $0.celebrate() }
            addFish(StudyTimer.rewardFish)
            var habits = save.ownerHabits ?? OwnerHabits()
            habits.recordHour(Calendar.current.component(.hour, from: Date()))
            save.ownerHabits = habits
            writeDiary(L10n.tr("Studied for 25 minutes with the pets. Time for a 5-minute break!",
                               "陪着宠物学习了 25 分钟，休息 5 分钟吧！",
                               "陪著寵物學習了 25 分鐘，休息 5 分鐘吧！"))
        }
        Log.debug(finished == .study ? "学习计时：学完一轮，休息" : "学习计时：休息结束，接着学习")
        calmChanged()
    }

    // MARK: - 菜单

    /// 菜单里的"安静模式"：开关 + 学习计时
    func calmMenu() -> MenuAction {
        .group(calmMenuTitle, "moon.zzz", [
            MenuAction(title: L10n.tr("Calm Mode On", "开启安静模式", "開啟安靜模式"), checked: isCalmModeOn,
                       symbol: "moon.zzz") { [unowned self] in self.toggleCalmMode() },
            .separator,
        ] + studyMenuActions())
    }

    /// 标题上写现在怎么样：计时剩多久、开着、或者为什么自动安静
    private var calmMenuTitle: String {
        let now: String
        if let t = studyTimer, t.phase != .ready {
            let left = t.remainingLabel(at: Date())
            now = t.phase == .rest ? L10n.tr("break, \(left) left", "休息，剩 \(left)", "休息，剩 \(left)")
                                   : L10n.tr("\(left) left", "剩 \(left)", "剩 \(left)")
        } else if isCalmModeOn {
            now = L10n.tr("On", "已开启", "已開啟")
        } else if workflowContext != .normal {
            now = workflowContext.displayName
        } else {
            return L10n.tr("Calm Mode", "安静模式", "安靜模式")
        }
        return L10n.tr("Calm Mode (\(now))", "安静模式（\(now)）", "安靜模式（\(now)）")
    }

    private func studyMenuActions() -> [MenuAction] {
        guard let t = studyTimer else {
            return [MenuAction(title: L10n.tr("Study Timer (25 + 5 min)", "学习计时（25 + 5 分钟）", "學習計時（25 + 5 分鐘）"),
                               symbol: "timer") { [unowned self] in self.startStudyTimer() }]
        }
        let title = t.phase == .ready ? L10n.tr("Study Timer (shake the sign to start)", "学习计时（摇一摇木牌开始）", "學習計時（搖一搖木牌開始）")
                                      : L10n.tr("Study Timer", "学习计时", "學習計時")
        let list = [MenuAction(title: title, checked: true, symbol: "timer") { [unowned self] in self.stopStudyTimer() }]
        guard t.phase != .ready else {
            return list + [MenuAction(title: L10n.tr("Start Studying", "开始学习", "開始學習"), symbol: "play.fill") { [unowned self] in
                self.beginStudying()
            }]
        }
        return list + [
            MenuAction(title: t.isPaused ? L10n.tr("Resume", "继续", "繼續") : L10n.tr("Pause", "暂停", "暫停"),
                       symbol: t.isPaused ? "play.fill" : "pause.fill") { [unowned self] in self.toggleStudyPause() },
            MenuAction(title: t.phase == .rest ? L10n.tr("Skip Break", "跳过休息", "跳過休息") : L10n.tr("Skip to Break", "直接休息", "直接休息"),
                       symbol: "forward.fill") { [unowned self] in self.skipStudyPhase() },
        ]
    }
}
