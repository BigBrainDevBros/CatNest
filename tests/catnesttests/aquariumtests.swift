import XCTest
@testable import CatNestLib

/// 鱼缸：几级住几只、价格、能不能领养、存档、起名字、摆放位置，还有游泳和吃东西的逻辑
final class AquariumTests: XCTestCase {

    /// 固定种子的随机数：每次跑测试结果都一样
    private struct SeededRNG: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    private func water(level: Int) -> AquaWater { AquaWater(spec: AquariumArt.spec(level: level)) }

    private func makeSim(level: Int, _ species: [AquaSpecies], rng: inout SeededRNG) -> (AquaSim, [AquaCreature]) {
        let plants = AquariumArt.plants(level: level).map { Double($0.x) + 1 }
        var sim = AquaSim(water: water(level: level), plants: plants, hideX: AquariumArt.anemoneX(level: level).map(Double.init))
        let creatures = species.enumerated().map { AquaCreature(name: "c\($0.offset)", species: $0.element) }
        _ = sim.sync(creatures, splash: false, rng: &rng)
        return (sim, creatures)
    }

    // MARK: - 规则

    func testCapacityAndTankPrices() {
        XCTAssertEqual(AquariumRules.capacity(level: 1), 3)
        XCTAssertEqual(AquariumRules.capacity(level: 2), 5)
        XCTAssertEqual(AquariumRules.capacity(level: 3), 8)
        // 存档被改坏了也不出错
        XCTAssertEqual(AquariumRules.capacity(level: 0), 3)
        XCTAssertEqual(AquariumRules.capacity(level: 99), 8)
        XCTAssertEqual(AquariumRules.nextPrice(level: nil), 150)
        XCTAssertEqual(AquariumRules.nextPrice(level: 1), 220)
        XCTAssertEqual(AquariumRules.nextPrice(level: 2), 320)
        XCTAssertNil(AquariumRules.nextPrice(level: 3))
        // 面板最多显示 8 行，正好等于大鱼缸的容量
        XCTAssertEqual(AquariumRules.capacity(level: AquariumRules.maxLevel), AquariumPanelView.maxRows)
    }

    func testSpeciesPrices() {
        for s in AquaSpecies.allCases { XCTAssertGreaterThan(s.price, 0, "\(s)") }
        XCTAssertEqual(AquaSpecies.goldfish.price, 30)
        XCTAssertLessThan(AquaSpecies.goldfish.price, AquaSpecies.clownfish.price)
        // 小虎鲸最贵
        let others = AquaSpecies.allCases.filter { $0 != .orca }.map(\.price)
        XCTAssertGreaterThan(AquaSpecies.orca.price, others.max() ?? 0)
        // 每种动物都有一张商店卡片，卡片和动物一一对应
        let ids = ShopItem.ID.allCases.compactMap { AquaSpecies(shopID: $0) }
        XCTAssertEqual(Set(ids), Set(AquaSpecies.allCases))
        XCTAssertEqual(ids.count, AquaSpecies.allCases.count)
    }

    func testOrcaNeedsLargeTankAndOnlyOne() {
        XCTAssertEqual(AquariumRules.adoptBlock(.orca, state: nil), .noTank)
        XCTAssertEqual(AquariumRules.adoptBlock(.orca, state: AquariumState(level: 1)), .needsLevel(3))
        XCTAssertEqual(AquariumRules.adoptBlock(.orca, state: AquariumState(level: 2)), .needsLevel(3))
        var big = AquariumState(level: 3)
        XCTAssertNil(AquariumRules.adoptBlock(.orca, state: big))
        big.creatures.append(AquaCreature(name: "Shamu", species: .orca))
        XCTAssertEqual(AquariumRules.adoptBlock(.orca, state: big), .onlyOne)
        XCTAssertNil(AquariumRules.adoptBlock(.goldfish, state: big), "别的鱼还能养")
    }

