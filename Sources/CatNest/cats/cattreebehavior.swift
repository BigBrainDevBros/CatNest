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

/// 猫在猫爬架上能做的事（挑选时用）
enum TreeChoice {
    case climb(Int)             // 爬到某一层（一层一层蹦上去）
    case scratch                // 去剑麻柱上磨爪子
    case condoNap               // 钻进猫窝睡觉
    case up(Int)                // 往上蹦一层
    case down                   // 往下走（下一层，或者直接跳到地上）
    case batBall                // 拍毛球
    case lookout                // 张望
    case swatDown(CatController)    // 往下伸爪子逗下面那只猫
    case leaveCondo             // 从猫窝里出来
    case peek                   // 在猫窝里醒着，门口露出眼睛
}

/// 猫和猫爬架：爬上爬下、磨爪子、钻猫窝、躺吊床、拍毛球、张望、抢位置……
extension CatController {

    var tree: CatTree? {
        guard let t = room?.tree, t.exists else { return nil }
        return t
    }

    /// 现在在爬架的哪个地方
    var treeSpot: TreeSpot? {
        guard case .tree(let id, _) = surface else { return nil }
        return tree?.spot(id)
    }

    // MARK: - 站在爬架上

    /// 每帧：跟着爬架走（爬架被拖动、全屏时掉下去）；那一层没了就掉下去
    func followTree(spot id: Int, offsetX: CGFloat, now: CFTimeInterval) -> Bool {
        guard let r = room?.tree.rect(of: id) else {
            inCondo = false
            startFalling(ignoring: nil, now)
            return false
        }
        let offset = clamp(offsetX, 0, r.maxX - r.minX)
        let p = CGPoint(x: r.minX + offset, y: r.y)
        if abs(p.x - pos.x) > 0.5 || abs(p.y - pos.y) > 0.5 { followBoostUntil = now + 0.5 }
        pos = p
        surface = .tree(spot: id, offsetX: offset)
        return true
    }

    // MARK: - 爬上去

    /// 从地上到某一层要经过哪几层（最后一个就是目的地）
    private func treePath(to goal: Int) -> [Int] {
        guard let tree else { return [] }
        var path = [goal]
        while let s = tree.spot(path[path.count - 1]), let f = s.from, path.count < 12 { path.append(f) }
        return path.reversed()
    }

    /// 从 cur 往 goal 去，下一步蹦到哪
    private func nextHop(from cur: Int, to goal: Int) -> Int? {
        let path = treePath(to: goal)
        if let i = path.firstIndex(of: cur), i + 1 < path.count { return path[i + 1] }
        if let a = tree?.spot(cur), let b = tree?.spot(goal), abs(a.y - b.y) <= 20 { return goal }
        return nil
    }

    /// 去爬架的某一层。在地上离得远就先走过去
    @discardableResult
    func climbTree(to goal: Int, _ now: CFTimeInterval) -> Bool {
        guard let tree, let target = tree.spot(goal) else { return false }
        if play != nil { cleanupPlay() }            // 正在玩玩具：先不玩了
        switch surface {
        case .tree(let cur, _):
            guard !inCondo, let next = nextHop(from: cur, to: goal) else { return false }
            treeGoal = goal
            hop(to: next, now)
        case .ground:
            guard let first = treePath(to: goal).first, let r = tree.rect(of: first) else { return false }
            let mid = (r.minX + r.maxX) / 2
            Log.debug("\(name) 要去猫爬架的\(target.kind == .condo ? "猫窝" : "第 \(goal) 个位置")")
            if abs(mid - pos.x) > 110 {
                walk(to: mid + (pos.x < mid ? -45 : 45), now)
                pendingTreeWalk = true          // 要在 walk 之后设置
                treeGoal = goal
            } else {
                treeGoal = goal
                hop(to: first, now)
            }
        default:
            return false
        }
        return true
    }

    /// 蹦到某一层：蹲一下，跳一小段（跳得不高，免得落到上面一层去）
    private func hop(to id: Int, _ now: CFTimeInterval) {
        guard let r = room?.tree.rect(of: id), let s = tree?.spot(id) else {
            treeGoal = nil
            setActivity(.sitting, now, duration: 2)
            return
        }
        let w = r.maxX - r.minX
        let x = s.kind == .condo ? (r.minX + r.maxX) / 2 : r.minX + w * .random(in: 0.3...0.7)
        wantsCondo = s.kind == .condo
        crouch(for: JumpPlan(target: CGPoint(x: x, y: r.y), windowID: nil, apexExtra: 3 * ps + .random(in: 0...(2 * ps))), now)
    }

