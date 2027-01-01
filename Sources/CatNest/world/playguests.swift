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

// 每种宠物怎么去游乐屋玩、右键面板上的"去玩"和"回家"按钮做什么（见 Playhouse.swift）

extension CatController: PlayGuest {
    var guestID: UUID { id }
    var tourStyle: TourStyle { .climber }
    var isNapping: Bool { activity == .sleeping }
    var wantsOut: Bool {
        guard let room else { return false }
        return (needs.isHungry && wants(room.bowl)) || (needs.isThirsty && wants(room.fountain))
    }
    var canGoHome: Bool { !isStray && room?.home(.catHouse)?.placed == true }
    var isFreeToPlay: Bool { isIdle && surface == .ground && !isLeaving && inBox == nil && !needs.isHungry && !needs.isSleepy }
    var canBeGuided: Bool {
        guard surface == .ground, !inCondo, isShowing, inBox == nil else { return false }
        if touring { return activity != .dragged }
        switch activity {
        case .dragged, .airborne, .crouching, .treating, .eating: return false
        default: return true
        }
    }

    func stroll(to x: CGFloat, _ now: CFTimeInterval) {
        dropPlans()
        cleanupPlay()
        walk(to: x, now)
    }

    func tourPose(_ s: TourSpot, _ now: CFTimeInterval) {
        facingLeft = s.facingLeft
        switch s.motion {
        case .walk, .climb, .fly:
            if case .walking = activity { return }
            setActivity(.walking(targetX: pos.x), now)
        case .rest:
            if activity != .sitting { setActivity(.sitting, now, duration: 60) }
        case .slide:
            if activity != .loafing { setActivity(.loafing, now, duration: 60) }
        case .stay:
            if case .walking = activity { neatSleep(now) } else if now >= activityEnd { neatSleep(now) }
        }
    }

    func endTour(held: Bool, _ now: CFTimeInterval) {
        guard !held else { return }
        dropPlans()
        needs.cheer(0.08)
        spawnHearts(2)
        setActivity(.sitting, now, duration: .random(in: 2...4))
    }

    func prepareToHide(_ now: CFTimeInterval) {
        dropPlans()
        cleanupPlay()
        if inCondo { leaveCondo(now) }
        if surface == .ground { setActivity(.sitting, now, duration: 2) }
    }

    func playNow(_ now: CFTimeInterval) {
        guard canBeGuided, !touring else { return }
        dropPlans()
        cleanupPlay()
        let toys = room?.floorToys.filter { $0.availableForCat && !$0.occupied && $0.claimedBy == nil } ?? []
        if let toy = toys.randomElement() {
            startPlay(with: toy, now)
        } else {
            actQueue = [.hop, .spin]
            startAct(.hop, now)
        }
        requestFrame()
    }

    func goHomeNow(_ now: CFTimeInterval) {
        guard canBeGuided, !touring, let h = room?.home(.catHouse), h.placed else { return }
        dropPlans()
        cleanupPlay()
        visitAttraction(Attraction(id: Self.homeNapID, x: h.settledBedX, kind: .nap, weight: 0), now)
        requestFrame()
    }
}

extension Dog: PlayGuest {
    var isNapping: Bool { act == .sleep }
    var guestID: UUID { id }
    var tourStyle: TourStyle { .climber }
    var canGoHome: Bool { !isVisitor }
    var isFreeToPlay: Bool { isAvailableForSocial && !wantsWalk && !needs.isTired && !isVisitor }
    var canBeGuided: Bool {
        guard placed, !isOut else { return false }
        switch act {
        case .dragged, .falling, .inHouse: return false
        default: return true
        }
    }

    func stroll(to x: CGFloat, _ now: CFTimeInterval) {
        walkToSocial(x: x, then: .wagSit, faceLeft: false, duration: 3, now: now)
        actUntil = now + 40
    }

    func tourPose(_ s: TourSpot, _ now: CFTimeInterval) {
        facingLeft = s.facingLeft
        switch s.motion {
        case .walk, .climb, .fly:
            targetX = pos.x                             // 有目标，走路的腿才会动
            if act != .walk { set(.walk, now, 60) }
        case .rest:
            if act != .wagSit { set(.wagSit, now, 60) }
        case .slide:
            if act != .lie { set(.lie, now, 60) }
        case .stay:
            if act == .walk || now >= actUntil { neatSleep(now) }
        }
    }

    func endTour(held: Bool, _ now: CFTimeInterval) {
        guard !held else { return }
        interrupt()
        needs.playSession(amount: 0.15)
        mood = min(1, mood + 0.08)
        spawnHearts(2)
        set(.wagSit, now, .random(in: 2...4))
    }

