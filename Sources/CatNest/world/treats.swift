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

/// 猫条的像素画
enum TreatArt {
    static let shelfSize = (w: 32, h: 18)
    static let stickSize = (w: 14, h: 14)
    /// 架子上三根猫条的横向位置（左下角）
    static let slotsX = [8, 15, 22]

    /// 一根竖着的猫条：下面是封口，上面是撕开的口
    private static func upright(_ p: inout Part, x: Int, y: Int) {
        p.rect(x, y, x + 1, y, .yarnDark)                       // 封口
        p.rect(x, y + 1, x + 1, y + 7, .fishOrange)             // 管身
        p.rect(x, y + 3, x + 1, y + 4, .goldLight)              // 标签
        p.rect(x, y + 8, x + 1, y + 8, .bubbleShine)            // 撕开的口
    }

    /// 墙上的小架子 + 上面还剩的猫条
    static func shelf(count: Int) -> PixelGrid {
        let (w, h) = shelfSize
        var g = PixelGrid(width: w, height: h)
        var p = Part()
        // 两个三角形的托架
        for bx in [5, w - 7] {
            for r in 0..<3 { p.rect(bx, 1 + r, bx + r, 1 + r, .woodDark) }
        }
        p.rect(2, 4, w - 3, 4, .wood)                           // 木板
        p.rect(2, 5, w - 3, 5, .woodLight)
        g.stamp(p, outline: .full)
        var sticks = Part()
        for i in 0..<min(count, slotsX.count) { upright(&sticks, x: slotsX[i], y: 6) }
        g.stamp(sticks, outline: .full)
        return g
    }

    /// 单独一根猫条：lying = 躺在地上，否则是被拎着（竖的）
    static func stick(lying: Bool) -> PixelGrid {
        let (w, h) = stickSize
        var g = PixelGrid(width: w, height: h)
        var p = Part()
        if lying {
            let x0 = w / 2 - 4, y = ToyArtist.foot
            p.rect(x0, y, x0, y + 1, .yarnDark)
            p.rect(x0 + 1, y, x0 + 7, y + 1, .fishOrange)
            p.rect(x0 + 3, y, x0 + 4, y + 1, .goldLight)
            p.rect(x0 + 8, y, x0 + 8, y + 1, .bubbleShine)
        } else {
            upright(&p, x: w / 2 - 1, y: 2)
        }
        g.stamp(p, outline: .full)
        return g
    }

    /// 一小撮猫粮（从碗里抓出来的）。step 0 = 满满一撮，1 = 吃了一半，2 = 只剩两粒
    static func kibble(step: Int) -> PixelGrid {
        let (w, h) = stickSize
        var g = PixelGrid(width: w, height: h)
        var p = Part()
        let y = ToyArtist.foot, cx = w / 2
        // 每一粒是 (x, y, 亮不亮)，按"吃的顺序"倒着排：最后几粒最后才被吃掉
        let grains: [(Int, Int, Bool)] = [(-1, 0, false), (1, 0, true), (-3, 0, true), (3, 0, false),
                                          (0, 1, true), (-2, 1, false), (2, 1, true)]
        let keep = [7, 4, 2][min(max(step, 0), 2)]
        for (dx, dy, light) in grains.prefix(keep) {
            p.add(cx + dx, y + dy, light ? .foodLight : .food)
        }
        g.stamp(p, outline: .full)
        return g
    }

    /// 猫嘴边的那一截：越吃越短（step 0 最长）。从左上（嘴）斜着往右下
    static func mouthStick(step: Int, facingLeft: Bool) -> PixelGrid {
        let len = [7, 5, 3][min(max(step, 0), 2)]
        var g = PixelGrid(width: len + 3, height: len + 3)
        var p = Part()
        for i in 0..<len {
            let ink: Ink = i == 0 ? .bubbleShine : (i == len - 1 ? .yarnDark : (i == len / 2 ? .goldLight : .fishOrange))
            p.add(1 + i, len - i, ink)
            p.add(2 + i, len - i, ink)
        }
        g.stamp(p, outline: .full)
        if facingLeft { g.flipHorizontally() }
        return g
    }
}

