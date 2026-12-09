#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// 狗窝的存档：买了没有、升到几级、你把它拖到了哪里
struct DogHouseState: Codable {
    var level = 1                   // 几级（级数越高住得下越多狗）
    var offsetX: Double? = nil      // 你拖动过的话，离默认位置多远
}

/// 狗窝：放在地上的一个小房子，狗困了会钻进去睡觉。
/// （这里先只写好"狗要用到的接口"，房子本身的样子、商店、拖动等在后面补上）
@MainActor
final class DogHouse {
    unowned let room: Playroom
    var state: DogHouseState

    init(room: Playroom, state: DogHouseState) {
        self.room = room
        self.state = state
    }

    /// 住在里面的狗
    private(set) var occupants: [Dog] = []
    /// 最多住几只
    var capacity: Int { 1 }
    var hasRoom: Bool { occupants.count < capacity }
    /// 门口中心的 x（屏幕坐标）：狗走到这里再钻进去
    var doorX: CGFloat { 0 }

    /// 狗钻进去了（之后它自己的窗口藏起来，由狗窝在门口画它）
    func enter(_ dog: Dog) {
        guard hasRoom, !occupants.contains(where: { $0 === dog }) else { return }
        occupants.append(dog)
    }

    /// 狗出来了
    func leave(_ dog: Dog) {
        occupants.removeAll { $0 === dog }
    }
}
