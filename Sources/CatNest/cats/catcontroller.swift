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

/// 飘在空中的小东西（爱心、Zzz、音符、泡泡……）。坐标单位是像素格，相对所在窗口的左下角。
struct Particle {
    enum Kind { case heart, zzz, note, leaf, sparkle, bubble, bigBubble, pop, laserDot, fish, gloom, drop }
    var kind: Kind
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var age: CGFloat        // 负数 = 还没出现（用来让几颗爱心错开时间冒出来）
    var life: CGFloat
}

/// 猫的"大脑 + 身体"：主循环、画面、鼠标。
/// 物理在 CatPhysics.swift，行为决策在 CatBehavior.swift，玩玩具在 CatPlay.swift——它们都是这个类的 extension。
@MainActor
final class CatController: NSObject, PixelMouseHandler {

    // MARK: - 外观

    let id: UUID
    var name: String
    let sex: Sex
    let coat: Coat
    /// 成长阶段。didSet：每次被赋新值后自动执行，这里用来重画猫
    var stage: LifeStage {
        didSet { if stage != oldValue { rebuildArt() } }
    }
    var equippedAccessory: Accessory? {
        didSet { if equippedAccessory != oldValue { rebuildArt(); requestFrame() } }
    }
    var onRightClick: (@MainActor () -> Void)?     // 右键猫：弹出信息面板
    var onPetClick: (@MainActor (CatController) -> Void)?   // 单击摸了一下（连点两下 = 击掌，见 AppInteractions.swift）
    weak var room: Playroom?            // 柜子和玩具
    var debugSleepOnLand = false
    var debugFast = false               // --debug-fast：动作时间缩短、更爱跳（测试用）
    var debugPlayKind: ToyKind?         // --debug-play：落地后马上去玩这个玩具

    // MARK: - 显示 / 隐藏

    weak var loop: GameLoop?            // 总循环（见 GameLoop.swift）
    var courtshipCount = 0              // 和伴侣蹭了几次（满 3 次生小猫，只记在妈妈身上）
    var kidCount = 0                    // 这只猫一共生过几个孩子（只是记一笔；限制是每一对最多 2 只）
    var breedReadyAt = 0.0              // 陪伴时钟走到这个读数之后才能再生小猫
    var isShowing: Bool { !(loop?.hidesEverything ?? false) && !isTucked }
    /// 被单独藏起来了（见 DeskThing.swift）
    var isTucked: Bool { room?.isTucked(id) ?? false }

    // MARK: - 窗口与画面

    private let panel: PetPanel
    /// 猫的画布有多大（点）。窗口比它大一圈，见 slack
    private let canvasSize: NSSize
    /// 猫的画布左下角现在在屏幕上的哪里
    private var canvasOrigin = NSPoint.zero
    private var canvasFrame: CGRect { CGRect(origin: canvasOrigin, size: canvasSize) }
    #if canImport(AppKit) && !WINSHIM
    /// 窗口比画布左右各宽 160 点、上下各高 48 点：猫在里面走动时只挪里面的画布，窗口不动，
    /// 快走出去了才把窗口挪一次。每挪一次窗口 macOS 的 WindowManager 都要重新算一遍，
    /// 一秒挪 60 次能让它占掉三成 CPU，整台电脑都跟着卡。
    static let slack = NSSize(width: 160, height: 48)
    #else
    static let slack = NSSize.zero          // Windows 没有这个问题，窗口照旧跟着猫走
    #endif
    private let view: PixelView
    let book: SpriteBook
    let ps = CatCanvas.pixelSize

    // MARK: - 状态（物理和行为的 extension 会读写这些）

