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

/// 狗的"身体"部分：窗口怎么摆、帧率、走路、被鼠标拎起来和掉下来
extension Dog {

    // MARK: - 窗口（省 CPU 的关键）

    #if canImport(AppKit) && !WINSHIM
    /// 窗口比画布左右各宽 160 点、上下各高 48 点：狗走动时只挪里面的画布，窗口不动，
    /// 快走出去了才把窗口挪一次。每挪一次窗口 macOS 的 WindowManager 都要重算一遍，
    /// 一秒挪 60 次会让它吃掉三成 CPU（和猫的做法一样，见 CatController.slack）
    static let slack = NSSize(width: 160, height: 48)
    #else
    static let slack = NSSize.zero          // Windows 没有这个问题，窗口照旧跟着狗走
    #endif

    /// 把狗的画布放到 canvasOrigin：画布还在窗口里面就只挪画布；出界了才挪窗口（让画布回到正中间）
    func placeCanvas() {
        let inner = canvasFrame
        if !panel.frame.contains(inner) {
            panel.setFrameOrigin(NSPoint(x: inner.minX - Self.slack.width, y: inner.minY - Self.slack.height))
        }
        #if canImport(AppKit) && !WINSHIM
        let local = NSPoint(x: inner.minX - panel.frame.minX, y: inner.minY - panel.frame.minY)
        if view.frame.origin != local { view.setFrameOrigin(local) }
        #endif
    }

    // MARK: - 帧率：动得越少，帧率越低

    /// 现在是不是真的在挪位置
    var isMovingNow: Bool {
        switch act {
        case .walk, .run, .zoomies, .carry, .greet: return targetX != nil
        case .follow: return followMoving
        case .falling, .dragged: return true
        default: return false
        }
    }

    /// 需要的帧率：走路跑步 30，原地小动作 6～20，趴着睡觉 3，在狗窝里 2
    func desiredFPS(hidden: Bool) -> Double {
        if hidden || isOut { return 0 }
        if act == .inHouse { return 2 }
        var fps = Self.baseFPS(act, moving: isMovingNow)
        if isPressing { fps = max(fps, 20) }
        if !particles.isEmpty {
            // 只有 Zzz 在慢慢飘：6 帧就够；爱心星星飘得快一点：20 帧
            let onlyZzz = !particles.contains { $0.kind != .zzz }
            fps = max(fps, onlyZzz ? 6 : 20)
        }
        return fps
    }

    /// 每个动作本身要多少帧（动画换帧越快，要的帧越多）
    static func baseFPS(_ act: Act, moving: Bool) -> Double {
        switch act {
        case .walk, .run, .zoomies, .carry, .greet, .falling: return 30
        case .follow: return moving ? 30 : 12
        case .dragged, .spin, .chaseTail, .shake, .dig, .scratch: return 20
        case .hop, .bark, .playBow, .trickPaw, .sneeze, .nudge, .drink, .wagSit, .pant: return 12
        case .stand, .sit, .sniff, .sniffBowl, .leash, .headTilt, .stretch, .bellyUp, .yawn, .howl, .beg, .rollOver: return 6
        case .lie, .sleep, .cuddle: return 3
        case .inHouse: return 2
        }
    }

    // MARK: - 走路

    /// 往 targetX 走（跑、疯跑、叼着玩具、去找猫都走这里）
    func stepWalk(_ now: CFTimeInterval, dt: CGFloat, lo: CGFloat, hi: CGFloat) {
        refreshErrandTarget(now)
        guard act == .walk || act == .run || act == .zoomies || act == .carry || act == .greet else { return }
        guard let raw = targetX else {
            finish(now)
            return
        }
        let tx: CGFloat
        if case .none = errand {
            tx = min(max(raw, lo), hi)
        } else {
            tx = raw                        // 去饮水机、狗窝：可以走出平时的范围一点
        }
        let speed = Self.speed(act) * ps
        let dx = tx - pos.x
        if abs(dx) <= speed * dt {
            pos.x = tx
            targetX = nil
            arrive(now)
        } else {
            pos.x += dx > 0 ? speed * dt : -speed * dt
            facingLeft = dx < 0
        }
    }

    /// 走路速度（格 / 秒）
    static func speed(_ act: Act) -> CGFloat {
        switch act {
        case .run: return 30
        case .zoomies: return 46
        case .carry: return 15
        case .follow: return 14
        default: return 12
        }
    }

    /// 跟着鼠标走：离得远就小跑，到了旁边就坐下摇尾巴看着它
    func stepFollow(_ now: CFTimeInterval, dt: CGFloat, lo: CGFloat, hi: CGFloat) {
        let m = NSEvent.mouseLocation
        let tooFar = abs(m.x - pos.x) > 520 || m.y > lastFloor.y + 320 || m.y < lastFloor.y - 120
        if now >= actUntil || tooFar {
            followMoving = false
            facingLeft = m.x < pos.x
            set(.wagSit, now, .random(in: 2...3.5))
            if !tooFar { spawnHearts(1) }
            return
        }
        let side: CGFloat = m.x >= pos.x ? -1 : 1
        let goal = min(max(m.x + side * 28, lo), hi)
        let dx = goal - pos.x
        let threshold: CGFloat = followMoving ? 3 : 18          // 停下以后要离远一点才重新走（不然会一抖一抖）
        if abs(dx) > threshold {
            let speed = (abs(dx) > 160 ? 28 : Self.speed(.follow)) * ps
            pos.x += dx > 0 ? min(speed * dt, dx) : max(-speed * dt, dx)
            facingLeft = dx < 0
            followMoving = true
        } else {
            followMoving = false
            facingLeft = m.x < pos.x
        }
    }

