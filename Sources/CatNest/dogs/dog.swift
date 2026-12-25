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

/// 家里最多养几只：猫不限数量；狗最多 4 只（狗要遛，多了照顾不过来）
enum Household {
    static let maxDogs = 4
}

/// 一只狗的存档记录（所有新增字段均可选，向后兼容旧存档）
struct DogRecord: Codable {
    var id = UUID()
    var name: String
    var look: DogLook
    var walkNeed = 0.8              // 想出门的程度（0...1）。刚领养回来就很想出去玩
    var mood = 0.7                  // 心情（0...1）
    var bond = 0.0                  // 亲密度（0...100）
    var walks = 0                   // 一共散了几次步
    var adoptedAt = Date()
    var lastWalkAt: Date?
    var needs: DogNeeds?
    var traits: [DogTrait]?
    var tricks: [DogTrick]?
    var affinities: [String: Double]?
    var treatsFed: Int?
    var brushes: Int?

    init(id: UUID = UUID(), name: String, look: DogLook, walkNeed: Double = 0.8, mood: Double = 0.7,
         bond: Double = 0.0, walks: Int = 0, adoptedAt: Date = Date(), lastWalkAt: Date? = nil,
         needs: DogNeeds? = nil, traits: [DogTrait]? = nil, tricks: [DogTrick]? = nil,
         affinities: [String: Double]? = nil, treatsFed: Int? = nil, brushes: Int? = nil) {
        self.id = id
        self.name = name
        self.look = look
        self.walkNeed = walkNeed
        self.mood = mood
        self.bond = bond
        self.walks = walks
        self.adoptedAt = adoptedAt
        self.lastWalkAt = lastWalkAt
        self.needs = needs ?? DogNeeds(walkNeed: walkNeed)
        self.traits = traits ?? DogTrait.randomPair()
        self.tricks = tricks ?? [.sit]
        self.affinities = affinities ?? [:]
        self.treatsFed = treatsFed ?? 0
        self.brushes = brushes ?? 0
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decode(String.self, forKey: .name)
        look = try c.decode(DogLook.self, forKey: .look)
        walkNeed = try c.decodeIfPresent(Double.self, forKey: .walkNeed) ?? 0.8
        mood = try c.decodeIfPresent(Double.self, forKey: .mood) ?? 0.7
        bond = try c.decodeIfPresent(Double.self, forKey: .bond) ?? 0.0
        walks = try c.decodeIfPresent(Int.self, forKey: .walks) ?? 0
        adoptedAt = try c.decodeIfPresent(Date.self, forKey: .adoptedAt) ?? Date()
        lastWalkAt = try c.decodeIfPresent(Date.self, forKey: .lastWalkAt)
        needs = try c.decodeIfPresent(DogNeeds.self, forKey: .needs) ?? DogNeeds(walkNeed: walkNeed)
        traits = try c.decodeIfPresent([DogTrait].self, forKey: .traits)
        tricks = try c.decodeIfPresent([DogTrick].self, forKey: .tricks)
        affinities = try c.decodeIfPresent([String: Double].self, forKey: .affinities)
        treatsFed = try c.decodeIfPresent(Int.self, forKey: .treatsFed)
        brushes = try c.decodeIfPresent(Int.self, forKey: .brushes)
    }
}

