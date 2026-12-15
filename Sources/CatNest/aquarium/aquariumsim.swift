import Foundation

/// 鱼缸里游泳、吃东西的逻辑。只算位置和状态，不管画图，所以能直接写测试。
/// 单位都是像素格，原点在鱼缸画布左下角（和 AquariumArt 一样），时间单位是秒。

/// 每种动物怎么活动
extension AquaSpecies {
    enum Habitat { case swim, bottom, drift }

    /// 金鱼、小丑鱼、虎鲸在水里游；六角恐龙、小乌龟在沙子上走；水母飘
    var habitat: Habitat {
        switch self {
        case .goldfish, .clownfish, .orca: return .swim
        case .axolotl, .turtle: return .bottom
        case .jellyfish: return .drift
        }
    }

    /// 平时游多快（格 / 秒）
    var cruise: Double {
        switch self {
        case .goldfish: return 6
        case .clownfish: return 7
        case .orca: return 6.5
        case .axolotl: return 2.6
        case .turtle: return 2.2
        case .jellyfish: return 1.6
        }
    }

    /// 喜欢和同类凑在一起（松松地成群）
    var schools: Bool { self == .goldfish || self == .clownfish }
    /// 会跟着手指（鼠标）游
    var followsFinger: Bool { self != .jellyfish }
    /// 会去啃水草
    var nibbles: Bool { self == .goldfish || self == .clownfish || self == .turtle }
    /// 猫来了会凑过去看（false = 会躲起来，比如小丑鱼钻进海葵）
    var curiousOfCats: Bool { self != .clownfish && self != .jellyfish }
    /// 猫来了完全不在乎（水母）
    var ignoresCats: Bool { self == .jellyfish }
    /// 一般画在前面还是后面：数字小的先画（在后面）
    var layer: Int {
        switch self {
        case .orca: return 0
        case .jellyfish: return 1
        case .turtle: return 2
        case .axolotl: return 3
        case .goldfish, .clownfish: return 4
        }
    }
}

/// 鱼缸里的水在哪（格）
struct AquaWater {
    var minX: Double        // 左边玻璃里面
    var maxX: Double        // 右边玻璃里面
    var floorY: Double      // 沙子表面
    var surfaceY: Double    // 水面
    var airTop: Double      // 盖子下面（虎鲸跳起来最高到这里）

    init(minX: Double, maxX: Double, floorY: Double, surfaceY: Double, airTop: Double) {
        self.minX = minX
        self.maxX = maxX
        self.floorY = floorY
        self.surfaceY = surfaceY
        self.airTop = airTop
    }

    /// 按鱼缸的尺寸算出来
    init(spec s: AquariumArt.Spec) {
        self.init(minX: Double(s.innerLeft) + 1, maxX: Double(s.innerRight), floorY: Double(s.gravelTop) + 1,
                  surfaceY: Double(s.surface), airTop: Double(s.glassTop))
    }

    var midY: Double { (floorY + surfaceY) / 2 }
    /// 水面上面那一截够不够虎鲸跳一下
    var canBreach: Bool { airTop - surfaceY >= 5 }
}

/// 撒下去的一片鱼食
struct AquaFlake {
    var x: Double
    var y: Double
    var age = 0.0
    var landed = false
    var variant = 0
}

/// 模拟里发生的事（画面那边据此冒爱心、溅水花）
enum AquaEvent: Equatable {
    case ate(UUID)                          // 某一只吃到了一片鱼食
    case heart(x: Double, y: Double)
    case bubble(x: Double, y: Double)
    case splash(x: Double)                  // 水面溅起水珠
    case spout(x: Double, y: Double)        // 虎鲸喷水
}

/// 水里的一只动物现在的样子（不存档，每次启动重新摆）
struct AquaSwimmer {
    enum Mode: Equatable {
        case wander     // 随便游
        case eat        // 去吃鱼食
        case nibble     // 啃水草
        case flee       // 被敲玻璃吓一跳，冲开
        case curious    // 吓完了又好奇地游回来看
        case follow     // 跟着手指
        case crowd      // 猫来了，凑到玻璃边看
        case hide       // 猫来了，躲起来（小丑鱼进海葵、乌龟缩壳）
        case rest       // 停一会儿
        case rise       // 慢慢浮上去（六角恐龙、乌龟换气；虎鲸去喷水）
        case breach     // 虎鲸冲出水面跳一下
        case roll       // 虎鲸翻个身
    }