    func prepareToHide(_ now: CFTimeInterval) {
        interrupt()
        set(.sit, now, 2)
    }

    func playNow(_ now: CFTimeInterval) {
        guard canBeGuided, !touring else { return }
        interrupt()
        begin(Bool.random() ? .zoomies : .playBow, now)
        room.requestFrame()
    }

    func goHomeNow(_ now: CFTimeInterval) {
        guard canBeGuided, !touring else { return }
        interrupt()
        if let h = usableHouse() { goToHouse(h, now) } else if let x = bedSpot() { restAt(x, now) } else { set(.sleep, now, .random(in: 40...80)) }
        room.requestFrame()
    }
}

extension Snake: PlayGuest {
    var isNapping: Bool { act == .sleep }
    var guestID: UUID { id }
    var tourStyle: TourStyle { .ground }
    var canGoHome: Bool { room.home(.terrarium)?.placed == true }
    var isFreeToPlay: Bool {
        guard placed, errandToy == nil, !goingToBuddy else { return false }
        switch act {
        case .rest, .tongue, .raise, .bask: return true
        default: return false
        }
    }
    var canBeGuided: Bool {
        guard placed else { return false }
        switch act {
        case .dragged, .falling, .inBox, .shed: return false
        default: return true
        }
    }

    func stroll(to x: CGFloat, _ now: CFTimeInterval) {
        interrupt()
        walk(to: x, then: .tongue, now)
    }

    func tourPose(_ s: TourSpot, _ now: CFTimeInterval) {
        facingLeft = s.facingLeft
        if s.motion == .stay {
            if act == .slither || now >= actUntil { neatSleep(now) }
        } else if s.motion == .rest {
            if act != .coil { set(.coil, now, 60) }
        } else {
            targetX = pos.x
            if act != .slither { set(.slither, now, 60) }
        }
    }

    func endTour(held: Bool, _ now: CFTimeInterval) {
        guard !held else { return }
        interrupt()
        mood = min(1, mood + 0.08)
        spawnHearts(1)
        set(.tongue, now, 1.6)
    }

    func prepareToHide(_ now: CFTimeInterval) {
        interrupt()
        set(.rest, now, 2)
    }

    func playNow(_ now: CFTimeInterval) {
        guard canBeGuided, !touring else { return }
        interrupt()
        begin(coilableToy() != nil ? .coilToy : .raise, now)
        room.requestFrame()
    }

    func goHomeNow(_ now: CFTimeInterval) {
        guard canBeGuided, !touring else { return }
        interrupt()
        begin(.sleep, now)
        room.requestFrame()
    }
}

extension Tiger: PlayGuest {
    var isNapping: Bool { act == .sleep }
    var guestID: UUID { id }
    var tourStyle: TourStyle { .ground }
    var canGoHome: Bool { room.home(.tigerDen)?.placed == true }
    var isFreeToPlay: Bool {
        guard placed else { return false }
        switch act {
        case .stand, .sit, .loaf: return true
        default: return false
        }
    }
    var canBeGuided: Bool {
        guard placed else { return false }
        switch act {
        case .dragged, .falling, .leap: return false
        default: return true
        }
    }

    func stroll(to x: CGFloat, _ now: CFTimeInterval) {
        pounceToy = nil
        walk(to: x, then: .sit, now)
    }

    func tourPose(_ s: TourSpot, _ now: CFTimeInterval) {
        facingLeft = s.facingLeft
        if s.motion == .stay {
            if act == .walk || now >= actUntil { neatSleep(now) }
            return
        }
        let want: Act = s.motion == .rest ? .loaf : .walk
        if act != want { set(want, now, 60) }
    }

    func endTour(held: Bool, _ now: CFTimeInterval) {
        targetX = nil
        guard !held else { return }
        mood = min(1, mood + 0.08)
        spawnHearts(2)
        set(.sit, now, 3)
    }

    func prepareToHide(_ now: CFTimeInterval) {
        targetX = nil
        pounceToy = nil
        set(.sit, now, 2)
    }

    func playNow(_ now: CFTimeInterval) {
        guard canBeGuided, !touring else { return }
        targetX = nil
        begin(pounceTarget() != nil ? .crouch : .walk, now)
        room.requestFrame()
    }

    func goHomeNow(_ now: CFTimeInterval) {
        guard canBeGuided, !touring else { return }
        targetX = nil
        pounceToy = nil
        begin(.sleep, now)
        room.requestFrame()
    }
}

extension Critter: PlayGuest {
    var guestID: UUID { id }
    var tourStyle: TourStyle { kind == .bird ? .flyer : .climber }
}
