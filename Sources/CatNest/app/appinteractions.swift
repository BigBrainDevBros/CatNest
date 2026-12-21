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

// 和所有宠物一起玩的小互动（菜单"一起玩"里的几项，加上几个不用菜单的小手势）：
// 1. 激光笔：地上出现一个小红点跟着鼠标，猫追着跑、扑，狗跑过去趴下摇尾巴
// 2. 逗猫棒：鼠标上挂一根羽毛，旁边的猫伸爪子、站起来够，狗原地蹦
// 3. 叫大家过来：所有醒着的宠物都跑到鼠标下面
// 4. 双击击掌：双击猫，它站起来跟你击掌；双击狗，它伸爪子"握手"
// 5. 摇摇鼠标叫醒：在睡着的宠物旁边左右晃鼠标，它会醒过来伸个懒腰
// 6. 凑到窗边：全屏小屋开着时，大家跑到大窗户底下看外面（见 FullscreenRoom.swift）
// 7. 拍张合照：大家排成一排，"咔嚓"一下白光，每只都冒爱心，日记里记一笔
// 8. 该睡觉啦：大家原地（小屋开着就到地毯上）躺下睡一觉
// 9. 狗在狗窝里睡觉时，猫会好奇地过去看看
// 都很温和：不会吵醒睡觉的宠物（除了你特意去摇），也没有任何惩罚。

/// 现在用鼠标玩的是哪一种
enum PlayMode: Equatable { case none, laser, wand }

/// 一起玩的状态（都挂在 AppDelegate.play 上）
struct PlayState {
    var mode = PlayMode.none
    var timer: Timer?
    var panel: PetPanel?
    var view: PixelView?
    var lastMouse = CGPoint.zero
    var lastMoveAt: CFTimeInterval = 0
    var nextThinkAt: CFTimeInterval = 0
    var cooldown: [UUID: CFTimeInterval] = [:]      // 每只宠物下一次扑 / 蹦的时间
    var chasingDogs: Set<UUID> = []                 // 正被我们叫着跑的狗
    var wandFrame = 1
    // 双击
    var lastClick: [UUID: CFTimeInterval] = [:]
    // 摇鼠标叫醒
    var wakeWatch: Timer?
    var wakeCheck: Timer?
    var shake = ShakeDetector()
    // 拍照
    var flash: PetPanel?
    var photoBusy = false
}

/// 认出"左右来回晃鼠标"：1.2 秒内掉头 4 次（每次至少走 25 点）
struct ShakeDetector {
    private var lastX: CGFloat?
    private var dir: CGFloat = 0
    private var travel: CGFloat = 0
    private var turns: [CFTimeInterval] = []

    /// 喂一个新的鼠标 x；返回 true = 刚好晃够了
    mutating func feed(x: CGFloat, now: CFTimeInterval) -> Bool {
        defer { lastX = x }
        guard let last = lastX else { return false }
        let dx = x - last
        guard abs(dx) > 0.5 else { return false }
        let d: CGFloat = dx > 0 ? 1 : -1
        if d != dir {
            if travel >= 25 { turns.append(now) }
            dir = d
            travel = 0
        }
        travel += abs(dx)
        turns.removeAll { now - $0 > 1.2 }
        if turns.count >= 4 {
            turns.removeAll()
            return true
        }
        return false
    }

    mutating func reset() {
        lastX = nil
        dir = 0
        travel = 0
        turns.removeAll()
    }
}

extension AppDelegate {
    func setupInteractions() {
        setupFullscreenRoom()
        restorePlayground()
        // 狗在狗窝里睡觉：猫会好奇地过去看看
        room.attractionSources.append { [weak self] in
            guard let self, let house = self.room.dogHouse, house.placed,
                  house.occupants.contains(where: { $0.act == .inHouse }) else { return [] }
            return [Attraction(id: "dogHouse", x: house.pos.x, kind: .watch, weight: 4)]
        }
        // 有宠物睡着时才去看鼠标（3 秒看一次有没有睡着的，很便宜）
        play.wakeCheck = makeTimer(3, tolerance: 1) { [weak self] in self?.updateWakeWatch() }
    }

    /// 有没有能一起玩的宠物（猫或狗）
    private var hasPlayablePets: Bool {
        cats.contains { !$0.isLeaving } || dogs.contains { !$0.isOut }
    }