    func testTurtleNeedsMediumTankAndFullTank() {
        XCTAssertEqual(AquariumRules.adoptBlock(.turtle, state: AquariumState(level: 1)), .needsLevel(2))
        XCTAssertNil(AquariumRules.adoptBlock(.turtle, state: AquariumState(level: 2)))
        var small = AquariumState(level: 1)
        for i in 0..<3 { small.creatures.append(AquaCreature(name: "f\(i)", species: .goldfish)) }
        XCTAssertEqual(AquariumRules.adoptBlock(.goldfish, state: small), .full)
        XCTAssertEqual(AquariumRules.adoptBlock(.jellyfish, state: small), .full)
        // 升级以后又有空位
        small.level = 2
        XCTAssertNil(AquariumRules.adoptBlock(.goldfish, state: small))
    }

    func testStarterTank() {
        let s = AquariumState.starter(names: ["A", "B"])
        XCTAssertEqual(s.level, 1)
        XCTAssertEqual(s.creatures.map(\.name), ["A", "B"])
        XCTAssertEqual(s.count(of: .goldfish), 2)
        XCTAssertNil(AquariumRules.adoptBlock(.clownfish, state: s), "开局的小鱼缸还能再养一只")
        XCTAssertEqual(AquariumState.starter(names: []).creatures.count, 2)
    }

    func testPickNameAvoidsUsedNames() {
        let pool = ["A", "B", "C"]
        for _ in 0..<20 {
            XCTAssertEqual(AquariumRules.pickName(pool: pool, used: ["A", "C"], fallback: "Z"), "B")
        }
        XCTAssertEqual(AquariumRules.pickName(pool: pool, used: ["A", "B", "C"], fallback: "Z"), "Z")
        XCTAssertEqual(Set(AquariumRules.names).count, AquariumRules.names.count, "中文名字不重复")
        XCTAssertEqual(Set(AquariumRules.englishNames).count, AquariumRules.englishNames.count, "英文名字不重复")
    }

    func testFreeSpotAvoidsFurniture() {
        // 什么都没有：就放在想放的地方
        XCTAssertEqual(AquariumRules.freeSpot(preferred: 500, half: 50, lo: 100, hi: 900, blocks: []), 500)
        // 正中间有个狗窝：挪到它旁边，选离中间近的一边
        let x = AquariumRules.freeSpot(preferred: 500, half: 50, lo: 100, hi: 900, blocks: [(480, 560)])
        XCTAssertEqual(x, 430)
        XCTAssertTrue(x + 50 <= 480 || x - 50 >= 560)
        // 两边都被挡住了：找得到空当就去空当
        let y = AquariumRules.freeSpot(preferred: 500, half: 50, lo: 100, hi: 900, blocks: [(300, 560), (560, 700)])
        XCTAssertEqual(y, 250)
        // 实在没地方：还是放在想放的地方
        XCTAssertEqual(AquariumRules.freeSpot(preferred: 500, half: 50, lo: 450, hi: 550, blocks: [(400, 600)]), 500)
    }

    // MARK: - 存档

    func testStateCodableRoundTrip() throws {
        var state = AquariumState(level: 2, offsetX: -37.5)
        state.creatures = [AquaCreature(name: "波波", species: .goldfish, meals: 4),
                           AquaCreature(name: "Shelly", species: .turtle)]
        let data = try JSONEncoder().encode(state)
        let back = try JSONDecoder().decode(AquariumState.self, from: data)
        XCTAssertEqual(back.level, 2)
        XCTAssertEqual(back.offsetX ?? 0, -37.5, accuracy: 0.0001)
        XCTAssertEqual(back.creatures.map(\.id), state.creatures.map(\.id))
        XCTAssertEqual(back.creatures.map(\.name), ["波波", "Shelly"])
        XCTAssertEqual(back.creatures.map(\.species), [.goldfish, .turtle])
        XCTAssertEqual(back.creatures[0].meals, 4)
        XCTAssertNil(back.creatures[1].meals)
    }

