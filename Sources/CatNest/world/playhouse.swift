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

// 游乐屋：所有宠物都能进去玩的小房子（样子在 PlayhouseArt.swift，商店在 AppHomes.swift）。
//
// - 闲着的宠物时不时自己走过去；右键宠物也可以叫它去
// - 走到门口以后由游乐屋带着它玩一圈：爬梯子上二楼 → 歇一会儿、看看风景 → 坐滑梯下来
// - 老虎太大、蛇没有脚：在一楼的海洋球池里玩；小鸟直接飞上二楼
// - 玩的时候还是宠物自己的窗口在画，位置由这里算。被你拎起来就算玩完了
// - 整理模式、安静模式里不请新的客人

/// 玩一圈的走法
enum TourStyle { case climber, ground, flyer }

/// 这一段在干什么（宠物按它换姿势）
enum TourMotion: Equatable { case walk, climb, rest, slide, fly, stay }

/// 玩一圈的一段路。坐标：从房子正中间往右几格、离地几格
struct TourLeg: Equatable {
    var motion: TourMotion
    var from: SIMD2<Double>
    var to: SIMD2<Double>
    var seconds: Double
}

/// 某个时刻在哪、在干什么、朝哪边
struct TourSpot: Equatable {
    var at: SIMD2<Double>
    var motion: TourMotion
    var facingLeft: Bool
}

/// 走法的计算：纯函数，方便写测试
enum PlayTour {
    static let doorX = -36.0        // 门口（从左边进）
    static let exitX = 38.0         // 滑梯出口
    static let ladderX = -27.0
    static let floorY = 28.0        // 二楼地板上面那一行
    static let slideTop = 12.0      // 滑梯顶端的 x
    static let slideEnd = 34.0
    static let walkSpeed = 15.0     // 格 / 秒
    static let climbSpeed = 11.0

    /// 滑梯上 p（0 顶 ... 1 底）的位置：上面陡，快到底时变平。画滑梯也用它
    static func slidePoint(_ p: Double) -> SIMD2<Double> {
        let k = min(max(p, 0), 1)
        return SIMD2(slideTop + (slideEnd - slideTop) * k, floorY * (1 - k) * (1 - k * 0.35))
    }

    /// slot：同时在里面的第几只，歇脚的地方错开。start：它现在站在哪（从那里接着走，不会跳一下）
    static func legs(_ style: TourStyle, slot: Int, rest: Double, start: Double = doorX) -> [TourLeg] {
        func leg(_ m: TourMotion, _ a: SIMD2<Double>, _ b: SIMD2<Double>, _ speed: Double) -> TourLeg {
            let d = b - a
            return TourLeg(motion: m, from: a, to: b, seconds: max(0.05, (d.x * d.x + d.y * d.y).squareRoot() / speed))
        }
        let door = SIMD2(start, 0), exit = SIMD2(exitX, 0)
        let top = SIMD2(slideTop, floorY), end = slidePoint(1)
        let seat = SIMD2([-8.0, 4, -16, -2][max(0, slot) % 4], floorY)
        let down = [TourLeg(motion: .slide, from: top, to: end, seconds: 1.3), leg(.walk, end, exit, walkSpeed)]
        switch style {
        case .climber:
            let a = SIMD2(ladderX, 0), b = SIMD2(ladderX, floorY)
            return [leg(.walk, door, a, walkSpeed), leg(.climb, a, b, climbSpeed), leg(.walk, b, seat, walkSpeed),
                    TourLeg(motion: .rest, from: seat, to: seat, seconds: rest), leg(.walk, seat, top, walkSpeed)] + down
        case .flyer:
            return [leg(.fly, door, seat, 24), TourLeg(motion: .rest, from: seat, to: seat, seconds: rest),
                    leg(.walk, seat, top, walkSpeed)] + down
        case .ground:
            let pit = SIMD2([-6.0, 6, -14, 0][max(0, slot) % 4], 0)
            return [leg(.walk, door, pit, walkSpeed), TourLeg(motion: .rest, from: pit, to: pit, seconds: rest * 1.5),
                    leg(.walk, pit, exit, walkSpeed)]
        }
    }

    /// 整理模式里：走到自己的位置，一直待着
    static func stayLegs(_ bed: NeatBed, start: Double) -> [TourLeg] {
        let seat = bedSeat(bed)
        func leg(_ m: TourMotion, _ a: SIMD2<Double>, _ b: SIMD2<Double>, _ speed: Double) -> TourLeg {
            let d = b - a
            return TourLeg(motion: m, from: a, to: b, seconds: max(0.05, (d.x * d.x + d.y * d.y).squareRoot() / speed))
        }
        let stay = TourLeg(motion: .stay, from: seat, to: seat, seconds: 1e9)
        let door = SIMD2(start, 0)
        guard seat.y > 0 else { return [leg(.walk, door, seat, walkSpeed), stay] }
        let a = SIMD2(ladderX, 0), b = SIMD2(ladderX, floorY)
        return [leg(.walk, door, a, walkSpeed), leg(.climb, a, b, climbSpeed), leg(.walk, b, seat, walkSpeed), stay]
    }

