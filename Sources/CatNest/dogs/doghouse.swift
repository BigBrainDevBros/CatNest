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

/// 狗窝的存档：买了没有、升到几级、你把它拖到了哪里
struct DogHouseState: Codable {
    var level = 1                   // 几级（级数越高住得下越多狗）
    var offsetX: Double? = nil      // 你拖动过的话，离默认位置多远
}

/// 狗窝：放在地上的一个小房子，狗困了会钻进去睡觉。
///
/// - 在小鱼干商店里买，可以升到 3 级：1 级住 1 只，2 级住 2 只，3 级住 4 只
/// - 默认放在地面右边（碗的左边），按住可以左右拖着换位置
/// - 狗在里面睡觉时，门口露出它的脑袋，还会冒 Zzz
/// - 点一下：里面有狗就叫醒它们（冒爱心）；没狗就晃一晃
/// - 右键：打开商店（可以升级）
///
/// 样子和尺寸在 DogHouseArt.swift，商店和存档在 AppDogHouse.swift。
@MainActor
final class DogHouse: PixelMouseHandler {
    unowned let room: Playroom
    var state: DogHouseState {
        didSet { roster.capacity = capacity }
    }
    /// 一格像素多大（全屏小屋里会放大，见 RoomLayout.swift）
    var ps: CGFloat { room.buildingPixel }

    init(room: Playroom, state: DogHouseState) {
        self.room = room
        var s = state
        s.level = DogHouseRules.clampLevel(s.level)
        self.state = s
        roster = HouseRoster(capacity: DogHouseRules.capacity(level: s.level))
        let size = NSSize(width: CGFloat(DogHouseArt.canvas.w) * CatCanvas.pixelSize,
                          height: CGFloat(DogHouseArt.canvas.h) * CatCanvas.pixelSize)
        panel = PetPanel(size: size, level: PetPanel.Layer.toys)
        view = PixelView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = view
        view.handler = self
    }

    // MARK: - 狗要用到的接口

    private var roster: HouseRoster<Dog>
    /// 住在里面的狗
    var occupants: [Dog] { roster.members }
    /// 最多住几只
    var capacity: Int { DogHouseRules.capacity(level: state.level) }
    var hasRoom: Bool { roster.hasRoom }
    /// 门口中心的 x（屏幕坐标）：狗走到这里再钻进去。两个门的话，指向下一只狗会住的那个门
    var doorX: CGFloat {
        let s = DogHouseArt.spec(level: level)
        let next = min(occupants.count, capacity - 1)
        let slot = DogHouseArt.slot(level: level, index: max(0, next), count: next + 1)
        let d = s.doors[min(slot.door, s.doors.count - 1)]
        let mid = CGFloat(d.x0 + d.x1 + 1) / 2
        return pos.x + (mid - CGFloat(DogHouseArt.cx)) * ps
    }

    /// 狗钻进去了（之后它自己的窗口藏起来，由狗窝在门口画它）
    func enter(_ dog: Dog) {
        guard roster.add(dog) else { return }
        nextZzzAt = CACurrentMediaTime() + 0.8
        Log.debug("\(dog.name) 钻进了狗窝（\(occupants.count)/\(capacity)）")
        room.requestFrame()
    }

    /// 狗出来了
    func leave(_ dog: Dog) {
        guard roster.contains(dog) else { return }
        roster.remove(dog)
        Log.debug("\(dog.name) 从狗窝里出来了")
        room.requestFrame()
    }

    // MARK: - 其他

    var level: Int { state.level }
    var isFull: Bool { level >= DogHouseRules.maxLevel }
    /// 已经放到地上了（刚买的那一帧还没摆好）
    private(set) var placed = false
    var pos = CGPoint.zero                  // 底边中点（屏幕坐标）

    /// 狗窝被拖到了新位置（AppDelegate 用来存档）
    var onMoved: (@MainActor () -> Void)?
    /// 右键狗窝（AppDelegate 打开商店）
    var onRightClick: (@MainActor (CGRect) -> Void)?
    /// 点狗窝叫醒了里面的狗（AppDelegate 记日记）
    var onWoke: (@MainActor ([Dog]) -> Void)?