    func testOldSaveWithoutAquariumDecodesNil() throws {
        let save = SaveData.newCat()
        let data = try JSONEncoder().encode(save)
        var dict = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        dict.removeValue(forKey: "aquarium")
        let old = try JSONSerialization.data(withJSONObject: dict)
        let back = try JSONDecoder().decode(SaveData.self, from: old)
        XCTAssertNil(back.aquarium)
    }

    func testSaveWithAquariumRoundTripsAndSkipsUnknownSpecies() throws {
        var save = SaveData.newCat()
        save.aquarium = AquariumState(level: 3, creatures: [AquaCreature(name: "Orca", species: .orca)])
        let data = try JSONEncoder().encode(save)
        var dict = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        var tank = try XCTUnwrap(dict["aquarium"] as? [String: Any])
        var list = try XCTUnwrap(tank["creatures"] as? [[String: Any]])
        // 以后的新品种（这个版本不认识）、缺字段的老记录
        list.append(["name": "Future", "species": "seaDragon"])
        list.append(["species": "goldfish"])
        tank["creatures"] = list
        tank.removeValue(forKey: "offsetX")
        dict["aquarium"] = tank
        let back = try JSONDecoder().decode(SaveData.self, from: JSONSerialization.data(withJSONObject: dict))
        let a = try XCTUnwrap(back.aquarium)
        XCTAssertEqual(a.level, 3)
        XCTAssertNil(a.offsetX)
        XCTAssertEqual(a.creatures.map(\.species), [.orca, .goldfish], "不认识的那只被跳过，整个存档照样能读")
        XCTAssertFalse(a.creatures[1].name.isEmpty)
    }

    // MARK: - 鱼食

    func testFlakesSinkLandAndDissolve() {
        var rng = SeededRNG(state: 1)
        var (sim, _) = makeSim(level: 2, [], rng: &rng)
        let w = sim.water
        sim.sprinkle(x: (w.minX + w.maxX) / 2, count: 3, rng: &rng)
        XCTAssertEqual(sim.flakes.count, 3)
        let startY = sim.flakes.map(\.y).max() ?? 0
        _ = sim.step(dt: 1, rng: &rng)
        XCTAssertLessThan(sim.flakes.map(\.y).max() ?? 0, startY, "鱼食往下沉")
        for _ in 0..<40 { _ = sim.step(dt: 0.25, rng: &rng) }
        XCTAssertTrue(sim.flakes.allSatisfy { $0.landed }, "落到沙子上")
        XCTAssertTrue(sim.flakes.allSatisfy { $0.y >= w.floorY }, "不会掉进沙子里")
        for _ in 0..<50 { _ = sim.step(dt: 0.25, rng: &rng) }
        XCTAssertTrue(sim.flakes.isEmpty, "没人吃就慢慢化掉")
        // 一次撒太多也有上限
        for _ in 0..<20 { sim.sprinkle(x: w.minX + 5, count: 5, rng: &rng) }
        XCTAssertEqual(sim.flakes.count, AquaSim.maxFlakes)
    }

    func testFishSwimsUpAndEats() {
        var rng = SeededRNG(state: 7)
        var (sim, fish) = makeSim(level: 1, [.goldfish], rng: &rng)
        let w = sim.water
        let id = fish[0].id
        sim.place(id, x: w.minX + 8, y: w.floorY + 6)
        sim.sprinkle(x: w.maxX - 8, count: 2, rng: &rng)
        var ate = 0
        for _ in 0..<200 {
            for e in sim.step(dt: 0.1, rng: &rng) { if e == .ate(id) { ate += 1 } }
            if sim.flakes.isEmpty { break }
        }
        XCTAssertEqual(ate, 2, "两片都吃到了")
        XCTAssertTrue(sim.flakes.isEmpty)
        XCTAssertGreaterThan(sim.swimmer(id)?.full ?? 0, 0.5)
    }