    var activity: Activity = .airborne
    var surface: Surface = .ground
    var pos = CGPoint.zero              // 猫脚底中心，全局屏幕坐标（单位 pt）
    var vel = CGVector.zero             // 速度（pt/秒）
    var facingLeft = false
    var activityStart: CFTimeInterval = 0
    var activityEnd: CFTimeInterval = 0
    var pendingLaunch: JumpPlan?        // 蹲完之后要跳去哪
    var pendingJumpWindow: CGWindowID?  // 走到窗口附近后要跳上去
    var pendingClimb = false            // 走到柜子附近后要跳上去
    var treeGoal: Int?                  // 想去猫爬架的哪个地方（一层一层蹦上去，见 CatTreeBehavior.swift）
    var pendingTreeWalk = false         // 正走向猫爬架，到了就往上蹦
    var pendingScratch = false          // 正走向剑麻柱，到了就磨爪子
    var wantsCondo = false              // 正往猫窝里跳
    var isStray = false                 // 来串门的流浪猫（不是你家的，见 AppStray.swift）
    var isLeaving = false               // 流浪猫正要走：走到头就坐着等，不再找别的事做
    var touring = false                 // 正在游乐屋里玩
    var inCondo = false                 // 躲在猫窝里（看不见，门口露出眼睛）
    var ignoreTreeSpot: Int?            // 刚从爬架的这一层跳起来：这次别又落回它上面
    weak var pendingStation: Station?   // 正走向的碗 / 饮水机
    weak var usingStation: Station?     // 正在吃 / 喝的碗 / 饮水机
    weak var pendingTreat: TreatStick?  // 正跑过去要吃的猫条
    weak var kibble: TreatStick?        // 正在吃的那撮猫粮（你从碗里抓给它的）
    var actQueue: [Act] = []            // 排着队要做的小动作（吃完猫条的庆祝、睡醒后的哈欠）
    var nextActFxAt: CFTimeInterval = 0 // 下一次冒爱心 / 音符的时间
    var onEvent: (@MainActor (CatEvent) -> Void)?   // 发生了值得记一笔的事（记日记、发小鱼干）
    var ownerHabitsProvider: (() -> OwnerHabits?)?
    var onOwnerHabit: (@MainActor (Bool) -> Void)?  // true = bellyRub, false = stroke
    var traits: Set<Trait> = []         // 性格（见 Journal.swift）
    var quirk: Quirk?
    var emotion: Emotion = .content
    var affinities: [String: Double] = [:]
    var lastPlayedToy: ToyKind?
    var recentlyStartledUntil: CFTimeInterval = 0
    var recentlyPraisedUntil: CFTimeInterval = 0
    var favToy: ToyKind?                // 最爱的玩具
    var wasDragged = false              // 刚被你拎过（胆小的猫落地后会躲起来）
    var onAte: (@MainActor () -> Void)? // 吃了一顿（AppDelegate 用来记"喂过几次"）
    var nextJumpAllowed: CFTimeInterval = 0
    var ignoreWindowID: CGWindowID?     // 从这个窗口跳下/掉下时，别又落回它身上
    var skipPerchesDuringFall = false   // 主动跳回地面时，别被下方窗口/柜子/爬架截胡

    // 状态和亲密度（见 CatNeeds.swift）
    var needs = Needs()
    var zoomiesLeft = 0                 // 疯跑还剩几趟
    var pendingVisit = false            // 正走向鼠标，到了就坐下陪你
    var pendingAttraction: Attraction?  // 正走向一个好奇点（鱼缸、蛇……见 Attraction.swift）
    var thoughtKind: Particle.Kind?     // 头顶正在冒的小图（小鱼 / 乌云）
    var thoughtUntil: CFTimeInterval = 0
    var nextThoughtAt: CFTimeInterval = 0
    var lastPetBondAt: CFTimeInterval = -100

    // 玩玩具（见 CatPlay.swift）
    var play: PlaySession?
    var carrying: Toy?                  // 嘴里叼着的玩具
    var inBox: Toy?                     // 正待在里面的纸箱

    // 随成长阶段变化的尺寸（pt）
    var halfWidth: CGFloat = 30
    var catHeight: CGFloat = 60
    var gripHeight: CGFloat = 50        // 被拎起来时，鼠标到脚底的距离

    // 窗口快照：下落时用来判断能不能落到某个窗口顶上
    var snapshot: [WindowInfo] = []
    var snapshotTime: CFTimeInterval = -100
    var lastCoverCheck: CFTimeInterval = 0
    var followBoostUntil: CFTimeInterval = 0   // 趴着的窗口在动 → 临时提高帧率

    // MARK: - 动画

    var particles: [Particle] = []
    var happyUntil: CFTimeInterval = 0
    var nextZzzAt: CFTimeInterval = 0
    private var blinkUntil: CFTimeInterval = 0
    private var nextBlinkAt: CFTimeInterval = 0
    private(set) var currentBox: GridBox?
    private var hitOffsetY: CGFloat = 0
    private var lastSignature = ""

    // MARK: - 鼠标

    var isPressing = false
    private var pressPoint = CGPoint.zero
    private var drag = DragTracker()