    let id: UUID
    let species: AquaSpecies
    var x: Double
    var y: Double
    var vx = 0.0
    var vy = 0.0
    var facingLeft = false
    var mode: Mode = .wander
    var modeStart = 0.0
    var modeUntil = 0.0
    var goalX: Double
    var goalY: Double
    var anim = 0.0              // 动画时钟（游得快就走得快）
    var full = 0.0              // 吃饱了多少（0...1，慢慢降回去）
    var nextTrickAt = 0.0       // 下一次做点特别的事
    var nextBubbleAt = 0.0
    var nextGoalAt = 0.0
    var airborne = false        // 虎鲸跳起来了（从冲出水面到落回水里）
    var splashedDown = false    // 落回水面时已经溅过水花了
    var pulseAt = -10.0         // 水母上一次收缩

    init(id: UUID, species: AquaSpecies, x: Double, y: Double) {
        self.id = id
        self.species = species
        self.x = x
        self.y = y
        goalX = x
        goalY = y
    }

    var half: (w: Double, h: Double) { AquariumArt.bodyHalf(species) }

    /// 现在该画哪一帧、哪种样子
    func pose(at time: Double) -> (frame: Int, pose: AquaPose) {
        let rate: Double = species == .jellyfish ? 2 : 4
        let frame = Int(anim * rate) % 2
        switch mode {
        case .roll:
            let total = max(modeUntil - modeStart, 0.01)
            let p = (time - modeStart) / total
            if p < 0.2 || p > 0.85 { return (frame, .normal) }
            if p < 0.4 || p > 0.65 { return (frame, .side) }
            return (frame, .bellyUp)
        case .nibble:
            return (frame, Int(time * 4) % 2 == 0 ? .mouth : .normal)
        case .eat:
            return (frame, .mouth)
        case .hide:
            return (frame, species == .turtle ? .shell : .normal)
        default:
            break
        }
        if species == .jellyfish && time - pulseAt < 0.45 { return (frame, .pulse) }
        return (frame, .normal)
    }
}

/// 整个鱼缸的模拟
struct AquaSim {
    var water: AquaWater
    var plants: [Double]                    // 水草的 x（小鱼去啃）
    var hideX: Double?                      // 小丑鱼躲哪里（海葵）
    private(set) var swimmers: [AquaSwimmer] = []
    private(set) var flakes: [AquaFlake] = []
    private(set) var time = 0.0
    /// 鼠标（手指）在水里的位置；nil = 不在
    var finger: (x: Double, y: Double)?
    private(set) var visitX: Double?        // 猫（或狗）在玻璃外面看
    private(set) var visitUntil = 0.0
    private var nextPawAt = 0.0
    private var tapX = 0.0
    private var tapY = 0.0
    private(set) var tapAt = -100.0

    static let maxFlakes = 24
    static let flakeLife = 22.0             // 鱼食掉在沙子上没被吃，过一会儿就化掉
    static let flakeSink = 2.4              // 鱼食往下沉的速度
    static let breachGravity = 30.0

    init(water: AquaWater, plants: [Double], hideX: Double? = nil) {
        self.water = water
        self.plants = plants
        self.hideX = hideX
    }

    /// 动画要不要快一点（吃东西、被吓、虎鲸在跳）
    var isBusy: Bool {
        if !flakes.isEmpty || time - tapAt < 2.5 { return true }
        return swimmers.contains { $0.mode == .breach || $0.mode == .roll || $0.mode == .flee || $0.airborne }
    }

    var catWatching: Bool { visitX != nil && time < visitUntil }

    func swimmer(_ id: UUID) -> AquaSwimmer? { swimmers.first { $0.id == id } }

    // MARK: - 外面告诉它的事