/// 桌面上的一只小狗：拥有独立需求、性格、情绪、技能和社交关系。
/// 这里是"身体"：状态、每帧、画面、照顾动作。
/// 想做什么事在 DogActs.swift，窗口摆放、拎起来、掉下来在 DogPhysics.swift——它们都是这个类的 extension。
@MainActor
final class Dog: PixelMouseHandler {
    /// 现在在干什么
    enum Act: Hashable, CaseIterable {
        case stand, walk, run, sit, lie, sleep, sniff, hop, bark, leash
        case playBow, bellyUp, headTilt, stretch, spin, dig, trickPaw, cuddle
        // 新加的
        case dragged        // 被你用鼠标拎着
        case falling        // 被放下来，正往下掉
        case yawn           // 打哈欠
        case scratch        // 用后腿挠耳朵
        case shake          // 甩毛
        case sneeze         // 打喷嚏
        case rollOver       // 打个滚
        case chaseTail      // 原地追尾巴
        case zoomies        // 疯跑好几趟
        case wagSit         // 坐着拼命摇尾巴
        case howl           // 仰头嚎叫
        case pant           // 跑累了喘气
        case beg            // 坐起来讨吃的
        case nudge          // 用鼻子拱地上的玩具
        case carry          // 叼着玩具走
        case drink          // 在饮水机喝水
        case sniffBowl      // 闻闻猫碗
        case follow         // 跟着鼠标走几步
        case greet          // 走过去跟猫打招呼
        case inHouse        // 在狗窝里睡觉（自己的窗口藏起来）
    }

    /// 正在跑的"差事"：走到某个地方以后要做的事
    enum Errand {
        case none
        case toy(Toy)                   // 去拱玩具
        case drink                      // 去饮水机喝水
        case bowl                       // 去闻猫碗
        case house(DogHouse)            // 回狗窝睡觉
        case greet(CatController)       // 去跟猫打招呼
    }

    let id: UUID
    var name: String
    let book: DogArtBook
    unowned let room: Playroom
    let ps = CatCanvas.pixelSize

    var needs: DogNeeds
    var walkNeed: Double {
        get { needs.walkNeed }
        set { needs.walkNeed = newValue }
    }
    var mood: Double
    var bond: Double
    var traits: Set<DogTrait>
    var learnedTricks: Set<DogTrick>
    var affinities: [String: Double]
    var emotion: Emotion = .content
    var isVisitor = false               // 送给别人后回来看你的狗：不进存档的 dogs（见 AppGiveaway.swift）
    var debugFast = false
    /// --debug-dog-acts：每个动作轮流做几秒，方便检查（见 DogActs.swift）
    var debugCycleActs = CommandLine.arguments.contains(DogDebug.flag)
    var debugIndex = -1

    /// 出去散步了：桌面上的这只先藏起来
    var isOut = false {
        didSet {
            guard isOut else { return }
            particles.removeAll()
            // 在狗窝里、叼着玩具、被拎着时出门：先把这些都收拾好
            if act != .stand { set(.stand, CACurrentMediaTime(), 1) }
            interrupt()
        }
    }
    var onClick: (@MainActor (Dog) -> Void)?
    var onRightClick: (@MainActor (Dog) -> Void)?

    var pos = CGPoint.zero              // 脚底中心，全局屏幕坐标（pt）
    var vel = CGVector.zero             // 掉下来时的速度（pt/秒）
    var touring = false                 // 正在游乐屋里玩
    var facingLeft = false
    var placed = false
    private(set) var act: Act = .stand
    var actStart: CFTimeInterval = 0
    var actUntil: CFTimeInterval = 0
    var targetX: CGFloat?
    var afterArrive: Act = .stand
    var afterArriveDuration: Double?
    var afterArriveFaceLeft: Bool?
    var errand: Errand = .none
    /// 排着队要做的小动作（比如睡醒：先打哈欠，再伸懒腰）
    var queue: [(act: Act, duration: Double)] = []
    var particles: [Particle] = []
    var nextZzzAt: CFTimeInterval = 0
    var lastPetAt: CFTimeInterval = -100
    var recentActs: [Act] = []
    var lastFloor = Floor(y: 0, minX: 0, maxX: 0)

    // 新动作用到的小状态
    var zoomLaps = 0                    // 疯跑还剩几趟
    var carried: Toy?                   // 嘴里叼着的玩具
    var nudgeToy: Toy?                  // 正在拱的玩具
    var nudged = false                  // 这一下已经拱出去了
    var nudgeChain = 0                  // 连着追了几次玩具
    var chaseToy: Toy?                  // 刚拱出去、要追上去再拱的玩具
    var wantsCarry = false              // 走到玩具那里后叼起来
    var followMoving = false            // 跟鼠标时正在走
    weak var homeHouse: DogHouse?       // 住在哪个狗窝里
    var sneezed = false
    var bounced = false
    var fallStartY: CGFloat = 0
    var lastMouse = CGPoint.zero
    var nextWatchAt: CFTimeInterval = 0
    var nextFollowAt: CFTimeInterval = 0
    var nextReactAt: CFTimeInterval = 0
    var nextBegAt: CFTimeInterval = 0
    var nextHowlNoteAt: CFTimeInterval = 0

