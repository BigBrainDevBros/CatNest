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

/// 蛇的品种
enum SnakeSpecies: String, Codable, CaseIterable {
    case cornSnake, ballPython, milkSnake, greenTree
}

/// 一条蛇的存档记录（新加的字段都要给默认值，老存档才读得出来）
struct SnakeRecord: Codable {
    var id = UUID()
    var name: String
    var species: SnakeSpecies
    var adoptedAt = Date()
    // 下面是后来加的，都是可选的：老存档里没有也能读
    var fullness: Double? = nil         // 饱不饱（0...1）
    var mood: Double? = nil             // 心情（0...1）
    var bond: Double? = nil             // 亲密度（0...100）
    var treatsFed: Int? = nil           // 一共喂过几次零食
    var sheds: Int? = nil               // 蜕过几次皮

    static func random(name: String) -> SnakeRecord {
        SnakeRecord(name: name, species: SnakeSpecies.allCases.randomElement() ?? .cornSnake)
    }
}

/// 养蛇的规则（纯函数，测试直接用）
enum SnakeRules {
    /// 最多养几条
    static let maxSnakes = 3
    /// 领养第 1、2、3 条要多少小鱼干
    static let prices = [120, 170, 230]

    static func canAdopt(owned: Int) -> Bool { owned < maxSnakes }

    /// 再领养一条要多少钱；满了就是 nil
    static func price(owned: Int) -> Int? {
        owned >= 0 && owned < prices.count && owned < maxSnakes ? prices[owned] : nil
    }

    /// 商店里下一条给你看哪个品种：优先挑家里还没有的
    static func suggestSpecies(owned: [SnakeSpecies]) -> SnakeSpecies {
        let missing = SnakeSpecies.allCases.filter { !owned.contains($0) }
        return (missing.isEmpty ? SnakeSpecies.allCases : missing).randomElement() ?? .cornSnake
    }

    /// 饿得很慢：大约 8 小时从饱到饿
    static let hungerPerSecond = 1.0 / (8 * 3600)

    /// 吃一口零食以后有多饱；太饱了（> 0.9）就不吃了
    static func afterTreat(_ fullness: Double) -> Double? {
        fullness > 0.9 ? nil : min(1, fullness + 0.4)
    }
}

/// 桌面上的一条蛇。这里是"身体"：状态、每帧、窗口、画面、鼠标。
/// 想做什么事、和别的宠物怎么相处在 SnakeActs.swift。
@MainActor
final class Snake: PixelMouseHandler {
    /// 现在在干什么
    enum Act: Hashable, CaseIterable {
        case slither        // 爬来爬去
        case rest           // 趴着
        case tongue         // 吐舌头
        case raise          // 抬头好奇地摇
        case alert          // 抬头盯着看（猫来了、狗来了、鼠标在旁边）
        case turn           // 转身（先缩成一团，再朝另一边）
        case coil           // 盘起来
        case sleep          // 盘着睡觉
        case bask           // 伸长晒太阳
        case yawn           // 打哈欠
        case happy          // 被摸了，眯眼笑
        case eat            // 吃零食
        case follow         // 跟着鼠标爬几步
        case inBox          // 躲在纸箱里探头
        case coilToy        // 盘在玩具上
        case cuddle         // 挨着睡觉的猫狗一起睡
        case shed           // 蜕皮
        case dragged        // 被你拎着
        case falling        // 被放下来，往下掉
    }

    let id: UUID
    var name: String
    let species: SnakeSpecies
    let adoptedAt: Date
    unowned let room: Playroom
    let book: SnakeArtBook
    let ps = CatCanvas.pixelSize
    var touring = false                 // 正在游乐屋里玩

    var fullness: Double
    var mood: Double
    var bond: Double
    var treatsFed: Int
    var sheds: Int
    /// --debug-snake 临时加的蛇：不写进存档
    var isTemporary = false

    var onClick: (@MainActor (Snake) -> Void)?
    var onRightClick: (@MainActor (Snake) -> Void)?
    var onShed: (@MainActor (Snake) -> Void)?

