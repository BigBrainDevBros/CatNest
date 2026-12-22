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

/// 专注整洁：学习的时候把地上的东西摆整齐，猫都回小房子里挤着睡；休息了再放回原样
enum NeatRules {
    /// 在小房子里睡多久（比一轮 25 分钟长，休息时会被叫醒）
    static let napSeconds: Double = 1800

    /// 第 i 只猫在小房子里的位置：第一只在软垫正中，后面的左右交替往外挤，但不出房子
    static func nestX(bed: Double, index i: Int, step: Double, limit: Double) -> Double {
        guard i > 0 else { return bed }
        let ring = Double((i + 1) / 2)
        let side: Double = i % 2 == 1 ? -1 : 1
        return bed + side * min(ring * step, limit)
    }

    /// x 在地面上的比例（最左 0，最右 1），和反过来
    static func fraction(of x: CGFloat, on g: Floor) -> CGFloat {
        g.maxX > g.minX ? (x - g.minX) / (g.maxX - g.minX) : 0.5
    }

    static func x(at f: CGFloat, on g: Floor) -> CGFloat {
        g.minX + min(max(f, 0), 1) * (g.maxX - g.minX)
    }
}

extension Playroom {
    /// 开始专注：记下现在的摆法，然后整理，猫都回小房子
    func enterNeatMode() {
        guard !neatMode else { return }
        neatRestore = layoutSnapshot()
        let out = toys.filter { !$0.inCabinet }
        tidyUp()
        neatStored = out.filter(\.inCabinet)
        neatMode = true
        settleCats()
        Log.debug("专注整洁：东西摆好了，猫回小房子睡")
    }

    /// 休息 / 停下：东西放回原来的地方，猫醒过来
    func leaveNeatMode() {
        guard neatMode else { return }
        neatMode = false
        neatRestore?()
        neatRestore = nil
        neatStored = []
        settleCats()
        requestFrame()
        Log.debug("专注整洁：东西放回原样")
    }

    /// 让闲着的猫马上重新想想要干嘛（去小房子 / 醒过来）
    private func settleCats() {
        let now = CACurrentMediaTime()
        for c in cats where !c.isStray {
            switch c.activity {
            case .sitting, .licking, .loafing, .sleeping: c.activityEnd = now
            default: break
            }
        }
    }

    /// 现在每样东西在哪：返回一个把它们放回去的函数。
    /// 记的是在地面上的比例，中途开关游乐场、地面换了地方也能放回去
    private func layoutSnapshot() -> @MainActor () -> Void {
        let from = ground
        func spot(_ x: CGFloat) -> CGFloat { NeatRules.fraction(of: x, on: from) }
        var undo: [@MainActor (Floor) -> Void] = []
        if tree.exists {
            let t: CatTree = tree, f = spot(t.pos.x)
            undo.append { g in t.place(centerX: NeatRules.x(at: f, on: g), ground: g) }
        }
        if let h = dogHouse {
            let f = spot(h.pos.x)
            undo.append { g in h.place(centerX: NeatRules.x(at: f, on: g), ground: g) }
        }
        if let a = aquarium {
            let f = spot(a.pos.x)
            undo.append { g in a.place(centerX: NeatRules.x(at: f, on: g), ground: g) }
        }
        for h in homes where h.placed {
            let f = spot(h.pos.x)
            undo.append { g in h.place(centerX: NeatRules.x(at: f, on: g), ground: g) }
        }
        let spots = toys.filter(\.isOnFloor).map { ($0, spot($0.pos.x)) }
        return { [weak self] in
            guard let self else { return }
            let g = self.ground
            guard g.maxX > g.minX else { return }
            for u in undo { u(g) }
            for (toy, f) in spots {
                let p = CGPoint(x: NeatRules.x(at: f, on: g), y: g.y)
                if toy.inCabinet {
                    // 只拿出整理时收进去的；你自己收的不动
                    guard self.neatStored.contains(where: { $0 === toy }) else { continue }
                    toy.inCabinet = false
                    toy.needsPlacement = false
                } else if !toy.isOnFloor || toy.occupied || toy.claimedBy != nil {
                    continue
                }
                toy.pos = p
                toy.vel = .zero
                toy.onGround = true
            }
        }
    }
}

extension CatController {
    /// 专注整洁时这只猫该待在小房子的哪里；nil = 不用管（没开、流浪猫、没有小房子）
    func neatNestX() -> CGFloat? {
        guard let room, room.neatMode, !isStray, let h = room.home(.catHouse), h.placed else { return nil }
        let mates = room.cats.filter { !$0.isStray }
        let i = mates.firstIndex { $0 === self } ?? 0
        let x = NeatRules.nestX(bed: Double(h.settledBedX), index: i,
                                step: Double(halfWidth) * 0.6, limit: Double(h.halfWidth))
        return CGFloat(x)
    }
}