    // 窗口和画布（见 DogPhysics.swift）
    let panel: PetPanel
    let view: PixelView
    /// 狗的画布有多大（点）。窗口比它大一圈，见 Dog.slack
    let canvasSize: NSSize
    /// 狗的画布左下角现在在屏幕上的哪里
    var canvasOrigin = NSPoint.zero
    var canvasFrame: CGRect { CGRect(origin: canvasOrigin, size: canvasSize) }
    var box: GridBox?
    var shownSignature = ""
    var isPressing = false
    var pressPoint = CGPoint.zero
    var drag = DragTracker()

    /// 窗口比狗高 10 格，给头上冒的爱心、Zzz 留地方
    static let headroom = 10

    /// 想出门了（叼着绳子等你）
    var wantsWalk: Bool { needs.wantsWalk }

    /// 当前是否空闲、可以参与多宠社交互动
    var isAvailableForSocial: Bool {
        guard placed, !isOut, !isPressing, !touring, !room.isTucked(id) else { return false }
        switch act {
        case .stand, .sit, .lie, .sniff, .wagSit: return true
        case .walk: return isIdleWalk
        default: return false
        }
    }

    /// 只是随便走走（不是去办事，也不是社交引擎叫它走的）
    var isIdleWalk: Bool {
        guard act == .walk, afterArriveDuration == nil else { return false }
        if case .none = errand { return true }
        return false
    }

    init(record r: DogRecord, room: Playroom) {
        id = r.id
        name = r.name
        book = DogArtBook(look: r.look, base: room.art.palette)
        self.room = room
        needs = r.needs ?? DogNeeds(walkNeed: r.walkNeed)
        mood = r.mood
        bond = r.bond
        traits = Set((r.traits ?? []).isEmpty ? DogTrait.randomPair() : (r.traits ?? []))
        learnedTricks = Set((r.tricks ?? []).isEmpty ? [.sit] : (r.tricks ?? []))
        affinities = r.affinities ?? [:]
        let size = NSSize(width: CGFloat(DogArtist.width) * CatCanvas.pixelSize,
                          height: CGFloat(DogArtist.height + Self.headroom) * CatCanvas.pixelSize)
        canvasSize = size
        let slack = Self.slack
        panel = PetPanel(size: NSSize(width: size.width + slack.width * 2, height: size.height + slack.height * 2),
                         level: PetPanel.Layer.cat)
        view = PixelView(frame: NSRect(origin: NSPoint(x: slack.width, y: slack.height), size: size))
        #if canImport(AppKit) && !WINSHIM
        // 窗口里放一个透明的大盒子，狗的画布是盒子里的一个小格子，可以在里面挪
        let container = NSView(frame: NSRect(origin: .zero, size: panel.frame.size))
        container.addSubview(view)
        panel.contentView = container
        #else
        panel.contentView = view
        #endif
        view.handler = self
    }

    var look: DogLook { book.look }

    /// 狗在屏幕上实际占的范围（面板弹在它上面）
    var spriteFrame: CGRect {
        guard let b = box else { return canvasFrame }
        let f = canvasFrame
        return CGRect(x: f.minX + CGFloat(b.minX) * ps, y: f.minY + CGFloat(b.minY) * ps,
                      width: CGFloat(b.width) * ps, height: CGFloat(b.height) * ps)
    }

    // MARK: - Affinity Helpers

    func affinity(with otherID: UUID) -> Double {
        affinities[otherID.uuidString] ?? 0.0
    }