    /// 让水里的动物和存档对上：新来的加进来（splash = 从水面"扑通"掉进来），不在了的拿掉
    mutating func sync<R: RandomNumberGenerator>(_ creatures: [AquaCreature], splash: Bool, rng: inout R) -> [AquaEvent] {
        var events: [AquaEvent] = []
        let ids = Set(creatures.map(\.id))
        swimmers.removeAll { !ids.contains($0.id) }
        for c in creatures where !swimmers.contains(where: { $0.id == c.id }) {
            var s = AquaSwimmer(id: c.id, species: c.species, x: 0, y: 0)
            let lo = water.minX + s.half.w, hi = max(lo, water.maxX - s.half.w)
            s.x = Self.rand(lo, hi, &rng)
            if splash {
                s.y = water.surfaceY - s.half.h
                s.vy = -4
                events.append(.splash(x: s.x))
            } else {
                s.y = s.species.habitat == .bottom ? bottomY(s) : Self.rand(bottomY(s) + 1, topY(s), &rng)
            }
            s.facingLeft = Bool.random(using: &rng)
            s.goalX = s.x
            s.goalY = s.y
            s.nextTrickAt = time + Self.rand(8, 20, &rng)
            s.nextBubbleAt = time + Self.rand(3, 10, &rng)
            swimmers.append(s)
        }
        swimmers.sort { $0.species.layer < $1.species.layer }
        clampAll()
        return events
    }

    /// 鱼缸升级变大了：水的范围换掉，动物都还在里面
    mutating func resize(water w: AquaWater, plants p: [Double], hideX h: Double?) {
        water = w
        plants = p
        hideX = h
        clampAll()
    }

    /// 在水面某处撒一小撮鱼食
    mutating func sprinkle<R: RandomNumberGenerator>(x: Double, count: Int, rng: inout R) {
        for _ in 0..<count where flakes.count < Self.maxFlakes {
            let fx = min(max(x + Self.rand(-3, 3, &rng), water.minX + 1), water.maxX - 1)
            let f = AquaFlake(x: fx, y: water.surfaceY - Self.rand(0, 1, &rng), variant: Int.random(in: 0..<6, using: &rng))
            flakes.append(f)
        }
    }

    /// 敲了一下玻璃：附近的动物冲开，过一会儿又好奇地游回来
    mutating func tap(x: Double, y: Double, strength: Double = 1) {
        tapX = x
        tapY = y
        tapAt = time
        for i in swimmers.indices {
            var s = swimmers[i]
            if s.airborne { continue }
            let dx = s.x - x, dy = s.y - y
            let d = max((dx * dx + dy * dy).squareRoot(), 0.01)
            if d > 30 * strength { continue }
            let nx = dx / d, ny = dy / d
            let push = (s.species.cruise * 2.6 + 5) * strength
            switch s.species {
            case .orca:
                begin(&s, .roll, 1.4)
                s.vx = (nx >= 0 ? 1 : -1) * push * 0.5
            case .turtle:
                begin(&s, .hide, 2.4)           // 缩进壳里
                s.vx = 0
            case .jellyfish:
                s.vx += nx * 2
                s.vy += 2.5
                s.pulseAt = time
            case .axolotl:
                begin(&s, .flee, 0.7)
                s.vx = (nx >= 0 ? 1 : -1) * push * 0.6
                s.vy = 3                        // 小小地一蹦
            default:
                begin(&s, .flee, 0.8)
                s.vx = nx * push
                s.vy = ny * push * 0.7
            }
            if abs(s.vx) > 0.3 { s.facingLeft = s.vx < 0 }
            swimmers[i] = s
        }
    }

    /// 猫（或狗）走到鱼缸前面看。x 是它在鱼缸画布上的位置
    mutating func visit(x: Double, duration: Double) {
        visitX = min(max(x, water.minX + 4), water.maxX - 4)
        visitUntil = time + duration
        nextPawAt = time + 2
        for i in swimmers.indices where !swimmers[i].airborne && !swimmers[i].species.ignoresCats {
            var s = swimmers[i]
            begin(&s, s.species.curiousOfCats ? .crowd : .hide, duration)
            swimmers[i] = s
        }
    }

    // MARK: - 每一帧