    // 更多互动（见 CatInteract.swift）
    var pressStart: CFTimeInterval = 0
    var stroking = false                // 正在被顺毛（按住不动）
    var strokeTicks = 0
    var nextStrokeAt: CFTimeInterval = 0
    var dizzy = false                   // 被甩晕了，落地后冒星星
    var shakeTimes: [CFTimeInterval] = []
    var lastDragX: CGFloat = 0
    var lastDragRight = false
    var lastMouse = CGPoint.zero
    var teaseTime = 0.0                 // 鼠标在旁边快速晃了多久
    var nextTeaseAt: CFTimeInterval = 0
    weak var pendingFriend: CatController?   // 正走向的另一只猫
    var thoughtEvery = 1.4
    var recentChoices: [String] = []

    init(id: UUID, name: String, sex: Sex, coat: Coat, stage: LifeStage) {
        self.id = id
        self.name = name
        self.sex = sex
        self.coat = coat
        self.stage = stage
        book = SpriteBook(artist: CatArtist(coat: coat, dims: stage.dims))
        let size = NSSize(width: CGFloat(CatCanvas.width) * CatCanvas.pixelSize,
                          height: CGFloat(CatCanvas.height) * CatCanvas.pixelSize)
        canvasSize = size
        let slack = Self.slack
        panel = PetPanel(size: NSSize(width: size.width + slack.width * 2, height: size.height + slack.height * 2),
                         level: PetPanel.Layer.cat)
        view = PixelView(frame: NSRect(origin: NSPoint(x: slack.width, y: slack.height), size: size))
        super.init()
        #if canImport(AppKit) && !WINSHIM
        // 窗口里放一个透明的大盒子，猫的画布是盒子里的一个小格子，可以在里面挪
        let box = NSView(frame: NSRect(origin: .zero, size: panel.frame.size))
        box.addSubview(view)
        panel.contentView = box
        #else
        panel.contentView = view
        #endif
        view.handler = self
        rebuildArt()
    }

    // MARK: - 给 AppDelegate 用的接口

    func start() {
        let now = CACurrentMediaTime()
        nextJumpAllowed = now + 8
        spawn(now)
    }

    /// 流浪猫走了：把窗口收起来
    func dismiss() {
        panel.orderOut(nil)
    }

    /// 长大了：冒一串爱心
    func celebrate() {
        spawnHearts(6)
        requestFrame()
    }

    /// 显示器插拔、分辨率变化
    func screensChanged() {
        let onSomeScreen = NSScreen.screens.contains { $0.frame.insetBy(dx: -2, dy: -2).contains(pos) }
        if !onSomeScreen {
            dropPlans()
            cleanupPlay()
            skipPerchesDuringFall = false
            spawn(CACurrentMediaTime())
        }
        requestFrame()
    }

    /// 状态变了：让总循环立刻跑一帧，并重新决定帧率
    func requestFrame() {
        loop?.requestFrame()
    }

    // MARK: - 每一帧（由 GameLoop 调用）

    func step(now: CFTimeInterval, dt: CGFloat) {
        updateBlink(now)
        tickNeeds(dt: dt)
        if touring {                                // 在游乐屋里玩：位置由游乐屋管（见 Playhouse.swift）
            updateParticles(dt: dt)
            return
        }
        updateInteractions(now, dt)
        updateTreatChase(now)
        if let kind = debugPlayKind, activity != .airborne, case .ground = surface {
            debugPlayKind = nil
            debugPlay(kind, now)
        }
        switch activity {
        case .dragged:
            break                                   // 位置由鼠标事件直接更新
        case .airborne:
            integrate(dt: dt, now: now)
            if play != nil { playAirTick(now) }     // 跳起来扑泡泡 / 够羽毛
        case .walking(let targetX):
            stepWalking(targetX: targetX, dt: dt, now: now)
        case .playing:
            stepPlay(now: now, dt: dt)
        case .crouching:
            guard stayOnSurface(now) else { break }
            if now >= activityEnd {
                if let plan = pendingLaunch {
                    pendingLaunch = nil
                    launch(plan, now)
                } else {
                    chooseNextActivity(now)
                }
            }
        default:                                    // 坐、舔毛、趴、睡、吃、翻肚皮
            guard stayOnSurface(now) else { break }
            if activity == .sleeping { emitZzz(now) }
            actTick(now)
            emitThought(now)
            if now >= activityEnd { finishActivity(now) }
        }
        updateParticles(dt: dt)
    }