    /// "一起玩"子菜单
    func playMenuActions() -> [MenuAction] {
        guard !awaitingStarter, hasPlayablePets else { return [] }
        var list = [
            MenuAction(title: L10n.tr("Laser Pointer", "激光笔", "雷射筆"), checked: play.mode == .laser, symbol: "smallcircle.filled.circle") { [unowned self] in
                self.togglePlayMode(.laser)
            },
            MenuAction(title: L10n.tr("Feather Wand", "逗猫棒", "逗貓棒"), checked: play.mode == .wand, symbol: "wand.and.stars") { [unowned self] in
                self.togglePlayMode(.wand)
            },
            MenuAction(title: L10n.tr("Call Everyone Over", "叫大家过来", "叫大家過來"), symbol: "megaphone") { [unowned self] in
                self.callEveryone()
            },
            MenuAction(title: L10n.tr("Group Photo (Say Cheese!)", "拍张合照", "拍張合照"), enabled: !play.photoBusy, symbol: "camera") { [unowned self] in
                self.takeGroupPhoto()
            },
            MenuAction(title: L10n.tr("Bedtime", "该睡觉啦", "該睡覺囉"), symbol: "moon.zzz") { [unowned self] in
                self.bedtime()
            },
        ]
        if isRoomOpen {
            list.insert(MenuAction(title: L10n.tr("Look Out the Window", "到窗边看看", "到窗邊看看"), symbol: "sun.haze") { [unowned self] in
                self.gatherAtRoomWindow()
            }, at: 2)
        }
        // 两个不用菜单的小手势：灰色的小提示
        list.append(MenuAction(title: L10n.tr("Tip: double-click a pet for a high five", "小提示：双击宠物，和它击掌",
                                              "小提示：雙擊寵物，和牠擊掌"), enabled: false) {})
        list.append(MenuAction(title: L10n.tr("Tip: wiggle the mouse by a sleeping pet to wake it", "小提示：在睡着的宠物旁边晃晃鼠标，叫醒它",
                                              "小提示：在睡著的寵物旁邊晃晃滑鼠，叫醒牠"), enabled: false) {})
        return list
    }

    /// 菜单里的开关
    func topMenuActions() -> [MenuAction] {
        [starterMenuAction(), awaitingStarter ? nil : roomMenuAction(), awaitingStarter ? nil : playgroundMenuAction(),
         awaitingStarter ? nil : tidyMenuAction()].compactMap { $0 }
            + (awaitingStarter ? [] : studyMenuActions())
    }

    /// 一键整理：爬架、狗窝、鱼缸、玩具沿地面均匀排开
    private func tidyMenuAction() -> MenuAction {
        MenuAction(title: L10n.tr("Tidy Up", "一键整理", "一鍵整理"), symbol: "square.grid.3x1.below.line.grid.1x2") { [unowned self] in
            let fit = self.room.tidyUp()
            self.persist()
            if !fit {
                self.notify(title: L10n.tr("Not enough room", "地方有点挤", "地方有點擠"),
                            message: L10n.tr("Everything didn't fit along the ground, so the loose toys went back into the cabinet.",
                                             "地面放不下所有东西，散落的玩具先收回柜子里了。",
                                             "地面放不下所有東西，散落的玩具先收回櫃子裡了。"))
            }
        }
    }

    /// 要玩之前：宠物藏着的话先放出来
    private func showPetsForPlay() {
        if save.userHidden { setUserHidden(false) }
    }

    // MARK: - 1 + 2. 激光笔、逗猫棒

    func togglePlayMode(_ mode: PlayMode) {
        let next: PlayMode = play.mode == mode ? .none : mode
        stopPlayMode()
        guard next != .none else { return }
        showPetsForPlay()
        play.mode = next
        let now = CACurrentMediaTime()
        play.lastMouse = NSEvent.mouseLocation
        play.lastMoveAt = now
        let size = playToySize(next)
        let panel = PetPanel(size: size, level: next == .laser ? PetPanel.Layer.toys : PetPanel.Layer.held)
        let view = PixelView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = view
        play.panel = panel
        play.view = view
        updatePlayToy(now)
        panel.orderFrontRegardless()
        writeDiary(next == .laser ? L10n.tr("Played with the laser pointer together.", "一起玩了激光笔。", "一起玩了雷射筆。")
                                  : L10n.tr("Played with the feather wand together.", "一起玩了逗猫棒。", "一起玩了逗貓棒。"),
                   key: "play-\(next)", every: 600)
        // 只有玩的时候才 30 帧地看鼠标；关掉就停
        play.timer = makeTimer(1.0 / 30) { [weak self] in self?.playTick() }
        statusBar.refresh()
    }