    func adjustAffinity(with otherID: UUID, by delta: Double) {
        let key = otherID.uuidString
        affinities[key] = clamp((affinities[key] ?? 0.0) + delta, -1.0, 1.0)
    }

    // MARK: - 每帧

    func step(now: CFTimeInterval, dt: CGFloat, floor: Floor) {
        if !isOut {
            let pace: DogNeeds.Pace
            switch act {
            case .sleep, .cuddle, .inHouse: pace = .sleeping
            case .walk, .run, .hop, .playBow, .spin, .dig, .zoomies, .chaseTail, .rollOver, .follow, .carry, .nudge, .greet:
                pace = .active
            default: pace = .idle
            }
            needs.tick(dt: Double(dt), pace: pace, traits: traits, debugFast: debugFast)
        }
        let moodFloor = (needs.isHungry || needs.wantsPlay) ? 0.35 : 0.55
        if mood > moodFloor {
            mood = max(moodFloor, mood - Double(dt) / 2400)
        }
        updateParticles(dt: dt)
        if isOut { return }
        lastFloor = floor

        let (lo, hi) = walkRange(floor)
        if !placed {
            pos = CGPoint(x: .random(in: lo...hi), y: floor.y)
            placed = true
            set(.sit, now, 2)
        }

        if touring { return }                   // 在游乐屋里玩：位置由游乐屋管（见 Playhouse.swift）

        // 在空中 / 在窝里：不贴地面
        switch act {
        case .dragged:
            if debugCycleActs && !isPressing && now >= actUntil { startFall(now) }
            return
        case .falling:
            stepFall(now, dt: dt, floor: floor, lo: lo, hi: hi)
            return
        case .inHouse:
            stepHouse(now)
            return
        default:
            break
        }

        pos.y = floor.y
        keepInRange(now, lo: lo, hi: hi)
        updateCarried()
        watchSurroundings(now, floor: floor)

        switch act {
        case .walk, .run, .zoomies, .carry, .greet:
            stepWalk(now, dt: dt, lo: lo, hi: hi)
        case .follow:
            stepFollow(now, dt: dt, lo: lo, hi: hi)
        case .sleep, .cuddle:
            emitZzz(now)
            if now >= actUntil { wakeUp(now) }
        default:
            stepInPlace(now)
            if now >= actUntil { finish(now) }
        }
    }

    /// 狗能活动的左右范围（脚底中心）
    func walkRange(_ floor: Floor) -> (CGFloat, CGFloat) {
        let half = 9 * ps
        var lo = floor.minX + half, hi = floor.maxX - half
        if hi < lo { (lo, hi) = ((lo + hi) / 2, (lo + hi) / 2) }
        return (lo, hi)
    }

    /// 走出了活动范围（比如刚在饮水机喝完水）：离得近就走回来，太远（换了显示器）就直接放回去
    private func keepInRange(_ now: CFTimeInterval, lo: CGFloat, hi: CGFloat) {
        guard pos.x < lo - 1 || pos.x > hi + 1 else { return }
        if case .none = errand {} else { return }
        let back = min(max(pos.x, lo), hi)
        if abs(back - pos.x) > 260 {
            pos.x = back
        } else if targetX == nil && now >= actUntil {
            walk(to: back, then: .stand, now)
        }
    }

    /// 换动作。所有动作切换都走这里：顺手把叼着的玩具放下、从狗窝里出来
    func set(_ a: Act, _ now: CFTimeInterval, _ duration: Double) {
        if a != .carry { dropCarried() }
        if act == .inHouse && a != .inHouse { leaveHouseQuietly() }
        act = a
        actStart = now
        actUntil = now + duration
        if a != .nudge { nudgeToy = nil }
    }

    /// 被别的事打断：差事、排队的小动作都不要了
    func interrupt() {
        targetX = nil
        errand = .none
        queue.removeAll()
        zoomLaps = 0
        wantsCarry = false
        chaseToy = nil
        afterArriveDuration = nil
        afterArriveFaceLeft = nil
        afterArrive = .stand
        if act == .inHouse { leaveHouseQuietly() }
        dropCarried()
    }

