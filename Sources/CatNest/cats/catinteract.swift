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

/// 更多互动：顺毛、揉肚皮、甩晕、扑鼠标、猫和猫之间、进出猫笼。
extension CatController {

    // MARK: - 每帧检查

    func updateInteractions(_ now: CFTimeInterval, _ dt: CGFloat) {
        updateStroking(now)
        updateTease(now, dt)
    }

    /// 顺毛：在猫身上按住不动。一直冒爱心，心情慢慢变好
    private func updateStroking(_ now: CFTimeInterval) {
        guard isPressing, activity != .dragged, now - pressStart > 0.45 else { return }
        if !stroking {
            stroking = true
            strokeTicks = 0
            Log.debug("顺毛")
            switch activity {
            case .sleeping, .walking, .crouching:
                zoomiesLeft = 0
                pendingVisit = false
                pendingFriend = nil
                pendingLaunch = nil
                setActivity(.sitting, now, duration: 3)
            default:
                break
            }
        }
        happyUntil = now + 0.4                          // 眯着眼
        activityEnd = max(activityEnd, now + 1.5)
        if now >= nextStrokeAt {
            nextStrokeAt = now + 0.5
            spawnHearts(1)
            needs.cheer(0.015)
            strokeTicks += 1
            if strokeTicks % 8 == 0 {
                gainBond(1)
                onOwnerHabit?(false)
            }     // 每顺 4 秒加 1 点亲密度
        }
    }

    /// 逗猫：鼠标在猫附近快速晃动一会儿，猫会扑过来
    private func updateTease(_ now: CFTimeInterval, _ dt: CGFloat) {
        let m = NSEvent.mouseLocation
        defer { lastMouse = m }
        guard dt > 0, !isPressing else {
            teaseTime = 0
            return
        }
        let speed = hypot(m.x - lastMouse.x, m.y - lastMouse.y) / dt
        let onGround: Bool
        if case .ground = surface { onGround = true } else { onGround = false }
        let ground = currentTerrain.groundY
        let dx = abs(m.x - pos.x)
        // Gentle cursor curiosity: turn toward nearby cursor, or playfully bat if playful/lively
        if dx < 110 && abs(m.y - pos.y) < maxJumpHeight && speed > 40 && speed <= 700 {
            if activity == .sitting || activity == .loafing {
                facingLeft = m.x < pos.x
                if (traits.contains(.playful) || traits.contains(.lively)), now >= nextTeaseAt, !needs.isSleepy, dx < 75, Double.random(in: 0..<1) < 0.08 {
                    nextTeaseAt = now + 8
                    startAct(.pawBat, now)
                    return
                }
            }
        }
        guard onGround else {
            teaseTime = 0
            return
        }
        let near = dx < 170 && dx > 25 && m.y - ground > 0 && m.y - ground < maxJumpHeight
        teaseTime = (near && speed > 700) ? teaseTime + Double(dt) : max(0, teaseTime - Double(dt) * 2)
        guard teaseTime > 0.5, now >= nextTeaseAt, !needs.isSleepy else { return }
        switch activity {
        case .sitting, .licking, .loafing, .walking: break
        default: return
        }
        nextTeaseAt = now + 6
        teaseTime = 0
        zoomiesLeft = 0
        pendingVisit = false
        pendingFriend = nil
        Log.debug("被鼠标逗到了，扑！")
        let t = currentTerrain
        crouch(for: JumpPlan(target: CGPoint(x: t.landingX(near: m.x, halfWidth: halfWidth), y: ground), windowID: nil,
                             apexExtra: max(15, m.y - ground - catHeight * 0.5)), now)
    }

    // MARK: - 揉肚皮（滚轮）

    func bellyRub(_ now: CFTimeInterval) {
        onOwnerHabit?(true)
        switch activity {
        case .rolling:
            activityEnd = max(activityEnd, now + 1.2)   // 继续滚轮就继续翻着
        case .sitting, .licking, .loafing, .sleeping, .walking:
            guard case .ground = surface else { return }
            zoomiesLeft = 0
            pendingVisit = false
            pendingFriend = nil
            Log.debug("翻肚皮")
            setActivity(.rolling, now, duration: 1.5)
            gainBond(1)
        default:
            return
        }
        needs.cheer(0.01)
        if now >= nextStrokeAt {
            nextStrokeAt = now + 0.4
            spawnHearts(1)
        }
        requestFrame()
    }

    // MARK: - 拎着甩

    /// 拖动时调用：一秒半里左右换了 5 次方向，就算被甩晕了
    func trackShake(_ p: CGPoint, _ now: CFTimeInterval) {
        let dx = p.x - lastDragX
        guard abs(dx) > 8 else { return }
        let right = dx > 0
        if right != lastDragRight { shakeTimes.append(now) }
        lastDragRight = right
        lastDragX = p.x
        shakeTimes.removeAll { now - $0 > 1.5 }
        if shakeTimes.count >= 5 { dizzy = true }
    }

    // MARK: - 猫和猫

    /// 离得最近、也在地上闲逛的另一只猫
    func nearestFriend() -> CatController? {
        guard let loop else { return nil }
        return loop.cats.filter { other in
            // 正要去吃饭 / 喝水的猫不打扰
            guard other !== self, other.pendingStation == nil, other.pendingTreat == nil, case .ground = other.surface else { return false }
            switch other.activity {
            case .sitting, .licking, .loafing, .walking: return true
            case .sleeping: return needs.isSleepy || traits.contains(.clingy)
            default: return false
            }
        }.min { abs($0.pos.x - pos.x) < abs($1.pos.x - pos.x) }
    }