    private let panel: PetPanel
    private let view: PixelView
    private var velY: CGFloat = 0
    private var sliding = false
    private var ground = Floor(y: 0, minX: 0, maxX: 0)
    private var particles: [Particle] = []
    private var nextZzzAt: CFTimeInterval = 0
    private var wobbleUntil: CFTimeInterval = 0
    private var wokeUntil: CFTimeInterval = 0       // 刚被叫醒：门口的狗睁着眼
    private var baseLevel = 0
    private var baseImage: CGImage?
    private var mask: PixelGrid?                    // 狗窝本身的样子，用来判断鼠标点没点在上面
    private var peekCache: [String: CGImage] = [:]
    private var shownSignature = ""

    private var isPressing = false
    private var pressPoint = CGPoint.zero
    private var dragging = false
    private var grabDX: CGFloat = 0

    /// 在门口能看见的狗（出去散步的不算）
    private var sleepers: [Dog] { occupants.filter { !$0.isOut } }

    /// 狗窝一半宽（含屋檐），pt
    var halfWidth: CGFloat { CGFloat(DogHouseArt.spec(level: level).half + DogHouseArt.overhang) * ps }

    var isDragged: Bool { dragging }
    var isMoving: Bool { dragging || sliding }

    /// 需要的帧率：拖动 / 滑动 60；晃动、冒爱心 30；只有 Zzz 在飘 6；否则不需要
    var wantsFPS: Double {
        if isMoving { return 60 }
        let now = CACurrentMediaTime()
        let busy = now < wobbleUntil || now < wokeUntil || particles.contains { $0.kind != .zzz }
        if busy { return 30 }
        if !particles.isEmpty || !sleepers.isEmpty { return 6 }
        return 0
    }

    /// 画布左下角在屏幕上的位置
    private var origin: CGPoint {
        CGPoint(x: pos.x - CGFloat(DogHouseArt.cx) * ps, y: pos.y - CGFloat(DogHouseArt.foot) * ps)
    }

    /// 狗窝在屏幕上占的范围（商店面板弹在它上面）
    var frame: CGRect {
        let top = CGFloat(DogHouseArt.topRow(level: level) - DogHouseArt.foot + 1) * ps
        return CGRect(x: pos.x - halfWidth, y: pos.y, width: halfWidth * 2, height: top)
    }

    // MARK: - 位置

    /// 默认位置：地面最右边（喂食碗的左边），离柜子、爬架都远
    private func homeX(_ g: Floor) -> CGFloat { g.maxX - halfWidth - 2 * ps }

    /// 能放的范围
    private func range(_ g: Floor) -> (lo: CGFloat, hi: CGFloat) {
        let lo = g.minX + halfWidth
        return (lo, max(lo, g.maxX - halfWidth))
    }

    private func wantX(_ g: Floor) -> CGFloat {
        let r = range(g)
        let offset = CGFloat(state.offsetX ?? 0)
        return clamp(homeX(g) + offset, r.lo, r.hi)
    }

    // MARK: - 升级

    /// 升一级：住得下更多狗，晃一下、冒星星
    func upgrade() {
        guard !isFull else { return }
        state.level += 1
        celebrate()
        Log.debug("狗窝升到了 \(level) 级，能住 \(capacity) 只")
    }

    /// 刚买 / 刚升级：晃一下，屋顶冒星星
    func celebrate() {
        let now = CACurrentMediaTime()
        wobbleUntil = now + 0.6
        let s = DogHouseArt.spec(level: level)
        let lo = CGFloat(s.roofLeft), hi = CGFloat(s.roofRight)
        let y0 = CGFloat(s.wallTop)
        for _ in 0..<14 {
            let p = Particle(kind: .sparkle, x: CGFloat.random(in: lo...hi), y: y0 + CGFloat.random(in: -6...8),
                             vx: CGFloat.random(in: -4...4), vy: CGFloat.random(in: 3...9),
                             age: -CGFloat.random(in: 0...0.4), life: 1.1)
            particles.append(p)
        }
        room.requestFrame()
    }

    /// 切换房间主题后重画
    func invalidateArt() {
        baseImage = nil
        baseLevel = 0
        shownSignature = ""
    }