    /// 这件事做完了：先做排队的，再看是不是调试轮播，最后才自己挑
    func finish(_ now: CFTimeInterval) {
        if act == .rollOver { facingLeft.toggle() }         // 滚了一圈，换个方向
        if !queue.isEmpty {
            let next = queue.removeFirst()
            begin(next.act, now, duration: next.duration)
            return
        }
        let (lo, hi) = walkRange(lastFloor)
        if debugCycleActs {
            debugNext(now, lo: lo, hi: hi)
        } else {
            decide(now, lo: lo, hi: hi)
        }
    }

    /// 睡醒了：打个哈欠、伸个懒腰，有时甩甩毛
    private func wakeUp(_ now: CFTimeInterval) {
        if debugCycleActs { finish(now); return }
        let r = Double.random(in: 0..<1)
        if r < 0.4 {
            queue = [(.stretch, 2.4)]
            set(.yawn, now, 1.6)
        } else if r < 0.7 {
            set(.stretch, now, 2.4)
        } else if r < 0.85 {
            queue = [(.shake, 1.1)]
            set(.yawn, now, 1.6)
        } else {
            finish(now)
        }
    }

    /// 走到目的地了
    func arrive(_ now: CFTimeInterval) {
        if case .none = errand {} else {
            arriveErrand(now)
            return
        }
        if act == .zoomies {
            nextZoomLap(now)
            return
        }
        if act == .carry {
            finishCarry(now)
            return
        }
        let next = afterArrive
        let customDur = afterArriveDuration
        let customFace = afterArriveFaceLeft
        afterArrive = .stand
        afterArriveDuration = nil
        afterArriveFaceLeft = nil
        if let f = customFace { facingLeft = f }
        switch next {
        case .sniff: set(.sniff, now, customDur ?? .random(in: 2...3.5))
        case .hop: set(.hop, now, customDur ?? 0.9)
        case .playBow: set(.playBow, now, customDur ?? 2.2)
        case .sleep: set(.sleep, now, customDur ?? .random(in: 20...40))
        case .cuddle: set(.cuddle, now, customDur ?? .random(in: 10...18))
        case .bellyUp: set(.bellyUp, now, customDur ?? 3.2)
        case .headTilt: set(.headTilt, now, customDur ?? 2.2)
        case .pant: set(.pant, now, customDur ?? .random(in: 2.5...4))
        case .wagSit: set(.wagSit, now, customDur ?? .random(in: 2.5...4))
        default: set(.stand, now, customDur ?? .random(in: 1...2.5))
        }
    }

    /// 外部社交引擎触发的互动动作
    func performSocial(_ action: Act, faceLeft: Bool, duration: Double, now: CFTimeInterval, hearts: Int = 0, sparkles: Int = 0) {
        interrupt()
        facingLeft = faceLeft
        set(action, now, duration)
        if hearts > 0 { spawnHearts(hearts) }
        if sparkles > 0 { spawnSparkles(sparkles) }
        mood = min(1.0, mood + 0.05)
        needs.playSession(amount: 0.12)
        room.requestFrame()
    }

    func walkToSocial(x: CGFloat, then action: Act, faceLeft: Bool, duration: Double, now: CFTimeInterval, run: Bool = false) {
        interrupt()
        targetX = x
        afterArrive = action
        afterArriveDuration = duration
        afterArriveFaceLeft = faceLeft
        set(run ? .run : .walk, now, 20)
        facingLeft = x < pos.x
    }

    func walk(to x: CGFloat, then next: Act, _ now: CFTimeInterval, run: Bool = false) {
        targetX = x
        afterArrive = next
        afterArriveDuration = nil
        afterArriveFaceLeft = nil
        set(run ? .run : .walk, now, 30)
        facingLeft = x < pos.x
    }

    // MARK: - 狗窝

