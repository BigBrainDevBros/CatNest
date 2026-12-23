import Foundation
#if canImport(AppKit) && !WINSHIM
import AppKit
#endif

/// 学习模式的开关和计时状态（AppDelegate 里存一份）
struct StudyState {
    var on = false
    var timer = StudyTimer()
}

/// 学习模式：菜单里打开 → 右上角挂下来一块木牌时钟 → 摇一摇开始，学 25 分钟、休息 5 分钟，一直循环。
/// 学习的时候宠物安静陪着你（安静模式），学完一轮大家庆祝一下，还奖励小鱼干。
extension AppDelegate {
    /// 正在学习（没暂停）：宠物要安静，流浪猫也先别来
    var isStudying: Bool { study.on && study.timer.isStudying }

    func toggleStudyMode() {
        if study.on { stopStudyMode() } else { startStudyMode() }
    }

    func startStudyMode() {
        guard !study.on else { return }
        if save.userHidden { setUserHidden(false) }       // 宠物藏着的话先放出来，木牌要跟着显示
        study = StudyState(on: true)
        if options.debugStudy {
            study.timer.studyLength = 40
            study.timer.restLength = 20
        }
        let clock = StudyClock(room: room)
        clock.faceProvider = { [unowned self] in
            self.study.timer.face(at: Date(), blink: false)
        }
        clock.onShaken = { [unowned self] in self.beginStudying() }
        clock.onRightClick = { [unowned self] in self.toggleStudyPause() }
        clock.onGone = { [unowned self] in
            if !self.study.on { self.room.studyClock = nil }
        }
        room.studyClock?.leave()
        room.studyClock = clock
        room.requestFrame()
        Log.debug("学习模式：挂好木牌，等你摇一摇")
        statusBar.refresh()
    }

    func stopStudyMode() {
        guard study.on else { return }
        study.on = false
        room.studyClock?.leave()
        Log.debug("学习模式：收起木牌")
        evaluateWorkflow(hasFullscreen: !Desk.fullscreenFrames.isEmpty)
        statusBar.refresh()
    }

    /// 摇了木牌：开始学习
    func beginStudying() {
        guard study.on, study.timer.phase == .ready else { return }
        study.timer.start(at: Date())
        Log.debug("学习模式：开始 25 分钟学习")
        evaluateWorkflow(hasFullscreen: !Desk.fullscreenFrames.isEmpty)
        statusBar.refresh()
    }

    func toggleStudyPause() {
        guard study.on, study.timer.phase != .ready else { return }
        let now = Date()
        if study.timer.isPaused { study.timer.resume(at: now) } else { study.timer.pause(at: now) }
        Log.debug(study.timer.isPaused ? "学习模式：暂停" : "学习模式：继续")
        evaluateWorkflow(hasFullscreen: !Desk.fullscreenFrames.isEmpty)
        statusBar.refresh()
    }

    func skipStudyPhase() {
        guard study.on else { return }
        study.timer.skip(at: Date())
        room.studyClock?.ring()
        evaluateWorkflow(hasFullscreen: !Desk.fullscreenFrames.isEmpty)
        statusBar.refresh()
    }

    /// 每 1.5 秒看一下：时间到了没有
    func studyTick() {
        guard study.on, let finished = study.timer.advance(at: Date()) else { return }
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
            Log.debug("学习模式：学完第 \(study.timer.rounds) 轮，休息 5 分钟")
            persist()
        } else {
            Log.debug("学习模式：休息结束，接着学习")
        }
        evaluateWorkflow(hasFullscreen: !Desk.fullscreenFrames.isEmpty)
        statusBar.refresh()
    }

    // MARK: - 专注整洁

    /// 开着整理模式，或者正在学习（没暂停）而且开了学习时整洁：东西归位、宠物回家；否则放回原样
    func syncNeatMode() {
        let want = save.tidyMode == true || (save.neatFocus == true && isStudying)
        guard !awaitingStarter, want != room.neatMode else { return }
        if want { room.enterNeatMode() } else { room.leaveNeatMode() }
        persist()
    }

    /// 菜单里的"整理模式"：打勾 = 开着，下次打开 App 也还开着
    func tidyModeMenuAction() -> MenuAction {
        MenuAction(title: L10n.tr("Tidy Mode", "整理模式", "整理模式"), checked: save.tidyMode == true,
                   symbol: "square.grid.3x1.below.line.grid.1x2") { [unowned self] in
            self.save.tidyMode = self.save.tidyMode == true ? nil : true
            if self.save.tidyMode == true, self.save.userHidden { self.setUserHidden(false) }
            self.syncNeatMode()
            self.statusBar.refresh()
            self.persist()
        }
    }

    func toggleNeatFocus() {
        save.neatFocus = save.neatFocus == true ? nil : true
        syncNeatMode()
        statusBar.refresh()
        persist()
    }

    private func neatFocusMenuAction() -> MenuAction {
        MenuAction(title: L10n.tr("Neat While Studying", "学习时整洁模式", "學習時整潔模式"),
                   checked: save.neatFocus == true, symbol: "sparkles") { [unowned self] in
            self.toggleNeatFocus()
        }
    }

    /// 菜单里的学习模式（开关 + 暂停 / 跳过 + 专注整洁）
    func studyMenuActions() -> [MenuAction] {
        studyTimerMenuActions() + [neatFocusMenuAction()]
    }

    private func studyTimerMenuActions() -> [MenuAction] {
        let now = Date()
        guard study.on else {
            return [MenuAction(title: L10n.tr("Study Mode (25 + 5 min)", "学习模式（25 + 5 分钟）", "學習模式（25 + 5 分鐘）"),
                               symbol: "timer") { [unowned self] in self.toggleStudyMode() }]
        }
        let t = study.timer
        let left = t.remainingLabel(at: now)
        let title: String
        switch t.phase {
        case .ready:
            title = L10n.tr("Study Mode (shake the sign to start)", "学习模式（摇一摇木牌开始）", "學習模式（搖一搖木牌開始）")
        case .study:
            title = L10n.tr("Study Mode (studying, \(left) left)", "学习模式（学习中，剩 \(left)）", "學習模式（學習中，剩 \(left)）")
        case .rest:
            title = L10n.tr("Study Mode (break, \(left) left)", "学习模式（休息中，剩 \(left)）", "學習模式（休息中，剩 \(left)）")
        }
        var list = [MenuAction(title: title, checked: true, symbol: "timer") { [unowned self] in self.toggleStudyMode() }]
        if t.phase == .ready {
            list.append(MenuAction(title: L10n.tr("Start Studying", "开始学习", "開始學習"), symbol: "play.fill") { [unowned self] in
                self.beginStudying()
            })
        } else {
            list.append(MenuAction(title: t.isPaused ? L10n.tr("Resume", "继续", "繼續") : L10n.tr("Pause", "暂停", "暫停"),
                                   symbol: t.isPaused ? "play.fill" : "pause.fill") { [unowned self] in
                self.toggleStudyPause()
            })
            list.append(MenuAction(title: t.phase == .rest ? L10n.tr("Skip Break", "跳过休息", "跳過休息")
                                                           : L10n.tr("Skip to Break", "直接休息", "直接休息"),
                                   symbol: "forward.fill") { [unowned self] in
                self.skipStudyPhase()
            })
        }
        return list
    }
}