    mutating func step<R: RandomNumberGenerator>(dt rawDT: Double, rng: inout R) -> [AquaEvent] {
        let dt = min(max(rawDT, 0), 0.25)
        time += dt
        var events: [AquaEvent] = []
        stepFlakes(dt)
        // 猫看着看着，偶尔伸爪子碰一下玻璃
        if let vx = visitX {
            if time >= visitUntil {
                visitX = nil
            } else if time >= nextPawAt {
                nextPawAt = time + Self.rand(2.5, 4, &rng)
                tap(x: vx, y: water.midY, strength: 0.35)
            }
        }
        for i in swimmers.indices {
            var s = swimmers[i]
            stepOne(&s, index: i, dt: dt, events: &events, rng: &rng)
            swimmers[i] = s
        }
        separate(dt)
        clampAll()
        return events
    }

    private mutating func stepFlakes(_ dt: Double) {
        guard !flakes.isEmpty else { return }
        for i in flakes.indices {
            flakes[i].age += dt
            if !flakes[i].landed {
                flakes[i].y -= Self.flakeSink * dt
                flakes[i].x += sin(flakes[i].age * 3 + Double(flakes[i].variant)) * 0.6 * dt
                if flakes[i].y <= water.floorY + 0.3 {
                    flakes[i].y = water.floorY + 0.3
                    flakes[i].landed = true
                }
            }
        }
        flakes.removeAll { $0.age > Self.flakeLife }
    }

    // MARK: - 一只动物

    private func bottomY(_ s: AquaSwimmer) -> Double { water.floorY + s.half.h }
    private func topY(_ s: AquaSwimmer) -> Double { max(bottomY(s), water.surfaceY - s.half.h - 0.5) }

    private func begin(_ s: inout AquaSwimmer, _ m: AquaSwimmer.Mode, _ duration: Double) {
        s.mode = m
        s.modeStart = time
        s.modeUntil = time + duration
    }

