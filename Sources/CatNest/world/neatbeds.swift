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

/// 整理模式里一只宠物睡在哪。一个睡觉的地方只睡一只
enum NeatBed: Equatable {
    case home                       // 自己的小家（猫房子、狗垫、老虎窝、饲养箱）
    case dogHouse(Int)              // 狗窝的第几个床位（买了几个就住几只）；醒着时在门口
    case tree(Int)                  // 猫爬架的第几个位置
    case upstairs(Int)              // 游乐屋二楼，两个位置
    case downstairs                 // 游乐屋一楼，一个位置
    case floor(Int, of: Int)        // 到处都满了：在建筑之间的空地上隔开睡
}

/// 谁睡哪：纯计算，方便写测试。先住自己的家，多的猫上爬架，再多的进游乐屋，最后才睡地上
struct NeatBeds {
    var cats: [UUID] = [], dogs: [UUID] = [], tigers: [UUID] = [], snakes: [UUID] = []
    var catHouse = false, dogBed = false, tigerDen = false, terrarium = false, playhouse = false
    var dogHouseBeds = 0
    var treeSpots: [Int] = []

    /// 爬架上哪里好睡，舒服的在前面：软垫床、吊床、猫窝，再是几层平台（4 号紧贴吊床，不用）
    static let treeOrder = [7, 3, 2, 5, 6, 8, 1, 0]
    static let upstairsCount = 2

    func assign() -> [UUID: NeatBed] {
        var out: [UUID: NeatBed] = [:]
        var up = playhouse ? (0..<Self.upstairsCount).map { NeatBed.upstairs($0) } : []
        var down = playhouse ? [NeatBed.downstairs] : []
        var left: [UUID] = []
        func place(_ pets: [UUID], _ own: [NeatBed], canClimb: Bool) {
            var free = own
            for p in pets {
                if !free.isEmpty { out[p] = free.removeFirst() }
                else if canClimb, !up.isEmpty { out[p] = up.removeFirst() }
                else if !down.isEmpty { out[p] = down.removeFirst() }
                else { left.append(p) }
            }
        }
        // 老虎和蛇上不了二楼，一楼的位置先给它们
        place(tigers, tigerDen ? [.home] : [], canClimb: false)
        place(snakes, terrarium ? [.home] : [], canClimb: false)
        place(cats, (catHouse ? [.home] : []) + Self.treeOrder.filter(treeSpots.contains).map { .tree($0) }, canClimb: true)
        place(dogs, (0..<dogHouseBeds).map { .dogHouse($0) } + (dogBed ? [.home] : []), canClimb: true)
        for (i, p) in left.enumerated() { out[p] = .floor(i, of: left.count) }
        return out
    }

    /// 睡地上的第 i 只在哪：从空地左边开始一只挨一只，放不下就挤紧一点
    static func floorX(_ i: Int, of n: Int, from lo: Double, to hi: Double, step: Double) -> Double {
        guard hi > lo, n > 0 else { return (lo + hi) / 2 }
        return lo + (Double(i) + 0.5) * min(step, (hi - lo) / Double(n))
    }

    /// 建筑之间最宽的一段空地。spans：每样建筑占的左右两边
    static func widestGap(_ spans: [(Double, Double)], minX: Double, maxX: Double) -> (Double, Double) {
        var best = (minX, minX), edge = minX
        for (l, r) in spans.sorted(by: { $0.0 < $1.0 }) + [(maxX, maxX)] {
            if l - edge > best.1 - best.0 { best = (edge, l) }
            edge = max(edge, r)
        }
        return best.1 > best.0 ? best : (minX, maxX)
    }
}

extension Playroom {
    /// 整理模式里每只宠物睡哪；没开就是空的
    var neatBeds: [UUID: NeatBed] {
        guard neatMode else { return [:] }
        func has(_ k: PetHomeKind) -> Bool { home(k)?.placed == true }
        var b = NeatBeds()
        b.cats = cats.filter { !$0.isStray && !$0.isLeaving && !isTucked($0.id) }.map(\.id)
        b.dogs = dogs.filter { !$0.isVisitor && !isTucked($0.id) }.map(\.id)
        b.tigers = tigers.map(\.id).filter { !isTucked($0) }
        b.snakes = snakes.map(\.id).filter { !isTucked($0) }
        b.catHouse = has(.catHouse)
        b.dogBed = has(.dogBed)
        b.tigerDen = has(.tigerDen)
        b.terrarium = has(.terrarium)
        b.playhouse = has(.playhouse)
        b.dogHouseBeds = openDogHouse?.capacity ?? 0
        b.treeSpots = tree.exists ? tree.spots.map(\.id) : []
        return b.assign()
    }