    /// 狗窝被点了：住在里面的狗醒过来、钻出来（DogHouse 调用）
    func wakeUpInHouse() {
        guard act == .inHouse else { return }
        let now = CACurrentMediaTime()
        leaveHouse(now)
        spawnHearts(1)
        room.requestFrame()
    }

    /// 狗要离开桌面了（送人、被删掉）：从狗窝出来、放下玩具、收起窗口
    func removeFromDesk() {
        interrupt()
        panel.orderOut(nil)
    }

    // MARK: - Care Actions

    /// 被摸了：冒爱心、蹦一下或翻肚皮、心情变好；每 4 秒最多涨一次亲密度
    func pet() {
        let now = CACurrentMediaTime()
        interrupt()
        spawnHearts(3)
        mood = min(1, mood + 0.1)
        needs.playSession(amount: 0.08)
        if now - lastPetAt > 4 { bond = min(100, bond + 1) }
        lastPetAt = now
        let r = Double.random(in: 0..<1)
        if traits.contains(.cuddly) || traits.contains(.goofy) {
            set(r < 0.4 ? .bellyUp : (r < 0.7 ? .hop : .rollOver), now, r < 0.7 ? 1.8 : 2.4)
        } else if r < 0.3 {
            set(.wagSit, now, 2.2)
        } else {
            set(.hop, now, 0.9)
        }
        room.requestFrame()
    }

    func feedTreat() {
        let now = CACurrentMediaTime()
        interrupt()
        needs.feedTreat()
        mood = min(1.0, mood + (traits.contains(.foodie) ? 0.18 : 0.12))
        bond = min(100, bond + 1.5)
        spawnHearts(4)
        set(.hop, now, 1.2)
        queue = [(.wagSit, 2.4)]
        room.requestFrame()
    }

    func brushCoat() {
        let now = CACurrentMediaTime()
        interrupt()
        needs.brushCoat()
        mood = min(1.0, mood + 0.14)
        bond = min(100, bond + 1.5)
        spawnSparkles(3)
        spawnHearts(2)
        set(.sit, now, 3.0)
        queue = [(.shake, 1.1)]                    // 梳完甩甩毛
        room.requestFrame()
    }

    func bellyRub() {
        let now = CACurrentMediaTime()
        interrupt()
        needs.playSession(amount: 0.35)
        mood = min(1.0, mood + 0.16)
        bond = min(100, bond + 1.5)
        spawnHearts(4)
        set(.bellyUp, now, 3.6)
        room.requestFrame()
    }

    /// Practices a trick (learning a new one if bond threshold is met) and returns the trick performed.
    @discardableResult
    func practiceTrick() -> (trick: DogTrick, newlyLearned: Bool) {
        let now = CACurrentMediaTime()
        interrupt()
        let newlyLearned: Bool
        let trick: DogTrick
        if let next = DogEmotionEngine.nextLearnableTrick(bond: bond, learned: learnedTricks) {
            learnedTricks.insert(next)
            trick = next
            newlyLearned = true
            bond = min(100, bond + 3)
        } else {
            trick = learnedTricks.randomElement() ?? .sit
            newlyLearned = false
            bond = min(100, bond + 1)
        }
        needs.playSession(amount: 0.22)
        mood = min(1.0, mood + 0.12)
        spawnSparkles(newlyLearned ? 5 : 2)
        spawnHearts(newlyLearned ? 4 : 2)
        switch trick {
        case .sit: set(.sit, now, 2.5)
        case .paw: set(.trickPaw, now, 2.8)
        case .spin: set(.spin, now, 2.0)
        case .playBow: set(.playBow, now, 2.6)
        case .rollOver: set(.rollOver, now, 2.6)
        }
        room.requestFrame()
        return (trick, newlyLearned)
    }

    /// 散步回来：开心地冒一串爱心，坐下
    func welcomeHome() {
        let now = CACurrentMediaTime()
        interrupt()
        spawnHearts(4)
        set(.sit, now, 4)
        queue = [(.shake, 1.1), (.wagSit, 2.5)]
    }

    // MARK: - 画