    // 位置和动作
    var pos = CGPoint.zero              // 身体中间、贴地的那一点（全局屏幕坐标）
    var vel = CGVector.zero             // 掉下来时的速度
    var facingLeft = false
    var placed = false
    private(set) var act: Act = .rest
    var actStart: CFTimeInterval = 0
    var actUntil: CFTimeInterval = 0
    var targetX: CGFloat?
    var afterArrive: Act = .rest
    var turnThen: Act = .slither        // 转完身接着做什么
    var queue: [(act: Act, duration: Double)] = []
    var recentActs: [Act] = []
    var lastFloor = Floor(y: 0, minX: 0, maxX: 0)
    var speed: CGFloat = 0              // 现在爬多快（格 / 秒）
    var targetSpeed: CGFloat = 10
    var nextSpeedAt: CFTimeInterval = 0
    var restFrame = 0                   // 停下来时身体的拱在哪（别一停就变形）
    var followUntil: CFTimeInterval = 0
    var followMoving = false

    // 要去办的事（纸箱、玩具、睡觉的伙伴）
    weak var errandToy: Toy?
    weak var buddyCat: CatController?
    weak var buddyDog: Dog?
    var goingToBuddy = false

    // 和猫狗的互动
    weak var standoffCat: CatController?
    var catStage = 0
    var catNextAt: CFTimeInterval = 0
    weak var visitingDog: Dog?
    var dogStage = 0
    var dogNextAt: CFTimeInterval = 0
    var nextDogCheckAt: CFTimeInterval = 0

    // 小东西
    var particles: [Particle] = []
    var nextZzzAt: CFTimeInterval = 0
    var lastPetAt: CFTimeInterval = -100
    var lastRubAt: CFTimeInterval = -100
    var rubAmount: CGFloat = 0
    var nextShedAt: CFTimeInterval
    var skins: [SnakeSkin] = []

    // 窗口和画布（和小狗一样：窗口比画布大一圈，蛇爬的时候只挪画布）
    let panel: PetPanel
    let view: PixelView
    let canvasSize: NSSize
    var canvasOrigin = NSPoint.zero
    var canvasFrame: CGRect { CGRect(origin: canvasOrigin, size: canvasSize) }
    var box: GridBox?
    var shownSignature = ""
    var isPressing = false
    var pressPoint = CGPoint.zero
    var drag = DragTracker()

    /// 窗口比蛇高 8 格，给爱心、Zzz 留地方
    static let headroom = 8

    #if canImport(AppKit) && !WINSHIM
    /// 窗口比画布左右各宽 160 点、上下各高 48 点（见 Dog.slack）
    static let slack = NSSize(width: 160, height: 48)
    #else
    static let slack = NSSize.zero
    #endif

    init(record r: SnakeRecord, room: Playroom) {
        id = r.id
        name = r.name
        species = r.species
        adoptedAt = r.adoptedAt
        self.room = room
        book = SnakeArtBook(species: r.species, base: room.art.palette)
        fullness = min(max(r.fullness ?? 0.8, 0), 1)
        mood = min(max(r.mood ?? 0.7, 0), 1)
        bond = min(max(r.bond ?? 0, 0), 100)
        treatsFed = r.treatsFed ?? 0
        sheds = r.sheds ?? 0
        nextShedAt = CACurrentMediaTime() + .random(in: 600...1500)
        let size = NSSize(width: CGFloat(SnakeArtist.width) * CatCanvas.pixelSize,
                          height: CGFloat(SnakeArtist.height + Self.headroom) * CatCanvas.pixelSize)
        canvasSize = size
        let slack = Self.slack
        panel = PetPanel(size: NSSize(width: size.width + slack.width * 2, height: size.height + slack.height * 2),
                         level: PetPanel.Layer.cat)
        view = PixelView(frame: NSRect(origin: NSPoint(x: slack.width, y: slack.height), size: size))
        #if canImport(AppKit) && !WINSHIM
        let container = NSView(frame: NSRect(origin: .zero, size: panel.frame.size))
        container.addSubview(view)
        panel.contentView = container
        #else
        panel.contentView = view
        #endif
        view.handler = self
    }

    /// 现在的状态抄成存档记录
    var record: SnakeRecord {
        SnakeRecord(id: id, name: name, species: species, adoptedAt: adoptedAt, fullness: fullness, mood: mood,
                    bond: bond, treatsFed: treatsFed, sheds: sheds)
    }

