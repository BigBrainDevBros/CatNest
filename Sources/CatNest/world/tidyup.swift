#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// 一键整理：把建筑和玩具沿着地面均匀排开，互不重叠
enum TidyLayout {
    /// 一个要摆的东西：中心往左占多宽、往右占多宽
    struct Item: Equatable {
        var left: Double
        var right: Double
        var width: Double { left + right }
    }

    /// 在 [minX, maxX] 里从左到右按顺序摆，每个间隔一样大。放不下就返回 nil
    static func centers(_ items: [Item], minX: Double, maxX: Double) -> [Double]? {
        guard !items.isEmpty else { return [] }
        let total = items.reduce(0) { $0 + $1.width }
        let gap = (maxX - minX - total) / Double(items.count + 1)
        guard gap >= 0 else { return nil }
        var x = minX
        return items.map { item in
            x += gap
            let c = x + item.left
            x += item.width
            return c
        }
    }

    /// 放不下时的退路：一个挨一个从左边排，尽量少重叠
    static func packed(_ items: [Item], minX: Double) -> [Double] {
        var x = minX
        return items.map { item in
            let c = x + item.left
            x += item.width
            return c
        }
    }
}

extension Playroom {
    /// 能挪的玩具：在地上、没人拿着、没猫在玩
    private var tidyToys: [Toy] {
        toys.filter { $0.isOnFloor && !$0.occupied && $0.claimedBy == nil && !$0.thrownByUser }
    }

    /// 整理一下。返回 false = 地方太小，玩具收进了柜子
    @discardableResult
    func tidyUp() -> Bool {
        let g = ground
        guard g.maxX > g.minX else { return true }
        let ps = Double(CatCanvas.pixelSize)
        // 每样东西：(现在的位置, 占的宽度, 摆到 x 的办法)
        typealias Entry = (x: Double, item: TidyLayout.Item, place: (CGFloat) -> Void)
        var buildings: [Entry] = []
        if tree.exists {
            // 爬架自己限制了离两边的距离（左 19 格、右 23 格），按这个算才不会被它自己挤回去
            let t: CatTree = tree
            buildings.append((Double(t.pos.x), .init(left: 19 * ps, right: 23 * ps), { x in t.place(centerX: x, ground: g) }))
        }
        if let h = dogHouse {
            let w = Double(h.halfWidth)
            buildings.append((Double(h.pos.x), .init(left: w, right: w), { x in h.place(centerX: x, ground: g) }))
        }
        if let a = aquarium {
            let w = Double(a.halfWidth)
            buildings.append((Double(a.pos.x), .init(left: w, right: w), { x in a.place(centerX: x, ground: g) }))
        }
        for h in homes {
            let w = Double(h.halfWidth)
            buildings.append((Double(h.pos.x), .init(left: w, right: w), { x in h.place(centerX: x, ground: g) }))
        }
        var loose: [Entry] = tidyToys.map { toy in
            let w = Double(toy.halfWidth)
            return (Double(toy.pos.x), .init(left: w, right: w), { x in
                toy.pos = CGPoint(x: x, y: g.y)
                toy.vel = .zero
                toy.onGround = true
            })
        }
        // 按现在从左到右的顺序排，东西不会乱跳
        func lay(_ list: [Entry]) -> Bool {
            let sorted = list.sorted { $0.x < $1.x }
            let items = sorted.map(\.item)
            if let xs = TidyLayout.centers(items, minX: Double(g.minX), maxX: Double(g.maxX)) {
                for (e, x) in zip(sorted, xs) { e.place(CGFloat(x)) }
                return true
            }
            return false
        }
        defer { requestFrame() }
        if lay(buildings + loose) { return true }
        // 地方不够：玩具先收进柜子，只排建筑
        for toy in tidyToys { store(toy, slot: nil) }
        loose = []
        if lay(buildings) { return false }
        let sorted = buildings.sorted { $0.x < $1.x }
        for (e, x) in zip(sorted, TidyLayout.packed(sorted.map(\.item), minX: Double(g.minX))) { e.place(CGFloat(x)) }
        return false
    }
}