    func stopPlayMode() {
        guard play.mode != .none else { return }
        play.timer?.invalidate()
        play.timer = nil
        play.panel?.orderOut(nil)
        play.panel = nil
        play.view = nil
        play.mode = .none
        play.chasingDogs.removeAll()
        play.cooldown.removeAll()
        statusBar.refresh()
    }

    private func playToySize(_ mode: PlayMode) -> NSSize {
        let ps = CatCanvas.pixelSize
        if mode == .laser {
            let img = room.art.particle(.laserDot)
            return NSSize(width: CGFloat(img.width) * ps, height: CGFloat(img.height) * ps)
        }
        let img = room.art.cropped(ToyKey(kind: .wand, frame: 1, variant: .held)).image
        return NSSize(width: CGFloat(img.width + 4) * ps, height: CGFloat(img.height) * ps)
    }

    /// 地面：宠物脚踩的那条线（和猫用的是同一套，见 Terrain.swift）
    private func playGround() -> (y: CGFloat, range: ClosedRange<CGFloat>)? {
        guard let screen = roomScreen() else { return nil }
        let t = Terrain.of(screen)
        return (t.groundY, (t.minX + 20)...(t.maxX - 20))
    }

    /// 红点 / 羽毛挪到鼠标那里
    private func updatePlayToy(_ now: CFTimeInterval) {
        guard let panel = play.panel, let view = play.view, let g = playGround() else { return }
        let m = NSEvent.mouseLocation
        let ps = CatCanvas.pixelSize
        if play.mode == .laser {
            let img = room.art.particle(.laserDot)
            if view.items.isEmpty { view.items = [DrawItem(image: img, x: 0, y: 0)] }
            let x = clamp(m.x, g.range.lowerBound, g.range.upperBound)
            panel.setFrameOrigin(NSPoint(x: (x - CGFloat(img.width) * ps / 2).rounded(), y: g.y.rounded()))
        } else {
            // 羽毛跟着手晃：往右拉，羽毛落在左边；往左拉，落在右边
            let dx = m.x - play.lastMouse.x
            let frame = dx > 3 ? 0 : (dx < -3 ? 2 : 1)
            let crop = room.art.cropped(ToyKey(kind: .wand, frame: frame, variant: .held))
            if frame != play.wandFrame || view.items.isEmpty {
                play.wandFrame = frame
                view.items = [DrawItem(image: crop.image, x: 2, y: 0)]
                view.needsDisplay = true
            }
            // 棒子顶端在鼠标稍微右下一点
            let stickX = CGFloat(13 - crop.box.minX + 2) * ps
            panel.setFrameOrigin(NSPoint(x: (m.x - stickX + 10).rounded(), y: (m.y - panel.frame.height - 6).rounded()))
        }
    }

    private func playTick() {
        guard play.mode != .none else { return }
        let now = CACurrentMediaTime()
        let m = NSEvent.mouseLocation
        updatePlayToy(now)
        if hypot(m.x - play.lastMouse.x, m.y - play.lastMouse.y) > 1.5 { play.lastMoveAt = now }
        play.lastMouse = m
        // 一分钟没动鼠标：收起来，不一直开着
        if now - play.lastMoveAt > 60 || save.userHidden || awaitingStarter {
            stopPlayMode()
            return
        }
        guard now >= play.nextThinkAt, let g = playGround() else { return }
        play.nextThinkAt = now + 0.3
        let x = clamp(m.x, g.range.lowerBound, g.range.upperBound)
        let still = now - play.lastMoveAt > 0.6
        let height = m.y - g.y
        for cat in cats { reactToPlay(cat, x: x, height: height, still: still, now) }
        for dog in dogs { reactToPlay(dog, x: x, height: height, still: still, now) }
    }

    /// 能不能来玩：在地上、醒着、没被拎着、没在吃
    private func canPlay(_ cat: CatController) -> Bool {
        guard cat.isShowing, !cat.inCondo, !cat.isLeaving, case .ground = cat.surface,
              cat.usingStation == nil else { return false }
        switch cat.activity {
        case .sitting, .licking, .loafing, .walking, .acting: return true
        default: return false
        }
    }

