import XCTest
@testable import CatNestLib

/// 小蛇：存档、像素画、身体形状、领养规则、挑动作
final class SnakeTests: XCTestCase {

    private func isoEncoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }

    private func isoDecoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    // MARK: - 存档

    func testSnakeRecordRoundTrip() throws {
        var r = SnakeRecord(name: "Noodle", species: .milkSnake)
        r.fullness = 0.42
        r.mood = 0.9
        r.bond = 12.5
        r.treatsFed = 7
        r.sheds = 2
        let back = try JSONDecoder().decode(SnakeRecord.self, from: JSONEncoder().encode(r))
        XCTAssertEqual(back.id, r.id)
        XCTAssertEqual(back.name, "Noodle")
        XCTAssertEqual(back.species, .milkSnake)
        XCTAssertEqual(back.fullness ?? 0, 0.42, accuracy: 0.0001)
        XCTAssertEqual(back.mood ?? 0, 0.9, accuracy: 0.0001)
        XCTAssertEqual(back.bond ?? 0, 12.5, accuracy: 0.0001)
        XCTAssertEqual(back.treatsFed, 7)
        XCTAssertEqual(back.sheds, 2)
    }

    /// 开局选蛇时用的 random(name:) 还是好好的
    func testRandomRecordKeepsName() {
        let r = SnakeRecord.random(name: "Mochi")
        XCTAssertEqual(r.name, "Mochi")
        XCTAssertTrue(SnakeSpecies.allCases.contains(r.species))
        XCTAssertNil(r.fullness)
    }

    /// 只有最早那几个字段的蛇记录也能读（后来加的字段都是可选的）
    func testEarlySnakeRecordDecodes() throws {
        let json = """
        { "id": "8A0D4E43-2F3C-4F7E-9D6B-1B2C3D4E5F60", "name": "Bean", "species": "greenTree",
          "adoptedAt": "2026-12-01T00:00:00Z" }
        """
        let r = try isoDecoder().decode(SnakeRecord.self, from: Data(json.utf8))
        XCTAssertEqual(r.name, "Bean")
        XCTAssertEqual(r.species, .greenTree)
        XCTAssertNil(r.fullness)
        XCTAssertNil(r.treatsFed)
    }

    func testOldSaveWithoutSnakesDecodes() throws {
        let legacyJSON = """
        {
          "version": 1,
          "name": "Mochi",
          "coat": { "base": "orange", "tabby": true, "whiteSpotting": 0.25 },
          "companionSeconds": 3600,
          "adoptedAt": "2026-12-01T00:00:00Z",
          "feedCount": 3,
          "userHidden": false
        }
        """
        let save = try isoDecoder().decode(SaveData.self, from: Data(legacyJSON.utf8))
        XCTAssertNil(save.snakes)
    }

    func testSaveWithSnakesRoundTrip() throws {
        var save = SaveData.newCat()
        save.snakes = [SnakeRecord(name: "A", species: .cornSnake), SnakeRecord(name: "B", species: .ballPython)]
        let back = try isoDecoder().decode(SaveData.self, from: isoEncoder().encode(save))
        XCTAssertEqual(back.snakes?.map(\.name), ["A", "B"])
        XCTAssertEqual(back.snakes?.map(\.species), [.cornSnake, .ballPython])
    }

    // MARK: - 像素画

    /// 每个品种的每个姿势、每一帧、朝左朝右都画得出东西，而且不会被画布边切掉
    func testEverySpeciesAndPoseRenders() {
        for species in SnakeSpecies.allCases {
            for pose in SnakePose.allCases {
                for frame in 0..<pose.frames {
                    for left in [false, true] {
                        let g = SnakeArtist.draw(SnakeKey(pose: pose, frame: frame, facingLeft: left), species: species)
                        guard let box = g.boundingBox else {
                            XCTFail("\(species) \(pose) \(frame) 是空的")
                            continue
                        }
                        XCTAssertGreaterThan(box.width, 6, "\(species) \(pose)")
                        XCTAssertGreaterThan(box.minX, 0, "\(species) \(pose) 碰到左边了")
                        XCTAssertLessThan(box.maxX, SnakeArtist.width - 1, "\(species) \(pose) 碰到右边了")
                        XCTAssertLessThan(box.maxY, SnakeArtist.height - 1, "\(species) \(pose) 碰到顶了")
                    }
                }
            }
        }
    }

    /// 有眼睛的姿势画得出眼睛；四个品种的颜色不一样
    func testFaceAndColorsDiffer() {
        let g = SnakeArtist.draw(SnakeKey(pose: .slither), species: .cornSnake)
        var eyes = 0
        for y in 0..<g.height { for x in 0..<g.width where g[x, y] == .eye { eyes += 1 } }
        XCTAssertGreaterThan(eyes, 3)
        let mains = Set(SnakeSpecies.allCases.map(\.colors.main))
        XCTAssertEqual(mains.count, SnakeSpecies.allCases.count)
        // 奶蛇有一圈一圈的黑环和白环
        let milk = SnakeArtist.draw(SnakeKey(pose: .bask), species: .milkSnake)
        var inks = Set<Ink>()
        for y in 0..<milk.height { for x in 0..<milk.width { inks.insert(milk[x, y]) } }
        XCTAssertTrue(inks.contains(.stripe))
        XCTAssertTrue(inks.contains(.whiteShade))
    }

    func testSkinRenders() {
        XCTAssertNotNil(SnakeArtist.skin().boundingBox)
    }

    // MARK: - 身体形状

    /// 趴在地上的姿势：身体的每一段都不会钻到地下，而且总有一段贴着地面
    func testGroundPosesStayOnFloor() {
        let ground: [SnakePose] = [.slither, .rest, .tongue, .raise, .alert, .coil, .sleep, .bask, .yawn, .happy, .eat, .coilToy]
        for pose in ground {
            for frame in 0..<pose.frames {
                let shape = SnakeArtist.shape(for: SnakeKey(pose: pose, frame: frame))
                let n = shape.spine.count
                XCTAssertGreaterThan(n, 5)
                var touches = false
                for (i, p) in shape.spine.enumerated() {
                    let r = SnakeArtist.radius(Double(i) / Double(max(n - 1, 1)), thick: shape.thick)
                    XCTAssertGreaterThanOrEqual(p.y, Double(SnakeArtist.foot) + 0.5, "\(pose) \(frame) 第 \(i) 点钻到地下了")
                    if p.y - r < Double(SnakeArtist.foot) + 0.6 { touches = true }
                }
                XCTAssertTrue(touches, "\(pose) \(frame) 飘在空中")
                // 画出来以后：最低的颜色在 foot 行，下面只有一行描边
                let g = SnakeArtist.draw(SnakeKey(pose: pose, frame: frame), species: .cornSnake)
                var lowestBody = Int.max
                for y in 0..<g.height {
                    for x in 0..<g.width where g[x, y] != .clear && g[x, y] != .outline {
                        lowestBody = min(lowestBody, y)
                    }
                }
                XCTAssertEqual(lowestBody, SnakeArtist.foot, "\(pose) \(frame)")
            }
        }
    }

    /// 被拎着时：身体垂下来，尾巴尖在最下面，也不会掉出画布
    func testDangleHangsBelowGrip() {
        for frame in 0..<SnakePose.dangle.frames {
            let s = SnakeArtist.shape(for: SnakeKey(pose: .dangle, frame: frame))
            guard let tail = s.spine.first, let neck = s.spine.last else { return XCTFail("没有身体") }
            XCTAssertLessThan(tail.y, neck.y)
            XCTAssertGreaterThan(tail.y, Double(SnakeArtist.foot))
            XCTAssertEqual(neck.x, Double(SnakeArtist.dangleGrip.x), accuracy: 0.01)
            XCTAssertEqual(neck.y, Double(SnakeArtist.dangleGrip.y), accuracy: 0.01)
        }
    }

    /// 爬的时候，每个拱停在地面上同一个地方：往前挪一格，帧号也跟着挪一格
    func testSlitherFramePinsHumpsToTheGround() {
        for cell in -30...30 {
            let r0 = SnakeArtist.slitherFrame(originCell: cell, facingLeft: false)
            let r1 = SnakeArtist.slitherFrame(originCell: cell + 1, facingLeft: false)
            XCTAssertTrue((0..<SnakeArtist.wave).contains(r0))
            XCTAssertEqual(r1, (r0 + 1) % SnakeArtist.wave)
            let l0 = SnakeArtist.slitherFrame(originCell: cell, facingLeft: true)
            let l1 = SnakeArtist.slitherFrame(originCell: cell - 1, facingLeft: true)
            XCTAssertTrue((0..<SnakeArtist.wave).contains(l0))
            XCTAssertEqual(l1, (l0 + 1) % SnakeArtist.wave)
        }
    }

    /// 每个动作都能找到一帧画，而且帧号不会超出那个姿势有的帧数
    @MainActor
    func testEveryActHasAValidSprite() {
        for act in Snake.Act.allCases {
            for t in stride(from: 0.0, through: 3.0, by: 0.37) {
                for moving in [false, true] {
                    let key = Snake.spriteKey(act: act, t: t, duration: 3, now: 1000 + t, facingLeft: false,
                                              moving: moving, slitherFrame: 5, restFrame: 2)
                    XCTAssertTrue((0..<key.pose.frames).contains(key.frame), "\(act) → \(key)")
                }
            }
            XCTAssertGreaterThan(Snake.baseFPS(act, moving: true), 0)
        }
        // 转身：前一半朝原来的方向，后一半换过来
        let a = Snake.spriteKey(act: .turn, t: 0.1, duration: 0.5, now: 0, facingLeft: false, moving: false, slitherFrame: 0, restFrame: 0)
        let b = Snake.spriteKey(act: .turn, t: 0.4, duration: 0.5, now: 0, facingLeft: false, moving: false, slitherFrame: 0, restFrame: 0)
        XCTAssertFalse(a.facingLeft)
        XCTAssertTrue(b.facingLeft)
    }

    /// 睡觉、盘着的时候帧率很低；爬的时候才要 30 帧
    @MainActor
    func testIdleSnakesUseFewFrames() {
        XCTAssertLessThanOrEqual(Snake.baseFPS(.sleep, moving: false), 3)
        XCTAssertLessThanOrEqual(Snake.baseFPS(.coil, moving: false), 4)
        XCTAssertLessThanOrEqual(Snake.baseFPS(.inBox, moving: false), 4)
        XCTAssertEqual(Snake.baseFPS(.slither, moving: true), 30)
    }

    // MARK: - 领养和照顾

    func testAdoptionCap() {
        XCTAssertEqual(SnakeRules.maxSnakes, 3)
        for owned in 0..<SnakeRules.maxSnakes {
            XCTAssertTrue(SnakeRules.canAdopt(owned: owned))
            XCTAssertNotNil(SnakeRules.price(owned: owned))
        }
        XCTAssertFalse(SnakeRules.canAdopt(owned: SnakeRules.maxSnakes))
        XCTAssertNil(SnakeRules.price(owned: SnakeRules.maxSnakes))
        XCTAssertNil(SnakeRules.price(owned: 10))
        // 越往后越贵
        let prices = (0..<SnakeRules.maxSnakes).compactMap { SnakeRules.price(owned: $0) }
        XCTAssertEqual(prices, prices.sorted())
    }

    func testSuggestedSpeciesPrefersNewOnes() {
        for _ in 0..<20 {
            let s = SnakeRules.suggestSpecies(owned: [.cornSnake, .ballPython, .milkSnake])
            XCTAssertEqual(s, .greenTree)
        }
        XCTAssertTrue(SnakeSpecies.allCases.contains(SnakeRules.suggestSpecies(owned: SnakeSpecies.allCases)))
    }

    func testTreatsAndSlowHunger() {
        XCTAssertNil(SnakeRules.afterTreat(0.95))               // 太饱了不吃
        XCTAssertEqual(SnakeRules.afterTreat(0.2) ?? 0, 0.6, accuracy: 0.0001)
        XCTAssertEqual(SnakeRules.afterTreat(0.8) ?? 0, 1, accuracy: 0.0001)
        // 一个小时只饿一点点
        XCTAssertLessThan(SnakeRules.hungerPerSecond * 3600, 0.2)
    }

    // MARK: - 挑动作

    @MainActor
    func testChoiceWeightsFollowContext() {
        func weight(_ list: [(Double, Snake.Act)], _ a: Snake.Act) -> Double {
            list.filter { $0.1 == a }.reduce(0) { $0 + $1.0 }
        }
        var c = SnakeChoiceContext()
        let plain = Snake.choiceWeights(c)
        XCTAssertEqual(weight(plain, .inBox), 0)
        XCTAssertEqual(weight(plain, .coilToy), 0)
        XCTAssertEqual(weight(plain, .cuddle), 0)
        XCTAssertEqual(weight(plain, .shed), 0)
        XCTAssertGreaterThan(weight(plain, .slither), 0)

        c.boxFree = true
        c.toyNearby = true
        c.buddyAsleep = true
        c.canShed = true
        let rich = Snake.choiceWeights(c)
        XCTAssertGreaterThan(weight(rich, .inBox), 0)
        XCTAssertGreaterThan(weight(rich, .coilToy), 0)
        XCTAssertGreaterThan(weight(rich, .cuddle), 0)
        XCTAssertGreaterThan(weight(rich, .shed), 0)

        // 饿了：爬得少，趴得多
        var hungry = SnakeChoiceContext()
        hungry.hungry = true
        XCTAssertLessThan(weight(Snake.choiceWeights(hungry), .slither), weight(plain, .slither))
        XCTAssertGreaterThan(weight(Snake.choiceWeights(hungry), .rest), weight(plain, .rest))

        // 安静模式：不爬来爬去
        var calm = SnakeChoiceContext()
        calm.calm = true
        let quiet = Snake.choiceWeights(calm)
        XCTAssertEqual(weight(quiet, .slither), 0)
        XCTAssertGreaterThan(weight(quiet, .sleep), 0)
    }

    func testSpeciesNamesAreLocalized() {
        for s in SnakeSpecies.allCases { XCTAssertFalse(s.displayName.isEmpty) }
    }
}
