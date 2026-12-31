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

/// 安静模式里的"整理"：建筑往两边归位、玩具收进柜子，宠物都待在自己的位置附近，醒着、少走动，困了才睡；关掉以后放回原样。
/// 什么时候整理由 AppCalm.swift 决定（手动打开或学习计时；自动安静不整理）
enum NeatRules {
    /// 整理时接下来干嘛
    enum Next: Equatable { case idle, stroll, goHome, sleep }

    /// 醒着的时候大多待在自己的位置上，偶尔出来走一小段再回去；真的困了才睡。roll：0...1 的随机数
    static func next(atPlace: Bool, sleepy: Bool, roll: Double) -> Next {
        if atPlace { return sleepy ? .sleep : (roll < 0.1 ? .stroll : .idle) }
        return sleepy || roll < 0.6 ? .goHome : .idle
    }

    /// 没有精力值的宠物（老虎、蛇）困不困：白天不睡，夜里偶尔打个盹
    static func dozy(hour: Int, roll: Double) -> Bool { roll < (hour >= 8 && hour < 21 ? 0 : 0.012) }

    @MainActor static func dozy() -> Bool {
        dozy(hour: Calendar.current.component(.hour, from: Date()), roll: .random(in: 0..<1))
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
        layoutDone = ""
        neatStoreToys()
        syncLayout(previousGround: ground)      // 先算好建筑停在哪，宠物才知道往哪走
        settlePets()
        requestFrame()
        Log.debug("安静模式：建筑归位，宠物回家")
    }

    /// 关掉：东西放回原来的地方，宠物继续玩
    func leaveNeatMode() {
        guard let original = neatRestore else { return }
        neatRestore = nil
        if isEnlarged {
            roomRestore = roomRestore ?? original           // 还在全屏小屋里：重新均匀排开，出去时再回到桌面上的摆法
        } else {
            original.restore(on: ground)
        }
        layoutDone = ""
        // 只拿出整理时收进去的；你自己收的、已经拿出来的不动
        for toy in neatStored {
            guard let x = neatSpot(of: toy) else { continue }
            toy.inCabinet = false
            toy.needsPlacement = false
            toy.pos = CGPoint(x: x, y: ground.y)
            toy.vel = .zero
            toy.onGround = true
        }
        neatToys = []
        neatStored = []
        cabinet.refresh()
        settlePets()
        requestFrame()
        Log.debug("安静模式：东西放回原样")
    }

    /// 整理时收进柜子的玩具，原来在地上的哪里。不是整理时收的、或者已经拿出来了 = nil
    func neatSpot(of toy: Toy) -> CGFloat? {
        guard toy.inCabinet, neatStored.contains(where: { $0 === toy }),
              let f = neatToys.first(where: { $0.0 === toy })?.1 else { return nil }
        return NeatRules.x(at: f, on: ground)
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
}