/// 一根离开了架子的猫条：被你拎着、正在掉、或者躺在地上等猫来吃。
/// 从碗里抓出来的一小撮猫粮也用它（isKibble = true），玩法一样：拎着、扔、猫跑来吃。
@MainActor
final class TreatStick: PixelMouseHandler {
    /// served = 放在猫嘴边、正在被吃（只有猫粮会这样，猫条是叼起来吃的）
    enum State { case held, falling, resting, served, gone }

    /// true = 这是一小撮猫粮，不是猫条
    let isKibble: Bool
    /// 这撮猫粮有多少（1 = 正好一顿的量）
    var amount: Double = 1

    unowned let room: Playroom
    private(set) var state: State
    var pos: CGPoint                    // 底边中点
    var vel = CGVector.zero
    weak var claimedBy: CatController?  // 正跑过来的猫
    let ps = CatCanvas.pixelSize

    private let panel: PetPanel
    private let view: PixelView
    private var box: GridBox?
    private var shownKey: Int?
    private var drag = DragTracker()

    /// 有猫正跑过来吃它（或者正在吃）
    var isClaimed: Bool { claimedBy?.pendingTreat === self || claimedBy?.kibble === self }
    var isMoving: Bool { state == .held || state == .falling }

    init(room: Playroom, at p: CGPoint, state: State, kibble: Bool = false) {
        self.room = room
        self.state = state
        isKibble = kibble
        pos = p
        let size = NSSize(width: CGFloat(TreatArt.stickSize.w) * ps, height: CGFloat(TreatArt.stickSize.h) * ps)
        panel = PetPanel(size: size, level: state == .held ? PetPanel.Layer.held : PetPanel.Layer.toys)
        view = PixelView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = view
        view.handler = self
    }

    func step(dt: CGFloat, ground: Floor) {
        switch state {
        case .falling:
            vel.dy = max(vel.dy - Physics.gravity * dt, -Physics.maxFallSpeed)
            pos.x = clamp(pos.x + vel.dx * dt, ground.minX + 12, max(ground.minX + 13, ground.maxX - 12))
            pos.y += vel.dy * dt
            if pos.y <= ground.y {
                pos.y = ground.y
                vel = .zero
                state = .resting
                room.treats.stickLanded(self)
            }
        case .resting:
            if pos.y > ground.y + 0.5 { state = .falling } else { pos.y = ground.y }   // 地面变了（进出全屏）
        case .held, .served, .gone:
            break
        }
    }

    /// 放到猫嘴边，开始被吃
    func serve(at p: CGPoint, by cat: CatController) {
        state = .served
        pos = p
        vel = .zero
        claimedBy = cat
        panel.level = PetPanel.Layer.toys
    }

    /// 吃到一半猫被叫走了：剩下的留在原地，谁都可以来吃（在高处的话掉下去）
    func abandon() {
        guard state == .served else { return }
        claimedBy = nil
        state = .falling
    }

    /// 猫粮吃到第几口了（0 满，2 快吃完）
    private var eatStep: Int {
        guard state == .served, let c = claimedBy else { return 0 }
        let p = (CACurrentMediaTime() - c.activityStart) / max(0.1, c.activityEnd - c.activityStart)
        return min(2, max(0, Int(p * 3)))
    }

    func render(hidden: Bool) {
        guard !hidden, state != .gone else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        let lying = state == .resting
        let key = isKibble ? eatStep : (lying ? 1 : 0)
        if key != shownKey {
            shownKey = key
            let grid = isKibble ? TreatArt.kibble(step: key) : TreatArt.stick(lying: lying)
            box = grid.boundingBox
            view.items = [DrawItem(image: grid.makeImage(palette: room.art.palette), x: 0, y: 0)]
            view.needsDisplay = true
        }
        let origin = NSPoint(x: (pos.x - panel.frame.width / 2).rounded(), y: (pos.y - CGFloat(ToyArtist.foot) * ps).rounded())
        if panel.frame.origin != origin { panel.setFrameOrigin(origin) }
        if !panel.isVisible { panel.orderFrontRegardless() }
        panel.updatePassThrough(hitBox: box, force: state == .held)
    }

    /// 被吃掉了
    func remove() {
        state = .gone
        panel.orderOut(nil)
    }

    // MARK: - 被你拎着

    func beginHeld(at p: CGPoint) {
        state = .held
        claimedBy = nil
        vel = .zero
        panel.level = PetPanel.Layer.held
        drag.reset(p, CACurrentMediaTime())
        moveHeld(to: p)
    }