    /// 走到爬架旁边了：开始往上蹦
    func arrivedAtTree(_ now: CFTimeInterval) {
        guard let tree, let goal = treeGoal, let first = treePath(to: goal).first,
              let r = tree.rect(of: first), abs((r.minX + r.maxX) / 2 - pos.x) <= 180 else {
            treeGoal = nil
            wantsCondo = false
            setActivity(.sitting, now, duration: 2)
            return
        }
        hop(to: first, now)
    }

    /// 落在爬架上了：没到目的地就接着蹦，到了就在那儿做点什么
    func landedOnTree(_ id: Int, _ now: CFTimeInterval) {
        guard let tree, let s = tree.spot(id) else { return }
        if s.kind == .condo {
            enterCondo(now)
            return
        }
        wantsCondo = false
        // 这一层已经有别的猫了：它让开（往上蹦或者跳下去）
        // （整理模式里只是路过的话，不吵醒睡在这一层的）
        let passing = room?.neatMode == true && treeGoal != nil && treeGoal != id
        if !passing, let other = room?.cats.first(where: { $0 !== self && CatTree.spotID(of: $0) == id && !$0.inCondo }) {
            Log.debug("\(name) 抢了 \(other.name) 的位置")
            other.yieldTreeSpot(now)
        }
        if let goal = treeGoal, goal != id {
            if let next = nextHop(from: id, to: goal) {
                hop(to: next, now)
                return
            }
        }
        treeGoal = nil
        if wasDragged {                         // 被你放上来的：先坐着看看四周
            setActivity(.sitting, now, duration: .random(in: 2...4))
            happyUntil = now + 1
            return
        }
        if room?.neatBed(of: self.id) == .tree(id) {        // 整理模式：这就是它的床
            setActivity(.sleeping, now, duration: .random(in: 120...240))
            return
        }
        arriveTreeSpot(s, now)
    }

    /// 到了想去的那一层：看是什么地方，做对应的事
    private func arriveTreeSpot(_ s: TreeSpot, _ now: CFTimeInterval) {
        switch s.kind {
        case .roof where tree?.hasBall == true && Double.random(in: 0..<1) < 0.6:
            startAct(.batBall, now)
        case .hammock:
            Log.debug("\(name) 躺进吊床")
            spawnHearts(1)
            if needs.isSleepy || Double.random(in: 0..<1) < 0.6 {
                setActivity(.sleeping, now, duration: .random(in: 30...90))
            } else {
                setActivity(.loafing, now, duration: .random(in: 8...16))
            }
        case .bed:
            Log.debug("\(name) 在软垫床上踩奶，准备睡觉")
            actQueue = [.nap]
            startAct(.knead, now)
        case .top:
            onEvent?(.treeTop)
            startAct(.lookout, now)
        case .condo:
            enterCondo(now)
        default:
            let r = Double.random(in: 0..<1)
            if s.y >= 60 && r < 0.25 {
                startAct(.lookout, now)
            } else if r < 0.6 {
                setActivity(.loafing, now, duration: .random(in: 6...16))
            } else if r < 0.85 {
                setActivity(.sitting, now, duration: .random(in: 4...9))
            } else {
                setActivity(.licking, now, duration: .random(in: 3...6))
            }
        }
    }

    /// 选一个想去的地方：越活泼越爱往高处跑，困了想去吊床 / 软垫床
    func pickTreeGoal() -> Int? {
        guard let tree else { return nil }
        var options: [(Double, Int)] = []
        for s in tree.spots where s.kind != .condo && tree.occupant(of: s.id, except: self) == nil {
            var w = 1.0 + Double(s.y) / 30 * (traits.contains(.lively) ? 1.5 : 1)
            if needs.isSleepy && (s.kind == .hammock || s.kind == .bed) { w *= 4 }
            if s.kind == .top { w *= 1.5 }
            options.append((w, s.id))
        }
        let total = options.reduce(0) { $0 + $1.0 }
        guard total > 0 else { return nil }
        var r = Double.random(in: 0..<total)
        for (w, id) in options {
            r -= w
            if r < 0 { return id }
        }
        return options.last?.1
    }

    // MARK: - 下来