    /// 待够了出去：二楼的坐滑梯下来
    static func leaveLegs(_ bed: NeatBed) -> [TourLeg] {
        let seat = bedSeat(bed), exit = SIMD2(exitX, 0)
        func walk(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> TourLeg {
            TourLeg(motion: .walk, from: a, to: b, seconds: max(0.05, abs(b.x - a.x) / walkSpeed))
        }
        guard seat.y > 0 else { return [walk(seat, exit)] }
        let top = SIMD2(slideTop, floorY), end = slidePoint(1)
        return [walk(seat, top), TourLeg(motion: .slide, from: top, to: end, seconds: 1.3), walk(end, exit)]
    }

    static func bedSeat(_ bed: NeatBed) -> SIMD2<Double> {
        if case .upstairs(let i) = bed { return SIMD2(i == 0 ? 4 : -19, floorY) }
        return SIMD2(-4, 0)
    }

    /// 出发 t 秒以后在哪；玩完了 = nil
    static func spot(_ legs: [TourLeg], at t: Double) -> TourSpot? {
        var left = max(0, t)
        for leg in legs {
            if left < leg.seconds {
                let p = left / leg.seconds
                let at = leg.motion == .slide ? slidePoint(p * p * (3 - 2 * p)) : leg.from + (leg.to - leg.from) * p
                return TourSpot(at: at, motion: leg.motion, facingLeft: leg.to.x < leg.from.x)
            }
            left -= leg.seconds
        }
        return nil
    }

    /// 游乐屋几级：能同时玩几只
    static func capacity(level: Int) -> Int { min(max(level, 1), 3) + 1 }
}

/// 能进游乐屋的宠物
@MainActor
protocol PlayGuest: AnyObject {
    var guestID: UUID { get }
    var tourStyle: TourStyle { get }
    var pos: CGPoint { get set }
    var touring: Bool { get set }
    /// 现在闲着，可以叫它去
    var isFreeToPlay: Bool { get }
    /// 能不能马上开始玩（没被拎着、没在半空）
    var canBeGuided: Bool { get }
    /// 待在游乐屋里的时候想出来（饿了、渴了，而且有得吃喝）
    var wantsOut: Bool { get }
    /// 睡着了
    var isNapping: Bool { get }
    /// 有没有家可以回（右键面板上的"回家"能不能点）
    var canGoHome: Bool { get }
    /// 自己走到 x
    func stroll(to x: CGFloat, _ now: CFTimeInterval)
    /// 换成这一段的姿势（每帧都会调用）
    func tourPose(_ s: TourSpot, _ now: CFTimeInterval)
    /// 玩完了（held = 被你拎走的）
    func endTour(held: Bool, _ now: CFTimeInterval)
    /// 要被单独藏起来了：手上的事都放下（见 AppTuck.swift）
    func prepareToHide(_ now: CFTimeInterval)
    /// 右键面板上的按钮
    func playNow(_ now: CFTimeInterval)
    func goHomeNow(_ now: CFTimeInterval)
}

extension PlayGuest {
    var wantsOut: Bool { false }
}

/// 请宠物进游乐屋、带着它们玩一圈。挂在 Playroom.playhouse 上
@MainActor
final class PlayhouseHost {
    private final class Visit {
        weak var guest: (any PlayGuest)?
        var slot: Int
        var giveUpAt: CFTimeInterval
        var startedAt: CFTimeInterval?
        var legs: [TourLeg] = []
        var bed: NeatBed?               // 整理模式里住进来的：哪个位置（nil = 来玩的）
        var settled = false             // 到了自己的位置，待着不动
        var stayUntil: CFTimeInterval = 0
        init(guest: any PlayGuest, slot: Int, giveUpAt: CFTimeInterval) {
            self.guest = guest
            self.slot = slot
            self.giveUpAt = giveUpAt
        }
    }

    private var visits: [Visit] = []
    private var nextInviteAt: CFTimeInterval = 0
    private var lastGuest: UUID?

    /// 有宠物在里面玩：要 30 帧才顺
    var isBusy: Bool { visits.contains { $0.startedAt != nil && !$0.settled } }

    func step(now: CFTimeInterval, room: Playroom) {
        guard let house = room.home(.playhouse), house.placed else {
            endAll(now, groundY: room.ground.y)
            return
        }
        let quiet = room.neatMode || room.loop?.calmMode == true || room.hidden
        for v in visits { advance(v, house: house, quiet: v.bed == nil ? quiet : !room.neatMode, now) }
        visits.removeAll { $0.guest == nil || $0.giveUpAt < 0 }
        guard !quiet else { return }
        if nextInviteAt == 0 { nextInviteAt = now + .random(in: 6...14) }
        guard now >= nextInviteAt else { return }
        nextInviteAt = now + .random(in: 14...34)
        let free = room.playGuests.filter { $0.isFreeToPlay && !room.isTucked($0.guestID) && !isVisiting($0) }
        let fresh = free.filter { $0.guestID != lastGuest }     // 别老是同一只
        if let g = (fresh.isEmpty ? free : fresh).randomElement() { invite(g, room: room, now) }
    }

