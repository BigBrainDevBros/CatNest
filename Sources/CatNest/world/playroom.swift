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

/// "游戏室"：管着柜子和所有玩具。
/// 它没有自己的计时器，由猫的主循环每帧调用 step / render（这样整个 App 只有一个主循环）。
@MainActor
final class Playroom {
    weak var loop: GameLoop?
    var cats: [CatController] { loop?.cats ?? [] }
    var onThingRightClick: (@MainActor (DeskThing, CGRect) -> Void)?     // 右键物件：弹出小菜单（见 AppTuck.swift）
    var tucked: Set<String> = []                // 单独藏起来的宠物和物件（见 DeskThing.swift）
    let art = ToyArtBook()
    private(set) var toys: [Toy] = []
    private(set) var cabinet: Cabinet!
    private(set) var bowl: Station!             // 喂食碗
    private(set) var fountain: Station!         // 自动饮水机
    private(set) var treats: TreatShelf!        // 猫条架子
    private(set) var tree: CatTree!             // 猫爬架（在商店里一块一块买）
    var dogs: [Dog] = []                        // 小狗（见 Dog.swift），也在 Dock 上活动
    var dogHouse: DogHouse?                     // 狗窝（见 DogHouse.swift）；nil = 还没买
    var snakes: [Snake] = []                    // 蛇（见 Snake.swift）
    var tigers: [Tiger] = []                    // 小老虎（见 Tiger.swift）
    var critters: [Critter] = []                // 小鸟和仓鼠（见 Critter.swift）
    var aquarium: Aquarium?                     // 鱼缸（见 Aquarium.swift）；nil = 还没有
    var studyClock: StudyClock?                 // 学习计时的木牌时钟（见 StudyClock.swift）；nil = 没开
    var homes: [PetHome] = []                   // 送的小家：猫的小房子、蛇的饲养箱（见 PetHome.swift）
    var homeStates: [PetHomeKind: PetHomeState] = [:]   // 小家的存档（还没摆出来的也留着）
    var onHomeMoved: (@MainActor () -> Void)?   // 小家挪了位置：AppDelegate 存档
    var neatGap: (Double, Double)?              // 整理好以后，建筑之间的空地（见 NeatBeds.swift）
    var neatRestore: LayoutSnapshot?            // 整理之前的摆法，关掉时放回去；nil = 没在整理（见 NeatMode.swift）
    var neatMode: Bool { neatRestore != nil }
    var toysToStore: [Toy] = []                  // 点了"整理"，等着收进柜子的玩具（见 RoomLayout.swift）
    var neatToys: [(Toy, CGFloat)] = []         // 整理时在外面的玩具，和它在地面上的位置（0...1）
    var neatStored: [Toy] = []                  // 其中已经收进柜子的
    var isEnlarged = false                      // 全屏小屋开着，建筑放大了（见 RoomLayout.swift）
    var buildingScale: CGFloat = 1
    var roomRestore: LayoutSnapshot?            // 进全屏小屋之前的摆法
    var layoutDone = ""                         // 上次是按什么情况摆的，没变就不用再摆
    let playhouse = PlayhouseHost()             // 游乐屋：请宠物进去玩（见 Playhouse.swift）
    /// 谁有"猫会好奇的地方"就往这里登记一个函数（见 Attraction.swift）
    var attractionSources: [@MainActor () -> [Attraction]] = []
    var attractions: [Attraction] { attractionSources.flatMap { $0() } }
    let social = PetSocialCoordinator()         // 多宠自发社交互动引擎
    /// 你点了一个没解锁的玩具：AppDelegate 看小鱼干够不够，够就扣掉并返回 true
    var onUnlockRequest: (@MainActor (Toy) -> Bool)?
    var onRefill: (@MainActor (Station) -> Void)?
    private var lastRightX: CGFloat?
    var hidden = false
    private var lastAnchorX: CGFloat?
    private(set) var ground = Floor(y: 0, minX: 0, maxX: 0)
    private var ready = false

