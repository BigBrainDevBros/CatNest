#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// Categorises which two species are interacting.
enum PetPairKind: Equatable {
    case dogCat
    case dogDog
    case catCat
}

/// Varied spontaneous social interactions driven by personality, energy, and friendship.
enum SocialInteractionKind: String, Codable, CaseIterable, Hashable {
    // Dog <-> Cat
    case noseBoop
    case playBowTease
    case gentleChase
    case crossCuddle
    case watchGroom
    // Dog <-> Dog
    case packPlayBow
    case packZoomies
    case packBellyPlay
    case packNapPile
    // Cat <-> Cat
    case allogroom
    case sunbeamSnuggle
    case pounceTag
    case headTiltGreeting

    var affinityDelta: Double {
        switch self {
        case .crossCuddle, .packNapPile, .sunbeamSnuggle, .allogroom: return 0.10
        case .playBowTease, .packPlayBow, .packBellyPlay, .pounceTag: return 0.08
        case .gentleChase, .packZoomies: return 0.07
        case .noseBoop, .watchGroom, .headTiltGreeting: return 0.05
        }
    }

    var duration: Double {
        switch self {
        case .crossCuddle, .packNapPile, .sunbeamSnuggle: return 14.0
        case .allogroom, .watchGroom: return 5.0
        case .playBowTease, .packPlayBow, .packBellyPlay: return 3.4
        case .gentleChase, .packZoomies, .pounceTag: return 3.2
        case .noseBoop, .headTiltGreeting: return 2.8
        }
    }

    func diaryText(first: String, second: String) -> String {
        switch self {
        case .noseBoop:
            return L10n.tr("\(first) and \(second) shared a curious nose boop",
                           "\(first)和\(second)好奇地碰了碰鼻子",
                           "\(first)和\(second)好奇地碰了碰鼻子")
        case .playBowTease:
            return L10n.tr("\(first) play-bowed to \(second) and sparked a playful paw-tap",
                           "\(first)对\(second)行了玩耍鞠躬，逗得对方挥爪回应",
                           "\(first)對\(second)行了玩耍鞠躬，逗得對方揮爪回應")
        case .gentleChase:
            return L10n.tr("\(first) and \(second) played a gentle game of chase",
                           "\(first)和\(second)在桌面上开心追逐",
                           "\(first)和\(second)在桌面上開心追逐")
        case .crossCuddle:
            return L10n.tr("\(first) and \(second) curled up together for a cozy nap",
                           "\(first)和\(second)紧挨着团在一起打盹",
                           "\(first)和\(second)緊挨著團在一起打盹")
        case .watchGroom:
            return L10n.tr("\(first) sat politely watching \(second) groom",
                           "\(first)乖乖坐在一旁看\(second)舔毛",
                           "\(first)乖乖坐在一旁看\(second)舔毛")
        case .packPlayBow:
            return L10n.tr("\(first) and \(second) greeted each other with excited play bows",
                           "\(first)和\(second)互相鞠躬摇尾巴打招呼",
                           "\(first)和\(second)互相鞠躬搖尾巴打招呼")
        case .packZoomies:
            return L10n.tr("\(first) and \(second) broke into pack zoomies together",
                           "\(first)和\(second)结伴开启了小狗疯跑",
                           "\(first)和\(second)結伴開啟了小狗瘋跑")
        case .packBellyPlay:
            return L10n.tr("\(first) rolled belly-up to wrestle playfully with \(second)",
                           "\(first)翻出肚皮和\(second)打闹玩耍",
                           "\(first)翻出肚皮和\(second)打鬧玩耍")
        case .packNapPile:
            return L10n.tr("\(first) and \(second) snoozed in a warm puppy pile",
                           "\(first)和\(second)挤在一起睡成了暖暖的小狗堆",
                           "\(first)和\(second)擠在一起睡成了暖暖的小狗堆")
        case .allogroom:
            return L10n.tr("\(first) and \(second) groomed each other side by side",
                           "\(first)和\(second)并排互相舔毛",
                           "\(first)和\(second)並排互相舔毛")
        case .sunbeamSnuggle:
            return L10n.tr("\(first) and \(second) snuggled up together for a shared nap",
                           "\(first)和\(second)依偎在一起甜甜打盹",
                           "\(first)和\(second)依偎在一起甜甜打盹")
        case .pounceTag:
            return L10n.tr("\(first) and \(second) played a lively round of pounce tag",
                           "\(first)和\(second)玩了一轮你追我扑",
                           "\(first)和\(second)玩了一輪你追我撲")
        case .headTiltGreeting:
            return L10n.tr("\(first) and \(second) exchanged curious head tilts",
                           "\(first)和\(second)互相歪头打量了一番",
                           "\(first)和\(second)互相歪頭打量了一番")
        }
    }
}