    func render(now: CFTimeInterval, hidden: Bool) {
        guard !hidden, !isOut, placed, act != .inHouse else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        let key = Self.spriteKey(act: act, t: now - actStart, duration: actUntil - actStart, now: now,
                                 facingLeft: facingLeft, moving: isMovingNow)
        let sprite = book.sprite(key)
        let cx = CGFloat(key.facingLeft ? DogArtist.width - DogArtist.centerX : DogArtist.centerX)
        canvasOrigin = NSPoint(x: (pos.x - cx * ps).rounded(), y: (pos.y - CGFloat(DogArtist.foot) * ps).rounded())
        placeCanvas()
        if !panel.isVisible { panel.orderFrontRegardless() }

        let toyKind = carried?.kind
        let signature = "\(key)|\(toyKind?.rawValue ?? "")"
        if signature != shownSignature || !particles.isEmpty {
            var items = [DrawItem(image: sprite.image, x: 0, y: 0)]
            if let kind = toyKind {
                // 嘴里叼着的玩具（和猫叼玩具一样画在嘴边）
                let icon = room.art.cropped(ToyKey(kind: kind, facingLeft: key.facingLeft))
                items.append(DrawItem(image: icon.image, x: (sprite.mouth.x - CGFloat(icon.box.width) / 2).rounded(),
                                      y: (sprite.mouth.y - CGFloat(icon.box.height) / 2).rounded()))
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

    // MARK: - 爱心、星光、Zzz、叫声

    func spawnHearts(_ count: Int) {
        let b = box ?? GridBox(minX: 8, minY: 2, maxX: 28, maxY: 20)
        let midX = CGFloat(b.minX + b.maxX) / 2
        for i in 0..<count {
            particles.append(Particle(kind: .heart, x: midX - 3.5 + .random(in: -5...5), y: CGFloat(b.maxY) - 2,
                                      vx: .random(in: -1.5...1.5), vy: .random(in: 6...9),
                                      age: -CGFloat(i) * 0.18, life: .random(in: 1.0...1.4)))
        }
    }

    func spawnSparkles(_ count: Int) {
        let b = box ?? GridBox(minX: 8, minY: 2, maxX: 28, maxY: 20)
        let midX = CGFloat(b.minX + b.maxX) / 2
        for i in 0..<count {
            particles.append(Particle(kind: .sparkle, x: midX + .random(in: -6...6), y: CGFloat(b.maxY) - 1,
                                      vx: .random(in: -2...2), vy: .random(in: 4...7),
                                      age: -CGFloat(i) * 0.14, life: 0.9))
        }
    }

    /// 甩毛时四处飞的小水珠
    func spawnDrops(_ count: Int) {
        let b = box ?? GridBox(minX: 8, minY: 2, maxX: 28, maxY: 20)
        for i in 0..<count {
            let left = i % 2 == 0
            let x = left ? CGFloat(b.minX) - 1 : CGFloat(b.maxX) - 1
            particles.append(Particle(kind: .drop, x: x, y: CGFloat(b.minY + b.maxY) / 2 + .random(in: -2...3),
                                      vx: left ? .random(in: -9 ... -4) : .random(in: 4...9), vy: .random(in: 3...7),
                                      age: -CGFloat(i / 2) * 0.12, life: 0.6))
        }
    }

    func emitZzz(_ now: CFTimeInterval) {
        guard now >= nextZzzAt, let b = box else { return }
        nextZzzAt = now + 2.2
        let x = facingLeft ? CGFloat(b.minX) - 1 : CGFloat(b.maxX) - 5
        particles.append(Particle(kind: .zzz, x: x, y: CGFloat(b.maxY) - 1,
                                  vx: facingLeft ? -1.2 : 1.2, vy: 2.6, age: 0, life: 2.8))
    }

    func emitNote() {
        let b = box ?? GridBox(minX: 8, minY: 2, maxX: 28, maxY: 20)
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

    func pixelRightMouseDown(_ view: PixelView, with event: NSEvent) {
        onRightClick?(self)
    }
}
