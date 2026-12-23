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

/// 喂食碗和自动饮水机。放在地面最右边，单击就加满。
/// 猫饿了 / 渴了会自己走过来用，每次用掉一份。
/// 按住碗往外拖，可以抓出一撮猫粮亲手喂猫。
///
/// 在商店里可以升级：
/// - 喂食碗 → 自动喂食器（碗左边多一个储粮仓）。碗吃空了，粮仓会自己往碗里补满一碗；等级越高，粮仓能存的碗数越多。
/// - 饮水机 → 大水箱。等级越高水箱越高，一箱水能喝的次数越多。
@MainActor
final class Station: PixelMouseHandler {
    enum Kind { case food, water }

    let kind: Kind
    unowned let room: Playroom
    let ps = CatCanvas.pixelSize

    /// 碗 / 水箱里还剩多少（0...1）
    var level: Double
    /// 升级到了几级（0 = 没升级）。喂食碗最多 5 级，饮水机最多 3 级
    var upgrade: Int {
        didSet { shownKey = "" }
    }
    /// 自动喂食器的粮仓里还有几碗粮（只有喂食碗用）
    var stock: Double

    static func maxUpgrade(_ kind: Kind) -> Int { kind == .food ? 5 : 3 }
    /// 喂食器每一级的粮仓能存几碗
    static let feederCapacity = [0, 4, 8, 12, 18, 25]
    /// 粮仓能存几碗（没买喂食器就是 0）
    var capacity: Int { kind == .food ? Self.feederCapacity[min(upgrade, Self.maxUpgrade(.food))] : 0 }

    /// 猫每次用掉多少：一碗粮够吃 4 顿；一箱水够喝 6 次，水箱每升一级多 6 次
    var portion: Double { kind == .food ? 0.25 : 1.0 / Double(6 * (upgrade + 1)) }
    var isEmpty: Bool { level < portion - 0.001 }
    /// 正在用（或正走过来要用）的猫
    weak var user: CatController?

    var pos = CGPoint.zero              // 底边中点（碗的正中间）
    private var velY: CGFloat = 0
    private var placed = false
    private(set) var isMoving = false
    private var wiggleUntil: CFTimeInterval = 0
    private var dispenseAt: CFTimeInterval?       // 碗空了：过一会儿粮仓往碗里补粮

    private let panel: PetPanel
    private let view: PixelView
    private var box: GridBox?
    private var shownKey = ""
    private var isPressing = false
    private var pressPoint = CGPoint.zero
    private var scoop: TreatStick?      // 这次按住从碗里抓出来的一撮猫粮

    init(kind: Kind, room: Playroom, level: Double, upgrade: Int = 0, stock: Double = 0) {
        self.kind = kind
        self.room = room
        self.level = min(max(level, 0), 1)
        self.upgrade = min(max(upgrade, 0), Self.maxUpgrade(kind))
        self.stock = max(0, stock)
        // 窗口按满级的大小建，升级时就不用改窗口大小了（空的地方鼠标会穿过去）
        let (w, h) = Self.canvas(kind, upgrade: Self.maxUpgrade(kind))
        let size = NSSize(width: CGFloat(w) * CatCanvas.pixelSize, height: CGFloat(h) * CatCanvas.pixelSize)
        panel = PetPanel(size: size, level: PetPanel.Layer.toys)
        view = PixelView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = view
        view.handler = self
        self.stock = min(self.stock, Double(capacity))
    }

    var name: String { kind == .food ? (upgrade > 0 ? "自动喂食器" : "喂食碗") : "饮水机" }
    var halfWidth: CGFloat { (kind == .food ? 6 : 5.5) * ps }
    /// 画出来的东西在屏幕上占的范围（教程气泡要指着它）
    var frame: CGRect {
        guard let b = box else { return panel.frame }
        let f = panel.frame
        return CGRect(x: f.minX + CGFloat(b.minX) * ps, y: f.minY + CGFloat(b.minY) * ps,
                      width: CGFloat(b.width) * ps, height: CGFloat(b.height) * ps)
    }
    /// 最左边伸到哪（喂食器的粮仓在碗左边，玩具别滚进去）
    var leftEdge: CGFloat { pos.x - CGFloat(Self.anchor(kind)) * ps + CGFloat(box?.minX ?? 0) * ps }
    /// 最高点（猫条架子要挂在它上面）
    var topY: CGFloat { pos.y + CGFloat(Self.topRow(kind, upgrade: upgrade) - ToyArtist.foot + 1) * ps }
    var isAnimating: Bool { isMoving || CACurrentMediaTime() < wiggleUntil || dispenseAt != nil }

    /// 这只猫现在能不能来用（别的猫正在用、或者正走过来，就不能）
    func isFree(for cat: CatController) -> Bool {
        guard let u = user, u !== cat else { return true }
        return !(u.pendingStation === self || u.usingStation === self)
    }

    func consume() {
        level = max(0, level - portion)
        scheduleDispense()
    }

    /// 单击加满。有喂食器的话，粮仓也顺便装满
    func refill() {
        level = 1
        if kind == .food { stock = Double(capacity) }
        dispenseAt = nil
        wiggleUntil = CACurrentMediaTime() + 0.35
    }