    var isHungry: Bool { fullness < 0.3 }
    var isAsleep: Bool { act == .sleep || act == .cuddle }

    /// 头在屏幕上的横坐标
    var headX: CGFloat {
        let dx = CGFloat(SnakeArtist.slitherX0 + 32 - SnakeArtist.centerX) * ps
        return pos.x + (facingLeft ? -dx : dx)
    }

    /// 蛇在屏幕上实际占的范围（面板弹在它上面）
    var spriteFrame: CGRect {
        guard let b = box else { return canvasFrame }
        let f = canvasFrame
        return CGRect(x: f.minX + CGFloat(b.minX) * ps, y: f.minY + CGFloat(b.minY) * ps,
                      width: CGFloat(b.width) * ps, height: CGFloat(b.height) * ps)
    }

    /// 给面板看的心情
    var moodText: String {
        if isAsleep { return L10n.tr("Sleepy", "困困的", "睏睏的") }
        if isHungry { return L10n.tr("Peckish", "有点饿", "有點餓") }
        if mood > 0.75 { return L10n.tr("Happy", "很开心", "很開心") }
        if mood < 0.35 { return L10n.tr("A bit lonely", "有点寂寞", "有點寂寞") }
        return L10n.tr("Calm", "很平静", "很平靜")
    }

    // MARK: - 每帧

    func step(now: CFTimeInterval, dt: CGFloat, floor: Floor) {
        let restful = act == .sleep || act == .cuddle || act == .coil
        fullness = max(0, fullness - SnakeRules.hungerPerSecond * Double(dt) * (restful ? 0.6 : 1))
        let moodFloor = isHungry ? 0.3 : 0.5
        if mood > moodFloor { mood = max(moodFloor, mood - Double(dt) / 3000) }
        updateParticles(dt: dt)
        skins.removeAll { skin in
            let gone = skin.isGone(now)
            if gone { skin.remove() }
            return gone
        }
        lastFloor = floor
        let (lo, hi) = walkRange(floor)
        if !placed {
            pos = CGPoint(x: .random(in: lo...hi), y: floor.y)
            placed = true
            facingLeft = Bool.random()
            set(.coil, now, 2)
        }
        switch act {
        case .dragged:
            return
        case .falling:
            stepFall(now, dt: dt, floor: floor, lo: lo, hi: hi)
            return
        default:
            break
        }
        if touring { return }                   // 在游乐屋里玩：位置由游乐屋管（见 Playhouse.swift）
        pos.y = floor.y
        keepInRange(now, lo: lo, hi: hi)
        if !room.neatMode { watchFriends(now) }
        switch act {
        case .slither:
            stepSlither(now, dt: dt, lo: lo, hi: hi)
        case .follow:
            stepFollow(now, dt: dt, lo: lo, hi: hi)
        case .turn:
            if now >= actUntil { finishTurn(now) }
        case .inBox:
            stepBox(now)
        case .coilToy:
            stepCoilToy(now)
        case .cuddle:
            stepCuddle(now)
        case .sleep:
            emitZzz(now)
            if now >= actUntil { wakeUp(now) }
        default:
            if now >= actUntil { finish(now) }
        }
    }

    /// 蛇能活动的左右范围（身体中间那一点）
    func walkRange(_ floor: Floor) -> (CGFloat, CGFloat) {
        let half = 20 * ps
        var lo = floor.minX + half, hi = floor.maxX - half
        if hi < lo { (lo, hi) = ((lo + hi) / 2, (lo + hi) / 2) }
        return (lo, hi)
    }

    /// 跑出活动范围（比如 Dock 变短了）：近就爬回来，远就直接放回去
    private func keepInRange(_ now: CFTimeInterval, lo: CGFloat, hi: CGFloat) {
        guard pos.x < lo - 1 || pos.x > hi + 1, act != .inBox, act != .coilToy else { return }
        let back = min(max(pos.x, lo), hi)
        if abs(back - pos.x) > 260 {
            pos.x = back
        } else if targetX == nil && act != .turn {
            walk(to: back, then: .rest, now)
        }
    }

