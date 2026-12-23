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

/// 小橱柜：放在地面最左边。单击开 / 关门；打开时上方弹出置物架，可以把玩具拖进拖出。
/// 猫可以站在柜子顶上。
@MainActor
final class Cabinet: PixelMouseHandler {
    unowned let room: Playroom
    let ps = CatCanvas.pixelSize

    private(set) var isOpen = false
    var pos = CGPoint.zero              // 底边中点
    private var velY: CGFloat = 0
    private var placed = false
    private(set) var isMoving = false

    private let panel: PetPanel
    private let view: PixelView
    private let shelfPanel: PetPanel
    private let shelfView: PixelView
    private let closedBox: GridBox
    private let openBox: GridBox
    private var signature = ""

    private var isPressing = false
    private var pressPoint = CGPoint.zero
    private var draggingToy: Toy?       // 正从置物架上往外拖的玩具

    init(room: Playroom) {
        self.room = room
        let p = CatCanvas.pixelSize
        let (w, h) = ToyArtist.cabinetCanvas
        let size = NSSize(width: CGFloat(w) * p, height: CGFloat(h) * p)
        panel = PetPanel(size: size, level: PetPanel.Layer.toys)
        view = PixelView(frame: NSRect(origin: .zero, size: size))
        let (sw, sh) = ToyArtist.shelfSize
        let shelfSize = NSSize(width: CGFloat(sw) * p, height: CGFloat(sh) * p)
        shelfPanel = PetPanel(size: shelfSize, level: PetPanel.Layer.top)
        shelfView = PixelView(frame: NSRect(origin: .zero, size: shelfSize))
        closedBox = ToyArtist.cabinet(open: false, storedCount: 0).boundingBox!
        openBox = ToyArtist.cabinet(open: true, storedCount: 0).boundingBox!
        panel.contentView = view
        shelfPanel.contentView = shelfView
        view.handler = self
        shelfView.handler = self
    }

    // MARK: - 位置

    /// 柜子在屏幕上的位置（新手教程的气泡要指着它）
    var frame: CGRect { CGRect(x: leftEdge, y: pos.y, width: rightEdge - leftEdge, height: platform.y - pos.y) }

    /// 柜身左右边缘（不算打开的门）
    var leftEdge: CGFloat { pos.x - 9.5 * ps }
    var rightEdge: CGFloat { pos.x + 9.5 * ps }

    /// 柜子顶面：猫可以站上去
    var platform: (minX: CGFloat, maxX: CGFloat, y: CGFloat) {
        (pos.x - 9 * ps, pos.x + 9 * ps, pos.y + CGFloat(ToyArtist.cabinetTopRow - ToyArtist.foot + 1) * ps)
    }

    /// 拖动玩具经过置物架时要高亮的格子
    var hoverSlot: Int? {
        didSet { if hoverSlot != oldValue { signature = "" } }
    }

    /// 柜子开着、鼠标在置物架上
    func isOverShelf(_ p: CGPoint) -> Bool {
        isOpen && shelfPanel.isVisible && shelfPanel.frame.insetBy(dx: -6, dy: -6).contains(p)
    }

    /// 碰到柜身（开着关着都算）：玩具碰到这里就能直接放回柜子
    func isOverBody(_ p: CGPoint) -> Bool {
        let w: CGFloat = isOpen ? 25 : 21               // 开着的时候门往两边打开，范围宽一点
        let top = platform.y - pos.y + 3 * ps
        return CGRect(x: pos.x - w / 2 * ps, y: pos.y - 2 * ps, width: w * ps, height: top + 2 * ps).contains(p)
    }

    /// 拖着玩具碰到柜子时自己打开的门（松手或拖走后再关上）
    var openedForToy = false

    /// 鼠标在置物架的第几格（不管格子里有没有玩具）
    func slotIndex(at p: CGPoint) -> Int? {
        let f = shelfPanel.frame
        let gx = (p.x - f.minX) / ps, gy = (p.y - f.minY) / ps
        let size = CGFloat(ToyArtist.slotSize)
        for i in 0..<ToyKind.allCases.count {
            let o = ToyArtist.slotOrigin(i)
            // 格子之间有 2 格的缝，判断时把格子往外扩 1 格，免得松手时落在缝里
            if gx >= CGFloat(o.x) - 1, gx < CGFloat(o.x) + size + 1, gy >= CGFloat(o.y) - 1, gy < CGFloat(o.y) + size + 1 {
                return i
            }
        }
        return nil
    }

