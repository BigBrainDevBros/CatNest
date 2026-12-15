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
    }
    var id: String
    var x: CGFloat                  // 在地面上的位置（屏幕坐标）
    var kind: Kind = .watch
    var weight: Double = 8          // 被选中的权重（猫自己的其他事大多在 5 到 30 之间）
    /// 猫走到了：给那边一个机会做反应（比如鱼游到玻璃边、蛇抬头）
    var onVisit: (@MainActor (CatController) -> Void)? = nil
}

extension CatController {
    /// 走去看一个好奇点
    func visitAttraction(_ a: Attraction, _ now: CFTimeInterval) {
        let gap: CGFloat = a.kind == .wary ? 120 : 55
        let side: CGFloat = pos.x < a.x ? -1 : 1
        walk(to: a.x + side * gap, now)
        pendingAttraction = a           // walk 会清空打算，所以放在它后面
    }

    /// 到了：面朝它坐着看；好奇的会歪头、伸爪子，怕的会坐远一点、看一会儿就走
    func arrivedAtAttraction(_ a: Attraction, _ now: CFTimeInterval) {
        facingLeft = a.x < pos.x
        a.onVisit?(self)
        if a.kind == .watch {
            setActivity(.sitting, now, duration: .random(in: 5...10))
            if Bool.random() { startAct(Bool.random() ? .headTilt : .pawBat, now) }
        } else {
            setActivity(.sitting, now, duration: .random(in: 3...5))
            if Double.random(in: 0..<1) < 0.4 { startAct(.headTilt, now) }
        }
    }
}