    /// 换动作。所有动作切换都走这里
    func set(_ a: Act, _ now: CFTimeInterval, _ duration: Double) {
        if act == .inBox && a != .inBox { leaveBoxQuietly() }
        act = a
        actStart = now
        actUntil = now + duration
    }

    /// 被别的事打断：要去的地方、排队的小动作都不要了
    func interrupt() {
        if act == .inBox { leaveBoxQuietly() }      // 先从纸箱里出来（要在清空 errandToy 之前）
        targetX = nil
        queue.removeAll()
        errandToy = nil
        buddyCat = nil
        buddyDog = nil
        goingToBuddy = false
        afterArrive = .rest
    }

    /// 这件事做完了：先做排队的，没有就自己挑下一件
    func finish(_ now: CFTimeInterval) {
        if !queue.isEmpty {
            let next = queue.removeFirst()
            set(next.act, now, next.duration)
            return
        }
        if act == .shed {
            finishShed(now)                 // 蜕完皮：留下一张皮，往前爬开
            return
        }
        decide(now)
    }

    /// 睡醒了：打个哈欠，吐吐舌头
    func wakeUp(_ now: CFTimeInterval) {
        queue = [(.tongue, 1.4)]
        set(.yawn, now, 1.8)
    }

    // MARK: - 爬

    /// 往 x 爬过去；方向反了先转身
    func walk(to x: CGFloat, then next: Act, _ now: CFTimeInterval) {
        targetX = x
        afterArrive = next
        let wantLeft = x < pos.x
        if wantLeft != facingLeft && abs(x - pos.x) > 6 {
            turnThen = .slither
            set(.turn, now, 0.5)
        } else {
            set(.slither, now, 60)
        }
    }

    /// 转身做完了：朝向新方向，接着爬 / 跟鼠标 / 抬头看
    func finishTurn(_ now: CFTimeInterval) {
        facingLeft.toggle()
        switch turnThen {
        case .follow: set(.follow, now, max(1, followUntil - now))
        case .slither: set(.slither, now, 60)
        default: set(turnThen, now, 2.4)
        }
    }

    func stepSlither(_ now: CFTimeInterval, dt: CGFloat, lo: CGFloat, hi: CGFloat) {
        refreshErrand(now)
        guard act == .slither else { return }
        guard let raw = targetX else {
            finish(now)
            return
        }
        let tx = errandToy != nil || goingToBuddy ? raw : min(max(raw, lo), hi)
        moveToward(tx, now, dt: dt) { self.arrive(now) }
    }

    /// 一点一点地爬：速度忽快忽慢，快到了就慢下来
    func moveToward(_ tx: CGFloat, _ now: CFTimeInterval, dt: CGFloat, arrived: () -> Void) {
        if now >= nextSpeedAt {
            targetSpeed = .random(in: 7...16)
            nextSpeedAt = now + .random(in: 1.2...2.8)
        }
        let dx = tx - pos.x
        let desired = min(targetSpeed, max(4, abs(dx) / ps * 0.7))
        speed += (desired - speed) * min(1, dt * 2.5)
        let stepLen = max(speed, 2) * ps * dt
        if abs(dx) <= stepLen {
            pos.x = tx
            targetX = nil
            speed = 0
            arrived()
        } else {
            pos.x += dx > 0 ? stepLen : -stepLen
        }
    }

    /// 跟着鼠标：离远了就爬过去，到了旁边就抬头看着它
    func stepFollow(_ now: CFTimeInterval, dt: CGFloat, lo: CGFloat, hi: CGFloat) {
        let m = NSEvent.mouseLocation
        let tooFar = abs(m.x - pos.x) > 520 || m.y > lastFloor.y + 320 || m.y < lastFloor.y - 120
        if now >= followUntil || tooFar {
            followMoving = false
            set(.alert, now, 1.6)
            if !tooFar { spawnHearts(1) }
            return
        }
        let wantLeft = m.x < pos.x
        if wantLeft != facingLeft && abs(m.x - pos.x) > 70 {
            turnThen = .follow
            set(.turn, now, 0.5)
            return
        }
        // 头停在鼠标前面一点点
        let reach = headX - pos.x
        let goal = min(max(m.x - reach - (facingLeft ? -16 : 16), lo), hi)
        let gap = abs(goal - pos.x)
        if gap > (followMoving ? 3 : 24) {
            followMoving = true
            moveToward(goal, now, dt: dt) { self.followMoving = false }
        } else {
            followMoving = false
        }
    }

