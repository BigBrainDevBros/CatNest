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

/// 家里最多养几只：猫和狗加起来 6 只，同一种最多 4 只
enum Household {
    static let maxPets = 6
    static let maxPerKind = 4
}

/// 一只狗的存档记录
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
}

/// 桌面上的一只小狗：在 Dock 上走来走去、坐着、趴着、睡觉、闻闻猫。
/// 想出门的时候会叼着牵引绳坐在那儿等你，点它就带它去散步（散步的窗口在 WalkPanel.swift）。
/// 不带它出去也不会怎样，它只是一直叼着绳子等你。
@MainActor
final class Dog: PixelMouseHandler {
    /// 现在在干什么
    enum Act { case stand, walk, run, sit, lie, sleep, sniff, hop, bark, leash }

    let id: UUID
    var name: String
    let book: DogArtBook
    unowned let room: Playroom
    let ps = CatCanvas.pixelSize

    var walkNeed: Double
    var mood: Double
    var bond: Double
    var debugFast = false
    /// 出去散步了：桌面上的这只先藏起来
    var isOut = false {
        didSet { if isOut { particles.removeAll() } }
    }
    var onClick: (@MainActor (Dog) -> Void)?
    var onRightClick: (@MainActor (Dog) -> Void)?

    var pos = CGPoint.zero              // 脚底中心，全局屏幕坐标（pt）
    private(set) var facingLeft = false
    private var placed = false
    private(set) var act: Act = .stand
    private var actStart: CFTimeInterval = 0
    private var actUntil: CFTimeInterval = 0
    private var targetX: CGFloat?
    private var afterArrive: Act = .stand
    private var particles: [Particle] = []
    private var nextZzzAt: CFTimeInterval = 0
    private var lastPetAt: CFTimeInterval = -100

    private let panel: PetPanel
    private let view: PixelView
    private var box: GridBox?
    private var shownSignature = ""
    private var isPressing = false
    private var pressPoint = CGPoint.zero

    /// 窗口比狗高 10 格，给头上冒的爱心、Zzz 留地方
    private static let headroom = 10

    /// 想出门了（叼着绳子等你）
    var wantsWalk: Bool { walkNeed >= 0.7 }

    init(record r: DogRecord, room: Playroom) {
        id = r.id
        name = r.name
        book = DogArtBook(look: r.look, base: room.art.palette)
        self.room = room
        walkNeed = r.walkNeed
        mood = r.mood
        bond = r.bond
        let size = NSSize(width: CGFloat(DogArtist.width) * CatCanvas.pixelSize,
                          height: CGFloat(DogArtist.height + Self.headroom) * CatCanvas.pixelSize)
        panel = PetPanel(size: size, level: PetPanel.Layer.cat)
        view = PixelView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = view
        view.handler = self
    }

    var look: DogLook { book.look }

    /// 狗在屏幕上实际占的范围（面板弹在它上面）
    var spriteFrame: CGRect {
        guard let b = box else { return panel.frame }
        let f = panel.frame
        return CGRect(x: f.minX + CGFloat(b.minX) * ps, y: f.minY + CGFloat(b.minY) * ps,
                      width: CGFloat(b.width) * ps, height: CGFloat(b.height) * ps)
    }

    /// 需要的帧率：跑跳 30，坐着站着 8，趴着睡觉 3
    func desiredFPS(hidden: Bool) -> Double {
        if hidden || isOut { return 0 }
        if !particles.isEmpty || isPressing { return 30 }
        switch act {
        case .walk, .run, .hop, .bark: return 30
        case .stand, .sit, .sniff, .leash: return 8
        case .lie, .sleep: return 3
        }
    }

    // MARK: - 每帧