    func neatBed(of id: UUID) -> NeatBed? { neatBeds[id] }

    /// 在地面上的位置（小家、狗窝门口、空地）的 x；别的地方 = nil。建筑还在滑动也没关系：按它最后停下的地方算
    func neatX(_ bed: NeatBed, home kind: PetHomeKind) -> CGFloat? {
        switch bed {
        case .home:
            return home(kind)?.settledBedX
        case .dogHouse(let i):
            // 醒着的在门口排开：0, +1, -1, +2……
            let side: CGFloat = i % 2 == 1 ? 1 : -1
            return openDogHouse.map { $0.doorX + side * CGFloat((i + 1) / 2) * 24 * CatCanvas.pixelSize }
        case .floor(let i, let n):
            let gap = neatGap ?? (Double(ground.minX), Double(ground.maxX))
            return CGFloat(NeatBeds.floorX(i, of: n, from: gap.0, to: gap.1, step: Double(40 * CatCanvas.pixelSize)))
        default:
            return nil
        }
    }
}

extension CatController {
    /// 整理模式里接下来干嘛：醒着待在自己的位置，偶尔走一小段，困了才睡；饿了 / 渴了先去吃喝。返回 false = 不用管
    func neatActivity(_ now: CFTimeInterval) -> Bool {
        guard let room, let bed = room.neatBed(of: id) else { return false }
        let roll = Double.random(in: 0..<1)
        switch surface {
        case .ground:
            if needs.isHungry, wants(room.bowl) { goUse(room.bowl, now); return true }
            if needs.isThirsty, wants(room.fountain) { goUse(room.fountain, now); return true }
            let x = room.neatX(bed, home: .catHouse)
            switch NeatRules.next(atPlace: x.map { abs($0 - pos.x) < 12 } ?? false, sleepy: needs.isSleepy, roll: roll) {
            case .idle:
                neatIdle(now)
            case .stroll:
                let range = currentTerrain.walkRange(halfWidth: halfWidth)
                walk(to: clamp(pos.x + (Bool.random() ? 1 : -1) * .random(in: 90...220), range.lowerBound, range.upperBound), now)
            case .goHome, .sleep:
                goToNeatBed(bed, x, room, now)
            }
        case .tree(let spot, _):
            if case .tree(let goal) = bed, !wantsOut {
                if goal == spot {
                    if needs.isSleepy || roll >= 0.1 { neatIdle(now); return true }
                } else if climbTree(to: goal, now) {
                    return true
                }
            }
            descendTree(now)
        default:
            crouch(for: planJumpDown(), now)
        }
        return true
    }

    private func goToNeatBed(_ bed: NeatBed, _ x: CGFloat?, _ room: Playroom, _ now: CFTimeInterval) {
        switch bed {
        case .tree(let spot):
            if !climbTree(to: spot, now) { neatIdle(now) }
        case .upstairs, .downstairs:
            if !room.playhouse.moveIn(self, bed, room: room, now) { setActivity(.sitting, now, duration: 1.5) }
        default:
            guard let x else { neatIdle(now); return }
            visitAttraction(Attraction(id: Self.homeNapID, x: x, kind: .nap, weight: 0), now)
        }
    }

    /// 在自己的位置上：困了就睡，不困就坐着、趴着、舔毛、做点小动作
    func neatIdle(_ now: CFTimeInterval) {
        if needs.isSleepy {
            setActivity(.sleeping, now, duration: .random(in: 60...150))
            return
        }
        if inCondo {                                    // 猫窝里：醒着，门口的眼睛一眨一眨
            setActivity(.loafing, now, duration: .random(in: 12...30))
            return
        }
        if Double.random(in: 0..<1) < 0.3 { facingLeft.toggle() }
        let r = Double.random(in: 0..<1)
        if r < 0.3, !touring, let act = idleActs(onGround: surface == .ground).randomElement()?.1 {
            startAct(act, now)
        } else if r < 0.55 {
            setActivity(.sitting, now, duration: .random(in: 8...18))
        } else if r < 0.75 {
            setActivity(.licking, now, duration: .random(in: 4...8))
        } else {
            setActivity(.loafing, now, duration: .random(in: 12...28))
        }
    }
}