    /// states 是存档里的玩具记录；nil 表示第一次运行
    /// unlocked = 已经解锁的玩具；nil 表示老存档（全部解锁）。全新的存档只解锁随机三个
    init(states: [ToyState]?, food: Double, water: Double, treats savedTreats: Int? = nil, treatDay: String? = nil,
         unlocked: Set<ToyKind>? = nil, feeder: Int = 0, feederStock: Double = 0, tank: Int = 0,
         treePieces: Int = 0, treeOffset: Double? = nil) {
        cabinet = Cabinet(room: self)
        bowl = Station(kind: .food, room: self, level: food, upgrade: feeder, stock: feederStock)
        fountain = Station(kind: .water, room: self, level: water, upgrade: tank)
        tree = CatTree(room: self, pieces: treePieces, offset: treeOffset)
        treats = TreatShelf(room: self, saved: savedTreats, day: treatDay)
        let saved = states ?? []
        for kind in ToyKind.allCases {
            let s = saved.first { $0.kind == kind }
            toys.append(Toy(kind: kind, room: self, inCabinet: s?.inCabinet ?? true, x: s?.x, slot: s?.slot))
        }
        // 整理格子：存档里的格子号有效又不重复就用，否则按默认顺序（第 i 种玩具放第 i 格）找空格
        var used = Set<Int>()
        for toy in toys {
            if let s = toy.slot, (0..<ToyKind.allCases.count).contains(s), !used.contains(s) {
                used.insert(s)
            } else {
                toy.slot = nil
            }
        }
        for (i, toy) in toys.enumerated() where toy.slot == nil {
            let s = used.contains(i) ? (0..<ToyKind.allCases.count).first { !used.contains($0) }! : i
            toy.slot = s
            used.insert(s)
        }
        if saved.isEmpty {
            // 第一次：随机解锁三个玩具，其中两个放在地上；其他的要用小鱼干解锁
            let starters = Array(toys.shuffled().prefix(3))
            for toy in toys { toy.locked = !starters.contains { $0 === toy } }
            for toy in starters.prefix(2) {
                toy.inCabinet = false
                toy.needsPlacement = true
            }
        } else if let unlocked {
            for toy in toys where !unlocked.contains(toy.kind) {
                toy.locked = true
                toy.inCabinet = true
            }
        }
    }

    // MARK: - 查询

    var floorToys: [Toy] { toys.filter(\.isOnFloor) }
    var unlockedKinds: [ToyKind] { toys.filter { !$0.locked }.map(\.kind) }
    /// 下一个玩具要多少小鱼干：越往后越贵。全解锁了就是 nil
    var nextToyPrice: Int? {
        let n = unlockedKinds.count
        return n >= toys.count ? nil : 20 + 10 * max(0, n - 3)
    }

    /// 点了置物架上一个没解锁的玩具
    func tryUnlock(_ toy: Toy) {
        guard toy.locked, onUnlockRequest?(toy) == true else { return }
        toy.locked = false
        cabinet.refresh()
        requestFrame()
    }

    func applyTheme(_ theme: RoomTheme) {
        art.apply(theme: theme)
        tree.invalidateArt()
        dogHouse?.invalidateArt()
        aquarium?.invalidateArt()
        for h in homes { h.invalidateArt() }
        cabinet.refresh()
        requestFrame()
    }

    /// 柜子顶面（猫可以站的平台）
    var cabinetPlatform: (minX: CGFloat, maxX: CGFloat, y: CGFloat)? {
        (hidden || !ready || isTucked(.cabinet)) ? nil : cabinet.platform
    }

    var isCabinetOpen: Bool { cabinet.isOpen }

    /// True while any toy, pet, or building in the room is actively dragged by the user.
    var hasActiveDrag: Bool {
        if toys.contains(where: \.heldByUser) { return true }
        if dogHouse?.isDragged == true { return true }
        for dog in dogs where dog.isBeingDragged { return true }
        for snake in snakes where snake.isBeingDragged { return true }
        for tiger in tigers where tiger.isBeingDragged { return true }
        for critter in critters where critter.isBeingDragged { return true }
        return false
    }

    /// 需要的帧率：有东西在快速移动就 60，只有特效在飘就 30，柜子开着 20（让鼠标反应快一点），否则不需要
    var wantsFPS: Double {
        if hidden { return 0 }
        var fps: Double = playhouse.isBusy ? 30 : 0
        fps = max(fps, thingsFPS)
        if let houseFPS = openDogHouse?.wantsFPS, houseFPS > fps { fps = houseFPS }
        if !isTucked(.aquarium), let tankFPS = aquarium?.wantsFPS, tankFPS > fps { fps = tankFPS }
        if let clockFPS = studyClock?.wantsFPS, clockFPS > fps { fps = clockFPS }
        for h in homes {
            let hf = h.wantsFPS
            if hf > fps { fps = hf }
        }
        for dog in dogs where !isTucked(dog.id) {
            let df = dog.petDesiredFPS(hidden: hidden)
            if df > fps { fps = df }
        }
        for snake in snakes where !isTucked(snake.id) {
            let sf = snake.petDesiredFPS(hidden: hidden)
            if sf > fps { fps = sf }
        }
        for tiger in tigers where !isTucked(tiger.id) {
            let tf = tiger.petDesiredFPS(hidden: hidden)
            if tf > fps { fps = tf }
        }
        for critter in critters where !isTucked(critter.id) {
            let cf = critter.petDesiredFPS(hidden: hidden)
            if cf > fps { fps = cf }
        }
        return fps
    }