    // MARK: - 窗口（省 CPU：画布在窗口里挪，快出界了才挪窗口）

    func placeCanvas() {
        let inner = canvasFrame
        if !panel.frame.contains(inner) {
            panel.setFrameOrigin(NSPoint(x: inner.minX - Self.slack.width, y: inner.minY - Self.slack.height))
        }
        #if canImport(AppKit) && !WINSHIM
        let local = NSPoint(x: inner.minX - panel.frame.minX, y: inner.minY - panel.frame.minY)
        if view.frame.origin != local { view.setFrameOrigin(local) }
        #endif
    }

    /// 现在是不是真的在挪位置
    var isMovingNow: Bool {
        switch act {
        case .slither: return targetX != nil
        case .follow: return followMoving
        case .dragged, .falling: return true
        default: return false
        }
    }

    /// 需要的帧率：爬 30，原地小动作 6～12，盘着、睡觉 3，藏起来 0
    func desiredFPS(hidden: Bool) -> Double {
        if hidden || !placed { return 0 }
        var fps = Self.baseFPS(act, moving: isMovingNow)
        if isPressing { fps = max(fps, 20) }
        if !particles.isEmpty {
            let onlyZzz = !particles.contains { $0.kind != .zzz }
            fps = max(fps, onlyZzz ? 6 : 20)
        }
        return fps
    }

    static func baseFPS(_ act: Act, moving: Bool) -> Double {
        switch act {
        case .slither, .falling, .dragged: return 30
        case .follow: return moving ? 30 : 8
        case .turn, .shed, .tongue, .happy, .eat, .yawn, .alert: return 10
        case .raise: return 6
        case .rest, .bask, .coil, .inBox: return 4
        case .sleep, .cuddle, .coilToy: return 3
        }
    }

    // MARK: - 姿势表

    /// 某个动作在某个时刻画哪一帧（纯函数，测试也用它）
    static func spriteKey(act: Act, t: Double, duration: Double, now: Double, facingLeft: Bool,
                          moving: Bool, slitherFrame: Int, restFrame: Int) -> SnakeKey {
        var key = SnakeKey(pose: .rest, frame: 0, facingLeft: facingLeft)
        switch act {
        case .slither: key.pose = .slither; key.frame = moving ? slitherFrame : restFrame
        case .follow:
            if moving {
                key.pose = .slither; key.frame = slitherFrame
            } else {
                key.pose = .alert; key.frame = Int(now * 1.5) % 2
            }
        case .rest: key.pose = .rest; key.frame = Int(now * 0.8) % 2
        case .tongue: key.pose = .tongue; key.frame = Int(t * 6) % 4
        case .raise: key.pose = .raise; key.frame = Int(now * 2.2) % 4
        case .alert: key.pose = .alert; key.frame = Int(t * 2.5) % 2
        case .turn:
            key.pose = .coil
            if t > duration / 2 { key.facingLeft.toggle() }       // 缩成一团的一瞬间换方向
        case .coil: key.pose = .coil; key.frame = Int(now * 0.7) % 2
        case .sleep, .cuddle: key.pose = .sleep; key.frame = Int(now * 0.6) % 2
        case .bask: key.pose = .bask; key.frame = Int(now * 0.5) % 2
        case .yawn: key.pose = .yawn; key.frame = (t > duration * 0.25 && t < duration * 0.85) ? 1 : 0
        case .happy: key.pose = .happy; key.frame = Int(t * 4) % 2
        case .eat: key.pose = .eat; key.frame = t < duration * 0.45 ? 0 : 1
        case .inBox: key.pose = .peek; key.frame = Int(now / 2.5) % 2       // 一会儿探出头，一会儿只露眼睛
        case .coilToy: key.pose = .coilToy; key.frame = Int(now * 0.7) % 2
        case .shed: key.pose = .slither; key.frame = Int(t * 9) % SnakeArtist.wave
        case .dragged: key.pose = .dangle; key.frame = Int(t * 5) % 4
        case .falling: key.pose = .dangle; key.frame = Int(t * 8) % 4
        }
        return key
    }