/// Pure, deterministic-capable planner that selects spontaneous social interactions from personality and affinity.
enum PetSocialPlanner {
    static func weights(
        pair: PetPairKind,
        affinity: Double,
        catTraitsA: Set<Trait> = [],
        catTraitsB: Set<Trait> = [],
        dogTraitsA: Set<DogTrait> = [],
        dogTraitsB: Set<DogTrait> = [],
        energyA: Double = 0.7,
        energyB: Double = 0.7,
        recentKind: SocialInteractionKind? = nil
    ) -> [(Double, SocialInteractionKind)] {
        let tier = AffinityTier.from(score: affinity)
        let closeFriends = tier == .buddy || tier == .bestFriend || tier == .family
        let sleepy = energyA < 0.4 || energyB < 0.4
        let lively = energyA > 0.6 && energyB > 0.6
        var raw: [(Double, SocialInteractionKind)]

        switch pair {
        case .dogCat:
            let dogGentle = dogTraitsA.contains(.gentle) || dogTraitsA.contains(.cuddly)
            let dogPlayful = dogTraitsA.contains(.energetic) || dogTraitsA.contains(.goofy)
            let catPlayful = catTraitsB.contains(.playful) || catTraitsB.contains(.lively)
            let catTimid = catTraitsB.contains(.timid)
            raw = [
                (16 * (dogTraitsA.contains(.curious) || catTraitsB.contains(.curious) ? 1.5 : 1.0), .noseBoop),
                (12 * (dogPlayful ? 1.4 : 1.0) * (catPlayful ? 1.3 : 1.0) * (catTimid ? 0.4 : 1.0), .playBowTease),
                (9 * (lively ? 1.5 : 0.4) * (dogPlayful || catPlayful ? 1.3 : 0.8) * (catTimid ? 0.3 : 1.0), .gentleChase),
                (closeFriends ? (14 * (sleepy || dogGentle || catTraitsB.contains(.clingy) ? 1.8 : 1.0)) : (dogGentle && sleepy ? 4 : 0.5), .crossCuddle),
                (11 * (dogGentle || dogTraitsA.contains(.loyal) ? 1.4 : 1.0), .watchGroom),
            ]
        case .dogDog:
            let bothPlayful = dogTraitsA.contains(.energetic) || dogTraitsB.contains(.energetic) || dogTraitsA.contains(.goofy) || dogTraitsB.contains(.goofy)
            let bothGentle = dogTraitsA.contains(.gentle) || dogTraitsB.contains(.gentle) || dogTraitsA.contains(.cuddly) || dogTraitsB.contains(.cuddly)
            raw = [
                (16 * (bothPlayful ? 1.4 : 1.0), .packPlayBow),
                (11 * (lively ? 1.5 : 0.35) * (bothPlayful ? 1.35 : 0.9), .packZoomies),
                (12 * (dogTraitsA.contains(.goofy) || dogTraitsB.contains(.goofy) ? 1.6 : 1.0), .packBellyPlay),
                ((closeFriends || sleepy || bothGentle) ? (14 * (sleepy ? 1.8 : 1.0)) : 2.0, .packNapPile),
            ]
        case .catCat:
            let playful = catTraitsA.contains(.playful) || catTraitsB.contains(.playful) || catTraitsA.contains(.lively) || catTraitsB.contains(.lively)
            let affectionate = catTraitsA.contains(.clingy) || catTraitsB.contains(.clingy) || closeFriends
            raw = [
                (15 * (affectionate ? 1.5 : 1.0), .allogroom),
                ((closeFriends || sleepy) ? (15 * (sleepy ? 1.8 : 1.0)) : 2.5, .sunbeamSnuggle),
                (11 * (lively ? 1.4 : 0.35) * (playful ? 1.5 : 0.8), .pounceTag),
                (12 * (catTraitsA.contains(.curious) || catTraitsB.contains(.curious) ? 1.5 : 1.0), .headTiltGreeting),
            ]
        }

        return raw.map { (w, kind) in
            (kind == recentKind ? w * 0.25 : w, kind)
        }
    }