    func isVisiting(_ g: any PlayGuest) -> Bool { visits.contains { $0.guest === g } }

    func hasRoom(_ room: Playroom) -> Bool {
        guard let h = room.home(.playhouse) else { return false }
        return visits.count < PlayTour.capacity(level: h.level)
    }

    /// 叫一只过去。满了 / 还没有游乐屋就返回 false
    @discardableResult
    func invite(_ g: any PlayGuest, room: Playroom, _ now: CFTimeInterval) -> Bool {
        guard let house = room.home(.playhouse), house.placed, hasRoom(room), !isVisiting(g), g.canBeGuided else { return false }
        let used = Set(visits.map(\.slot))
        let slot = (0..<4).first { !used.contains($0) } ?? 0
        visits.append(Visit(guest: g, slot: slot, giveUpAt: now + 40))
        lastGuest = g.guestID
        g.stroll(to: house.point(PlayTour.doorX, 0).x, now)
        room.requestFrame()
        return true
    }

    /// 整理模式：去游乐屋里自己的位置待着。已经在路上了 / 去不了就返回 false
    func moveIn(_ g: any PlayGuest, _ bed: NeatBed, room: Playroom, _ now: CFTimeInterval) -> Bool {
        guard let house = room.home(.playhouse), house.placed, !isVisiting(g), g.canBeGuided else { return false }
        let v = Visit(guest: g, slot: 0, giveUpAt: now + 40)
        v.bed = bed
        visits.append(v)
        g.stroll(to: house.settledBedX + CGFloat(PlayTour.doorX) * house.ps, now)
        room.requestFrame()
        return true
    }

    private func advance(_ v: Visit, house: PetHome, quiet: Bool, _ now: CFTimeInterval) {
        guard let g = v.guest else { return }
        guard let start = v.startedAt else {
            // 还在路上：到门口附近就开始玩（房子靠墙时身子长的走不到门边，从站着的地方接着走）；等太久就算了
            let door = house.point(PlayTour.doorX, 0)
            if quiet || now > v.giveUpAt || house.room.isTucked(g.guestID) {
                v.giveUpAt = -1
            } else if g.canBeGuided, v.bed == nil || !house.isMoving, abs(g.pos.x - door.x) < 24 * house.ps, abs(g.pos.y - door.y) < 4 {
                v.startedAt = now
                let start = Double((g.pos.x - house.pos.x) / house.ps)
                v.legs = v.bed.map { PlayTour.stayLegs($0, start: start) }
                    ?? PlayTour.legs(g.tourStyle, slot: v.slot, rest: .random(in: 4...8), start: start)
                g.touring = true
            }
            return
        }
        guard g.canBeGuided else {                      // 被你拎走了
            finish(v, g, held: true, now)
            return
        }
        guard let s = PlayTour.spot(v.legs, at: now - start) else {
            g.pos = CGPoint(x: house.point(PlayTour.exitX, 0).x, y: house.pos.y)
            finish(v, g, held: false, now)
            return
        }
        if s.motion == .stay, let bed = v.bed {
            if !v.settled {
                v.settled = true
                v.stayUntil = now + .random(in: 150...400)
            }
            // 整理模式关了、饿了、换位置了、待久了想走走：出去
            if g.wantsOut || house.room.neatBed(of: g.guestID) != bed || (now > v.stayUntil && !g.isNapping) {
                v.legs = PlayTour.leaveLegs(bed)
                v.startedAt = now
                v.bed = nil
                v.settled = false
                house.room.requestFrame()
                return
            }
        }
        g.pos = house.point(s.at.x, s.at.y)
        g.tourPose(s, now)
    }

    private func finish(_ v: Visit, _ g: any PlayGuest, held: Bool, _ now: CFTimeInterval) {
        v.giveUpAt = -1
        g.touring = false
        g.endTour(held: held, now)
    }

    private func endAll(_ now: CFTimeInterval, groundY: CGFloat) {
        for v in visits where v.startedAt != nil {
            // 游乐屋突然没了（被你藏起来）：先回到地上
            if let g = v.guest { if g.canBeGuided { g.pos.y = groundY }; finish(v, g, held: !g.canBeGuided, now) }
        }
        visits.removeAll()
    }
}

extension Playroom {
    /// 家里所有能去玩的宠物（流浪猫也欢迎，不过它不会自己去）
    var playGuests: [any PlayGuest] {
        cats.filter { !$0.isStray } as [any PlayGuest] + dogs + snakes + tigers + critters
    }
}