    /// 这只猫需要的帧率：动起来 60fps，发呆 20fps，睡觉 4fps
    func desiredFPS(_ now: CFTimeInterval) -> Double {
        var fps: Double
        switch activity {
        case .dragged, .airborne, .walking, .crouching: fps = 60
        case .playing:
            switch play?.phase {
            case .inBox: fps = 10
            case .approach, .carry, .watch: fps = (play?.moving ?? true) ? 60 : 30
            case .leaping, .windup: fps = 60
            default: fps = 24                   // 原地拍、闻、磨爪子、打滚
            }
        case .sleeping: fps = 4
        case .acting, .treating: fps = 30
        default: fps = 20
        }
        if now < followBoostUntil { fps = 60 }
        if stroking || isPressing || !particles.isEmpty { fps = max(fps, 30) }
        return fps
    }

    // MARK: - 画面

    private func rebuildArt() {
        book.update(artist: CatArtist(coat: coat, dims: stage.dims, accessory: equippedAccessory))
        let stand = book.sprite(SpriteKey(pose: .stand)).box
        let sit = book.sprite(SpriteKey(pose: .sit)).box
        halfWidth = CGFloat(stand.width) * ps / 2
        catHeight = CGFloat(max(stand.maxY, sit.maxY) - CatCanvas.footY + 1) * ps
        gripHeight = CGFloat(book.artist.gripY - CatCanvas.footY) * ps + ps / 2
        lastSignature = ""
    }

    private func spriteKey(_ now: CFTimeInterval) -> SpriteKey {
        let t = now - activityStart
        var key = SpriteKey(pose: .sit, frame: 0,
                            eyesClosed: now < blinkUntil || now < happyUntil,
                            facingLeft: facingLeft)
        let tailSway = Int(now / 0.9) % 2
        switch activity {
        case .walking:
            key.pose = .walk; key.frame = Int(t * (zoomiesLeft > 0 ? 14 : 8)) % 4
        case .sitting:
            key.pose = .sit; key.frame = tailSway
        case .licking:
            key.pose = .lick; key.frame = Int(t * 3) % 4; key.eyesClosed = true
        case .loafing:
            key.pose = .loaf; key.frame = tailSway
        case .sleeping:
            key.pose = .sleep; key.frame = Int(now / 1.4) % 2; key.eyesClosed = true
        case .eating:
            key.pose = .sniff; key.frame = Int(t * 4) % 2; key.eyesClosed = true     // 低头吃 / 喝
        case .crouching:
            key.pose = .crouch; key.frame = Int(t * 6) % 2
        case .airborne:
            key.pose = .leap; key.eyesClosed = false
        case .dragged:
            key.pose = .dangle; key.frame = Int(now * 3) % 2; key.eyesClosed = false
        case .playing:
            playSpriteKey(&key, now)
        case .rolling:
            key.pose = .roll; key.frame = Int(t * 5) % 2; key.eyesClosed = true
        case .treating:
            key.pose = .treat; key.frame = Int(t * 5) % 2; key.eyesClosed = true
        case .acting(let act):
            actSpriteKey(&key, act, now)
        }
        return key
    }