    static func choose(
        pair: PetPairKind,
        affinity: Double,
        catTraitsA: Set<Trait> = [],
        catTraitsB: Set<Trait> = [],
        dogTraitsA: Set<DogTrait> = [],
        dogTraitsB: Set<DogTrait> = [],
        energyA: Double = 0.7,
        energyB: Double = 0.7,
        recentKind: SocialInteractionKind? = nil,
        unitRoll: Double? = nil
    ) -> SocialInteractionKind {
        let list = weights(
            pair: pair,
            affinity: affinity,
            catTraitsA: catTraitsA,
            catTraitsB: catTraitsB,
            dogTraitsA: dogTraitsA,
            dogTraitsB: dogTraitsB,
            energyA: energyA,
            energyB: energyB,
            recentKind: recentKind
        )
        let total = list.reduce(0.0) { $0 + max(0, $1.0) }
        var r = (unitRoll ?? Double.random(in: 0..<1)) * max(total, 0.0001)
        for (w, kind) in list {
            r -= max(0, w)
            if r < 0 { return kind }
        }
        return list.last?.1 ?? .noseBoop
    }
}

/// Lightweight runtime coordinator running inside Playroom.step to spark spontaneous pet interactions.
@MainActor
final class PetSocialCoordinator {
    var onSocialEvent: (@MainActor (String, SocialInteractionKind, PetPairKind) -> Void)?
    private var nextCheckAt: CFTimeInterval = 0
    private var lastPairKind: [String: SocialInteractionKind] = [:]

    func step(now: CFTimeInterval, cats: [CatController], dogs: [Dog], calmMode: Bool) {
        guard now >= nextCheckAt else { return }
        nextCheckAt = now + (calmMode ? 14.0 : Double.random(in: 7.0...12.0))

        let eligibleDogs = dogs.filter(\.isAvailableForSocial)
        let eligibleCats = cats.filter {
            guard $0.isShowing, $0.isIdle, case .ground = $0.surface else { return false }
            return true
        }

        // Prioritize cross-species Dog <-> Cat interactions if both are present and near enough
        if !eligibleDogs.isEmpty && !eligibleCats.isEmpty && Double.random(in: 0..<1) < 0.55 {
            if triggerDogCat(dogs: eligibleDogs, cats: eligibleCats, now: now, calmMode: calmMode) { return }
        }
        // Dog <-> Dog pack interaction
        if eligibleDogs.count >= 2 && Double.random(in: 0..<1) < 0.6 {
            if triggerDogDog(dogs: eligibleDogs, now: now, calmMode: calmMode) { return }
        }
        // Cat <-> Cat spontaneous social interaction
        if eligibleCats.count >= 2 {
            _ = triggerCatCat(cats: eligibleCats, now: now, calmMode: calmMode)
        }
    }

    private func pairKey(_ a: UUID, _ b: UUID) -> String {
        let sa = a.uuidString, sb = b.uuidString
        return sa < sb ? "\(sa)-\(sb)" : "\(sb)-\(sa)"
    }