    func testFullFishStopsEating() {
        var rng = SeededRNG(state: 9)
        var (sim, fish) = makeSim(level: 1, [.goldfish], rng: &rng)
        let w = sim.water
        var ate = 0
        for _ in 0..<6 { sim.sprinkle(x: (w.minX + w.maxX) / 2, count: 4, rng: &rng) }
        for _ in 0..<100 {
            for e in sim.step(dt: 0.1, rng: &rng) { if e == .ate(fish[0].id) { ate += 1 } }
        }
        XCTAssertLessThanOrEqual(ate, 3, "吃饱了就不吃了（不会撑着）")
        XCTAssertGreaterThan(ate, 0)
    }

    func testBottomWalkersOnlyEatLowFood() {
        var rng = SeededRNG(state: 3)
        var (sim, list) = makeSim(level: 2, [.axolotl], rng: &rng)
        let w = sim.water
        sim.sprinkle(x: (w.minX + w.maxX) / 2, count: 1, rng: &rng)
        _ = sim.step(dt: 0.1, rng: &rng)
        let s = sim.swimmer(list[0].id)
        XCTAssertNotEqual(s?.mode, .eat, "鱼食还在水面，六角恐龙先等它沉下来")
        var ate = false
        for _ in 0..<300 where !ate {
            ate = sim.step(dt: 0.1, rng: &rng).contains(.ate(list[0].id))
        }
        XCTAssertTrue(ate, "沉到底以后走过去吃掉")
    }

    // MARK: - 游泳

    func testEveryoneStaysInTheWater() {
        var rng = SeededRNG(state: 42)
        var (sim, _) = makeSim(level: 3, AquaSpecies.allCases + [.goldfish, .clownfish], rng: &rng)
        let w = sim.water
        for i in 0..<4000 {
            if i % 300 == 0 { sim.sprinkle(x: w.minX + Double(i % 50), count: 3, rng: &rng) }
            if i % 450 == 0 { sim.tap(x: w.minX + Double((i / 7) % 60), y: w.midY) }
            if i % 700 == 0 { sim.visit(x: w.maxX - 10, duration: 6) }
            sim.finger = (i / 500) % 3 == 1 ? (w.minX + 20, w.midY) : nil
            _ = sim.step(dt: 0.05, rng: &rng)
            for s in sim.swimmers {
                let h = s.half
                XCTAssertGreaterThanOrEqual(s.x - h.w, w.minX - 0.01, "\(s.species) 撞出左边玻璃")
                XCTAssertLessThanOrEqual(s.x + h.w, w.maxX + 0.01, "\(s.species) 撞出右边玻璃")
                XCTAssertGreaterThanOrEqual(s.y - h.h, w.floorY - 0.01, "\(s.species) 钻进沙子")
                let top = s.airborne ? w.airTop : w.surfaceY + 1
                XCTAssertLessThanOrEqual(s.y + h.h, top + 0.61, "\(s.species) 跑出水面")
                XCTAssertFalse(s.x.isNaN || s.y.isNaN)
            }
        }
    }

    func testBottomWalkersStayOnGravel() {
        var rng = SeededRNG(state: 5)
        var (sim, list) = makeSim(level: 2, [.axolotl, .turtle], rng: &rng)
        for _ in 0..<100 { _ = sim.step(dt: 0.1, rng: &rng) }
        for c in list {
            let s = sim.swimmer(c.id)!
            if s.mode == .wander || s.mode == .rest {
                XCTAssertEqual(s.y - s.half.h, sim.water.floorY, accuracy: 1.5, "\(c.species) 在沙子上")
            }
        }
    }

    func testTapScaresFishAwayThenTheyComeBack() {
        var rng = SeededRNG(state: 11)
        var (sim, fish) = makeSim(level: 2, [.goldfish], rng: &rng)
        let w = sim.water
        let id = fish[0].id
        let x0 = (w.minX + w.maxX) / 2
        sim.place(id, x: x0, y: w.midY)
        sim.tap(x: x0 - 3, y: w.midY)
        XCTAssertEqual(sim.swimmer(id)?.mode, .flee)
        XCTAssertTrue(sim.isBusy, "吓一跳的时候帧率高一点")
        for _ in 0..<5 { _ = sim.step(dt: 0.1, rng: &rng) }
        XCTAssertGreaterThan(sim.swimmer(id)!.x, x0 + 1.5, "往远离敲的地方冲")
        for _ in 0..<6 { _ = sim.step(dt: 0.1, rng: &rng) }
        XCTAssertEqual(sim.swimmer(id)?.mode, .curious, "吓完了好奇地回来看")
    }

