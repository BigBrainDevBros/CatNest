import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// 摆建筑的算法：纯计算，方便写测试
enum TidyLayout {
    /// 一个要摆的东西：中心往左占多宽、往右占多宽、多高
    struct Item: Equatable {
        var left: Double
        var right: Double
        var height: Double = 0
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

    /// 整理模式：往两边归位。高的靠最外面，越往中间越矮，两边差不多宽，中间空出来。
    /// 间隔最多 gap；放不下就把每个间隔缩得一样小，再不够就一样多地叠一点。返回的顺序和 items 一样
    static func twoSides(_ items: [Item], minX: Double, maxX: Double, gap: Double) -> [Double] {
        guard !items.isEmpty else { return [] }
        let order = items.indices.sorted { (items[$0].height, -$0) > (items[$1].height, -$1) }
        var left: [Int] = [], right: [Int] = []             // 都是从外往里
        var leftW = 0.0, rightW = 0.0
        for i in order {
            if leftW <= rightW { left.append(i); leftW += items[i].width } else { right.append(i); rightW += items[i].width }
        }
        let total = leftW + rightW, room = maxX - minX, n = Double(items.count)
        // 两头各留一个间隔，中间至少也留一个
        let g: Double, edge: Double
        if total + gap * (n + 1) <= room {
            (g, edge) = (gap, gap)
        } else if total <= room {
            g = (room - total) / (n + 1)
            edge = g
        } else {
            g = n > 1 ? (room - total) / (n - 1) : 0        // 负数：叠着放
            edge = 0
        }
        var out = [Double](repeating: 0, count: items.count)
        var x = minX + edge
        for i in left { out[i] = x + items[i].left; x += items[i].width + g }
        x = maxX - edge
        for i in right { out[i] = x - items[i].right; x -= items[i].width + g }
        return out
    }

    /// 全屏小屋里建筑放大几倍：最多 limit 倍，要都放得下、最高的也不顶到天花板；
    /// 一格像素取 0.5 的倍数，画出来才整齐
    static func roomScale(totalWidth: Double, tallest: Double, ground: Double, ceiling: Double,
                          pixel: Double, limit: Double = 1.6) -> Double {
        guard totalWidth > 0, tallest > 0, pixel > 0 else { return 1 }
        let k = min(limit, ground * 0.9 / totalWidth, ceiling / tallest)
        return max(1, (pixel * k * 2).rounded(.down) / 2 / pixel)
    }
}