    func step(now: CFTimeInterval, dt: CGFloat, floor: Floor) {
        // 想出门的程度慢慢涨：5 个小时从 0 涨满（--debug-fast 时 90 秒）
        if !isOut {
            walkNeed = min(1, walkNeed + Double(dt) / (debugFast ? 90 : 5 * 3600))
        }
        mood += (0.6 - mood) * min(1, Double(dt) / 1800)        // 心情慢慢回到"普通"，不会越来越差
        updateParticles(dt: dt)
        if isOut { return }

        let half = 9 * ps
        var lo = floor.minX + half, hi = floor.maxX - half
        if hi < lo { (lo, hi) = ((lo + hi) / 2, (lo + hi) / 2) }
        if !placed {
            pos = CGPoint(x: .random(in: lo...hi), y: floor.y)
            placed = true
            set(.sit, now, 2)
        }
        // 贴着地面；地面变了（全屏、Dock 变宽变窄）就跟着挪
        pos.y = floor.y
        if pos.x < lo || pos.x > hi { pos.x = min(max(pos.x, lo), hi) }

        switch act {
        case .walk, .run:
            guard let tx = targetX.map({ min(max($0, lo), hi) }) else { decide(now, lo: lo, hi: hi); break }
            let dx = tx - pos.x
            let speed = (act == .run ? 30 : 12) * ps
            if abs(dx) <= speed * dt {
                pos.x = tx
                targetX = nil
                arrive(now)
            } else {
                pos.x += dx > 0 ? speed * dt : -speed * dt
                facingLeft = dx < 0
            }
        case .sleep:
            emitZzz(now)
            if now >= actUntil { decide(now, lo: lo, hi: hi) }
        default:
            if now >= actUntil { decide(now, lo: lo, hi: hi) }
        }
    }

    private func set(_ a: Act, _ now: CFTimeInterval, _ duration: Double) {
        act = a
        actStart = now
        actUntil = now + duration
    }

    /// 走到目的地了
    private func arrive(_ now: CFTimeInterval) {
        let next = afterArrive
        afterArrive = .stand
        switch next {
        case .sniff: set(.sniff, now, .random(in: 2...3.5))
        case .hop: set(.hop, now, 0.8)
        default: set(.stand, now, .random(in: 1...2.5))
        }
    }

    /// 这件事做完了，挑下一件
    private func decide(_ now: CFTimeInterval, lo: CGFloat, hi: CGFloat) {
        let m = NSEvent.mouseLocation
        let mouseNear = abs(m.x - pos.x) < 90 && m.y > pos.y - 20 && m.y < pos.y + 120

        // 想出门：叼着绳子坐着等，偶尔叫一声
        if wantsWalk {
            if mouseNear { facingLeft = m.x < pos.x }
            if act != .bark && Double.random(in: 0..<1) < 0.22 {
                set(.bark, now, 1.2)
                emitNote()
            } else {
                set(.leash, now, .random(in: 5...9))
            }
            return
        }
        // 鼠标就在旁边：转过来，坐下看着你摇尾巴
        if mouseNear && Double.random(in: 0..<1) < 0.5 {
            facingLeft = m.x < pos.x
            set(.sit, now, .random(in: 3...5))
            return
        }
        let r = Double.random(in: 0..<1)
        if r < 0.35 {
            // 走到别处。有时候去闻闻一只猫
            let groundCats = room.cats.filter { $0.isShowing && abs($0.pos.y - pos.y) < 4 }
            if let cat = groundCats.randomElement(), Double.random(in: 0..<1) < 0.35 {
                let side: CGFloat = cat.pos.x > pos.x ? -1 : 1
                walk(to: cat.pos.x + side * 14 * ps, then: .sniff, now)
            } else {
                walk(to: .random(in: lo...hi), then: .stand, now)
            }
        } else if r < 0.55 {
            set(.sit, now, .random(in: 4...8))
        } else if r < 0.7 {
            set(.lie, now, .random(in: 6...12))
        } else if r < 0.8 {
            set(.sleep, now, .random(in: 20...45))
        } else if r < 0.9 {
            set(.sniff, now, .random(in: 2...3))
        } else {
            // 一阵小疯跑，跑完蹦一下
            walk(to: .random(in: lo...hi), then: .hop, now, run: true)
        }
    }

    private func walk(to x: CGFloat, then next: Act, _ now: CFTimeInterval, run: Bool = false) {
        targetX = x
        afterArrive = next
        set(run ? .run : .walk, now, 30)
        facingLeft = x < pos.x
    }

    /// 被摸了：冒爱心、蹦一下、心情变好；每 4 秒最多涨一次亲密度
    func pet() {
        let now = CACurrentMediaTime()
        spawnHearts(3)
        mood = min(1, mood + 0.1)
        if now - lastPetAt > 4 { bond = min(100, bond + 1) }
        lastPetAt = now
        targetX = nil
        set(.hop, now, 0.8)
        room.requestFrame()
    }