    func moveHeld(to p: CGPoint) {
        pos = CGPoint(x: p.x, y: p.y - (isKibble ? 3 : 6) * ps)   // 鼠标捏在猫条中间 / 猫粮上面
        drag.add(p, CACurrentMediaTime())
        render(hidden: room.hidden)
    }

    /// 松手：往下掉，带一点甩出去的速度
    func letGo() {
        state = .falling
        vel = drag.throwVelocity
        panel.level = PetPanel.Layer.toys
    }

    func pixelMouseDown(_ view: PixelView, at p: CGPoint) {
        guard state == .resting else { return }
        beginHeld(at: p)
        room.requestFrame()
    }

    func pixelMouseDragged(_ view: PixelView, to p: CGPoint) {
        if state == .held { moveHeld(to: p) }
    }

    func pixelMouseUp(_ view: PixelView, at p: CGPoint) {
        if state == .held { room.treats.release(self, at: p) }
    }

    func pixelRightMouseDown(_ view: PixelView, with event: NSEvent) {
        room.onThingRightClick?(.treats, panel.frame)
    }
}

/// 碗和饮水机正上方的小架子：每天放三根猫条。
/// 把猫条拖到猫身上，或者点一下让它掉到地上，猫就会跑来吃。
@MainActor
final class TreatShelf: PixelMouseHandler {
    static let perDay = 3
    static let price = 30               // 用小鱼干买一根要多少条

    unowned let room: Playroom
    let ps = CatCanvas.pixelSize
    /// 架子上还有几根
    private(set) var count: Int
    /// 上次补货是哪一天（"2026-12-01" 这样的字符串）
    private(set) var day: String
    /// 离开了架子、还没被吃掉的猫条
    private(set) var sticks: [TreatStick] = []

    private var pos = CGPoint.zero      // 架子底边中点
    private var placed = false
    private let panel: PetPanel
    private let view: PixelView
    private var box: GridBox?
    private var shownCount = -1
    private var isPressing = false
    private var pressPoint = CGPoint.zero
    private var picked: TreatStick?     // 这次按住鼠标从架子上拿下来的那根
    private var nextDayCheck: CFTimeInterval = 0
    private var nextCallAt: CFTimeInterval = 0
    private var wiggleUntil: CFTimeInterval = 0
    /// 架子空了还点它：问主人要不要花小鱼干买一根。买成了返回 true
    var onBuyRequest: (@MainActor () -> Bool)?

    init(room: Playroom, saved: Int?, day savedDay: String?) {
        self.room = room
        let today = Self.today()
        if savedDay == today, let n = saved {
            count = min(max(n, 0), Self.perDay)
        } else {
            count = Self.perDay                 // 新的一天（或者第一次）：补满三根
        }
        day = today
        let size = NSSize(width: CGFloat(TreatArt.shelfSize.w) * ps, height: CGFloat(TreatArt.shelfSize.h) * ps)
        panel = PetPanel(size: size, level: PetPanel.Layer.toys)
        view = PixelView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = view
        view.handler = self
    }

    static func today() -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    // MARK: - 查询

    /// 架子在屏幕上的位置
    var frame: CGRect { panel.frame }
    /// 存档里记的数量：地上没吃的也算，下次打开它们回到架子上
    var savedCount: Int { count + sticks.filter { !$0.isKibble }.count }
    var heldStick: TreatStick? { sticks.first { $0.state == .held } }
    /// 躺在地上、还没有猫来吃的猫条
    var freeStick: TreatStick? { sticks.first { $0.state == .resting && !$0.isClaimed } }
    var isMoving: Bool { sticks.contains(where: \.isMoving) || CACurrentMediaTime() < wiggleUntil }
    var wantsIdleFrames: Bool { !sticks.isEmpty }

    // MARK: - 每帧

