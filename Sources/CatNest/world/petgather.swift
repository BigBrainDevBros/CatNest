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

/// 宠物们凑到一个地方以后做什么
enum GatherPose { case look, sit, sleep }

extension AppDelegate {
    /// 让闲着、在地上的宠物都走到 x 附近，一个挨一个排开。睡着的、正忙的不打扰
    func gatherPets(at x: CGFloat, spacing: CGFloat, then pose: GatherPose, includeBusy: Bool = false) {
        let now = CACurrentMediaTime()
        var slot = 0
        func offset() -> CGFloat {
            // 0, -1, +1, -2, +2 ... 个位置
            let n = (slot + 1) / 2
            let side: CGFloat = slot % 2 == 0 ? 1 : -1
            slot += 1
            return side * CGFloat(n) * spacing
        }
        for cat in cats where cat.isShowing && !cat.isLeaving && canBeCalled(cat, includeBusy: includeBusy) {
            let tx = x + offset()
            cat.dropPlans()
            cat.cleanupPlay()
            cat.walk(to: tx, now)
            // 走到了：面朝中间坐下（借用"好奇点"：到了以后坐着看它）
            cat.pendingAttraction = Attraction(id: "gather", x: x, kind: .watch, weight: 0, onVisit: { c in
                guard pose == .sleep else { return }
                // 到了以后它会先坐下；等它坐好，再躺下睡
                after(0.1) {
                    guard c.activity == .sitting || c.activity == .acting(.headTilt) || c.activity == .acting(.pawBat) else { return }
                    c.actQueue = []
                    c.setActivity(.sleeping, CACurrentMediaTime(), duration: .random(in: 90...150))
                    c.requestFrame()
                }
            })
        }
        for dog in dogs where !dog.isVisitor || includeBusy {
            guard dog.isAvailableForSocial || (includeBusy && !dog.isOut && dog.act != .dragged && dog.act != .falling) else { continue }
            let tx = x + offset()
            let act: Dog.Act
            switch pose {
            case .look: act = .headTilt
            case .sit: act = .wagSit
            case .sleep: act = .sleep
            }
            let duration: Double = pose == .sleep ? .random(in: 60...120) : 8
            dog.walkToSocial(x: tx, then: act, faceLeft: x < tx, duration: duration, now: now)
        }
        room.requestFrame()
    }

    /// 这只猫现在能不能被叫过来：在地上、没被拎着、没在吃、没在睡（includeBusy：在玩的也叫）
    func canBeCalled(_ cat: CatController, includeBusy: Bool) -> Bool {
        guard case .ground = cat.surface, !cat.inCondo else { return false }
        switch cat.activity {
        case .sitting, .licking, .loafing, .walking, .acting: return true
        case .playing, .rolling: return includeBusy
        default: return false
        }
    }
}