    func testTurtleHidesInShellAndOrcaRollsWhenTapped() {
        var rng = SeededRNG(state: 12)
        var (sim, list) = makeSim(level: 3, [.turtle, .orca], rng: &rng)
        let w = sim.water
        sim.place(list[0].id, x: w.minX + 15, y: w.floorY)
        sim.place(list[1].id, x: w.minX + 30, y: w.midY)
        sim.tap(x: w.minX + 20, y: w.midY)
        let turtle = sim.swimmer(list[0].id)!
        XCTAssertEqual(turtle.mode, .hide)
        XCTAssertEqual(turtle.pose(at: sim.time).pose, .shell)
        let orca = sim.swimmer(list[1].id)!
        XCTAssertEqual(orca.mode, .roll)
        // 翻身翻到一半是肚皮朝上
        var poses = Set<AquaPose>()
        for _ in 0..<14 {
            _ = sim.step(dt: 0.1, rng: &rng)
            if let o = sim.swimmer(list[1].id), o.mode == .roll { poses.insert(o.pose(at: sim.time).pose) }
        }
        XCTAssertTrue(poses.contains(.bellyUp))
        XCTAssertTrue(poses.contains(.side))
    }

    func testFishFollowFinger() {
        var rng = SeededRNG(state: 13)
        var (sim, fish) = makeSim(level: 2, [.clownfish], rng: &rng)
        let w = sim.water
        sim.place(fish[0].id, x: w.minX + 5, y: w.floorY + 5)
        sim.finger = (w.maxX - 6, w.midY + 2)
        for _ in 0..<80 { _ = sim.step(dt: 0.1, rng: &rng) }
        let s = sim.swimmer(fish[0].id)!
        XCTAssertEqual(s.mode, .follow)
        XCTAssertLessThan(abs(s.x - (w.maxX - 6)), 10, "游到手指旁边")
        sim.finger = nil
        _ = sim.step(dt: 0.1, rng: &rng)
        XCTAssertNotEqual(sim.swimmer(fish[0].id)?.mode, .follow, "手指拿开就不跟了")
    }

    func testOrcaBreachJumpsOutAndSplashes() {
        var rng = SeededRNG(state: 21)
        var (sim, list) = makeSim(level: 3, [.orca], rng: &rng)
        let w = sim.water
        XCTAssertTrue(w.canBreach, "大鱼缸水面上面留了空间")
        XCTAssertFalse(water(level: 1).canBreach, "小鱼缸没地方跳")
        let id = list[0].id
        sim.place(id, x: (w.minX + w.maxX) / 2, y: w.midY)
        sim.forceTrick(id, mode: .breach, duration: 6)
        var splashes = 0
        var wasAirborne = false
        var highest = -Double.infinity
        for _ in 0..<120 {
            for e in sim.step(dt: 0.05, rng: &rng) { if case .splash = e { splashes += 1 } }
            let o = sim.swimmer(id)!
            if o.airborne { wasAirborne = true }
            highest = max(highest, o.y + o.half.h)
        }
        XCTAssertTrue(wasAirborne, "跳出了水面")
        XCTAssertGreaterThan(highest, w.surfaceY + 2, "身子露出水面")
        XCTAssertLessThanOrEqual(highest, w.airTop, "不会顶到盖子")
        XCTAssertGreaterThanOrEqual(splashes, 2, "出水、落水各溅一次水花")
        XCTAssertFalse(sim.swimmer(id)!.airborne, "最后落回水里")
    }