    private var thingsFPS: Double {
        if cabinet.isMoving || bowl.isMoving || fountain.isMoving || treats.isMoving || tree.isMoving || toys.contains(where: \.isMovingFast) { return 60 }
        if toys.contains(where: \.isAnimating) || bowl.isAnimating || fountain.isAnimating || tree.wantsFrames { return 30 }
        if cabinet.isOpen { return 20 }
        return treats.wantsIdleFrames ? 4 : 0
    }

    func saveStates() -> [ToyState] {
        // 还没摆好位置的玩具不写 x，下次启动再随机摆
        toys.map { toy in
            if let x = neatSpot(of: toy) {          // 整理时收进去的：按原来在地上存
                return ToyState(kind: toy.kind, inCabinet: false, x: Double(x), slot: toy.slot)
            }
            return ToyState(kind: toy.kind, inCabinet: toy.inCabinet,
                            x: toy.needsPlacement ? nil : Double(toy.pos.x), slot: toy.slot)
        }
    }

    /// 柜子和玩具放在有 Dock 的那块屏幕上
    private func homeScreen() -> NSScreen? {
        if let p = Desk.playgroundFloor,
           let s = NSScreen.screens.first(where: { $0.frame.contains(CGPoint(x: p.midX, y: p.minY + 1)) }) {
            return s
        }
        if let d = DockLocator.dockFrame(),
           let s = NSScreen.screens.first(where: { $0.frame.contains(CGPoint(x: d.midX, y: d.midY)) }) {
            return s
        }
        return NSScreen.screens.first
    }

    /// 天花板：鸟笼和树枝挂在这里。桌面上是菜单栏下面，全屏小屋 / 游乐场开着时是它们的顶
    private static func ceiling(_ screen: NSScreen) -> Floor {
        let area = Desk.roomFrame ?? Desk.playgroundFloor ?? screen.visibleFrame
        return Floor(y: area.maxY, minX: area.minX, maxX: area.maxX)
    }

    // MARK: - 每帧