    // MARK: - 鼠标：单击摸它，按住拖动就把它拎起来

    /// 被拎着时，鼠标到脚底的距离（拎的是后颈）
    var gripHeight: CGFloat { CGFloat(DogArtist.dangleGrip.y - DogArtist.foot) * ps + ps / 2 }

    func pixelMouseDown(_ view: PixelView, at p: CGPoint) {
        isPressing = true
        pressPoint = p
        drag.reset(p, CACurrentMediaTime())
    }

    func pixelMouseDragged(_ view: PixelView, to p: CGPoint) {
        guard isPressing else { return }
        let now = CACurrentMediaTime()
        if act != .dragged {
            guard hypot(p.x - pressPoint.x, p.y - pressPoint.y) > 6, act != .inHouse else { return }   // 抖一下不算拖
            beginDrag(now)
        }
        pos = CGPoint(x: p.x, y: p.y - gripHeight)
        drag.add(p, now)
        render(now: now, hidden: room.hidden)
    }

    func pixelMouseUp(_ view: PixelView, at p: CGPoint) {
        guard isPressing else { return }
        isPressing = false
        let now = CACurrentMediaTime()
        if act == .dragged {
            startFall(now, throwing: drag.throwVelocity)
            room.requestFrame()
            return
        }
        if hypot(p.x - pressPoint.x, p.y - pressPoint.y) < 8 { onClick?(self) }
    }

    /// 被拎起来了：手上的事都不做了，四条腿在空中乱蹬
    func beginDrag(_ now: CFTimeInterval) {
        interrupt()
        set(.dragged, now, 3600)
        Log.debug("\(name) 被拎起来了")
        room.loop?.refreshTimer(now)
    }

    /// 松手：带着一点甩出去的速度往下掉
    func startFall(_ now: CFTimeInterval, throwing v: CGVector = .zero) {
        vel = CGVector(dx: clamp(v.dx * 0.5, -320, 320), dy: clamp(v.dy * 0.4, -200, 260))
        bounced = false
        fallStartY = pos.y
        set(.falling, now, 10)
    }

    /// 往下掉；落地时摔得重就弹一下，然后甩甩毛
    func stepFall(_ now: CFTimeInterval, dt: CGFloat, floor: Floor, lo: CGFloat, hi: CGFloat) {
        vel.dy = max(vel.dy - Physics.gravity * dt, -Physics.maxFallSpeed)
        vel.dx *= max(0, 1 - 0.8 * dt)
        pos.x += vel.dx * dt
        pos.y += vel.dy * dt
        if pos.x < lo { pos.x = lo; vel.dx = abs(vel.dx) * 0.4 }
        if pos.x > hi { pos.x = hi; vel.dx = -abs(vel.dx) * 0.4 }
        guard pos.y <= floor.y else { return }
        pos.y = floor.y
        if !bounced && vel.dy < -320 {
            vel.dy = -vel.dy * 0.28                 // 弹一小下
            bounced = true
            return
        }
        land(now)
    }

    private func land(_ now: CFTimeInterval) {
        let height = fallStartY - lastFloor.y
        vel = .zero
        if debugCycleActs {
            finish(now)
            return
        }
        if height > 90 {
            set(.shake, now, 1.1)                   // 摔得有点高：先甩甩毛定定神
            queue = [(Bool.random() ? .wagSit : .headTilt, 2.2)]
        } else {
            set(.stand, now, 0.4)
            queue = Bool.random() ? [(.shake, 1.1)] : [(.wagSit, 2.2)]
        }
        // 这里是在每帧的 step 里，不用 requestFrame（不然会在一帧里面又跑一帧）
    }

    // MARK: - 叼着的玩具

    /// 嘴在屏幕上的位置（叼玩具用）
    func mouthPoint() -> CGPoint {
        let m = book.sprite(DogKey(pose: .carryToy, facingLeft: facingLeft)).mouth
        let cx = CGFloat(facingLeft ? DogArtist.width - DogArtist.centerX : DogArtist.centerX)
        return CGPoint(x: pos.x + (m.x - cx) * ps, y: pos.y + (m.y - CGFloat(DogArtist.foot)) * ps)
    }

    /// 叼着走：让玩具的位置跟着嘴（存档时就是对的位置）
    func updateCarried() {
        guard let toy = carried else { return }
        toy.pos = CGPoint(x: mouthPoint().x, y: pos.y)
    }