    /// 柜子贴着地面最左边；地面变了（全屏、Dock 变宽变窄）就跟着挪
    func step(now: CFTimeInterval, dt: CGFloat, anchorX: CGFloat, groundY: CGFloat) {
        let targetX = anchorX + 9.5 * ps
        if !placed {
            pos = CGPoint(x: targetX, y: groundY)
            placed = true
        }
        let dx = targetX - pos.x
        let slide = 300 * dt
        pos.x = abs(dx) <= slide ? targetX : pos.x + (dx > 0 ? slide : -slide)
        if pos.y > groundY + 0.5 {                  // 地面变低：掉下去
            velY -= Physics.gravity * dt
            pos.y = max(groundY, pos.y + velY * dt)
            if pos.y == groundY { velY = 0 }
        } else {                                    // 地面变高：直接托上来
            pos.y = groundY
            velY = 0
        }
        isMoving = abs(dx) > 0.5 || velY != 0
    }

    /// 有玩具解锁了：重画置物架
    func refresh() { signature = "" }

    private var outsideMonitors: [Any] = []

    func setOpen(_ open: Bool) {
        isOpen = open
        signature = ""
        if open {
            if outsideMonitors.isEmpty {
                if let m = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in
                    MainActor.assumeIsolated { self?.setOpen(false) }
                }) { outsideMonitors.append(m) }
                if let m = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] event in
                    MainActor.assumeIsolated {
                        guard let self, self.isOpen else { return }
                        if event.window !== self.panel && event.window !== self.shelfPanel {
                            self.setOpen(false)
                        }
                    }
                    return event
                }) { outsideMonitors.append(m) }
            }
        } else {
            outsideMonitors.forEach(NSEvent.removeMonitor)
            outsideMonitors.removeAll()
        }
    }

    // MARK: - 画出来

    func render(now: CFTimeInterval, hidden: Bool) {
        guard !hidden else {
            if panel.isVisible { panel.orderOut(nil) }
            if shelfPanel.isVisible { shelfPanel.orderOut(nil) }
            return
        }
        let (w, _) = ToyArtist.cabinetCanvas
        let origin = NSPoint(x: (pos.x - CGFloat(w) * ps / 2).rounded(), y: (pos.y - CGFloat(ToyArtist.foot) * ps).rounded())
        if panel.frame.origin != origin { panel.setFrameOrigin(origin) }
        if !panel.isVisible { panel.orderFrontRegardless() }

        let stored = room.toys.filter(\.inCabinet)
        let sig = "\(isOpen)|\(hoverSlot ?? -1)|" + stored.map { "\($0.kind.rawValue)@\($0.slot ?? -1)\($0.locked ? "L" : "")" }.joined(separator: ",")
        if sig != signature {
            signature = sig
            view.items = [DrawItem(image: room.art.cabinet(open: isOpen, stored: stored.count), x: 0, y: 0)]
            view.needsDisplay = true
            rebuildShelf(stored)
        }
        panel.updatePassThrough(hitBox: isOpen ? openBox : closedBox, force: isPressing)

        if isOpen {
            // 置物架在柜子正上方，左边和柜子对齐，别超出屏幕右边
            let screenMaxX = NSScreen.screens.first { $0.frame.contains(pos) }?.frame.maxX ?? .greatestFiniteMagnitude
            let x = min(leftEdge - 3 * ps, screenMaxX - shelfPanel.frame.width)
            let o = NSPoint(x: x.rounded(), y: (platform.y + 6).rounded())
            if shelfPanel.frame.origin != o { shelfPanel.setFrameOrigin(o) }
            if !shelfPanel.isVisible { shelfPanel.orderFrontRegardless() }
            let (sw, sh) = ToyArtist.shelfSize
            shelfPanel.updatePassThrough(hitBox: GridBox(minX: 0, minY: 0, maxX: sw - 1, maxY: sh - 1),
                                         force: draggingToy != nil)
        } else if shelfPanel.isVisible {
            shelfPanel.orderOut(nil)
        }
    }

    /// 置物架：木框 + 每个格子里一个缩小的玩具
    private func rebuildShelf(_ stored: [Toy]) {
        var items = [DrawItem(image: room.art.shelf, x: 0, y: 0)]
        let slot = CGFloat(ToyArtist.slotSize)
        if let h = hoverSlot {
            let o = ToyArtist.slotOrigin(h)
            items.append(DrawItem(image: room.art.slotHighlight, x: CGFloat(o.x), y: CGFloat(o.y), alpha: 0.45))
        }
        for toy in stored {
            guard let i = toy.slot else { continue }
            let o = ToyArtist.slotOrigin(i)
            let icon = room.art.cropped(ToyKey(kind: toy.kind))
            let longest = CGFloat(max(icon.box.width, icon.box.height))
            // 缩小倍数只用 1、1/2、1/3：这样缩小后的像素还是整齐的方块
            let scale: CGFloat = longest <= 10 ? 1 : (longest <= 20 ? 0.5 : 1.0 / 3)
            let w = CGFloat(icon.box.width) * scale, h = CGFloat(icon.box.height) * scale
            let x = (CGFloat(o.x) + (slot - w) / 2) * 2 * ps, y = (CGFloat(o.y) + (slot - h) / 2) * 2 * ps
            // 没解锁的：淡淡的影子，右下角一条小鱼干表示"要用小鱼干换"
            items.append(DrawItem(image: icon.image, x: x.rounded() / (2 * ps), y: y.rounded() / (2 * ps), scale: scale,
                                  alpha: toy.locked ? 0.3 : 1))
            if toy.locked {
                items.append(DrawItem(image: room.art.particle(.fish), x: CGFloat(o.x) + slot - 6, y: CGFloat(o.y), scale: 0.5))
            }
        }
        shelfView.items = items
        shelfView.needsDisplay = true
    }

    /// 置物架第 i 格的中心（屏幕坐标，演示用）
    func slotCenter(_ i: Int) -> CGPoint {
        let o = ToyArtist.slotOrigin(i)
        let half = CGFloat(ToyArtist.slotSize) / 2
        return CGPoint(x: shelfPanel.frame.minX + (CGFloat(o.x) + half) * ps,
                       y: shelfPanel.frame.minY + (CGFloat(o.y) + half) * ps)
    }

    /// 鼠标在置物架的哪个格子上（格子里有玩具才算）
    private func toyInSlot(at p: CGPoint) -> Toy? {
        slotIndex(at: p).flatMap { room.storedToy(inSlot: $0) }
    }

    // MARK: - 鼠标

    func pixelMouseDown(_ v: PixelView, at p: CGPoint) {
        if v === shelfView {                        // 在置物架上按下：把那个玩具拿出来
            guard let toy = toyInSlot(at: p) else { return }
            if toy.locked {                          // 没解锁：点一下试着用小鱼干换
                room.tryUnlock(toy)
                return
            }
            draggingToy = toy
            room.takeOut(toy, at: p)
            return
        }
        isPressing = true
        pressPoint = p
    }

    func pixelMouseDragged(_ v: PixelView, to p: CGPoint) {
        if v === shelfView { draggingToy?.moveHeld(to: p) }
    }

    func pixelMouseUp(_ v: PixelView, at p: CGPoint) {
        if v === shelfView {
            if let toy = draggingToy {
                draggingToy = nil
                room.endUserDrag(toy, at: p)
            }
            return
        }
        guard isPressing else { return }
        isPressing = false
        if hypot(p.x - pressPoint.x, p.y - pressPoint.y) < 6 { room.toggleCabinet() }
    }

    func pixelRightMouseDown(_ v: PixelView, with event: NSEvent) {
        room.onThingRightClick?(.cabinet, v === shelfView ? shelfPanel.frame : panel.frame)
    }
}