    /// 往下：低的地方直接跳到地上，高的地方一层一层下
    func descendTree(_ now: CFTimeInterval) {
        guard let tree, let s = treeSpot else { return }
        if inCondo {
            leaveCondo(now)
            return
        }
        if s.y <= 50 || Double.random(in: 0..<1) < 0.35 {
            jumpOffTree(now)
        } else if let f = s.from, tree.occupant(of: f, except: self) == nil {
            treeGoal = f
            hop(to: f, now)
        } else {
            jumpOffTree(now)
        }
    }

    /// 从爬架上跳到地上（落在爬架旁边，不会落到下面的平台上）
    func jumpOffTree(_ now: CFTimeInterval) {
        guard let tree else { return }
        let t = currentTerrain
        let range = t.walkRange(halfWidth: halfWidth)
        let left = tree.leftEdge - halfWidth - .random(in: 8...50)
        let right = tree.rightEdge + halfWidth + .random(in: 8...50)
        var x = facingLeft ? left : right
        if !range.contains(x) { x = facingLeft ? right : left }
        x = clamp(x, range.lowerBound, range.upperBound)
        treeGoal = nil
        skipPerchesDuringFall = true
        Log.debug("\(name) 从猫爬架上跳下来")
        crouch(for: JumpPlan(target: CGPoint(x: x, y: t.groundY), windowID: nil, apexExtra: .random(in: 10...25)), now)
    }

    /// 别的猫跳到我这一层来了：让开
    func yieldTreeSpot(_ now: CFTimeInterval) {
        switch activity {
        case .dragged, .airborne, .crouching, .treating: return
        default: break
        }
        guard let tree, let s = treeSpot, !inCondo else { return }
        actQueue.removeAll()
        let ups = tree.spots.filter { $0.from == s.id && $0.kind != .condo && tree.occupant(of: $0.id, except: self) == nil }
        if let up = ups.randomElement(), Bool.random() {
            treeGoal = up.id
            hop(to: up.id, now)
        } else {
            descendTree(now)
        }
    }

    // MARK: - 猫窝

    /// 钻进猫窝：看不见了，门口露出眼睛；多半会睡一觉
    func enterCondo(_ now: CFTimeInterval) {
        wantsCondo = false
        treeGoal = nil
        inCondo = true
        surface = .tree(spot: CatTree.condoID, offsetX: 2 * ps)
        Log.debug("\(name) 钻进了猫窝")
        if needs.isSleepy || Double.random(in: 0..<1) < 0.6 {
            setActivity(.sleeping, now, duration: .random(in: 40...120))
        } else {
            setActivity(.loafing, now, duration: .random(in: 6...12))      // 醒着：门口的眼睛一眨一眨
        }
    }

    /// 从猫窝里出来，跳到地上
    func leaveCondo(_ now: CFTimeInterval) {
        inCondo = false
        Log.debug("\(name) 从猫窝里出来了")
        jumpOffTree(now)
    }

    /// 你敲了敲猫窝：睡着的醒过来探头看看，醒着的就出来了
    func knockedOnCondo(_ now: CFTimeInterval) {
        guard inCondo else { return }
        if activity == .sleeping {
            setActivity(.loafing, now, duration: 3)
        } else {
            happyUntil = now + 1
            leaveCondo(now)
        }
        requestFrame()
    }

    /// 你把猫拖到猫窝门口松手：直接钻进去
    func droppedIntoCondo(_ now: CFTimeInterval) {
        guard let r = room?.tree.rect(of: CatTree.condoID) else { return }
        vel = .zero
        pos = CGPoint(x: (r.minX + r.maxX) / 2, y: r.y)
        wasDragged = false
        enterCondo(now)
    }

    // MARK: - 磨爪子

    /// 走到剑麻柱旁边磨爪子
    func goScratch(_ now: CFTimeInterval) {
        guard let tree else { return }
        let side: CGFloat = pos.x < tree.trunkX ? -1 : 1
        walk(to: tree.trunkX + side * (halfWidth * 0.75 + 2 * ps), now)
        pendingScratch = true                   // 要在 walk 之后设置
    }

    func arrivedAtPost(_ now: CFTimeInterval) {
        guard let tree, abs(tree.trunkX - pos.x) < halfWidth * 2 else {
            setActivity(.sitting, now, duration: 2)
            return
        }
        facingLeft = tree.trunkX < pos.x
        needs.cheer(0.05)
        startAct(.scratchPost, now)
    }