    /// 刚升级：碗 / 水箱和粮仓都装满，晃一下
    func didUpgrade() {
        shownKey = ""
        refill()
        wiggleUntil = CACurrentMediaTime() + 0.6
    }

    /// 碗里不够一顿了，粮仓里还有粮：1 秒后"咔哒"一声补满一碗
    private func scheduleDispense() {
        guard kind == .food, upgrade > 0, dispenseAt == nil, isEmpty, stock >= 0.05 else { return }
        dispenseAt = CACurrentMediaTime() + 1.0
    }

    /// 贴着地面；地面变了（全屏、Dock 变宽变窄）就跟着挪
    func step(now: CFTimeInterval, dt: CGFloat, x: CGFloat, groundY: CGFloat) {
        if !placed {
            pos = CGPoint(x: x, y: groundY)
            placed = true
        }
        let dx = x - pos.x
        let slide = 300 * dt
        pos.x = abs(dx) <= slide ? x : pos.x + (dx > 0 ? slide : -slide)
        if pos.y > groundY + 0.5 {
            velY -= Physics.gravity * dt
            pos.y = max(groundY, pos.y + velY * dt)
            if pos.y == groundY { velY = 0 }
        } else {
            pos.y = groundY
            velY = 0
        }
        isMoving = abs(dx) > 0.5 || velY != 0

        scheduleDispense()                           // 读存档后碗本来就是空的，也要补
        if let t = dispenseAt, now >= t {
            dispenseAt = nil
            let need = 1 - level
            let take = min(need, stock)
            if take > 0 {
                stock -= take
                level += take
                wiggleUntil = now + 0.5
                Log.debug(String(format: "自动喂食器补了一碗粮，粮仓还剩 %.1f 碗", stock))
                for cat in room.cats { cat.noticeRefill(self, now) }
            }
        }
    }

    func render(now: CFTimeInterval, hidden: Bool) {
        guard !hidden else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        let wiggle: CGFloat = now < wiggleUntil ? (Int(now * 16) % 2 == 0 ? 1 : -1) : 0
        let origin = NSPoint(x: (pos.x - CGFloat(Self.anchor(kind)) * ps + wiggle).rounded(),
                             y: (pos.y - CGFloat(ToyArtist.foot) * ps).rounded())
        if panel.frame.origin != origin { panel.setFrameOrigin(origin) }
        if !panel.isVisible { panel.orderFrontRegardless() }

        // 剩余量分成几档来画，档位变了才重画
        let steps = kind == .food ? 3 : Self.tankRows(upgrade) - 1
        let step = level <= 0.01 ? 0 : max(1, Int((level * Double(steps)).rounded()))
        let stockStep = capacity > 0 ? Int((stock / Double(capacity) * Double(Self.windowRows(upgrade))).rounded(.up)) : 0
        let key = "\(step)|\(upgrade)|\(stockStep)"
        if key != shownKey {
            shownKey = key
            let grid = Self.draw(kind, step: step, upgrade: upgrade, stockStep: stockStep)
            box = grid.boundingBox
            view.items = [DrawItem(image: grid.makeImage(palette: room.art.palette), x: 0, y: 0)]
            view.needsDisplay = true
        }
        panel.updatePassThrough(hitBox: box, force: isPressing)
    }

    // MARK: - 画

    /// 画布大小（格）
    static func canvas(_ kind: Kind, upgrade: Int) -> (w: Int, h: Int) {
        kind == .food ? (26, 12 + 5 + 3 * 5 + 4) : (15, 22 + 5 * upgrade)
    }

    /// 画布上哪一格的左边线对准 pos.x（碗 / 水盆的正中间）
    static func anchor(_ kind: Kind) -> Double { kind == .food ? 18 : 7.5 }

    /// 喂食器粮仓的高度（格）；越升级越高
    static func hopperRows(_ upgrade: Int) -> Int { 5 + 3 * upgrade }
    /// 粮仓上透明小窗的高度（能看见里面还有多少粮）
    static func windowRows(_ upgrade: Int) -> Int { max(1, hopperRows(upgrade) - 2) }
    /// 饮水机水箱的高度（格）
    static func tankRows(_ upgrade: Int) -> Int { 12 + 5 * upgrade }

    /// 画出来的最高一行
    static func topRow(_ kind: Kind, upgrade: Int) -> Int {
        let foot = ToyArtist.foot
        switch kind {
        case .food: return upgrade > 0 ? foot + 2 + hopperRows(upgrade) + 2 : foot + 5
        case .water: return foot + 4 + tankRows(upgrade) + 2
        }
    }

