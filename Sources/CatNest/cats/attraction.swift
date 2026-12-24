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

/// 地上"有意思的地方"：猫闲着时可能走过去看看。
/// 鱼缸、蛇这些东西把自己登记成好奇点（Playroom.attractionSources），猫的行为里就会多一个选项。
struct Attraction {
    enum Kind {
        case watch      // 好奇：走到旁边坐下盯着看，偶尔伸爪子
        case wary       // 有点怕：远远地看，不靠太近
        case nap        // 回小房子睡觉：走到软垫上睡（见 PetHome.swift）
    }
    var id: String
    var x: CGFloat                  // 在地面上的位置（屏幕坐标）
    var kind: Kind = .watch
    var weight: Double = 8          // 被选中的权重（猫自己的其他事大多在 5 到 30 之间）
    /// 猫走到了：给那边一个机会做反应（比如鱼游到玻璃边、蛇抬头）
    var onVisit: (@MainActor (CatController) -> Void)? = nil
    /// 有这个 = 猫看着看着可能会追两步（小鸟、仓鼠）。只是闹着玩，对方会先溜走，永远抓不到
    var onChase: (@MainActor (CatController) -> Void)? = nil
}

extension CatController {
    /// 走去看一个好奇点
    func visitAttraction(_ a: Attraction, _ now: CFTimeInterval) {
        let gap: CGFloat = a.kind == .nap ? 0 : (a.kind == .wary ? 120 : 55)
        let side: CGFloat = pos.x < a.x ? -1 : 1
        walk(to: a.x + side * gap, now)
        pendingAttraction = a           // walk 会清空打算，所以放在它后面
    }

    /// 到了：面朝它坐着看；好奇的会歪头、伸爪子，怕的会坐远一点、看一会儿就走
    func arrivedAtAttraction(_ a: Attraction, _ now: CFTimeInterval) {
        if a.kind == .nap {
            napAtHome(a, now)
            return
        }
        facingLeft = a.x < pos.x
        a.onVisit?(self)
        if let flee = a.onChase, loop?.calmMode != true, Double.random(in: 0..<1) < 0.35 {
            flee(self)
            walk(to: pos.x + (facingLeft ? -1 : 1) * .random(in: 70...130), now)
            return
        }
        if a.kind == .watch {
            setActivity(.sitting, now, duration: .random(in: 5...10))
            if Bool.random() { startAct(Bool.random() ? .headTilt : .pawBat, now) }
        } else {
            setActivity(.sitting, now, duration: .random(in: 3...5))
            if Double.random(in: 0..<1) < 0.4 { startAct(.headTilt, now) }
        }
    }

    // MARK: - 回小房子睡觉

    static let homeNapID = "home-catHouse"

    /// 困了可以回小房子睡：有小房子、在地上、软垫没被别的猫占着
    func homeNapSpot() -> Attraction? {
        guard let room, !isStray, case .ground = surface, let h = room.home(.catHouse), h.placed else { return nil }
        let bed = h.bedX
        let others: [Double] = room.cats.compactMap { c in
            guard c !== self else { return nil }
            if c.pendingAttraction?.id == Self.homeNapID { return Double(bed) }
            guard c.activity == .sleeping, case .ground = c.surface else { return nil }
            return Double(c.pos.x)
        }
        guard !PetHomeRules.bedTaken(bedX: Double(bed), sleepersX: others, tolerance: Double(halfWidth)) else { return nil }
        return Attraction(id: Self.homeNapID, x: bed, kind: .nap, weight: 0)
    }

    /// 走到小房子了：软垫还空着就趴下睡一大觉，被占了就坐一会儿
    private func napAtHome(_ a: Attraction, _ now: CFTimeInterval) {
        if room?.neatMode == true {         // 整理模式：在自己的位置上睡，醒了看看饿不饿，再接着睡
            // 走到一半才开的整理模式：这里可能已经不是它的位置了，重新想
            let mine = room.flatMap { r in r.neatBed(of: id).flatMap { r.neatX($0, home: .catHouse) } }
            if abs(pos.x - a.x) < 12, let mine, abs(mine - a.x) < 12 {
                facingLeft = Bool.random()
                setActivity(.sleeping, now, duration: .random(in: 120...240))
            } else {
                setActivity(.sitting, now, duration: 2)
            }
            return
        }
        if abs(pos.x - a.x) < 12, homeNapSpot() != nil {
            facingLeft = Bool.random()
            Log.debug("\(name) 回小房子睡觉")
            setActivity(.sleeping, now, duration: .random(in: 60...150))
            needs.cheer(PetHomeRules.comfort(level: room?.home(.catHouse)?.level ?? 1))     // 小房子越高级，睡得越舒服
        } else {
            setActivity(.sitting, now, duration: .random(in: 3...5))
        }
    }
}