    func visitCat(_ friend: CatController, _ now: CFTimeInterval) {
        Log.debug("\(name) 去找 \(friend.name)")
        pendingFriend = friend
        let side: CGFloat = pos.x < friend.pos.x ? -1 : 1
        let target = friend.pos.x + side * (halfWidth + friend.halfWidth) * 0.8
        walk(to: target, now)
        // 对方坐下来等（如果正在睡觉就别吵醒它，过去挨着睡）
        if friend.activity != .sleeping {
            friend.dropPlans()
            friend.cleanupPlay()
            friend.facingLeft = pos.x < friend.pos.x
            friend.setActivity(.sitting, now, duration: 1)
            friend.activityEnd = now + Double(abs(target - pos.x) / stage.walkSpeed) + 1.5
        }
    }

    func affinity(with other: CatController) -> Double {
        affinities[other.id.uuidString] ?? 0.0
    }

    func adjustAffinity(with other: CatController, by delta: Double) {
        let key = other.id.uuidString
        let next = clamp((affinities[key] ?? 0.0) + delta, -1.0, 1.0)
        affinities[key] = next
        let selfKey = id.uuidString
        other.affinities[selfKey] = clamp((other.affinities[selfKey] ?? 0.0) + delta, -1.0, 1.0)
    }

    func affinityTier(with other: CatController, isFamily: Bool = false) -> AffinityTier {
        AffinityTier.from(score: affinity(with: other), isFamily: isFamily)
    }

    /// 走到朋友旁边了：面对面蹭蹭；精力旺的话顺便追着跑一圈
    func nuzzle(_ friend: CatController, _ now: CFTimeInterval) {
        guard abs(friend.pos.x - pos.x) < 130, case .ground = friend.surface else {
            setActivity(.sitting, now, duration: 3)
            return
        }
        let tier = affinityTier(with: friend)
        if friend.activity == .sleeping {
            pendingVisit = false
            pendingFriend = nil
            facingLeft = friend.pos.x < pos.x
            spawnHearts(tier == .bestFriend || tier == .family ? 3 : 2)
            needs.cheer(0.06)
            adjustAffinity(with: friend, by: 0.05)
            setActivity(.sleeping, now, duration: .random(in: 12...25))
            return
        }
        switch friend.activity {
        case .sitting, .licking, .loafing, .walking: break
        default:
            setActivity(.sitting, now, duration: 3)
            return
        }
        Log.debug("\(name) 和 \(friend.name) 蹭蹭")
        onEvent?(.nuzzled(friend.name))
        adjustAffinity(with: friend, by: 0.08)
        for (cat, other) in [(self, friend), (friend, self)] {
            cat.zoomiesLeft = 0
            cat.pendingVisit = false
            cat.pendingFriend = nil
            cat.facingLeft = other.pos.x < cat.pos.x
            cat.happyUntil = now + 1.2
            cat.spawnHearts(2)
            cat.needs.cheer(0.05)
            cat.setActivity(.sitting, now, duration: .random(in: 3...5))
        }
        if courtship(with: friend, now) { return }
        if (tier == .bestFriend || tier == .family) && needs.isSleepy {
            setActivity(.sleeping, now, duration: .random(in: 18...35))
            friend.setActivity(.sleeping, now, duration: .random(in: 18...35))
            return
        }
        if (needs.isHyper || traits.contains(.lively) || traits.contains(.playful)) && Bool.random() {
            if let toy = room?.floorToys.first(where: { $0.isOnFloor && ($0.kind == .yarn || $0.kind == .bell) }) {
                toy.vel.dx = (friend.pos.x > pos.x ? 1 : -1) * 180
                friend.startPlay(with: toy, now)
            } else {
                friend.startZoomies(now)
                startZoomies(now)
            }
        } else if Double.random(in: 0..<1) < 0.45 {
            // Mutual grooming side-by-side
            setActivity(.licking, now, duration: .random(in: 3...5))
            friend.setActivity(.licking, now, duration: .random(in: 3...5))
        } else if stage == .kitten && (tier == .family || tier == .bestFriend) {
            friend.startWalking(now)
            if case .walking(let tx) = friend.activity {
                walk(to: tx + (friend.facingLeft ? 28 : -28), now)
            }
        }
    }

    // MARK: - 生小猫

    /// 一公一母两只成年猫蹭蹭：不是近亲、都不饿、心情不差、休息够了、这一对一起生的还不到 2 只，
    /// 蹭满 5 次才生一只小猫（有一只是流浪猫的话 3 次就够，它待不了多久）。返回 true 表示生了
    static let maxKidsPerPair = 2       // 每一对猫最多一起生几只（换个伴还能再生）
    static let courtshipsNeeded = 5     // 要"看对眼"几次才生

    private func courtship(with friend: CatController, _ now: CFTimeInterval) -> Bool {
        guard let loop, sex != friend.sex, stage == .adult, friend.stage == .adult,
              !(loop.areRelated?(self, friend) ?? false),
              (loop.kittensTogether?(self, friend) ?? 0) < Self.maxKidsPerPair else { return false }
        let clock = loop.clockNow?() ?? 0
        for cat in [self, friend] {
            guard clock >= cat.breedReadyAt, !cat.needs.isHungry, cat.needs.mood >= 0.4 else { return false }
        }
        let mother = sex == .female ? self : friend
        let father = sex == .female ? friend : self
        mother.courtshipCount += 1
        let needed = (isStray || friend.isStray) ? 3 : Self.courtshipsNeeded
        Log.debug("\(mother.name) 和 \(father.name) 看对眼了（\(mother.courtshipCount)/\(needed)）")
        spawnHearts(3)
        friend.spawnHearts(3)
        guard mother.courtshipCount >= needed else { return false }
        mother.courtshipCount = 0
        loop.onBirth?(mother, father)
        return true
    }
}