    func step(now: CFTimeInterval, dt: CGFloat) {
        guard let screen = homeScreen() else { return }
        let t = Terrain.of(screen)                  // 不靠猫：一只猫都没有时，柜子和狗照样知道地面在哪
        let range = t.walkRange(halfWidth: 0)
        // 柜子放在 Dock 左端；全屏时 Dock 没了，柜子留在原来的横向位置往下掉
        // 游乐场开着：柜子靠院子左边，饮水机和碗靠右边
        let inYard = Desk.playgroundFloor != nil
        let anchor = inYard ? range.lowerBound + 4 : (t.dock.map { $0.minX + 4 } ?? lastAnchorX ?? (range.lowerBound + 4))
        if !inYard { lastAnchorX = anchor }
        cabinet.step(now: now, dt: dt, anchorX: anchor, groundY: t.groundY)
        // 饮水机和喂食碗放在 Dock 右端：饮水机靠边（稍微探出 Dock 一点），碗在它左边
        let ps = CatCanvas.pixelSize
        let rightX = inYard ? range.upperBound - 6 : (t.dock.map { min($0.maxX + 5 * ps, t.maxX - 4) } ?? lastRightX ?? (range.upperBound - 6))
        if !inYard { lastRightX = rightX }
        fountain.step(now: now, dt: dt, x: rightX - fountain.halfWidth, groundY: t.groundY)
        bowl.step(now: now, dt: dt, x: rightX - fountain.halfWidth * 2 - 3 * ps - bowl.halfWidth, groundY: t.groundY)
        // 玩具的活动范围：柜子右边到碗左边
        let oldGround = ground
        ground = Floor(y: t.groundY, minX: cabinet.rightEdge + 3, maxX: min(bowl.pos.x - bowl.halfWidth, bowl.leftEdge) - 6)
        syncHomes()
        syncLayout(previousGround: oldGround)
        if neatMode { neatStoreToys() }
        if !toysToStore.isEmpty { storeTidiedToys() }
        tree.step(now: now, dt: dt, ground: ground)
        dogHouse?.step(now: now, dt: dt, ground: ground)
        aquarium?.step(now: now, dt: dt, ground: ground)
        let ceiling = Self.ceiling(screen)
        for h in homes { h.step(now: now, dt: dt, ground: h.kind.hangs ? ceiling : ground) }
        // 全屏小屋里右上角是"退出"按钮，番茄钟往左让一让，别挡住它
        var clockArea = screen.visibleFrame
        if Desk.roomFrame != nil { clockArea.size.width -= RoomView.exitWidth }
        studyClock?.step(now: now, dt: dt, area: clockArea)
        // 猫条架子挂在碗和饮水机的正上方；喂食器 / 水箱升级变高了，架子也跟着往上挪
        let shelfX = (bowl.pos.x - bowl.halfWidth + fountain.pos.x + fountain.halfWidth) / 2
        let base = max(bowl.pos.y, fountain.pos.y)
        let shelfBase = max(base, max(bowl.topY, fountain.topY) + 2 * ps - 24 * ps)
        treats.step(now: now, dt: dt, x: shelfX, groundY: shelfBase, ground: ground)
        for toy in toys {
            if toy.needsPlacement && !toy.inCabinet && !toy.heldByUser {
                toy.needsPlacement = false
                let lo = ground.minX + 40, hi = max(lo + 1, ground.maxX - 40)
                toy.pos = CGPoint(x: .random(in: lo...hi), y: ground.y)
            }
            toy.step(now: now, dt: dt, ground: ground)
            // 被你扔出去的玩具飞到柜子上：直接收进去
            if toy.thrownByUser {
                if toy.inCabinet || toy.heldByUser || toy.onGround {
                    toy.thrownByUser = false
                } else if touchesCabinet(toy, mouse: nil) {
                    toy.thrownByUser = false
                    store(toy, slot: nil)
                    Log.debug("\(toy.kind.displayName) 飞进了柜子")
                }
            }
        }
        for dog in dogs where !isTucked(dog.id) { dog.step(now: now, dt: dt, floor: ground) }
        for snake in snakes where !isTucked(snake.id) { snake.step(now: now, dt: dt, floor: ground) }
        for tiger in tigers where !isTucked(tiger.id) { tiger.step(now: now, dt: dt, floor: ground) }
        for c in critters where !isTucked(c.id) { c.step(now: now, dt: dt, floor: ground) }
        playhouse.step(now: now, room: self)
        if !hidden, !neatMode {                     // 整理时：不互相找着玩
            social.step(now: now, cats: cats, dogs: dogs, calmMode: loop?.calmMode == true)
        }
        ready = true
    }

    func render(now: CFTimeInterval) {
        guard ready else { return }
        tree.render(now: now, hidden: hidden || isTucked(.tree))
        dogHouse?.render(now: now, hidden: hidden || isTucked(.dogHouse))
        aquarium?.render(now: now, hidden: hidden || isTucked(.aquarium))
        for h in homes { h.render(now: now, hidden: hidden || isTucked(.home(h.kind))) }
        studyClock?.render(now: now, hidden: hidden)
        cabinet.render(now: now, hidden: hidden || isTucked(.cabinet))
        bowl.render(now: now, hidden: hidden || isTucked(.bowl))
        fountain.render(now: now, hidden: hidden || isTucked(.fountain))
        treats.render(now: now, hidden: hidden || isTucked(.treats))
        for toy in toys { toy.render(now: now, hidden: hidden || toy.isTucked) }
        for dog in dogs { dog.render(now: now, hidden: hidden || isTucked(dog.id)) }
        for snake in snakes { snake.render(now: now, hidden: hidden || isTucked(snake.id)) }
        for tiger in tigers { tiger.render(now: now, hidden: hidden || isTucked(tiger.id)) }
        for c in critters { c.render(now: now, hidden: hidden || isTucked(c.id)) }
    }

    // MARK: - 加粮加水

    /// 把碗 / 饮水机加满。快空的时候加，猫会更喜欢你一点；饿着 / 渴着的猫马上过来
    func refill(_ station: Station) {
        let wasLow = station.level < 0.5
        station.refill()
        Log.debug("\(station.name)加满了")
        let now = CACurrentMediaTime()
        for cat in cats {
            if wasLow {
                cat.gainBond(1)
                cat.needs.cheer(0.03)
            }
            cat.noticeRefill(station, now)
        }
        onRefill?(station)
        requestFrame()
    }