    /// 一键整理：把狗窝中心摆到 x
    func place(centerX x: CGFloat, ground: Floor) {
        state.offsetX = Double(x - homeX(ground))
    }

    // MARK: - 每帧

    func step(now: CFTimeInterval, dt: CGFloat, ground g: Floor) {
        ground = g
        // 被送走的狗不在家里了，从名单里去掉
        let dogs = room.dogs
        roster.prune { d in dogs.contains { $0 === d } }

        let want = wantX(g)
        if !placed {
            pos = CGPoint(x: want, y: g.y)
            placed = true
        }
        var dx: CGFloat = 0
        if !dragging {
            dx = want - pos.x
            let slide = 300 * dt
            pos.x = abs(dx) <= slide ? want : pos.x + (dx > 0 ? slide : -slide)
        }
        if pos.y > g.y + 0.5 {                      // 地面变低（进了全屏）：掉下去
            velY -= Physics.gravity * dt
            pos.y = max(g.y, pos.y + velY * dt)
            if pos.y == g.y { velY = 0 }
        } else {
            pos.y = g.y
            velY = 0
        }
        sliding = abs(dx) > 0.5 || velY != 0

        // 有狗在里面睡觉：门口时不时冒一个 Zzz
        let inside = sleepers
        if !inside.isEmpty && now >= nextZzzAt && now >= wokeUntil {
            nextZzzAt = now + 1.6
            spawnZzz(inside.count)
        }
        if !particles.isEmpty {
            for i in particles.indices {
                particles[i].age += dt
                if particles[i].age > 0 {
                    particles[i].x += particles[i].vx * dt
                    particles[i].y += particles[i].vy * dt
                }
            }
            particles.removeAll { $0.age >= $0.life }
        }
    }

    /// 从某一只睡着的狗头上冒一个 Zzz
    private func spawnZzz(_ count: Int) {
        let i = Int.random(in: 0..<count)
        let slot = DogHouseArt.slot(level: level, index: i, count: count)
        let d = DogHouseArt.spec(level: level).doors[slot.door]
        let side: CGFloat = Bool.random() ? 1 : -1
        let x = CGFloat(d.midX - 2) + side * CGFloat.random(in: 2...5)
        let p = Particle(kind: .zzz, x: x, y: CGFloat(d.top - 3), vx: side * 1.2, vy: 2.6, age: 0, life: 2.4)
        particles.append(p)
    }

    /// 从门口冒几颗爱心
    private func spawnHearts(_ count: Int) {
        let doors = DogHouseArt.spec(level: level).doors
        for i in 0..<count {
            let d = doors[i % doors.count]
            let x = CGFloat(d.midX) - 2.5 + CGFloat.random(in: -4...4)
            let p = Particle(kind: .heart, x: x, y: CGFloat(d.top - 2), vx: CGFloat.random(in: -1.5...1.5),
                             vy: CGFloat.random(in: 6...9), age: -CGFloat(i) * 0.18, life: CGFloat.random(in: 1.0...1.4))
            particles.append(p)
        }
    }

    // MARK: - 画

    func render(now: CFTimeInterval, hidden: Bool) {
        guard !hidden, placed else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        let o = origin
        let frameOrigin = NSPoint(x: o.x.rounded(), y: o.y.rounded())
        panel.fit(view, cells: DogHouseArt.canvas, pixel: ps)
        if panel.frame.origin != frameOrigin { panel.setFrameOrigin(frameOrigin) }
        if !panel.isVisible { panel.orderFrontRegardless() }

        if baseLevel != level || baseImage == nil {
            let g = DogHouseArt.draw(level: level)
            mask = g
            baseImage = g.makeImage(palette: room.art.palette)
            baseLevel = level
        }
        // 晃动只挪画里的东西，不挪窗口
        let wob: Int = now < wobbleUntil ? (Int(now * 16) % 2 == 0 ? 1 : -1) : 0
        let peeks = peekImages(now)
        let keys: [String] = peeks.map { $0.key }
        let signature = "\(level)|\(wob)|\(particles.isEmpty)|" + keys.joined(separator: ",")
        if signature != shownSignature || !particles.isEmpty {
            shownSignature = signature
            let shift = CGFloat(wob)
            var items: [DrawItem] = []
            if let img = baseImage { items.append(DrawItem(image: img, x: shift, y: 0)) }
            for p in peeks { items.append(DrawItem(image: p.image, x: shift, y: 0)) }
            for p in particles where p.age >= 0 {
                let fade: CGFloat = max(0, 1 - pow(p.age / p.life, 3))
                items.append(DrawItem(image: room.art.particle(p.kind), x: floor(p.x) + shift, y: floor(p.y), alpha: fade))
            }
            view.items = items
            view.needsDisplay = true
        }
        panel.updatePassThrough(force: isPressing, pixel: ps) { [weak self] x, y in self?.isSolid(x, y) ?? false }
    }

