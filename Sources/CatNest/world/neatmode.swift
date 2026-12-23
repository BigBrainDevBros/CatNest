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

/// 整理模式：建筑往两边归位、玩具收进柜子，宠物都走回自己的家待着；关掉以后放回原样。
/// 两种开法：菜单里的"整理模式"（一直开着，直到你关掉），和"学习时整洁模式"（只在学习的 25 分钟里）
enum NeatRules {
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
    /// 开始整理：记下现在的摆法，建筑归位（见 RoomLayout.swift 的 syncLayout），玩具收好，宠物回家
    func enterNeatMode() {
        guard !neatMode, ground.maxX > ground.minX else { return }
        neatRestore = roomRestore ?? snapshotLayout(on: ground)
        neatToys = toys.filter { !$0.inCabinet && !$0.needsPlacement }
            .map { ($0, NeatRules.fraction(of: $0.pos.x, on: ground)) }
        neatMode = true
        layoutDone = ""
        neatStoreToys()
        settlePets()
        requestFrame()
        Log.debug("整理模式：建筑归位，宠物回家")
    }

    /// 关掉：东西放回原来的地方，宠物继续玩
    func leaveNeatMode() {
        guard neatMode else { return }
        neatMode = false
        if isEnlarged {
            roomRestore = roomRestore ?? neatRestore        // 还在全屏小屋里：重新均匀排开，出去时再回到桌面上的摆法
        } else {
            neatRestore?.restore(on: ground)
        }
        neatRestore = nil
        layoutDone = ""
        // 只拿出整理时收进去的；你自己收的、已经拿出来的不动
        for (toy, f) in neatToys where neatStored.contains(where: { $0 === toy }) && toy.inCabinet {
            toy.inCabinet = false
            toy.needsPlacement = false
            toy.pos = CGPoint(x: NeatRules.x(at: f, on: ground), y: ground.y)
            toy.vel = .zero
            toy.onGround = true
        }
        neatToys = []
        neatStored = []
        cabinet.refresh()
        settlePets()
        requestFrame()
        Log.debug("整理模式：东西放回原样")
    }

    /// 把地上的玩具收进柜子。有宠物正在玩的先等一等，玩完了再收（每帧看一眼）
    func neatStoreToys() {
        for (toy, _) in neatToys where !neatStored.contains(where: { $0 === toy }) {
            guard toy.isOnFloor, !toy.occupied, toy.claimedBy == nil else { continue }
            store(toy, slot: nil)
            neatStored.append(toy)
        }
    }

    /// 让闲着的宠物马上重新想想要干嘛（回家 / 醒过来）
    private func settlePets() {
        let now = CACurrentMediaTime()
        for c in cats where !c.isStray {
            switch c.activity {
            case .sitting, .licking, .loafing, .sleeping: c.activityEnd = now
            default: break
            }
        }
        for d in dogs { d.settle(now) }
        for s in snakes { s.settle(now) }
        for t in tigers { t.settle(now) }
        for c in critters { c.settle(now) }
    }

    /// 第 i 只宠物在自己家里待着的位置（建筑还在滑动也没关系：按它最后停下的地方算）
    func nestX(_ kind: PetHomeKind, index i: Int, step: CGFloat, limit: CGFloat? = nil) -> CGFloat? {
        guard let h = home(kind), h.placed else { return nil }
        return CGFloat(NeatRules.nestX(bed: Double(h.settledBedX), index: i, step: Double(step),
                                       limit: Double(limit ?? h.halfWidth)))
    }
}

extension CatController {
    /// 整理模式里这只猫该待在小房子的哪里；nil = 不用管（没开、流浪猫、没有小房子）
    func neatNestX() -> CGFloat? {
        guard let room, room.neatMode, !isStray else { return nil }
        let mates = room.cats.filter { !$0.isStray }
        return room.nestX(.catHouse, index: mates.firstIndex { $0 === self } ?? 0, step: halfWidth * 0.6)
    }
}