    /// step = 碗 / 水箱的档位（0 = 空）；stockStep = 粮仓小窗里画几行粮
    static func draw(_ kind: Kind, step: Int, upgrade: Int = 0, stockStep: Int = 0) -> PixelGrid {
        let (w, h) = canvas(kind, upgrade: kind == .food ? maxUpgrade(.food) : upgrade)
        var g = PixelGrid(width: w, height: h)
        let foot = ToyArtist.foot
        switch kind {
        case .food:
            let cx = Int(anchor(.food))
            if upgrade > 0 {                        // 先画碗后面的粮仓，再把碗盖在前面
                var hopper = Part()
                let left = cx - 15, right = cx - 7          // 粮仓宽 9 格，在碗的左边
                let bottom = foot + 2, top = bottom + hopperRows(upgrade) - 1
                hopper.rect(left + 1, foot, right - 1, foot + 1, .plasticDark)       // 底座
                let winL = left + 2, winR = right - 2
                hopper.roundRect(left, bottom, right, top, radius: 0) { x, y in
                    let row = y - bottom - 1                 // 小窗从粮仓第二行开始
                    if x >= winL && x <= winR && row >= 0 && row < windowRows(upgrade) {
                        if row < stockStep { return (x + y) % 2 == 0 ? .food : .foodLight }
                        return x == winL ? .bubbleShine : .bubble
                    }
                    if x == right { return .plasticDark }   // 右边一条阴影
                    return .plastic
                }
                hopper.rect(left - 1, top + 1, right + 1, top + 1, .plasticDark)     // 盖子
                hopper.rect(left + 3, top + 2, right - 3, top + 2, .gold)            // 盖子上的小把手
                hopper.rect(right + 1, foot + 3, right + 2, foot + 3, .plasticDark)  // 出粮口，通到碗里
                hopper.add(right + 3, foot + 3, .plasticDark)
                g.stamp(hopper, outline: .full)
                // 等级小灯：几级亮几颗
                for i in 0..<min(upgrade, 5) { g[left + 2 + i % 5, bottom] = .goldLight }
            }
            var p = Part()                          // 蓝色的碗，猫粮堆得越高表示越多
            p.rect(cx - 4, foot, cx + 3, foot, .bowlDark)
            p.rect(cx - 5, foot + 1, cx + 4, foot + 1, .bowl)
            p.rect(cx - 5, foot + 2, cx + 4, foot + 2, .bowlRim)
            let rows = [(cx - 4, cx + 3), (cx - 3, cx + 2), (cx - 1, cx)]
            for i in 0..<min(step, 3) {
                for x in rows[i].0...rows[i].1 { p.add(x, foot + 3 + i, (x + i) % 2 == 0 ? .food : .foodLight) }
            }
            g.stamp(p, outline: .full)
        case .water:                                // 下面是接水的小盆，上面是透明水箱，水位看得见
            let cx = w / 2
            let rows = tankRows(upgrade)
            var p = Part()
            p.rect(cx - 6, foot, cx + 5, foot, .plasticDark)
            p.rect(cx - 6, foot + 1, cx + 5, foot + 2, .plastic)
            p.rect(cx - 5, foot + 3, cx + 4, foot + 3, step > 0 ? .bubble : .plasticDark)
            // 大水箱更宽一点
            let half = upgrade > 0 ? 4 : 3
            p.roundRect(cx - half, foot + 4, cx + half - 1, foot + 3 + rows, radius: 0) { x, y in
                if upgrade > 0 && (y - foot - 4) % 5 == 4 && x == cx - half { return .plasticDark }   // 刻度线
                return y - (foot + 4) < step ? .bubble : .bubbleShine
            }
            p.rect(cx - 2, foot + 4 + rows, cx + 1, foot + 5 + rows, .plasticDark)
            g.stamp(p, outline: .full)
        }
        return g
    }

    // MARK: - 鼠标

    func pixelMouseDown(_ view: PixelView, at p: CGPoint) {
        isPressing = true
        pressPoint = p
    }

    /// 按住碗往外拖：抓出一撮猫粮（一顿的量，碗里不够一顿就把剩下的都抓出来）
    func pixelMouseDragged(_ view: PixelView, to p: CGPoint) {
        guard isPressing, kind == .food else { return }
        if scoop == nil {
            guard hypot(p.x - pressPoint.x, p.y - pressPoint.y) > 4 else { return }
            guard level >= 0.05 else {                  // 碗是空的：晃一下，什么也抓不到
                isPressing = false
                wiggleUntil = CACurrentMediaTime() + 0.3
                room.requestFrame()
                return
            }
            let take = min(portion, level)
            level = max(0, level - take)
            scheduleDispense()                          // 有喂食器的话，碗空了会自己补
            scoop = room.treats.scoopKibble(at: p, amount: take / portion)
        }
        scoop?.moveHeld(to: p)
    }

    /// 单击：加满；拖出来的猫粮：松手喂猫 / 撒在地上
    func pixelMouseUp(_ view: PixelView, at p: CGPoint) {
        guard isPressing else { return }
        isPressing = false
        if let k = scoop {
            scoop = nil
            room.treats.release(k, at: p)
        } else if hypot(p.x - pressPoint.x, p.y - pressPoint.y) < 6 {
            room.refill(self)
        }
    }

    func pixelRightMouseDown(_ view: PixelView, with event: NSEvent) {
        room.onThingRightClick?(self === room.bowl ? .bowl : .fountain, panel.frame)
    }
}