    private func reactToPlay(_ cat: CatController, x: CGFloat, height: CGFloat, still: Bool, _ now: CFTimeInterval) {
        guard canPlay(cat), now >= play.cooldown[cat.id, default: 0] else { return }
        let laser = play.mode == .laser
        let dx = x - cat.pos.x
        // 逗猫棒只逗旁边的猫；激光笔谁都想追
        if !laser && abs(dx) > 320 { return }
        let reach: CGFloat = laser ? 40 : 55
        if abs(dx) > reach {
            if case .walking(let t) = cat.activity, abs(t - x) < reach { return }      // 已经在往那边跑了
            cat.dropPlans()
            cat.cleanupPlay()
            cat.walk(to: x - (dx > 0 ? 1 : -1) * (laser ? 18 : 30), now)
            if laser { cat.zoomiesLeft = 1 }                                          // 追红点：跑得快
            cat.requestFrame()
            return
        }
        guard cat.activity == .sitting || cat.activity == .loafing || cat.activity == .licking else { return }
        cat.facingLeft = dx < 0
        if laser {
            guard still else { return }
            cat.startAct(.wiggle, now)                  // 撅屁股扭两下，扑！
            play.cooldown[cat.id] = now + 2.6
        } else {
            let act: Act = height < 90 ? .pawBat : (height < 230 ? .beg : .headTilt)
            cat.startAct(act, now)
            play.cooldown[cat.id] = now + 1.8
        }
        cat.needs.cheer(0.02)
        cat.requestFrame()
    }

    private func reactToPlay(_ dog: Dog, x: CGFloat, height: CGFloat, still: Bool, _ now: CFTimeInterval) {
        guard dog.placed, !dog.isOut, !dog.isPressing, now >= play.cooldown[dog.id, default: 0] else { return }
        let chasing = play.chasingDogs.contains(dog.id)
        guard dog.isAvailableForSocial || (chasing && [.run, .walk, .playBow, .hop, .wagSit].contains(dog.act)) else { return }
        let laser = play.mode == .laser
        let dx = x - dog.pos.x
        if !laser && abs(dx) > 340 { return }
        if abs(dx) > 60 {
            if let t = dog.targetX, abs(t - x) < 50 { return }
            dog.walkToSocial(x: x - (dx > 0 ? 1 : -1) * 34, then: laser ? .playBow : .wagSit, faceLeft: dx < 0,
                             duration: 1.8, now: now, run: laser || abs(dx) > 200)
            play.chasingDogs.insert(dog.id)
            return
        }
        guard still || !laser, dog.act != .run, dog.act != .walk else { return }
        dog.performSocial(laser ? .playBow : .hop, faceLeft: dx < 0, duration: laser ? 1.6 : 0.9, now: now, sparkles: 1)
        play.chasingDogs.insert(dog.id)
        play.cooldown[dog.id] = now + (laser ? 2.4 : 1.6)
    }

    // MARK: - 3. 叫大家过来

    func callEveryone() {
        showPetsForPlay()
        guard let g = playGround() else { return }
        let x = clamp(NSEvent.mouseLocation.x, g.range.lowerBound + 40, g.range.upperBound - 40)
        gatherPets(at: x, spacing: 64, then: .sit, includeBusy: true)
        for cat in cats where cat.isShowing && !cat.isLeaving { cat.spawnHearts(1) }
        writeDiary(L10n.tr("Called everyone over. They all came!", "叫了一声，大家都跑过来了！", "叫了一聲，大家都跑過來了！"),
                   key: "callAll", every: 600)
    }

    // MARK: - 4. 双击击掌

    /// 猫被点了一下（CatController 摸完以后调用）：0.45 秒内又点一下 = 击掌
    func catClicked(_ cat: CatController) {
        let now = CACurrentMediaTime()
        if now - play.lastClick[cat.id, default: -10] < 0.45 {
            play.lastClick[cat.id] = nil
            highFive(cat, now)
        } else {
            play.lastClick[cat.id] = now
        }
    }

    /// 狗被点了一下：0.45 秒内又点一下 = 握手。返回 true = 这一下算击掌了
    func dogClicked(_ dog: Dog) -> Bool {
        let now = CACurrentMediaTime()
        if now - play.lastClick[dog.id, default: -10] < 0.45 {
            play.lastClick[dog.id] = nil
            guard dog.placed, !dog.isOut, dog.act != .inHouse, dog.act != .dragged, dog.act != .falling else { return true }
            dog.performSocial(.trickPaw, faceLeft: NSEvent.mouseLocation.x < dog.pos.x, duration: 1.5, now: now, hearts: 1, sparkles: 3)
            writeDiary(L10n.tr("\(dog.name) gave you a paw!", "\(dog.name) 跟你握了握手！", "\(dog.name) 跟你握了握手！"),
                       key: "highfive-\(dog.id)", every: 1800)
            return true
        }
        play.lastClick[dog.id] = now
        return false
    }