    /// 门口每只狗的样子（睡着闭眼、一起一伏；刚被叫醒睁着眼）
    private func peekImages(_ now: CFTimeInterval) -> [(key: String, image: CGImage)] {
        let inside = sleepers
        let n = inside.count
        let awake = now < wokeUntil
        var out: [(key: String, image: CGImage)] = []
        for (i, dog) in inside.enumerated() {
            let slot = DogHouseArt.slot(level: level, index: i, count: n)
            let left = DogHouseArt.facesLeft(place: slot.place, together: slot.together)
            let pose: DogPose = awake ? .lie : .sleep
            let t: Double = awake ? now * 2 : now * 1.2 + Double(i) * 0.4
            let frame = Int(t) % 2
            let key = "\(dog.id)|\(level)|\(slot.door)|\(slot.place)|\(slot.together)|\(awake)|\(frame)"
            if let img = peekCache[key] {
                out.append((key, img))
                continue
            }
            let grid = DogArtist.draw(DogKey(pose: pose, frame: frame, facingLeft: left), breed: dog.look.breed)
            let clipped = DogHouseArt.peek(level: level, door: slot.door, place: slot.place, together: slot.together, dog: grid)
            let img = clipped.makeImage(palette: dog.book.palette)
            if peekCache.count > 48 { peekCache.removeAll() }
            peekCache[key] = img
            out.append((key, img))
        }
        return out
    }

    private func isSolid(_ x: Int, _ y: Int) -> Bool {
        guard let m = mask else { return false }
        return m[x, y] != .clear
    }

    // MARK: - 鼠标

    func pixelMouseDown(_ v: PixelView, at p: CGPoint) {
        isPressing = true
        pressPoint = p
        grabDX = p.x - pos.x
        dragging = false
    }

    /// 按住拖动：整个狗窝左右挪（里面的狗也跟着走）
    func pixelMouseDragged(_ v: PixelView, to p: CGPoint) {
        guard isPressing else { return }
        if !dragging {
            guard abs(p.x - pressPoint.x) > 6 else { return }
            dragging = true
        }
        let r = range(ground)
        pos.x = clamp(p.x - grabDX, r.lo, r.hi)
        state.offsetX = Double(pos.x - homeX(ground))
        room.requestFrame()
    }

    func pixelMouseUp(_ v: PixelView, at p: CGPoint) {
        guard isPressing else { return }
        isPressing = false
        if dragging {
            dragging = false
            Log.debug("狗窝挪到了新位置")
            onMoved?()
            room.requestFrame()
            return
        }
        guard hypot(p.x - pressPoint.x, p.y - pressPoint.y) < 6 else { return }
        clicked()
    }

    func pixelRightMouseDown(_ v: PixelView, with event: NSEvent) {
        onRightClick?(frame)
    }

    /// 点狗窝：有狗就叫醒（冒爱心），没狗就晃一晃
    func clicked() {
        let now = CACurrentMediaTime()
        let inside = sleepers
        if inside.isEmpty {
            wobbleUntil = now + 0.35
        } else {
            wokeUntil = now + 2.5
            spawnHearts(2 + inside.count)
            // 先抄一份名单：狗醒了可能马上调用 leave，名单会变
            for dog in inside { dog.wakeUpInHouse() }
            onWoke?(inside)
            Log.debug("敲了敲狗窝，叫醒了 \(inside.map(\.name).joined(separator: "、"))")
        }
        room.requestFrame()
    }
}
