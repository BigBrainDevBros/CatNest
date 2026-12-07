#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

enum Physics {
    static let gravity: CGFloat = 2200          // pt/秒²
    static let maxFallSpeed: CGFloat = 1800
    static let maxJumpDistance: CGFloat = 280   // 水平距离超过这个就先走过去再跳
}

/// 把 v 限制在 lo...hi 之间。<T: Comparable> 是泛型：任何能比大小的类型都能用。
func clamp<T: Comparable>(_ v: T, _ lo: T, _ hi: T) -> T { min(max(v, lo), hi) }

/// 物理：重力、落地、跟着窗口走。
extension CatController {

    // MARK: - 屏幕

    /// 猫所在（或正下方）的屏幕
    func screenUnder(_ p: CGPoint) -> NSScreen? {
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return nil }
        if let s = screens.first(where: { $0.frame.contains(p) }) { return s }
        let column = screens.filter { p.x >= $0.frame.minX && p.x < $0.frame.maxX }
        if let below = column.filter({ $0.frame.maxY <= p.y }).max(by: { $0.frame.maxY < $1.frame.maxY }) {
            return below
        }
        if let any = column.first { return any }
        return screens.min { distance(p, $0.frame) < distance(p, $1.frame) } ?? screens.first
    }

    private func distance(_ p: CGPoint, _ r: CGRect) -> CGFloat {
        hypot(max(r.minX - p.x, 0, p.x - r.maxX), max(r.minY - p.y, 0, p.y - r.maxY))
    }

    /// 能不能趴在 p 这个位置：不能钻到菜单栏下面，也不能贴着 Dock
    func isValidPerch(_ p: CGPoint) -> Bool {
        guard let s = NSScreen.screens.first(where: { $0.frame.contains(CGPoint(x: p.x, y: p.y - 1)) }) else {
            return false
        }
        let vf = s.visibleFrame      // visibleFrame = 屏幕去掉菜单栏和 Dock 之后的区域
        return p.y > vf.minY + 8 && p.y + catHeight <= vf.maxY
            && p.x >= vf.minX + halfWidth * 0.5 && p.x <= vf.maxX - halfWidth * 0.5
    }

    // MARK: - 站在地面 / 窗口上

    /// 返回 false 表示脚下没东西了，已经开始往下掉
    func stayOnSurface(_ now: CFTimeInterval) -> Bool {
        switch surface {
        case .ground:
            return keepOnGround(now)
        case .window(let id, let offsetX):
            return followPerch(id: id, offsetX: offsetX, now: now)
        case .cabinet(let offsetX):
            return followCabinet(offsetX: offsetX, now: now)
        case .tree(let spot, let offsetX):
            return followTree(spot: spot, offsetX: offsetX, now: now)
        }
    }

    /// 站在柜子上：柜子动（比如全屏时掉下去）猫也跟着动
    func followCabinet(offsetX: CGFloat, now: CFTimeInterval) -> Bool {
        guard let plat = room?.cabinetPlatform else {
            startFalling(ignoring: nil, now)
            return false
        }
        let offset = clamp(offsetX, 0, plat.maxX - plat.minX)
        let p = CGPoint(x: plat.minX + offset, y: plat.y)
        if abs(p.x - pos.x) > 0.5 || abs(p.y - pos.y) > 0.5 { followBoostUntil = now + 0.5 }
        pos = p
        surface = .cabinet(offsetX: offset)
        return true
    }

    /// 地面：主界面是 Dock 顶，全屏时是屏幕最底边（见 Terrain.swift）
    @discardableResult
    func keepOnGround(_ now: CFTimeInterval) -> Bool {
        let t = currentTerrain
        let ground = t.groundY
        let range = t.walkRange(halfWidth: halfWidth)
        if pos.y > ground + 2 {
            // 脚下空了：进了全屏（全屏没有 Dock）、或者 Dock 自动隐藏了
            Log.debug("脚下没有 Dock 了 → 掉到屏幕底部")
            startFalling(ignoring: nil, now)
            return false
        }
        if pos.y < ground - 2 {
            // 脚下冒出了 Dock（比如退出全屏）：跳上去
            Log.debug("Dock 出现在脚下 → 跳上去")
            let x = t.landingX(near: pos.x, halfWidth: halfWidth)
            launch(JumpPlan(target: CGPoint(x: x, y: ground), windowID: nil, apexExtra: 18), now)
            return false
        }
        pos.y = ground
        if !range.contains(pos.x) {
            // 站到 Dock 外面去了（比如有 App 退出、Dock 变窄）：自己走回 Dock 上
            switch activity {
            case .sitting, .licking, .loafing, .sleeping:
                Log.debug("站在 Dock 外面了 → 走回去")
                walk(to: t.landingX(near: pos.x, halfWidth: halfWidth), now)
            default:
                break
            }
        }
        pos.x = clamp(pos.x, t.minX + halfWidth, t.maxX - halfWidth)
        return true
    }

    /// 趴在窗口顶上：每帧查一次窗口位置，窗口动猫也动；窗口没了就掉下去
    func followPerch(id: CGWindowID, offsetX: CGFloat, now: CFTimeInterval) -> Bool {
        guard let w = WindowScanner.window(id: id), w.isOnScreen else {
            Log.debug("窗口不见了（关闭 / 最小化 / 切换了桌面）→ 掉下去")
            startFalling(ignoring: id, now)
            return false
        }
        guard w.frame.width >= halfWidth * 2 else {
            startFalling(ignoring: id, now)
            return false
        }
        let offset = clamp(offsetX, halfWidth, w.frame.width - halfWidth)
        let p = CGPoint(x: (w.frame.minX + offset).rounded(), y: w.frame.maxY)
        guard isValidPerch(p) else {
            Log.debug("窗口被拖到没地方站了 → 掉下去")
            startFalling(ignoring: id, now)
            return false
        }
        let moved = hypot(p.x - pos.x, p.y - pos.y)
        if moved > 0.5 {
            if now > followBoostUntil { Log.debug("窗口在移动，跟着走") }
            followBoostUntil = now + 1.0        // 窗口在被拖动：临时 60fps，跟得更顺
            if moved > 18 && activity == .sleeping {
                setActivity(.sitting, now, duration: 2)
            }
        }
        pos = p
        surface = .window(id: id, offsetX: offset)

        // Cursor-safe avoidance: if user's cursor lingers close on the window edge while loafing/sitting, scoot aside
        if activity == .sitting || activity == .loafing {
            let m = NSEvent.mouseLocation
            if abs(m.x - p.x) < 22 && abs(m.y - p.y) < 18 && w.frame.width > halfWidth * 4 {
                let shift: CGFloat = (m.x >= p.x ? -28 : 28)
                let newOffset = clamp(offset + shift, max(84, halfWidth), w.frame.width - halfWidth)
                if abs(newOffset - offset) > 6 {
                    pos.x = (w.frame.minX + newOffset).rounded()
                    surface = .window(id: id, offsetX: newOffset)
                }
            }
        }

        if now - lastCoverCheck > 1.0 {         // 每秒检查一次有没有被别的窗口盖住
            lastCoverCheck = now
            if WindowScanner.isPerchCovered(windowID: id, at: CGPoint(x: p.x, y: p.y - 3)) {
                Log.debug("趴的地方被别的窗口挡住了 → 掉下去")
                startFalling(ignoring: id, now)
                return false
            }
        }
        return true
    }

    // MARK: - 空中

    func startFalling(ignoring id: CGWindowID?, _ now: CFTimeInterval, keepVelocity: Bool = false) {
        if !keepVelocity { vel = .zero }
        ignoreWindowID = id
        pendingLaunch = nil
        setActivity(.airborne, now)
        refreshSnapshot(now)
    }

    func refreshSnapshot(_ now: CFTimeInterval) {
        snapshot = WindowScanner.visibleWindows()
        snapshotTime = now
    }

    /// 按抛物线算好初速度，正好落到目标点
    func launch(_ plan: JumpPlan, _ now: CFTimeInterval) {
        let g = Physics.gravity
        let apex = max(pos.y, plan.target.y) + plan.apexExtra         // 最高点
        let vy = sqrt(2 * g * max(apex - pos.y, 1))                   // 上升初速度：v² = 2gh
        let flightTime = vy / g + sqrt(2 * max(apex - plan.target.y, 0) / g)
        vel = CGVector(dx: (plan.target.x - pos.x) / flightTime, dy: vy)
        if abs(vel.dx) > 5 { facingLeft = vel.dx < 0 }
        var ignore: CGWindowID?
        if case .window(let id, _) = surface { ignore = id }
        if case .tree(let id, _) = surface { ignoreTreeSpot = id } else { ignoreTreeSpot = nil }
        Log.debug(String(format: "起跳！目标 (%.0f, %.0f)", plan.target.x, plan.target.y))
        startFalling(ignoring: ignore, now, keepVelocity: true)
    }

    /// 每帧的物理计算。拆成 1/120 秒的小步，免得速度快时"穿过"窗口边。
    func integrate(dt: CGFloat, now: CFTimeInterval) {
        if now - snapshotTime > 0.25 { refreshSnapshot(now) }
        var remaining = dt
        while remaining > 0.0001 {
            let h = min(remaining, 1.0 / 120)
            remaining -= h
            let prev = pos
            vel.dy = max(vel.dy - Physics.gravity * h, -Physics.maxFallSpeed)
            pos.x += vel.dx * h
            pos.y += vel.dy * h
            keepInsideScreens(previousX: prev.x)

            guard vel.dy <= 0 else { continue }          // 还在往上飞，不会落地
            if !skipPerchesDuringFall {
                if let (w, top) = landingWindow(from: prev, to: pos) {
                    pos.y = top
                    surface = .window(id: w.id, offsetX: pos.x - w.frame.minX)
                    Log.debug(String(format: "落在窗口 %d 的顶边上 (y=%.0f)", w.id, top))
                    didLand(now)
                    return
                }
                if let plat = room?.cabinetPlatform, prev.y >= plat.y - 0.01, pos.y <= plat.y,
                   pos.x >= plat.minX - 2, pos.x <= plat.maxX + 2 {
                    // 落在柜子顶上
                    Log.debug("站到柜子上了")
                    pos.y = plat.y
                    surface = .cabinet(offsetX: pos.x - plat.minX)
                    didLand(now)
                    return
                }
                if let (id, r) = room?.treeLanding(for: self, from: prev, to: pos) {
                    // 落在猫爬架的某一层上（或者钻进猫窝）
                    pos.y = r.y
                    surface = .tree(spot: id, offsetX: clamp(pos.x - r.minX, 0, r.maxX - r.minX))
                    Log.debug("落在猫爬架上（第 \(id) 个位置）")
                    didLand(now)
                    return
                }
            }
            let t = currentTerrain
            let ground = t.groundY
            let range = t.walkRange(halfWidth: halfWidth)
            if t.dock != nil, !range.contains(pos.x), pos.y > ground {
                // 在 Dock 外面往下掉：像猫一样在空中调整方向，保证落在 Dock 上
                let above = pos.y - ground
                let fallTime = (vel.dy + sqrt(vel.dy * vel.dy + 2 * Physics.gravity * above)) / Physics.gravity
                let targetX = t.landingX(near: pos.x, halfWidth: halfWidth)
                let needed = (targetX - pos.x) / max(fallTime, 1.0 / 60)
                vel.dx = clamp(needed, -600, 600)
            }
            if pos.y <= ground {
                if prev.y < ground - 0.5 && ground - pos.y > 4 {
                    // 本来就在 Dock 那一条的高度以下（比如在那里松手）：跳上 Dock
                    let x = t.landingX(near: pos.x, halfWidth: halfWidth)
                    launch(JumpPlan(target: CGPoint(x: x, y: ground), windowID: nil, apexExtra: 18), now)
                    return
                }
                pos.y = ground
                surface = .ground
                didLand(now)
                return
            }
        }
    }

    /// 飞出所有屏幕的左右边界 → 弹回来
    private func keepInsideScreens(previousX: CGFloat) {
        if NSScreen.screens.contains(where: { pos.x >= $0.frame.minX && pos.x < $0.frame.maxX }) { return }
        guard let f = screenUnder(CGPoint(x: previousX, y: pos.y))?.frame else { return }
        pos.x = clamp(pos.x, f.minX + halfWidth, f.maxX - halfWidth)
        vel.dx = -vel.dx * 0.4
    }

    /// 这一小步里，猫的脚有没有从上往下穿过某个窗口的顶边
    private func landingWindow(from a: CGPoint, to b: CGPoint) -> (WindowInfo, CGFloat)? {
        var best: (WindowInfo, CGFloat)?
        for (i, w) in snapshot.enumerated() where w.canBePerch && w.id != ignoreWindowID {
            let top = w.frame.maxY
            guard a.y >= top - 0.01, b.y <= top else { continue }
            guard b.x >= w.frame.minX + halfWidth * 0.5, b.x <= w.frame.maxX - halfWidth * 0.5 else { continue }
            guard isValidPerch(CGPoint(x: b.x, y: top)) else { continue }
            guard !WindowScanner.isCovered(CGPoint(x: b.x, y: top - 3), before: i, in: snapshot) else { continue }
            if best == nil || top > best!.1 { best = (w, top) }
        }
        return best
    }
}