    private mutating func stepOne<R: RandomNumberGenerator>(_ s: inout AquaSwimmer, index: Int, dt: Double,
                                                            events: inout [AquaEvent], rng: inout R) {
        s.full = max(0, s.full - dt * 0.012)
        let speedNow = (s.vx * s.vx + s.vy * s.vy).squareRoot()
        s.anim += dt * (0.6 + speedNow / max(s.species.cruise, 1))

        // 虎鲸跳起来了：抛物线飞，落回水面溅水花，进了水慢慢减速
        if s.airborne {
            let inWater = s.vy < 0 && s.y < water.surfaceY - 1     // 落回水里了
            s.vy -= Self.breachGravity * dt * (inWater ? 0.4 : 1)
            if inWater { s.vy *= max(0, 1 - dt * 3) }
            s.x += s.vx * dt
            s.y += s.vy * dt
            if s.vy < 0 && !s.splashedDown && s.y <= water.surfaceY - 1 {
                s.splashedDown = true
                events.append(.splash(x: s.x))
            }
            if s.vy < 0 && s.y <= topY(s) {
                s.airborne = false
                s.vy *= 0.3
                begin(&s, .wander, 0)
                s.nextTrickAt = time + Self.rand(25, 45, &rng)
            }
            return
        }

        if time >= s.nextBubbleAt {
            s.nextBubbleAt = time + Self.rand(5, 14, &rng)
            if s.species != .jellyfish {
                let mx = s.x + (s.facingLeft ? -s.half.w : s.half.w) * 0.8
                events.append(.bubble(x: mx, y: s.y + 1))
            }
        }

        // 一件一件看：越往前越优先
        switch s.mode {
        case .flee where time < s.modeUntil:
            s.vx *= max(0, 1 - dt * 1.5)
            s.vy *= max(0, 1 - dt * 2)
            integrate(&s, dt)
            return
        case .flee:
            // 吓完了：回头看看是谁
            begin(&s, .curious, Self.rand(2, 3.5, &rng))
            let side: Double = s.x < tapX ? -1 : 1
            s.goalX = tapX + side * (s.half.w + 3)
            s.goalY = min(max(tapY, bottomY(s)), topY(s))
        case .roll where time < s.modeUntil:
            s.vx *= max(0, 1 - dt * 0.8)
            s.vy *= max(0, 1 - dt * 2)
            s.anim += dt
            integrate(&s, dt)
            return
        case .hide where time < s.modeUntil:
            let hx = hideX ?? plants.min { abs($0 - s.x) < abs($1 - s.x) } ?? s.x
            if s.species == .turtle {
                s.vx *= max(0, 1 - dt * 4)
                settleBottom(&s, dt)
            } else {
                steer(&s, x: hx, y: bottomY(s) + 2, speed: s.species.cruise * 1.2, dt: dt)
            }
            integrate(&s, dt)
            return
        case .crowd where time < s.modeUntil:
            if let vx = visitX {
                let spread = Double(index % 4) * 2.5 - 3.75
                let gy = s.species.habitat == .bottom ? bottomY(s) : water.midY + Double(index % 3) * 2 - 2
                steer(&s, x: vx + spread, y: gy, speed: s.species.cruise * 1.1, dt: dt)
                if abs(s.x - vx - spread) < 1.5 { s.facingLeft = (index % 2 == 0) }
                if s.species.habitat == .bottom { settleBottom(&s, dt) }
                integrate(&s, dt)
                return
            }
            begin(&s, .wander, 0)
        case .rest where time < s.modeUntil, .nibble where time < s.modeUntil:
            s.vx *= max(0, 1 - dt * 3)
            s.vy *= max(0, 1 - dt * 3)
            if s.species.habitat == .bottom { settleBottom(&s, dt) }
            integrate(&s, dt)
            return
        case .curious where time < s.modeUntil:
            steer(&s, x: s.goalX, y: s.goalY, speed: s.species.cruise * 0.8, dt: dt)
            if s.species.habitat == .bottom { settleBottom(&s, dt) }
            integrate(&s, dt)
            return
        case .rise:
            if stepRise(&s, dt, &events, &rng) { return }
        case .breach:
            if stepBreach(&s, dt, &events) { return }
        default:
            if s.mode != .wander && s.mode != .eat && s.mode != .follow { begin(&s, .wander, 0) }
        }

        // 有鱼食又没吃饱：去吃
        if let fi = nearestFlake(for: s) {
            if s.mode != .eat { begin(&s, .eat, 0) }
            let f = flakes[fi]
            let mouth = s.half.w * 0.75
            let gx = f.x + (s.x < f.x ? -mouth : mouth)
            steer(&s, x: gx, y: max(f.y, bottomY(s)), speed: s.species.cruise * 1.7, dt: dt)
            if abs(f.x - s.x) > 0.5 { s.facingLeft = f.x < s.x }
            if s.species.habitat == .bottom { settleBottom(&s, dt) }
            integrate(&s, dt)
            let dx = abs(f.x - s.x) - mouth, dy = abs(f.y - s.y)
            if dx < 1.6 && dy < max(1.8, s.half.h * 0.8) {
                flakes.remove(at: fi)
                s.full = min(1, s.full + 0.34)
                events.append(.ate(s.id))
                if Double.random(in: 0..<1, using: &rng) < 0.35 { events.append(.heart(x: s.x, y: s.y + s.half.h)) }
            }
            return
        }
        if s.mode == .eat { begin(&s, .wander, 0) }

        // 手指在玻璃上：跟着游
        if let fg = finger, s.species.followsFinger {
            if s.mode != .follow { begin(&s, .follow, 0) }
            let angle = Double(index) * 2.1
            let gx = fg.x + cos(angle) * (2 + Double(index % 3)) - (s.facingLeft ? -1 : 1) * s.half.w * 0.6
            let gy = s.species.habitat == .bottom ? bottomY(s) : fg.y + sin(angle) * 2
            steer(&s, x: gx, y: gy, speed: s.species.cruise * 1.3, dt: dt)
            if abs(fg.x - s.x) > 1.5 { s.facingLeft = fg.x < s.x }
            if s.species.habitat == .bottom { settleBottom(&s, dt) }
            integrate(&s, dt)
            return
        }
        if s.mode == .follow { begin(&s, .wander, 0) }

        // 时不时做点特别的事
        if time >= s.nextTrickAt {
            s.nextTrickAt = time + Self.rand(14, 32, &rng)
            startTrick(&s, &rng)
            if s.mode != .wander { return }
        }
        wander(&s, index: index, dt: dt, rng: &rng)
    }