    func render(now: CFTimeInterval) {
        guard isShowing else {                  // 隐藏了
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        if !panel.isVisible { panel.orderFrontRegardless() }      // 显示，但不激活我们的 App
        let key = spriteKey(now)
        let sprite = book.sprite(key)

        // 画布跟着猫走（取整到整点，像素才清楚）；窗口只在画布快出界时才挪
        canvasOrigin = NSPoint(x: (pos.x - canvasSize.width / 2).rounded(),
                               y: (pos.y - CGFloat(CatCanvas.footY) * ps).rounded())
        placeCanvas()

        // 一层一层画：箱子后半边 → 猫 → 叼着的玩具 → 箱子前半边 → 爱心等
        var items: [DrawItem] = []
        var catY: CGFloat = 0
        let boxX = CGFloat(CatCanvas.centerX - ToyKind.box.canvas.w / 2)
        if inBox != nil, let art = room?.art {
            items.append(DrawItem(image: art.sprite(ToyKey(kind: .box, variant: .boxBack)).image, x: boxX, y: 0))
            catY = 1                                // 猫坐在箱子底上，抬高一格
        }
        // 小动作会让整只猫挪几格（原地蹦、扭屁股）；别蹦出画布
        var off = actOffset(now)
        if case .tree(let id, _) = surface, id == CatTree.hammockID, let tree = room?.tree {
            off.x += CGFloat(tree.hammockSway(now))              // 躺在吊床上：跟着吊床晃
        }
        off.y = min(off.y, CGFloat(max(0, CatCanvas.height - 2 - sprite.box.maxY)))
        catY += off.y
        if !inCondo { items.append(DrawItem(image: sprite.image, x: off.x, y: catY)) }   // 在猫窝里：只看得到冒出来的 Zzz
        var treatStep = -1
        if activity == .treating, let a = sprite.anchor, let art = room?.art {
            // 嘴边的猫条：越吃越短
            let p = (now - activityStart) / max(0.05, activityEnd - activityStart)
            treatStep = min(2, Int(p * 3))
            let img = art.mouthStick(step: treatStep, facingLeft: facingLeft)
            items.append(DrawItem(image: img, x: facingLeft ? a.x - CGFloat(img.width) + 1.5 : a.x - 1.5,
                                  y: a.y - CGFloat(img.height) + 1.5 + catY))
        }
        if let toy = carrying, let a = sprite.anchor, let art = room?.art {
            let icon = art.cropped(ToyKey(kind: toy.kind, facingLeft: facingLeft))
            items.append(DrawItem(image: icon.image, x: (a.x - CGFloat(icon.box.width) / 2).rounded(),
                                  y: (a.y - CGFloat(icon.box.height) / 2).rounded() + catY))
        }
        if inBox != nil, let art = room?.art {
            items.append(DrawItem(image: art.sprite(ToyKey(kind: .box, variant: .boxFront)).image, x: boxX, y: 0))
        }
        for p in particles where p.age >= 0 {
            let image = p.kind == .heart ? book.heart : (p.kind == .zzz ? book.zzz : (room?.art.particle(p.kind) ?? book.heart))
            items.append(DrawItem(image: image, x: floor(p.x), y: floor(p.y), alpha: max(0, 1 - pow(p.age / p.life, 3))))
        }

        // 画面没变就不重画（睡觉时省电）
        let signature = "\(key)|\(off.x)|\(inCondo)|\(treatStep)|\(catY)|\(carrying?.kind.rawValue ?? "")|\(particles.count)"
        if signature != lastSignature || !particles.isEmpty {
            view.items = items
            view.needsDisplay = true
            lastSignature = signature
        }
        currentBox = sprite.box
        hitOffsetY = catY
        panel.updatePassThrough(hitBox: inCondo ? nil : sprite.box, offsetY: catY,
                                origin: canvasOrigin, force: isPressing || activity == .dragged)
    }

    /// 把猫的画布放到 canvasOrigin：画布还在窗口里面就只挪画布；出界了才挪窗口（让画布回到正中间）
    private func placeCanvas() {
        let inner = canvasFrame
        if !panel.frame.contains(inner) {
            panel.setFrameOrigin(NSPoint(x: inner.minX - Self.slack.width, y: inner.minY - Self.slack.height))
        }
        #if canImport(AppKit) && !WINSHIM
        let local = NSPoint(x: inner.minX - panel.frame.minX, y: inner.minY - panel.frame.minY)
        if view.frame.origin != local { view.setFrameOrigin(local) }
        #endif
    }

    /// 屏幕上的点 p 是不是落在猫身上（往猫身上扔玩具时用），边缘放宽 3 格
    func isUnder(_ p: CGPoint) -> Bool {
        guard isShowing, panel.isVisible, !inCondo, let box = currentBox else { return false }
        let f = canvasFrame
        let gx = Int(floor((p.x - f.minX) / ps)), gy = Int(floor((p.y - f.minY) / ps - hitOffsetY))
        return box.contains(gx, gy, margin: 3)
    }

    private func updateBlink(_ now: CFTimeInterval) {
        if now >= nextBlinkAt {
            blinkUntil = now + 0.16
            nextBlinkAt = now + .random(in: 2.5...6)
        }
    }

    // MARK: - 爱心和 Zzz

    func spawnHearts(_ count: Int) {
        let box = currentBox ?? book.sprite(SpriteKey(pose: .sit)).box
        let midX = CGFloat(box.minX + box.maxX) / 2
        for i in 0..<count {
            particles.append(Particle(kind: .heart,
                                      x: midX - 3.5 + .random(in: -5...5),
                                      y: CGFloat(box.maxY) - 2 + hitOffsetY,
                                      vx: .random(in: -1.5...1.5),
                                      vy: .random(in: 6...9),
                                      age: -CGFloat(i) * 0.18,
                                      life: .random(in: 1.0...1.4)))
        }
    }

    func emitZzz(_ now: CFTimeInterval) {
        guard now >= nextZzzAt, let box = currentBox else { return }
        nextZzzAt = now + 1.8
        let x = facingLeft ? CGFloat(box.minX) - 2 : CGFloat(box.maxX) - 4
        particles.append(Particle(kind: .zzz, x: x, y: CGFloat(box.maxY) - 1 + hitOffsetY,
                                  vx: facingLeft ? -1.2 : 1.2, vy: 2.6, age: 0, life: 2.8))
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

    // MARK: - 鼠标：拎起来 / 单击 / 按住顺毛 / 滚轮揉肚皮

    func pixelMouseDown(_ view: PixelView, at p: CGPoint) {
        let now = CACurrentMediaTime()
        isPressing = true
        pressPoint = p
        pressStart = now
        stroking = false
        drag.reset(p, now)
        loop?.refreshTimer(now)
    }

    func pixelMouseDragged(_ view: PixelView, to p: CGPoint) {
        guard isPressing else { isPressing = false; return }
        let now = CACurrentMediaTime()
        if activity != .dragged {
            guard hypot(p.x - pressPoint.x, p.y - pressPoint.y) > 4 else { return }   // 抖一下不算拖
            stroking = false
            beginDrag(now)
            lastDragX = p.x
            shakeTimes.removeAll()
            dizzy = false
            loop?.refreshTimer(now)
        }
        pos = CGPoint(x: p.x, y: p.y - gripHeight)      // 拎着后颈
        drag.add(p, now)
        trackShake(p, now)
        render(now: now)
    }

    func pixelMouseUp(_ view: PixelView, at p: CGPoint) {
        guard isPressing else { isPressing = false; return }
        isPressing = false
        let now = CACurrentMediaTime()
        if activity == .dragged {
            if let tree = room?.tree, tree.exists, tree.isOnCondoDoor(p),
               tree.occupant(of: CatTree.condoID, except: self) == nil {
                droppedIntoCondo(now)                   // 放进猫窝
                requestFrame()
                return
            }
            if let tree = room?.tree, tree.exists {
                // 脚比某一层稍微低一点点松手，也算放到那一层上（不然很难对准）
                for s in tree.spots where s.kind != .condo {
                    guard let r = tree.rect(of: s.id) else { continue }
                    if pos.y < r.y, pos.y > r.y - 6 * ps, pos.x > r.minX - halfWidth * 0.5, pos.x < r.maxX + halfWidth * 0.5 {
                        pos.y = r.y + 1
                        break
                    }
                }
            }
            release(throwVelocity: drag.throwVelocity, now)
        } else if stroking {
            stroking = false                            // 刚才是在顺毛，松手不算"单击"
        } else {
            petted(now)
            onPetClick?(self)
        }
        requestFrame()
    }

    /// 滚轮在猫身上滚：揉肚皮
    func pixelScroll(_ view: PixelView, deltaY: CGFloat) {
        if abs(deltaY) > 0.5 { bellyRub(CACurrentMediaTime()) }
    }

    /// 右键点猫：弹出信息面板
    func pixelRightMouseDown(_ view: PixelView, with event: NSEvent) {
        onRightClick?()
    }

    /// 猫在屏幕上实际占的范围（面板弹在它上面）
    var spriteFrame: CGRect {
        guard let box = currentBox else { return canvasFrame }
        let f = canvasFrame
        return CGRect(x: f.minX + CGFloat(box.minX) * ps, y: f.minY + (CGFloat(box.minY) + hitOffsetY) * ps,
                      width: CGFloat(box.width) * ps, height: CGFloat(box.height) * ps)
    }

    /// 面板上的头像：坐着的样子（跟着毛色和成长阶段变）
    func portrait() -> CGImage? {
        let s = book.sprite(SpriteKey(pose: .sit))
        let b = s.box
        return s.image.cropping(to: CGRect(x: b.minX, y: CatCanvas.height - 1 - b.maxY, width: b.width, height: b.height))
    }
}