    private func highFive(_ cat: CatController, _ now: CFTimeInterval) {
        switch cat.activity {
        case .dragged, .airborne, .crouching, .eating, .treating, .sleeping: return
        default: break
        }
        cat.facingLeft = NSEvent.mouseLocation.x < cat.pos.x
        cat.actQueue = [.happyBounce]
        cat.startAct(.beg, now)                         // 站起来，举起小爪子
        cat.spawnSparkles(4)
        cat.happyUntil = max(cat.happyUntil, now + 2)
        cat.needs.cheer(0.04)
        cat.requestFrame()
        writeDiary(L10n.tr("High five with \(cat.name)!", "和\(cat.name)击了个掌！", "和\(cat.name)擊了個掌！"),
                   key: "highfive-\(cat.id)", every: 1800)
    }

    // MARK: - 5. 摇摇鼠标叫醒

    /// 有睡着的宠物：每秒看 10 次鼠标；没有就停
    private func updateWakeWatch() {
        let anyoneAsleep = cats.contains { $0.activity == .sleeping && $0.isShowing && !$0.inCondo }
            || dogs.contains { $0.act == .sleep && !$0.isOut }
        if anyoneAsleep && play.wakeWatch == nil {
            play.shake.reset()
            play.wakeWatch = makeTimer(0.1, tolerance: 0.02) { [weak self] in self?.watchForShake() }
        } else if !anyoneAsleep, let t = play.wakeWatch {
            t.invalidate()
            play.wakeWatch = nil
        }
    }

    private func watchForShake() {
        let now = CACurrentMediaTime()
        let m = NSEvent.mouseLocation
        guard play.shake.feed(x: m.x, now: now) else { return }
        // 在谁旁边晃的：离鼠标最近、睡着的那只（左右 150 点、地面往上 220 点以内）
        var best: (d: CGFloat, wake: () -> Void)?
        for cat in cats where cat.activity == .sleeping && cat.isShowing && !cat.inCondo {
            let d = abs(cat.pos.x - m.x)
            guard d < 150, m.y > cat.pos.y - 40, m.y < cat.pos.y + 220, d < (best?.d ?? .infinity) else { continue }
            best = (d, { [unowned self] in self.wakeGently(cat, now) })
        }
        for dog in dogs where dog.act == .sleep && !dog.isOut {
            let d = abs(dog.pos.x - m.x)
            guard d < 150, m.y > dog.pos.y - 40, m.y < dog.pos.y + 220, d < (best?.d ?? .infinity) else { continue }
            best = (d, { dog.performSocial(.stretch, faceLeft: m.x < dog.pos.x, duration: 1.8, now: now, hearts: 1) })
        }
        best?.wake()
    }

    /// 轻轻叫醒：坐起来，伸个懒腰，打个哈欠，冒一颗爱心
    private func wakeGently(_ cat: CatController, _ now: CFTimeInterval) {
        cat.dropPlans()
        cat.usingStation?.user = nil            // 在软垫床上睡的：从床上起来
        cat.usingStation = nil
        cat.facingLeft = NSEvent.mouseLocation.x < cat.pos.x
        cat.actQueue = [.yawn]
        cat.startAct(.stretch, now)
        cat.spawnHearts(1)
        cat.requestFrame()
        writeDiary(L10n.tr("Woke \(cat.name) up gently. Big stretch!", "轻轻叫醒了\(cat.name)，它伸了个大懒腰。",
                           "輕輕叫醒了\(cat.name)，牠伸了個大懶腰。"), key: "wake-\(cat.id)", every: 1800)
    }

    // MARK: - 7. 拍张合照

    func takeGroupPhoto() {
        guard !play.photoBusy, let g = playGround() else { return }
        showPetsForPlay()
        play.photoBusy = true
        let mid = (g.range.lowerBound + g.range.upperBound) / 2
        let x = fullscreenRoom?.windowCenterX ?? mid
        gatherPets(at: x, spacing: 70, then: .sit, includeBusy: true)
        statusBar.refresh()
        // 等大家走到位、坐好，再"咔嚓"
        after(4.0) { [weak self] in self?.snapPhoto(around: x, groundY: g.y) }
    }