    // MARK: - 画

    func render(now: CFTimeInterval, hidden: Bool) {
        for skin in skins { skin.render(now: now, hidden: hidden) }
        guard !hidden, placed else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        canvasOrigin = NSPoint(x: (pos.x - CGFloat(SnakeArtist.centerX) * ps).rounded(),
                               y: (pos.y - CGFloat(SnakeArtist.foot) * ps).rounded())
        let cell = Int((canvasOrigin.x / ps).rounded(.down))
        let moving = isMovingNow
        let frame = SnakeArtist.slitherFrame(originCell: cell, facingLeft: facingLeft)
        if moving { restFrame = frame }
        let key = Self.spriteKey(act: act, t: now - actStart, duration: actUntil - actStart, now: now,
                                 facingLeft: facingLeft, moving: moving, slitherFrame: frame, restFrame: restFrame)
        let sprite = book.sprite(key)
        placeCanvas()
        if !panel.isVisible { panel.orderFrontRegardless() }

        let signature = "\(key)|\(act == .inBox)"
        if signature != shownSignature || !particles.isEmpty {
            var items: [DrawItem] = []
            let boxX = CGFloat(SnakeArtist.centerX - ToyKind.box.canvas.w / 2)
            if act == .inBox {
                items.append(DrawItem(image: room.art.sprite(ToyKey(kind: .box, variant: .boxBack)).image, x: boxX, y: 0))
            }
            items.append(DrawItem(image: sprite.image, x: 0, y: 0))
            if act == .inBox {
                items.append(DrawItem(image: room.art.sprite(ToyKey(kind: .box, variant: .boxFront)).image, x: boxX, y: 0))
            }
            for p in particles where p.age >= 0 {
                items.append(DrawItem(image: room.art.particle(p.kind), x: p.x.rounded(.down), y: p.y.rounded(.down),
                                      alpha: max(0, 1 - pow(p.age / p.life, 3))))
            }
            view.items = items
            view.needsDisplay = true
            shownSignature = signature
        }
        box = sprite.box
        panel.updatePassThrough(hitBox: sprite.box, origin: canvasOrigin, force: isPressing || act == .dragged)
    }

    // MARK: - 爱心、星光、Zzz

    func spawnHearts(_ count: Int) {
        let b = box ?? GridBox(minX: 20, minY: 2, maxX: 40, maxY: 14)
        let x = facingLeft ? CGFloat(b.minX) + 3 : CGFloat(b.maxX) - 8
        for i in 0..<count {
            particles.append(Particle(kind: .heart, x: x + .random(in: -4...4), y: CGFloat(b.maxY) - 1,
                                      vx: .random(in: -1.5...1.5), vy: .random(in: 6...9),
                                      age: -CGFloat(i) * 0.18, life: .random(in: 1.0...1.4)))
        }
    }

    func spawnSparkles(_ count: Int) {
        let b = box ?? GridBox(minX: 20, minY: 2, maxX: 40, maxY: 14)
        let midX = CGFloat(b.minX + b.maxX) / 2
        for i in 0..<count {
            particles.append(Particle(kind: .sparkle, x: midX + .random(in: -10...10), y: CGFloat(b.maxY) - 1,
                                      vx: .random(in: -2...2), vy: .random(in: 4...7),
                                      age: -CGFloat(i) * 0.14, life: 0.9))
        }
    }

    func emitZzz(_ now: CFTimeInterval) {
        guard now >= nextZzzAt, let b = box else { return }
        nextZzzAt = now + 2.4
        let x = facingLeft ? CGFloat(b.minX) - 1 : CGFloat(b.maxX) - 5
        particles.append(Particle(kind: .zzz, x: x, y: CGFloat(b.maxY) - 1,
                                  vx: facingLeft ? -1.2 : 1.2, vy: 2.6, age: 0, life: 2.8))
    }