    /// 平时：朝着一个随便挑的地方游，到了再挑下一个
    private mutating func wander<R: RandomNumberGenerator>(_ s: inout AquaSwimmer, index: Int, dt: Double, rng: inout R) {
        let dx = s.goalX - s.x, dy = s.goalY - s.y
        if (dx * dx + dy * dy) < 2.5 || time >= s.nextGoalAt {
            pickGoal(&s, &rng)
        }
        switch s.species.habitat {
        case .drift:
            // 水母：一下一下地收缩往上冲，然后慢慢往下飘
            if time - s.pulseAt > 1.6 {
                s.pulseAt = time
                let up: Double = s.y < s.goalY ? 3.2 : 1.2
                s.vy += up
                s.vx += (s.goalX > s.x ? 1 : -1) * 0.8
            }
            s.vy -= 0.9 * dt
            s.vx *= max(0, 1 - dt * 0.8)
            s.vy *= max(0, 1 - dt * 0.6)
        case .bottom:
            steer(&s, x: s.goalX, y: bottomY(s), speed: s.species.cruise, dt: dt)
            settleBottom(&s, dt)
        case .swim:
            steer(&s, x: s.goalX, y: s.goalY, speed: s.species.cruise, dt: dt)
        }
        if abs(s.vx) > 0.6 { s.facingLeft = s.vx < 0 }
        integrate(&s, dt)
        // 到了水草旁边：啃两口
        if s.species.nibbles, s.mode == .wander, abs(s.goalX - s.x) < 1.2, plants.contains(where: { abs($0 - s.goalX) < 0.01 }) {
            begin(&s, .nibble, Self.rand(1.2, 2.2, &rng))
            s.goalX += s.facingLeft ? -0.001 : 0.001     // 啃完换一个目标
            s.nextGoalAt = s.modeUntil
        }
    }

    /// 挑下一个想去的地方
    private func pickGoal<R: RandomNumberGenerator>(_ s: inout AquaSwimmer, _ rng: inout R) {
        let lo = water.minX + s.half.w, hi = max(lo, water.maxX - s.half.w)
        var gx = Self.rand(lo, hi, &rng)
        let yLo = bottomY(s) + 1, yHi = topY(s)
        var gy = Self.rand(min(yLo, yHi), yHi, &rng)
        switch s.species {
        case .goldfish:
            gy = Self.rand(min((yLo + yHi) / 2 - 2, yHi), yHi, &rng)     // 金鱼喜欢上半截
        case .clownfish:
            gy = Self.rand(min(yLo, yHi), min(yHi, (yLo + yHi) / 2 + 3), &rng)
        default:
            break
        }
        // 成群：一半的时候往同伴那边去
        if s.species.schools, Bool.random(using: &rng), let c = schoolCenter(s.species, except: s.id) {
            gx = min(max(c.x + Self.rand(-6, 6, &rng), lo), hi)
            gy = min(max(c.y + Self.rand(-3, 3, &rng), min(yLo, yHi)), yHi)
        }
        // 有时候去啃水草
        if s.species.nibbles, !plants.isEmpty, Double.random(in: 0..<1, using: &rng) < 0.22,
           let p = plants.randomElement(using: &rng) {
            gx = min(max(p, lo), hi)
            if s.species == .turtle { gx = min(max(p - s.half.w, lo), hi) }
        }
        s.goalX = gx
        s.goalY = s.species.habitat == .bottom ? bottomY(s) : gy
        s.nextGoalAt = time + Self.rand(4, 9, &rng)
    }