    // MARK: - 挑下一件事

    /// 在地上时，跟爬架有关的选项
    func treeOptionsOnGround() -> [(Double, TreeChoice)] {
        guard let tree else { return [] }
        var list: [(Double, TreeChoice)] = []
        if let goal = pickTreeGoal() {
            list.append((debugFast ? 150 : (traits.contains(.lively) ? 14 : 9), .climb(goal)))
        }
        if !(room?.cats.contains { $0 !== self && $0.activity == .acting(.scratchPost) } ?? false) {
            list.append((debugFast ? 40 : 6, .scratch))
        }
        if tree.spot(CatTree.condoID) != nil, tree.occupant(of: CatTree.condoID, except: self) == nil {
            list.append((needs.isSleepy ? 14 : 3, .condoNap))
        }
        return list
    }

    /// 在爬架上时的选项
    func treeOptionsOnTree() -> [(Double, TreeChoice)] {
        guard let tree, let s = treeSpot else { return [] }
        if inCondo {
            return [((needs.isSleepy ? 3 : 1) * 25, .peek), (14, .leaveCondo),
                    (room?.treats.freeStick != nil ? 300 : 0, .leaveCondo)]
        }
        var list: [(Double, TreeChoice)] = [(12, .down)]
        for up in tree.spots where up.from == s.id && up.kind != .condo && tree.occupant(of: up.id, except: self) == nil {
            list.append((debugFast ? 60 : 12, .up(up.id)))
        }
        if s.kind == .roof && tree.hasBall { list.append((14, .batBall)) }
        if s.kind == .top || s.y >= 60 { list.append((s.kind == .top ? 18 : 8, .lookout)) }
        if let below = catBelow() { list.append((10, .swatDown(below))) }
        if room?.treats.freeStick != nil { list.append((300, .down)) }     // 地上有猫条：赶紧下去
        return list
    }

    /// 正下方有没有别的猫（往下伸爪子逗它）
    private func catBelow() -> CatController? {
        room?.cats.first { other in
            other !== self && !other.inCondo && other.isShowing && abs(other.pos.x - pos.x) < 70
                && other.pos.y < pos.y - 20 && pos.y - other.pos.y < 220
                && other.activity != .airborne && other.activity != .dragged
        }
    }

    /// 做选中的那件事
    func doTree(_ c: TreeChoice, _ now: CFTimeInterval) {
        switch c {
        case .climb(let goal):
            if !climbTree(to: goal, now) { setActivity(.sitting, now, duration: 3) }
        case .scratch:
            goScratch(now)
        case .condoNap:
            if !climbTree(to: CatTree.condoID, now) { setActivity(.sitting, now, duration: 3) }
        case .up(let id):
            treeGoal = id
            hop(to: id, now)
        case .down:
            descendTree(now)
        case .batBall:
            startAct(.batBall, now)
        case .lookout:
            startAct(.lookout, now)
        case .swatDown(let other):
            facingLeft = other.pos.x < pos.x
            startAct(.swatDown, now)
            // 下面那只猫被逗到了：一半的时候会追上来（上来以后会把这只挤走，于是变成你追我跑）
            if other.isIdle, Double.random(in: 0..<1) < 0.5, case .tree(let mine, _) = surface {
                other.dropPlans()
                if other.climbTree(to: mine, now) { Log.debug("\(other.name) 被逗到了，追上来") }
            }
        case .leaveCondo:
            leaveCondo(now)
        case .peek:
            if needs.isSleepy {
                setActivity(.sleeping, now, duration: .random(in: 30...80))
            } else {
                setActivity(.loafing, now, duration: .random(in: 5...10))
            }
        }
    }
}

// MARK: - 游戏室这边：落点、点爬架

extension Playroom {
    /// 猫从 a 掉到 b 这一小步，有没有落到爬架的某一层上。返回那一层和它的位置
    func treeLanding(for cat: CatController, from a: CGPoint, to b: CGPoint) -> (Int, (minX: CGFloat, maxX: CGFloat, y: CGFloat))? {
        guard tree.exists else { return nil }
        var best: (Int, (minX: CGFloat, maxX: CGFloat, y: CGFloat))?
        let margin: CGFloat = cat.wasDragged ? cat.halfWidth * 0.5 : 2
        for s in tree.spots {
            if s.kind == .condo && !cat.wantsCondo { continue }        // 猫窝只有"想进去"的时候才算
            if s.id == cat.ignoreTreeSpot { continue }                 // 刚从这一层跳起来
            guard let r = tree.rect(of: s.id) else { continue }
            guard a.y >= r.y - 0.01, b.y <= r.y, b.x >= r.minX - margin, b.x <= r.maxX + margin else { continue }
            if best == nil || r.y > best!.1.y { best = (s.id, r) }
        }
        return best
    }