    /// 把嘴里的玩具放下（它会自己掉到地上）
    func dropCarried() {
        guard let toy = carried else { return }
        carried = nil
        let m = mouthPoint()
        toy.dropByCat(at: CGPoint(x: m.x, y: max(pos.y, m.y - 3 * ps)))
    }

    // MARK: - 姿势表

    /// 某个动作在某个时刻画哪一帧（纯函数，测试也用它）
    /// t：这个动作做了多久；duration：一共要做多久；moving：是不是正在走
    static func spriteKey(act: Act, t: Double, duration: Double, now: Double,
                          facingLeft: Bool, moving: Bool) -> DogKey {
        var key = DogKey(pose: .stand, frame: 0, facingLeft: facingLeft)
        switch act {
        case .stand: key.pose = .stand; key.frame = Int(now * 2) % 2
        case .walk, .greet: key.pose = .walk; key.frame = Int(now * 8) % 4
        case .run: key.pose = .run; key.frame = Int(now * 12) % 4
        case .sit: key.pose = .sit; key.frame = Int(now * 3) % 2
        case .lie: key.pose = .lie; key.frame = Int(now) % 2
        case .sleep, .inHouse: key.pose = .sleep; key.frame = Int(now * 1.2) % 2
        case .sniff, .sniffBowl: key.pose = .sniff; key.frame = Int(now * 3) % 2
        case .hop: key.pose = .hop; key.frame = Int(t * 6) % 2
        case .bark: key.pose = .bark; key.frame = Int(t * 5) % 2
        case .leash: key.pose = .leash; key.frame = Int(now * 3) % 2
        case .playBow: key.pose = .playBow; key.frame = Int(t * 6) % 2
        case .bellyUp: key.pose = .bellyUp; key.frame = Int(t * 3) % 2
        case .headTilt: key.pose = .headTilt; key.frame = Int(t * 2) % 2
        case .stretch: key.pose = .stretch; key.frame = Int(t * 1.5) % 2
        case .spin:
            key.pose = .spin
            key.frame = Int(t * 10) % 4
            if Int(t * 5) % 2 == 1 { key.facingLeft.toggle() }
        case .dig: key.pose = .dig; key.frame = Int(t * 8) % 2
        case .trickPaw: key.pose = .trickPaw; key.frame = Int(t * 4) % 2
        case .cuddle: key.pose = .cuddle; key.frame = Int(now * 1.1) % 2
        default:
            newSpriteKey(&key, act: act, t: t, duration: duration, now: now, moving: moving)
        }
        return key
    }

    /// 新动作的姿势（拆出来写，免得一个 switch 太长）
    private static func newSpriteKey(_ key: inout DogKey, act: Act, t: Double, duration: Double,
                                     now: Double, moving: Bool) {
        switch act {
        case .dragged: key.pose = .dangle; key.frame = Int(t * 6) % 2
        case .falling: key.pose = .dangle; key.frame = Int(t * 10) % 2
        case .yawn: key.pose = .yawn; key.frame = t < duration * 0.3 ? 0 : 1
        case .scratch: key.pose = .scratch; key.frame = Int(t * 10) % 2
        case .shake: key.pose = .shake; key.frame = Int(t * 12) % 2
        case .sneeze: key.pose = .sneeze; key.frame = t < 0.6 ? 0 : 1
        case .rollOver: rollKey(&key, t: t, duration: duration)
        case .chaseTail:
            key.pose = .tailChase
            key.frame = Int(t * 8) % 2
            if Int(t * 3) % 2 == 1 { key.facingLeft.toggle() }
        case .zoomies: key.pose = .zoom; key.frame = Int(now * 14) % 2
        case .wagSit: key.pose = .wagSit; key.frame = Int(t * 8) % 2
        case .howl: key.pose = .howl; key.frame = Int(t * 1.5) % 2
        case .pant: key.pose = .pant; key.frame = Int(t * 5) % 2
        case .beg: key.pose = .beg; key.frame = Int(t * 3) % 2
        case .nudge: key.pose = .nudge; key.frame = t < 0.45 ? 0 : 1
        case .carry: key.pose = .carryToy; key.frame = moving ? Int(now * 8) % 4 : 0
        case .drink: key.pose = .drink; key.frame = Int(t * 5) % 2
        case .follow:
            if moving {
                key.pose = .walk; key.frame = Int(now * 8) % 4
            } else {
                key.pose = .wagSit; key.frame = Int(t * 8) % 2
            }
        default: break
        }
    }

    /// 打滚：趴下 → 侧躺 → 翻肚皮 → 另一边侧躺 → 另一边趴下
    private static func rollKey(_ key: inout DogKey, t: Double, duration: Double) {
        let p = duration > 0 ? t / duration : 0
        if p < 0.2 {
            key.pose = .lie
        } else if p < 0.4 {
            key.pose = .rollSide
            key.frame = Int(t * 6) % 2
        } else if p < 0.6 {
            key.pose = .bellyUp
            key.frame = Int(t * 4) % 2
        } else if p < 0.8 {
            key.pose = .rollSide
            key.frame = Int(t * 6) % 2
            key.facingLeft.toggle()
        } else {
            key.pose = .lie
            key.facingLeft.toggle()
        }
    }
}