    func emitNote() {
        let b = box ?? GridBox(minX: 20, minY: 2, maxX: 40, maxY: 14)
        let x = facingLeft ? CGFloat(b.minX) - 2 : CGFloat(b.maxX) - 3
        particles.append(Particle(kind: .note, x: x, y: CGFloat(b.maxY) - 3,
                                  vx: facingLeft ? -2 : 2, vy: 4, age: 0, life: 1.1))
    }

    private func updateParticles(dt: CGFloat) {
        guard !particles.isEmpty else { return }
        for i in particles.indices {
            particles[i].age += dt
            if particles[i].age > 0 {
                particles[i].x += particles[i].vx * dt
                particles[i].y += particles[i].vy * dt
            }
        }
        particles.removeAll { $0.age >= $0.life }
    }

    // MARK: - 鼠标：单击摸它，按住拖动拎起来，滚轮挠下巴，右键弹面板

    /// 被拎着时，鼠标到"脚底"的距离（拎的是脖子）
    var gripHeight: CGFloat { CGFloat(SnakeArtist.dangleGrip.y - SnakeArtist.foot) * ps + ps / 2 }

    func pixelMouseDown(_ view: PixelView, at p: CGPoint) {
        isPressing = true
        pressPoint = p
        drag.reset(p, CACurrentMediaTime())
    }

    func pixelMouseDragged(_ view: PixelView, to p: CGPoint) {
        guard isPressing else { return }
        let now = CACurrentMediaTime()
        if act != .dragged {
            guard hypot(p.x - pressPoint.x, p.y - pressPoint.y) > 6 else { return }   // 抖一下不算拖
            interrupt()
            set(.dragged, now, 3600)
            Log.debug("\(name) 被拎起来了")
            room.loop?.refreshTimer(now)
        }
        pos = CGPoint(x: p.x - CGFloat(SnakeArtist.dangleGrip.x - SnakeArtist.centerX) * ps, y: p.y - gripHeight)
        drag.add(p, now)
        render(now: now, hidden: room.hidden)
    }

    func pixelMouseUp(_ view: PixelView, at p: CGPoint) {
        guard isPressing else { return }
        isPressing = false
        let now = CACurrentMediaTime()
        if act == .dragged {
            startFall(now, throwing: drag.throwVelocity)
            room.requestFrame()
            return
        }
        if hypot(p.x - pressPoint.x, p.y - pressPoint.y) < 8 { onClick?(self) }
    }

    func pixelRightMouseDown(_ view: PixelView, with event: NSEvent) {
        onRightClick?(self)
    }

    /// 滚轮：挠下巴
    func pixelScroll(_ view: PixelView, deltaY: CGFloat) {
        rubAmount += abs(deltaY)
        guard rubAmount > 24 else { return }
        rubAmount = 0
        chinRub()
    }

    /// 松手：慢慢地落下来（蛇软软的，不弹）
    func startFall(_ now: CFTimeInterval, throwing v: CGVector = .zero) {
        vel = CGVector(dx: clamp(v.dx * 0.4, -260, 260), dy: clamp(v.dy * 0.3, -160, 200))
        set(.falling, now, 10)
    }

    func stepFall(_ now: CFTimeInterval, dt: CGFloat, floor: Floor, lo: CGFloat, hi: CGFloat) {
        vel.dy = max(vel.dy - Physics.gravity * 0.8 * dt, -Physics.maxFallSpeed * 0.7)
        vel.dx *= max(0, 1 - 1.2 * dt)
        pos.x += vel.dx * dt
        pos.y += vel.dy * dt
        if pos.x < lo { pos.x = lo; vel.dx = abs(vel.dx) * 0.3 }
        if pos.x > hi { pos.x = hi; vel.dx = -abs(vel.dx) * 0.3 }
        guard pos.y <= floor.y else { return }
        // 软软地落地：盘一下，吐吐舌头
        pos.y = floor.y
        vel = .zero
        spawnSparkles(2)
        queue = [(.tongue, 1.4)]
        set(.coil, now, 1.2)
    }

    /// 要离开桌面了：收起窗口、从纸箱里出来、蜕的皮也收走
    func removeFromDesk() {
        interrupt()
        panel.orderOut(nil)
        skins.forEach { $0.remove() }
        skins.removeAll()
    }
}