    // MARK: - 你和玩具的互动

    func beginUserDrag(_ toy: Toy) {
        toy.heldByUser = true
        toy.vel = .zero
        toy.onGround = false
        toy.panel.level = PetPanel.Layer.held       // 拎着的玩具在猫和置物架前面
        cats.forEach { $0.toyGrabbedByUser(toy) }
        requestFrame()
    }

    /// 松手：按顺序看落在哪 —— 置物架上 → 碰着柜子 → 猫身上 → 都不是就掉到地上
    func endUserDrag(_ toy: Toy, at p: CGPoint) {
        toy.heldByUser = false
        toy.panel.level = PetPanel.Layer.toys
        cabinet.hoverSlot = nil
        if cabinet.isOverShelf(p) {
            store(toy, slot: cabinet.slotIndex(at: p))          // 放进指定的格子（可以和别的玩具换位置）
        } else if touchesCabinet(toy, mouse: p) {
            store(toy, slot: nil)                               // 碰到柜子就直接放进去（关着也行）
        } else if let cat = cats.first(where: { $0.isUnder(p) }) {
            cat.receiveToy(toy, CACurrentMediaTime())          // 扔到猫身上：猫马上开始玩
        } else {
            toy.vel = toy.drag.throwVelocity
            toy.onGround = false
            toy.thrownByUser = true
        }
        closeCabinetOpenedForToy()
        requestFrame()
    }

    /// 玩具（或者拎着它的鼠标）碰到柜子了没有
    func touchesCabinet(_ toy: Toy, mouse p: CGPoint?) -> Bool {
        if let p, cabinet.isOverBody(p) { return true }
        let half = 4 * CatCanvas.pixelSize
        let corners = [toy.pos, CGPoint(x: toy.pos.x - half, y: toy.pos.y), CGPoint(x: toy.pos.x + half, y: toy.pos.y),
                       CGPoint(x: toy.pos.x, y: toy.pos.y + 2 * half)]
        return corners.contains { cabinet.isOverBody($0) }
    }

    /// 拖玩具时自己打开的柜门：用完关上
    private func closeCabinetOpenedForToy() {
        guard cabinet.openedForToy else { return }
        cabinet.openedForToy = false
        if cabinet.isOpen { cabinet.setOpen(false) }
    }

    func requestFrame() { loop?.requestFrame() }

    /// 拖动中：经过置物架时高亮目标格子
    func toyDragged(_ toy: Toy, to p: CGPoint) {
        let touching = touchesCabinet(toy, mouse: p)
        if touching && !cabinet.isOpen {
            cabinet.setOpen(true)                   // 碰到柜子：门自己打开，告诉你"松手就放进去"
            cabinet.openedForToy = true
        } else if !touching && cabinet.openedForToy && !cabinet.isOverShelf(p) {
            closeCabinetOpenedForToy()              // 拖走了：再关上
        }
        cabinet.hoverSlot = cabinet.isOverShelf(p) ? cabinet.slotIndex(at: p) : nil
    }

    /// 柜子里第 i 格放的是哪个玩具
    func storedToy(inSlot i: Int) -> Toy? {
        toys.first { $0.inCabinet && $0.slot == i }
    }

    /// 从置物架上把玩具拿出来（拿在手上）
    func takeOut(_ toy: Toy, at p: CGPoint) {
        toy.inCabinet = false
        toy.needsPlacement = false
        toy.beginHeld(at: p)
        beginUserDrag(toy)
        toy.moveHeld(to: p)
    }

    /// 放回柜子。wanted = 想放的格子；那一格有别的玩具就互换位置
    func store(_ toy: Toy, slot wanted: Int?) {
        let count = ToyKind.allCases.count
        func free(_ s: Int) -> Bool { storedToy(inSlot: s) == nil }
        func firstFree(excluding x: Int) -> Int { (0..<count).first { $0 != x && free($0) } ?? x }
        // 没指定格子：回原来的格子（还空着的话），否则找第一个空格
        let target = wanted ?? ((toy.slot.map(free) ?? false) ? toy.slot! : firstFree(excluding: -1))
        if let other = storedToy(inSlot: target), other !== toy {
            // 被挤开的玩具挪到这个玩具原来的格子；原来那格被占了就挪到第一个空格
            if let old = toy.slot, old != target, free(old) {
                other.slot = old
            } else {
                other.slot = firstFree(excluding: target)
            }
            Log.debug("\(toy.kind.displayName) 和 \(other.kind.displayName) 换了位置")
        }
        toy.slot = target
        toy.inCabinet = true
        toy.heldByUser = false
        toy.deactivate()
        toy.vel = .zero
        toy.particles.removeAll()
        cats.forEach { $0.toyStored(toy) }
    }