    private func snapPhoto(around x: CGFloat, groundY: CGFloat) {
        let now = CACurrentMediaTime()
        // 白光：盖住宠物们那一条，0.5 秒慢慢淡掉
        let frames = cats.filter(\.isShowing).map(\.spriteFrame) + dogs.filter { !$0.isOut }.map(\.spriteFrame)
        let left = (frames.map(\.minX).min() ?? x - 150) - 60
        let right = (frames.map(\.maxX).max() ?? x + 150) + 60
        let top = max(frames.map(\.maxY).max() ?? groundY + 120, groundY + 120) + 40
        let rect = NSRect(x: left, y: groundY - 20, width: right - left, height: top - groundY + 20)
        let flash = PetPanel(size: rect.size, level: PetPanel.Layer.menu)
        flash.contentView = FlashView(frame: NSRect(origin: .zero, size: rect.size))
        flash.setFrameOrigin(rect.origin)
        flash.alphaValue = 0.9
        flash.orderFrontRegardless()
        play.flash = flash
        var step = 0
        var fade: Timer?
        fade = makeTimer(0.04) { [weak self] in
            step += 1
            flash.alphaValue = max(0, 0.9 - CGFloat(step) * 0.08)
            guard step >= 12 else { return }
            fade?.invalidate()
            flash.orderOut(nil)
            self?.play.flash = nil
        }
        // 拍完：大家都很开心
        var names: [String] = []
        for cat in cats where cat.isShowing && !cat.isLeaving {
            names.append(cat.name)
            cat.spawnHearts(2)
            if cat.activity == .sitting || cat.activity == .loafing {
                cat.actQueue = []
                cat.startAct(.happyBounce, now)
            }
            cat.requestFrame()
        }
        for dog in dogs where !dog.isOut && dog.placed {
            names.append(dog.name)
            if dog.act != .inHouse && dog.act != .sleep && dog.act != .dragged && dog.act != .falling {
                dog.performSocial(.hop, faceLeft: dog.facingLeft, duration: 1.0, now: now, hearts: 2)
            }
        }
        if !names.isEmpty {
            let list = names.joined(separator: L10n.tr(", ", "、", "、"))
            writeDiary(L10n.tr("📸 Group photo: \(list). Everyone said cheese!", "📸 拍了张合照：\(list)，都笑得很开心。",
                               "📸 拍了張合照：\(list)，都笑得很開心。"))
            persist()
        }
        play.photoBusy = false
        statusBar.refresh()
    }

    // MARK: - 8. 该睡觉啦

    func bedtime() {
        showPetsForPlay()
        stopPlayMode()
        if let r = fullscreenRoom {
            gatherPets(at: r.windowCenterX, spacing: 56, then: .sleep, includeBusy: true)   // 小屋里：睡到地毯上
        } else {
            let now = CACurrentMediaTime()
            for cat in cats where canPlay(cat) || cat.activity == .playing || cat.activity == .rolling {
                cat.dropPlans()
                cat.cleanupPlay()
                cat.actQueue = []
                cat.setActivity(.sleeping, now, duration: .random(in: 90...150))
                cat.requestFrame()
            }
            for dog in dogs where dog.placed && !dog.isOut && dog.act != .inHouse && dog.act != .dragged && dog.act != .falling {
                dog.performSocial(.sleep, faceLeft: dog.facingLeft, duration: .random(in: 90...150), now: now)
            }
        }
        writeDiary(L10n.tr("Bedtime. Everyone curled up for a nap.", "该睡觉啦，大家都蜷起来睡了一觉。", "該睡覺囉，大家都蜷起來睡了一覺。"),
                   key: "bedtime", every: 1800)
    }
}

/// 拍照时一闪的白光
final class FlashView: NSView {
    override var isOpaque: Bool { false }
    override func draw(_ dirtyRect: NSRect) {
        NSColor(rgb: 0xFFFDF5).setFill()
        bounds.fill()
    }
}

extension CatController {
    /// 头上冒几颗小星星（击掌、拍照时用）
    func spawnSparkles(_ count: Int) {
        let box = currentBox ?? GridBox(minX: 8, minY: 2, maxX: 28, maxY: 20)
        let midX = CGFloat(box.minX + box.maxX) / 2
        for i in 0..<count {
            particles.append(Particle(kind: .sparkle, x: midX + .random(in: -6...6), y: CGFloat(box.maxY) - 1,
                                      vx: .random(in: -2...2), vy: .random(in: 4...7),
                                      age: -CGFloat(i) * 0.14, life: 0.9))
        }
    }
}