    /// 你点了一下爬架：叫一只闲着的猫上来
    func treeClicked() {
        let now = CACurrentMediaTime()
        let free = cats.filter { $0.isIdle && $0.surface == .ground }
        if let cat = free.min(by: { abs($0.pos.x - tree.pos.x) < abs($1.pos.x - tree.pos.x) }),
           let goal = cat.pickTreeGoal() {
            cat.dropPlans()
            cat.spawnHearts(1)
            cat.climbTree(to: goal, now)
        }
        requestFrame()
    }

    /// 你拨了一下毛球：屋顶上的猫马上拍它，没有的话叫一只猫上来拍
    func ballPoked() {
        let now = CACurrentMediaTime()
        if let cat = cats.first(where: { CatTree.spotID(of: $0) == CatTree.roofID && !$0.inCondo }) {
            switch cat.activity {
            case .sitting, .loafing, .licking, .sleeping: cat.startAct(.batBall, now)
            default: break
            }
        } else if tree.occupant(of: CatTree.roofID) == nil,
                  let cat = cats.first(where: { $0.isIdle && $0.surface == .ground }) {
            cat.dropPlans()
            cat.climbTree(to: CatTree.roofID, now)
        }
    }

    /// --debug-tree：用代码演示爬架上的各种动作，日志里能看到每一步
    func runTreeDemo() {
        Task { @MainActor in
            func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1_000_000_000)) }
            /// 等猫到某个地方（最多等 limit 秒）
            @MainActor func waitUntil(_ cat: CatController, at id: Int, limit: Double) async -> Bool {
                var t = 0.0
                while t < limit {
                    if CatTree.spotID(of: cat) == id, cat.activity != .airborne, cat.activity != .crouching { return true }
                    await wait(0.5)
                    t += 0.5
                }
                return false
            }
            let now = { CACurrentMediaTime() }
            await wait(4)
            /// 把猫放到爬架旁边的地上（演示用：开局猫可能都落在窗口上）
            @MainActor func bringOver(_ c: CatController, dx: CGFloat) async {
                c.dropPlans()
                c.inCondo = false
                c.surface = .ground
                c.pos = CGPoint(x: tree.pos.x + dx, y: tree.pos.y + 150)
                c.startFalling(ignoring: nil, now())
                await wait(1.5)
            }
            guard let cat = cats.first else { return }
            await bringOver(cat, dx: 140)
            Log.debug("[演示] 用 \(cat.name)。爬到顶层")
            cat.dropPlans()
            cat.climbTree(to: 8, now())
            let top = await waitUntil(cat, at: 8, limit: 40)
            Log.debug("[演示] 到顶层了吗：\(top)，\(cat.activity)")
            await wait(3)
            Log.debug("[演示] 下一层：软垫床")
            cat.dropPlans()
            cat.climbTree(to: 7, now())
            let bed = await waitUntil(cat, at: 7, limit: 8)
            Log.debug("[演示] 到软垫床了吗：\(bed)，\(cat.activity)")
            await wait(4)
            Log.debug("[演示] 现在 \(cat.activity)，排队的动作 \(cat.actQueue)")
            if let other = cats.dropFirst().first {
                await bringOver(other, dx: -60)
                Log.debug("[演示] 第二只猫 \(other.name) 来抢软垫床")
                other.dropPlans()
                other.climbTree(to: 7, now())
                let got = await waitUntil(other, at: 7, limit: 40)
                Log.debug("[演示] \(other.name) 到了吗：\(got)")
                await wait(2)
                Log.debug("[演示] \(cat.name)：\(String(describing: cat.surface))，\(cat.activity)；\(other.name)：\(String(describing: other.surface))")
            }
            await wait(3)
            Log.debug("[演示] 往下走")
            cat.dropPlans()
            if case .tree = cat.surface { cat.descendTree(now()) }
            await wait(4)
            Log.debug("[演示] \(cat.name)：\(String(describing: cat.surface))，\(cat.activity)。结束")
        }
    }
}