    private func triggerDogCat(dogs: [Dog], cats: [CatController], now: CFTimeInterval, calmMode: Bool) -> Bool {
        var best: (Dog, CatController, CGFloat)?
        for dog in dogs {
            for cat in cats {
                let dist = abs(dog.pos.x - cat.pos.x)
                if dist < 240, best == nil || dist < best!.2 {
                    best = (dog, cat, dist)
                }
            }
        }
        guard let (dog, cat, _) = best else { return false }
        let key = pairKey(dog.id, cat.id)
        let affinity = max(dog.affinity(with: cat.id), cat.affinities[dog.id.uuidString] ?? 0.0)
        var kind = PetSocialPlanner.choose(
            pair: .dogCat,
            affinity: affinity,
            catTraitsB: cat.traits,
            dogTraitsA: dog.traits,
            energyA: dog.needs.energy,
            energyB: cat.needs.energy,
            recentKind: lastPairKind[key]
        )
        if calmMode && (kind == .gentleChase || kind == .playBowTease) { kind = .crossCuddle }
        lastPairKind[key] = kind

        let dogFacesLeft = cat.pos.x < dog.pos.x
        let catFacesLeft = dog.pos.x < cat.pos.x
        let dur = kind.duration
        let delta = kind.affinityDelta
        dog.adjustAffinity(with: cat.id, by: delta)
        cat.affinities[dog.id.uuidString] = clamp((cat.affinities[dog.id.uuidString] ?? 0.0) + delta, -1.0, 1.0)
        cat.needs.cheer(0.06)

        switch kind {
        case .noseBoop:
            dog.performSocial(.sniff, faceLeft: dogFacesLeft, duration: dur, now: now, hearts: 1)
            cat.facingLeft = catFacesLeft
            cat.startAct(.headTilt, now)
            cat.spawnHearts(1)
        case .playBowTease:
            dog.performSocial(.playBow, faceLeft: dogFacesLeft, duration: dur, now: now, hearts: 1, sparkles: 2)
            cat.facingLeft = catFacesLeft
            cat.startAct(.pawBat, now)
            cat.spawnHearts(2)
        case .gentleChase:
            let midX = (dog.pos.x + cat.pos.x) / 2
            dog.walkToSocial(x: midX + (dogFacesLeft ? 30 : -30), then: .playBow, faceLeft: dogFacesLeft, duration: 2.0, now: now, run: true)
            cat.facingLeft = catFacesLeft
            cat.startAct(.happyBounce, now)
        case .crossCuddle:
            let targetX = cat.pos.x + (dogFacesLeft ? 34 : -34)
            dog.walkToSocial(x: targetX, then: .cuddle, faceLeft: dogFacesLeft, duration: dur, now: now, run: false)
            cat.facingLeft = catFacesLeft
            cat.startAct(.snuggle, now)
            cat.spawnHearts(3)
        case .watchGroom:
            dog.performSocial(.sit, faceLeft: dogFacesLeft, duration: dur, now: now, hearts: 1)
            cat.facingLeft = catFacesLeft
            cat.setActivity(.licking, now, duration: dur)
        default:
            break
        }

        onSocialEvent?(kind.diaryText(first: dog.name, second: cat.name), kind, .dogCat)
        return true
    }