    /// 特别的事：虎鲸跳、翻身、喷水；六角恐龙和乌龟浮上去换气；小鱼停下来发会儿呆
    private mutating func startTrick<R: RandomNumberGenerator>(_ s: inout AquaSwimmer, _ rng: inout R) {
        let r = Double.random(in: 0..<1, using: &rng)
        switch s.species {
        case .orca:
            if r < 0.45 && water.canBreach {
                begin(&s, .breach, 6)
            } else if r < 0.75 {
                begin(&s, .roll, 1.4)
            } else {
                begin(&s, .rise, 8)
            }
        case .axolotl, .turtle:
            if r < 0.5 { begin(&s, .rise, 12) } else { begin(&s, .rest, Self.rand(3, 6, &rng)) }
        case .goldfish, .clownfish:
            if r < 0.5 { begin(&s, .rest, Self.rand(1, 2.5, &rng)) }
        case .jellyfish:
            s.pulseAt = time
            s.vy += 3
        }
    }

    /// 浮上去：到了水面吐个泡泡（虎鲸喷水），然后回去。返回 true = 这一帧已经处理完了
    private mutating func stepRise<R: RandomNumberGenerator>(_ s: inout AquaSwimmer, _ dt: Double,
                                                             _ events: inout [AquaEvent], _ rng: inout R) -> Bool {
        if time >= s.modeUntil {
            begin(&s, .wander, 0)
            return false
        }
        let top = topY(s)
        let speed: Double = s.species == .orca ? s.species.cruise : 1.6
        steer(&s, x: s.x + (s.facingLeft ? -1 : 1), y: top + 0.5, speed: speed, dt: dt)
        integrate(&s, dt)
        if s.y >= top - 0.4 {
            if s.species == .orca {
                let hole = s.x + (s.facingLeft ? 1 : -1) * s.half.w * 0.1
                events.append(.spout(x: hole, y: water.surfaceY + 1))
            } else {
                events.append(.bubble(x: s.x + (s.facingLeft ? -s.half.w : s.half.w) * 0.7, y: s.y + 1))
            }
            begin(&s, .rest, s.species == .orca ? 1.2 : Self.rand(1.5, 3, &rng))
            s.goalX = s.x
            s.goalY = bottomY(s)
        }
        return true
    }

    /// 虎鲸冲出水面：先往上猛冲，到水面就飞起来。返回 true = 这一帧已经处理完了
    private mutating func stepBreach(_ s: inout AquaSwimmer, _ dt: Double, _ events: inout [AquaEvent]) -> Bool {
        if time >= s.modeUntil {
            begin(&s, .wander, 0)
            return false
        }
        let dir: Double = s.facingLeft ? -1 : 1
        // 快撞墙了就掉个头
        if (dir > 0 && s.x > water.maxX - s.half.w - 6) || (dir < 0 && s.x < water.minX + s.half.w + 6) {
            s.facingLeft.toggle()
        }
        steer(&s, x: s.x + dir * 4, y: water.surfaceY + 2, speed: 13, dt: dt, agility: 4)
        integrate(&s, dt)
        if s.y >= topY(s) - 0.3 {
            s.airborne = true
            s.splashedDown = false
            // 跳到最高时身子中间比水面高一点点，不会顶到盖子
            let peak = min(water.airTop - s.half.h - 0.5, water.surfaceY + 1.5)
            let rise = max(peak - s.y, 1)
            s.vy = (2 * Self.breachGravity * rise).squareRoot()
            s.vx = dir * 4
            events.append(.splash(x: s.x))
        }
        return true
    }

    // MARK: - 动起来

    /// 朝目标调整速度：越近越慢，转向有点"惯性"
    private func steer(_ s: inout AquaSwimmer, x gx: Double, y gy: Double, speed: Double, dt: Double, agility: Double = 2.5) {
        let dx = gx - s.x, dy = gy - s.y
        let d = (dx * dx + dy * dy).squareRoot()
        var tx = 0.0, ty = 0.0
        if d > 0.01 {
            let k = min(1, d / 3) * speed / d
            tx = dx * k
            ty = dy * k
        }
        let a = min(1, dt * agility)
        s.vx += (tx - s.vx) * a
        s.vy += (ty - s.vy) * a
    }

    /// 在沙子上走的：不在地上就慢慢沉下去
    private func settleBottom(_ s: inout AquaSwimmer, _ dt: Double) {
        let b = bottomY(s)
        if s.y > b + 0.05 {
            s.vy = max(s.vy - 2 * dt, -1.2)
        } else {
            s.vy = max(s.vy, 0)
        }
    }