    /// 散步回来：开心地冒一串爱心，坐下
    func welcomeHome() {
        let now = CACurrentMediaTime()
        spawnHearts(4)
        targetX = nil
        set(.sit, now, 4)
    }

    // MARK: - 画

    private func spriteKey(_ now: CFTimeInterval) -> DogKey {
        let t = now - actStart
        var key = DogKey(pose: .stand, frame: 0, facingLeft: facingLeft)
        switch act {
        case .stand: key.pose = .stand; key.frame = Int(now * 2) % 2
        case .walk: key.pose = .walk; key.frame = Int(now * 8) % 4
        case .run: key.pose = .run; key.frame = Int(now * 12) % 4
        case .sit: key.pose = .sit; key.frame = Int(now * 3) % 2
        case .lie: key.pose = .lie; key.frame = Int(now) % 2
        case .sleep: key.pose = .sleep; key.frame = Int(now * 1.2) % 2
        case .sniff: key.pose = .sniff; key.frame = Int(now * 3) % 2
        case .hop: key.pose = .hop; key.frame = Int(t * 6) % 2
        case .bark: key.pose = .bark; key.frame = Int(t * 5) % 2
        case .leash: key.pose = .leash; key.frame = Int(now * 3) % 2
        }
        return key
    }

    func render(now: CFTimeInterval, hidden: Bool) {
        guard !hidden, !isOut, placed else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        let key = spriteKey(now)
        let sprite = book.sprite(key)
        // 朝左时画布左右翻过来了，中心线也跟着变
        let cx = CGFloat(facingLeft ? DogArtist.width - DogArtist.centerX : DogArtist.centerX)
        let origin = NSPoint(x: (pos.x - cx * ps).rounded(), y: (pos.y - CGFloat(DogArtist.foot) * ps).rounded())
        if panel.frame.origin != origin { panel.setFrameOrigin(origin) }
        if !panel.isVisible { panel.orderFrontRegardless() }

        let signature = "\(key)"
        if signature != shownSignature || !particles.isEmpty {
            var items = [DrawItem(image: sprite.image, x: 0, y: 0)]
            for p in particles where p.age >= 0 {
                items.append(DrawItem(image: room.art.particle(p.kind), x: p.x.rounded(.down), y: p.y.rounded(.down),
                                      alpha: max(0, 1 - pow(p.age / p.life, 3))))
            }
            view.items = items
            view.needsDisplay = true
            shownSignature = signature
        }
        box = sprite.box
        panel.updatePassThrough(hitBox: sprite.box, force: isPressing)
    }

    // MARK: - 爱心、Zzz、叫声

    private func spawnHearts(_ count: Int) {
        let b = box ?? GridBox(minX: 8, minY: 2, maxX: 28, maxY: 20)
        let midX = CGFloat(b.minX + b.maxX) / 2
        for i in 0..<count {
            particles.append(Particle(kind: .heart, x: midX - 3.5 + .random(in: -5...5), y: CGFloat(b.maxY) - 2,
                                      vx: .random(in: -1.5...1.5), vy: .random(in: 6...9),
                                      age: -CGFloat(i) * 0.18, life: .random(in: 1.0...1.4)))
        }
    }

    private func emitZzz(_ now: CFTimeInterval) {
        guard now >= nextZzzAt, let b = box else { return }
        nextZzzAt = now + 2.2
        let x = facingLeft ? CGFloat(b.minX) - 1 : CGFloat(b.maxX) - 5
        particles.append(Particle(kind: .zzz, x: x, y: CGFloat(b.maxY) - 1,
                                  vx: facingLeft ? -1.2 : 1.2, vy: 2.6, age: 0, life: 2.8))
    }

    /// 汪一声：冒个小音符
    private func emitNote() {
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

    // MARK: - 鼠标：单击摸它（想出门时就是带它出去），右键弹面板

    func pixelMouseDown(_ view: PixelView, at p: CGPoint) {
        isPressing = true
        pressPoint = p
    }

    func pixelMouseDragged(_ view: PixelView, to p: CGPoint) {}

    func pixelMouseUp(_ view: PixelView, at p: CGPoint) {
        guard isPressing else { return }
        isPressing = false
        if hypot(p.x - pressPoint.x, p.y - pressPoint.y) < 8 { onClick?(self) }
    }

    func pixelRightMouseDown(_ view: PixelView, with event: NSEvent) {
        onRightClick?(self)
    }
}