    private func triggerDogDog(dogs: [Dog], now: CFTimeInterval, calmMode: Bool) -> Bool {
        var best: (Dog, Dog, CGFloat)?
        for i in 0..<dogs.count {
            for j in (i + 1)..<dogs.count {
                let dist = abs(dogs[i].pos.x - dogs[j].pos.x)
                if dist < 260, best == nil || dist < best!.2 {
                    best = (dogs[i], dogs[j], dist)
                }
            }
        }
        guard let (a, b, _) = best else { return false }
        let key = pairKey(a.id, b.id)
        let affinity = max(a.affinity(with: b.id), b.affinity(with: a.id))
        var kind = PetSocialPlanner.choose(
            pair: .dogDog,
            affinity: affinity,
            dogTraitsA: a.traits,
            dogTraitsB: b.traits,
            energyA: a.needs.energy,
            energyB: b.needs.energy,
            recentKind: lastPairKind[key]
        )
        if calmMode && (kind == .packZoomies || kind == .packPlayBow) { kind = .packNapPile }
        lastPairKind[key] = kind

        let aLeft = b.pos.x < a.pos.x
        let bLeft = a.pos.x < b.pos.x
        let dur = kind.duration
        a.adjustAffinity(with: b.id, by: kind.affinityDelta)
        b.adjustAffinity(with: a.id, by: kind.affinityDelta)

        switch kind {
        case .packPlayBow:
            a.performSocial(.playBow, faceLeft: aLeft, duration: dur, now: now, hearts: 2, sparkles: 1)
            b.performSocial(.playBow, faceLeft: bLeft, duration: dur, now: now, hearts: 2, sparkles: 1)
        case .packZoomies:
            let mid = (a.pos.x + b.pos.x) / 2
            a.walkToSocial(x: mid + (aLeft ? -70 : 70), then: .hop, faceLeft: aLeft, duration: 1.2, now: now, run: true)
            b.walkToSocial(x: mid + (bLeft ? -70 : 70), then: .hop, faceLeft: bLeft, duration: 1.2, now: now, run: true)
        case .packBellyPlay:
            a.performSocial(.bellyUp, faceLeft: aLeft, duration: dur, now: now, hearts: 2)
            b.performSocial(.playBow, faceLeft: bLeft, duration: dur, now: now, sparkles: 2)
        case .packNapPile:
            a.walkToSocial(x: b.pos.x + (aLeft ? 34 : -34), then: .cuddle, faceLeft: aLeft, duration: dur, now: now)
            b.performSocial(.cuddle, faceLeft: bLeft, duration: dur + 2, now: now, hearts: 2)
        default:
            break
        }

        onSocialEvent?(kind.diaryText(first: a.name, second: b.name), kind, .dogDog)
        return true
    }

    private func triggerCatCat(cats: [CatController], now: CFTimeInterval, calmMode: Bool) -> Bool {
        var best: (CatController, CatController, CGFloat)?
        for i in 0..<cats.count {
            for j in (i + 1)..<cats.count {
                let dist = abs(cats[i].pos.x - cats[j].pos.x)
                if dist < 200, best == nil || dist < best!.2 {
                    best = (cats[i], cats[j], dist)
                }
            }
        }
        guard let (a, b, _) = best else { return false }
        let key = pairKey(a.id, b.id)
        let affinity = a.affinity(with: b)
        var kind = PetSocialPlanner.choose(
            pair: .catCat,
            affinity: affinity,
            catTraitsA: a.traits,
            catTraitsB: b.traits,
            energyA: a.needs.energy,
            energyB: b.needs.energy,
            recentKind: lastPairKind[key]
        )
        if calmMode && kind == .pounceTag { kind = .sunbeamSnuggle }
        lastPairKind[key] = kind

        let aLeft = b.pos.x < a.pos.x
        let bLeft = a.pos.x < b.pos.x
        let dur = kind.duration
        a.adjustAffinity(with: b, by: kind.affinityDelta)
        a.needs.cheer(0.06)
        b.needs.cheer(0.06)

        switch kind {
        case .allogroom:
            a.facingLeft = aLeft; b.facingLeft = bLeft
            a.setActivity(.licking, now, duration: dur)
            b.setActivity(.licking, now, duration: dur)
            a.spawnHearts(2); b.spawnHearts(2)
        case .sunbeamSnuggle:
            a.facingLeft = aLeft; b.facingLeft = bLeft
            a.startAct(.snuggle, now)
            b.startAct(.snuggle, now)
            a.spawnHearts(2); b.spawnHearts(2)
        case .pounceTag:
            a.facingLeft = aLeft; b.facingLeft = bLeft
            a.startAct(.wiggle, now)
            b.startAct(.happyBounce, now)
        case .headTiltGreeting:
            a.facingLeft = aLeft; b.facingLeft = bLeft
            a.startAct(.headTilt, now)
            b.startAct(.slowBlink, now)
            a.spawnHearts(1); b.spawnHearts(1)
        default:
            break
        }

        onSocialEvent?(kind.diaryText(first: a.name, second: b.name), kind, .catCat)
        return true
    }
}