    private func integrate(_ s: inout AquaSwimmer, _ dt: Double) {
        s.x += s.vx * dt
        s.y += s.vy * dt
    }

    /// 离得太近的两只互相让开一点（别叠成一团）
    private mutating func separate(_ dt: Double) {
        guard swimmers.count > 1 else { return }
        for i in swimmers.indices {
            for j in swimmers.indices where j > i {
                let a = swimmers[i], b = swimmers[j]
                if a.airborne || b.airborne { continue }
                let dx = b.x - a.x, dy = b.y - a.y
                let need = (a.half.w + b.half.w) * 0.55
                let d = (dx * dx + dy * dy).squareRoot()
                guard d < need else { continue }
                let push = (need - d) * dt * 1.5
                let nx: Double = d > 0.01 ? dx / d : (i % 2 == 0 ? 1 : -1)
                let ny: Double = d > 0.01 ? dy / d : 0
                swimmers[i].x -= nx * push
                swimmers[i].y -= ny * push * 0.5
                swimmers[j].x += nx * push
                swimmers[j].y += ny * push * 0.5
            }
        }
    }

    /// 不让任何一只游出水外（虎鲸在空中时可以高过水面）
    private mutating func clampAll() {
        for i in swimmers.indices {
            var s = swimmers[i]
            let lo = water.minX + s.half.w, hi = max(lo, water.maxX - s.half.w)
            if s.x < lo { s.x = lo; s.vx = max(s.vx, 0) }
            if s.x > hi { s.x = hi; s.vx = min(s.vx, 0) }
            let bottom = bottomY(s)
            let top: Double = s.airborne ? water.airTop - s.half.h : topY(s) + 0.6
            if s.y < bottom { s.y = bottom; s.vy = max(s.vy, 0) }
            if s.y > top { s.y = top; s.vy = min(s.vy, 0) }
            swimmers[i] = s
        }
    }

    /// 同一种鱼的平均位置（不算自己）
    private func schoolCenter(_ species: AquaSpecies, except id: UUID) -> (x: Double, y: Double)? {
        let mates = swimmers.filter { $0.species == species && $0.id != id }
        guard !mates.isEmpty else { return nil }
        let n = Double(mates.count)
        return (mates.map(\.x).reduce(0, +) / n, mates.map(\.y).reduce(0, +) / n)
    }

    /// 最近的一片鱼食（吃饱了的不去；在沙子上走的只吃掉到下面来的）
    private func nearestFlake(for s: AquaSwimmer) -> Int? {
        guard !flakes.isEmpty, s.full < 0.9 else { return nil }
        var best: Int?
        var bestD = Double.infinity
        for (i, f) in flakes.enumerated() {
            if s.species.habitat == .bottom && !f.landed && f.y > bottomY(s) + 4 { continue }
            let dx = f.x - s.x, dy = f.y - s.y
            let d = dx * dx + dy * dy
            if d < bestD {
                bestD = d
                best = i
            }
        }
        return best
    }

    /// 在 a...b 里随便挑一个数（a > b 时直接返回 a，不会崩）
    static func rand<R: RandomNumberGenerator>(_ a: Double, _ b: Double, _ rng: inout R) -> Double {
        a < b ? Double.random(in: a...b, using: &rng) : a
    }

    // MARK: - 测试用

    /// 把某一只直接放到某个位置
    mutating func place(_ id: UUID, x: Double, y: Double) {
        guard let i = swimmers.firstIndex(where: { $0.id == id }) else { return }
        swimmers[i].x = x
        swimmers[i].y = y
        swimmers[i].goalX = x
        swimmers[i].goalY = y
        clampAll()
    }

    /// 让某一只马上做特别的事（比如虎鲸跳）
    mutating func forceTrick(_ id: UUID, mode: AquaSwimmer.Mode, duration: Double) {
        guard let i = swimmers.firstIndex(where: { $0.id == id }) else { return }
        var s = swimmers[i]
        begin(&s, mode, duration)
        swimmers[i] = s
    }
}