    /// x = 架子中心的横向位置；groundY = 地面高度
    func step(now: CFTimeInterval, dt: CGFloat, x: CGFloat, groundY: CGFloat, ground: Floor) {
        let target = CGPoint(x: x, y: groundY + 24 * ps)
        if !placed {
            pos = target
            placed = true
        }
        func approach(_ v: CGFloat, _ t: CGFloat, _ speed: CGFloat) -> CGFloat {
            abs(t - v) <= speed * dt ? t : v + (t > v ? speed : -speed) * dt
        }
        pos = CGPoint(x: approach(pos.x, target.x, 300), y: approach(pos.y, target.y, 900))

        if now >= nextDayCheck {                    // 过了半夜十二点：补满
            nextDayCheck = now + 20
            let today = Self.today()
            if today != day {
                day = today
                count = Self.perDay
                wiggleUntil = now + 0.5
                Log.debug("新的一天，猫条补满 \(count) 根")
            }
        }
        for stick in sticks { stick.step(dt: dt, ground: ground) }
        sticks.removeAll { $0.state == .gone }
        if now >= nextCallAt, let stick = freeStick {     // 地上有没人管的猫条：每秒喊一次猫
            nextCallAt = now + 1
            callCat(for: stick, now)
        }
    }

    func render(now: CFTimeInterval, hidden: Bool) {
        for stick in sticks { stick.render(hidden: hidden) }
        guard !hidden else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        let wiggle: CGFloat = now < wiggleUntil ? (Int(now * 16) % 2 == 0 ? 1 : -1) : 0
        let origin = NSPoint(x: (pos.x - panel.frame.width / 2 + wiggle).rounded(), y: pos.y.rounded())
        if panel.frame.origin != origin { panel.setFrameOrigin(origin) }
        if !panel.isVisible { panel.orderFrontRegardless() }
        if count != shownCount {
            shownCount = count
            let grid = TreatArt.shelf(count: count)
            box = grid.boundingBox
            view.items = [DrawItem(image: grid.makeImage(palette: room.art.palette), x: 0, y: 0)]
            view.needsDisplay = true
        }
        panel.updatePassThrough(hitBox: box, force: isPressing)
    }

    // MARK: - 拿猫条

    /// 从架子上拿下一根。p = 它出现的位置
    private func take(at p: CGPoint, state: TreatStick.State) -> TreatStick? {
        guard count > 0 else { return nil }
        count -= 1
        let stick = TreatStick(room: room, at: p, state: state)
        sticks.append(stick)
        return stick
    }

    /// 架子上还差几根才满
    var missing: Int { max(0, Self.perDay - count) }

    /// 用小鱼干补上 n 根（最多补到 3 根），架子晃一下
    func restock(_ n: Int) {
        guard n > 0 else { return }
        count = min(Self.perDay, count + n)
        wiggleUntil = CACurrentMediaTime() + 0.5
        Log.debug("用小鱼干补了 \(n) 根猫条，架子上现在 \(count) 根")
        room.requestFrame()
    }

    /// 单击架子：一根猫条从架子上蹦下来，掉到碗左边的地上。
    /// 架子空了的话，花小鱼干买一根（小鱼干够才行）
    func toss() {
        if count == 0, onBuyRequest?() == true { count = 1 }
        let slot = CGFloat(TreatArt.slotsX[max(0, min(count, TreatArt.slotsX.count) - 1)] - TreatArt.shelfSize.w / 2 + 1) * ps
        guard let stick = take(at: CGPoint(x: pos.x + slot, y: pos.y + 6 * ps), state: .falling) else {
            wiggleUntil = CACurrentMediaTime() + 0.3            // 空了：晃一下
            Log.debug("猫条今天发完了，小鱼干也没买成")
            room.requestFrame()
            return
        }
        Log.debug("猫条掉下来了（架子上还剩 \(count) 根）")
        let left = room.ground.maxX - pos.x - .random(in: 30...90)   // 落在碗左边一点
        stick.vel = CGVector(dx: left / 0.45, dy: 260)
        room.requestFrame()
    }

    /// 从碗里抓出一小撮猫粮，拿在手上（amount = 是一顿的几分之几）
    func scoopKibble(at p: CGPoint, amount: Double) -> TreatStick {
        let k = TreatStick(room: room, at: p, state: .held, kibble: true)
        k.amount = amount
        sticks.append(k)
        k.beginHeld(at: p)
        Log.debug("从碗里抓了一撮猫粮（\(Int((amount * 100).rounded()))% 顿）")
        room.requestFrame()
        return k
    }

    /// 你松手了：落在猫身上就直接开吃，否则掉到地上
    func release(_ stick: TreatStick, at p: CGPoint) {
        let now = CACurrentMediaTime()
        if stick.isKibble {
            if let cat = room.cats.first(where: { $0.isUnder(p) && $0.canTakeKibble }) {
                cat.startKibble(stick, now)
            } else {
                stick.letGo()
            }
            room.requestFrame()
            return
        }
        if let cat = room.cats.first(where: { $0.isUnder(p) && $0.canTakeTreat }) {
            stick.remove()
            cat.startTreat(now)
        } else {
            stick.letGo()
        }
        room.requestFrame()
    }