    func testCatVisitCuriousCrowdShyHide() {
        var rng = SeededRNG(state: 31)
        var (sim, list) = makeSim(level: 3, [.goldfish, .clownfish, .jellyfish, .axolotl], rng: &rng)
        let w = sim.water
        let catX = w.maxX - 12
        sim.visit(x: catX, duration: 9)
        XCTAssertTrue(sim.catWatching)
        XCTAssertEqual(sim.swimmer(list[0].id)?.mode, .crowd)
        XCTAssertEqual(sim.swimmer(list[1].id)?.mode, .hide)
        XCTAssertNotEqual(sim.swimmer(list[2].id)?.mode, .crowd, "水母不在乎猫")
        XCTAssertEqual(sim.swimmer(list[3].id)?.mode, .crowd)
        for _ in 0..<40 { _ = sim.step(dt: 0.1, rng: &rng) }
        let gold = sim.swimmer(list[0].id)!
        if gold.mode == .crowd {
            XCTAssertLessThan(abs(gold.x - catX), 8, "金鱼凑到猫那边的玻璃")
        }
        for _ in 0..<80 { _ = sim.step(dt: 0.1, rng: &rng) }
        XCTAssertFalse(sim.catWatching, "猫看完就走了")
    }

    func testSyncAddsAndRemoves() {
        var rng = SeededRNG(state: 2)
        var (sim, list) = makeSim(level: 2, [.goldfish, .clownfish], rng: &rng)
        XCTAssertEqual(sim.swimmers.count, 2)
        let newbie = AquaCreature(name: "new", species: .jellyfish)
        let events = sim.sync(list + [newbie], splash: true, rng: &rng)
        XCTAssertEqual(sim.swimmers.count, 3)
        XCTAssertTrue(events.contains { if case .splash = $0 { return true } else { return false } }, "新来的扑通一声掉进来")
        _ = sim.sync([newbie], splash: false, rng: &rng)
        XCTAssertEqual(sim.swimmers.map(\.id), [newbie.id])
        // 鱼缸变小了（存档被改了）也不会卡在玻璃外面
        sim.resize(water: water(level: 1), plants: [], hideX: nil)
        let s = sim.swimmers[0]
        XCTAssertLessThanOrEqual(s.x + s.half.w, sim.water.maxX + 0.01)
    }

    // MARK: - 样子

    func testArtFitsAndSpritesDiffer() {
        for lv in 1...AquariumRules.maxLevel {
            let s = AquariumArt.spec(level: lv)
            XCTAssertGreaterThanOrEqual(s.left - 2, 0, "Lv \(lv) 左边放得下")
            XCTAssertLessThan(s.right + 2, AquariumArt.canvas.w, "Lv \(lv) 右边放得下")
            XCTAssertLessThan(s.topRow + 8, AquariumArt.canvas.h, "Lv \(lv) 上面留了冒爱心的地方")
            XCTAssertGreaterThan(s.surface - s.gravelTop, 12, "Lv \(lv) 水够深")
            let tank = AquariumArt.drawTank(level: lv)
            XCTAssertNotEqual(tank[AquariumArt.cx, s.gravelTop + 8], .clear)
        }
        // 每种动物都放得进小鱼缸（虎鲸放得进大鱼缸）
        for sp in AquaSpecies.allCases {
            let h = AquariumArt.bodyHalf(sp)
            let w = water(level: sp.minLevel)
            XCTAssertLessThan(h.w * 2, w.maxX - w.minX, "\(sp)")
            XCTAssertLessThan(h.h * 2, w.surfaceY - w.floorY, "\(sp)")
            let a = AquariumArt.creature(AquaSpriteKey(species: sp, frame: 0, pose: .normal, facingLeft: false))
            let b = AquariumArt.creature(AquaSpriteKey(species: sp, frame: 1, pose: .normal, facingLeft: false))
            XCTAssertNotNil(a.boundingBox, "\(sp)")
            var differ = false
            for y in 0..<a.height { for x in 0..<a.width where a[x, y] != b[x, y] { differ = true } }
            XCTAssertTrue(differ, "\(sp) 两帧要不一样才会动")
        }
    }
}