    func toyClicked(_ toy: Toy) {
        let now = CACurrentMediaTime()
        toy.clicked(now)
        if toy.isLively { cats.forEach { $0.toyWantsAttention(toy, now) } }
        requestFrame()
    }

    /// --debug-cabinet：用代码模拟鼠标操作：开柜子、拖出、格子换位置、拖回、扔给猫、关柜子
    func runCabinetDemo() {
        Task { @MainActor in
            func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1_000_000_000)) }
            @MainActor func drag(_ toy: Toy, from a: CGPoint, to b: CGPoint) async {
                toy.beginHeld(at: a)
                if toy.inCabinet { takeOut(toy, at: a) } else { beginUserDrag(toy) }
                for i in 1...24 {
                    let k = CGFloat(i) / 24
                    toy.moveHeld(to: CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k))
                    await wait(0.016)
                }
                endUserDrag(toy, at: b)
            }
            @MainActor func slots() -> String {
                (0..<10).map { i in storedToy(inSlot: i).map { "\(i):\($0.kind.displayName)" } ?? "\(i):空" }.joined(separator: " ")
            }
            await wait(2.5)
            toggleCabinet()
            Log.debug("[演示] 打开柜子。格子：\(slots())")
            await wait(1)

            // 1. 拿一个出来扔到地上
            if let toy = toys.first(where: { $0.inCabinet && !$0.locked }) {
                await drag(toy, from: cabinet.slotCenter(toy.slot!), to: CGPoint(x: cabinet.rightEdge + 260, y: ground.y + 150))
                await wait(1.2)
                Log.debug("[演示] 拖出\(toy.kind.displayName)：在柜子里=\(toy.inCabinet)，落地 y=\(Int(toy.pos.y))（地面 \(Int(ground.y))）")
            }
            // 2. 拖到另一个有玩具的格子上：两个互换
            let stored = toys.filter { $0.inCabinet && !$0.locked }
            if stored.count >= 2 {
                let a = stored[0], b = stored[stored.count - 1]
                let (sa, sb) = (a.slot!, b.slot!)
                await drag(a, from: cabinet.slotCenter(sa), to: cabinet.slotCenter(sb))
                Log.debug("[演示] 把\(a.kind.displayName)(第\(sa)格)拖到\(b.kind.displayName)(第\(sb)格)上 → \(a.kind.displayName)在第\(a.slot!)格，\(b.kind.displayName)在第\(b.slot!)格")
            }
            // 3. 拖到空格子
            if let empty = (0..<10).first(where: { storedToy(inSlot: $0) == nil }), let c = toys.first(where: { $0.inCabinet && !$0.locked }) {
                let from = c.slot!
                await drag(c, from: cabinet.slotCenter(from), to: cabinet.slotCenter(empty))
                Log.debug("[演示] 把\(c.kind.displayName)从第\(from)格挪到空着的第\(empty)格 → 现在在第\(c.slot!)格")
            }
            Log.debug("[演示] 格子：\(slots())")
            await wait(1)
            // 4. 把纸箱扔到猫身上
            if let cat = cats.first, let box = toys.first(where: { $0.kind == .box }) {
                let start = box.inCabinet ? cabinet.slotCenter(box.slot!) : CGPoint(x: box.pos.x, y: box.pos.y + box.gripHeight)
                let onCat = CGPoint(x: cat.pos.x, y: cat.pos.y + cat.catHeight * 0.5)
                await drag(box, from: start, to: onCat)
                await wait(0.3)
                Log.debug("[演示] 纸箱扔到猫身上 → 猫在箱子里=\(cat.inBox === box)，在玩=\(cat.play?.toy.kind.displayName ?? "无")")
            }
            await wait(1.5)
            toggleCabinet()
            Log.debug("[演示] 关上柜子；柜子里有 \(toys.filter(\.inCabinet).count) 个玩具")
        }
    }

    func toggleCabinet() {
        cabinet.setOpen(!cabinet.isOpen)
        if cabinet.isOpen { cats.forEach { $0.cabinetOpened() } }
        requestFrame()
    }
}