    /// 猫条落地了：喊最近的一只有空的猫来吃
    func stickLanded(_ stick: TreatStick) {
        callCat(for: stick, CACurrentMediaTime())
    }

    private func callCat(for stick: TreatStick, _ now: CFTimeInterval) {
        guard stick.state == .resting, !stick.isClaimed else { return }
        let free = room.cats.filter(\.canFetchTreat)
        guard let cat = free.min(by: { abs($0.pos.x - stick.pos.x) < abs($1.pos.x - stick.pos.x) }) else { return }
        cat.fetchTreat(stick, now)
    }

    // MARK: - 鼠标

    func pixelMouseDown(_ view: PixelView, at p: CGPoint) {
        isPressing = true
        pressPoint = p
        picked = nil
    }

    /// 按住拖动：把一根猫条拿在手上
    func pixelMouseDragged(_ view: PixelView, to p: CGPoint) {
        guard isPressing else { return }
        if picked == nil {
            guard hypot(p.x - pressPoint.x, p.y - pressPoint.y) > 4, let stick = take(at: p, state: .held) else { return }
            picked = stick
            stick.beginHeld(at: p)
            Log.debug("拿起一根猫条（架子上还剩 \(count) 根）")
            room.requestFrame()
        }
        picked?.moveHeld(to: p)
    }

    func pixelMouseUp(_ view: PixelView, at p: CGPoint) {
        guard isPressing else { return }
        isPressing = false
        if let stick = picked {
            picked = nil
            release(stick, at: p)
        } else if hypot(p.x - pressPoint.x, p.y - pressPoint.y) < 6 {
            toss()
        }
    }

    func pixelRightMouseDown(_ view: PixelView, with event: NSEvent) {
        room.onThingRightClick?(.treats, panel.frame)
    }

    /// --debug-kibble：自动演示手喂猫粮。先抓一撮直接喂到猫身上，再抓一撮扔到地上
    func runKibbleDemo() {
        Task { @MainActor in
            func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1_000_000_000)) }
            @MainActor func scoop(at p: CGPoint) -> TreatStick {
                let bowl: Station = room.bowl
                let take = min(bowl.portion, max(bowl.level, 0.05))
                bowl.level = max(0, bowl.level - take)
                return scoopKibble(at: p, amount: take / bowl.portion)
            }
            await wait(4)
            if let cat = room.cats.first(where: \.canTakeKibble) {
                let p = CGPoint(x: cat.pos.x, y: cat.pos.y + cat.catHeight * 0.5)
                Log.debug("[演示] 把一撮猫粮放到 \(cat.name) 身上（饱食 \(Int(cat.needs.fullness * 100))%）")
                let k = scoop(at: p)
                release(k, at: p)
            }
            await wait(9)
            let p = CGPoint(x: room.bowl.pos.x - 160, y: room.bowl.pos.y + 120)
            Log.debug("[演示] 把一撮猫粮扔到地上")
            let k = scoop(at: p)
            release(k, at: p)
            await wait(16)
            Log.debug("[演示] 结束：碗里 \(Int(room.bowl.level * 100))%，地上还有 \(sticks.filter(\.isKibble).count) 撮猫粮")
        }
    }

    /// --debug-treat：自动演示。先让一根掉到地上，再把一根直接喂到猫嘴边
    func runDemo() {
        Task { @MainActor in
            func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1_000_000_000)) }
            await wait(4)
            Log.debug("[演示] 点一下架子")
            toss()
            await wait(14)
            if let cat = room.cats.last, let stick = take(at: cat.pos, state: .held) {
                Log.debug("[演示] 把猫条拖到 \(cat.name) 身上")
                stick.beginHeld(at: CGPoint(x: cat.pos.x, y: cat.pos.y + cat.catHeight * 0.5))
                release(stick, at: CGPoint(x: cat.pos.x, y: cat.pos.y + cat.catHeight * 0.5))
            }
            await wait(14)
            Log.debug("[演示] 结束：架子上 \(count) 根，地上 \(sticks.count) 根")
        }
    }
}
