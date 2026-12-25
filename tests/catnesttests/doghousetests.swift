import XCTest
@testable import CatNestLib

/// 狗窝：几级住几只、名单增减、存档、价格、画出来的样子
final class DogHouseTests: XCTestCase {
    /// 测试用的"狗"：名单只认是不是同一个对象
    private final class FakeDog {}

    func testCapacityPerLevel() {
        XCTAssertEqual(DogHouseRules.capacity(level: 1), 1)
        XCTAssertEqual(DogHouseRules.capacity(level: 2), 2)
        XCTAssertEqual(DogHouseRules.capacity(level: 3), 4)
        // 存档被改坏了也不出错
        XCTAssertEqual(DogHouseRules.capacity(level: 0), 1)
        XCTAssertEqual(DogHouseRules.capacity(level: 99), 4)
        // 满级正好住满家里最多的狗
        XCTAssertEqual(DogHouseRules.capacity(level: DogHouseRules.maxLevel), Household.maxDogs)
        // 每一级的门里位置加起来 = 能住几只
        for lv in 1...DogHouseRules.maxLevel {
            let slots = DogHouseArt.spec(level: lv).doors.reduce(0) { $0 + $1.slots }
            XCTAssertEqual(slots, DogHouseRules.capacity(level: lv), "level \(lv)")
        }
    }

    func testRosterEnterLeaveAndRoom() {
        var roster = HouseRoster<FakeDog>(capacity: 2)
        let a = FakeDog(), b = FakeDog(), c = FakeDog()
        XCTAssertTrue(roster.hasRoom)
        XCTAssertTrue(roster.add(a))
        XCTAssertFalse(roster.add(a), "同一只不能进两次")
        XCTAssertEqual(roster.members.count, 1)
        XCTAssertTrue(roster.add(b))
        XCTAssertFalse(roster.hasRoom)
        XCTAssertFalse(roster.add(c), "满了进不去")
        XCTAssertFalse(roster.contains(c))

        roster.remove(a)
        XCTAssertTrue(roster.hasRoom)
        XCTAssertFalse(roster.contains(a))
        roster.remove(a)                                    // 不在里面的狗出来：什么也不发生
        XCTAssertEqual(roster.members.count, 1)
        XCTAssertTrue(roster.add(c))
        XCTAssertTrue(roster.members.first === b)

        // 升级：容量变大就又有空位
        roster.capacity = 4
        XCTAssertTrue(roster.hasRoom)
        // 送走的狗从名单里去掉
        roster.prune { $0 !== b }
        XCTAssertEqual(roster.members.count, 1)
        XCTAssertTrue(roster.members.first === c)
    }

    func testStateCodableRoundTrip() throws {
        let state = DogHouseState(level: 2, offsetX: -42.5)
        let data = try JSONEncoder().encode(state)
        let back = try JSONDecoder().decode(DogHouseState.self, from: data)
        XCTAssertEqual(back.level, 2)
        XCTAssertEqual(back.offsetX ?? 0, -42.5, accuracy: 0.0001)

        // 没拖动过：offsetX 是 nil
        let plain = try JSONDecoder().decode(DogHouseState.self, from: JSONEncoder().encode(DogHouseState()))
        XCTAssertEqual(plain.level, 1)
        XCTAssertNil(plain.offsetX)

        // 整个存档一起存、一起读
        var save = SaveData.newCat()
        save.dogHouse = DogHouseState(level: 3, offsetX: 10)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let reloaded = try decoder.decode(SaveData.self, from: encoder.encode(save))
        XCTAssertEqual(reloaded.dogHouse?.level, 3)
        XCTAssertEqual(reloaded.dogHouse?.offsetX ?? 0, 10, accuracy: 0.0001)
    }

    func testOldSaveWithoutDogHouseDecodesToNil() throws {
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
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let data = try decoder.decode(SaveData.self, from: Data(legacyJSON.utf8))
        XCTAssertNil(data.dogHouse)
    }

    func testPrices() {
        XCTAssertEqual(DogHouseRules.nextPrice(level: nil), 120)
        XCTAssertEqual(DogHouseRules.nextPrice(level: 1), 200)
        XCTAssertEqual(DogHouseRules.nextPrice(level: 2), 300)
        XCTAssertNil(DogHouseRules.nextPrice(level: 3), "满级了不能再买")
        XCTAssertEqual(DogHouseRules.prices.count, DogHouseRules.maxLevel)
        XCTAssertEqual(DogHouseRules.prices, DogHouseRules.prices.sorted(), "越升越贵")
    }

    func testSlotsSpreadAcrossDoors() {
        // 3 级两个门：两只狗一个门一只
        let a = DogHouseArt.slot(level: 3, index: 0, count: 2)
        let b = DogHouseArt.slot(level: 3, index: 1, count: 2)
        XCTAssertNotEqual(a.door, b.door)
        XCTAssertEqual(a.together, 1)
        // 四只：每个门两只，位置不重复
        var seen = Set<String>()
        for i in 0..<4 {
            let s = DogHouseArt.slot(level: 3, index: i, count: 4)
            XCTAssertEqual(s.together, 2)
            seen.insert("\(s.door)-\(s.place)")
        }
        XCTAssertEqual(seen.count, 4)
    }

    func testHouseArtFitsCanvas() {
        for lv in 1...DogHouseRules.maxLevel {
            let g = DogHouseArt.draw(level: lv)
            guard let box = g.boundingBox else { return XCTFail("level \(lv) draws nothing") }
            // 左右各留一格给晃动
            XCTAssertGreaterThanOrEqual(box.minX, 1)
            XCTAssertLessThanOrEqual(box.maxX, DogHouseArt.canvas.w - 2)
            XCTAssertEqual(box.minY, DogHouseArt.foot - 1, "底边贴着地面")
            XCTAssertLessThanOrEqual(box.maxY, DogHouseArt.topRow(level: lv) + 1)
            // 顶上还要留地方给 Zzz 和爱心
            XCTAssertLessThan(box.maxY, DogHouseArt.canvas.h - 8)
            // 每个门里都有空着的地方
            for d in DogHouseArt.spec(level: lv).doors {
                var open = 0
                for y in d.bottom...d.top {
                    for x in d.x0...d.x1 where DogHouseArt.isOpen(d, x, y) { open += 1 }
                }
                XCTAssertGreaterThan(open, 100, "level \(lv) door")
            }
        }
    }

    func testPeekingDogStaysInsideDoor() {
        for breed in DogBreed.allCases {
            for lv in 1...DogHouseRules.maxLevel {
                let n = DogHouseRules.capacity(level: lv)
                for i in 0..<n {
                    let s = DogHouseArt.slot(level: lv, index: i, count: n)
                    let left = DogHouseArt.facesLeft(place: s.place, together: s.together)
                    let dog = DogArtist.draw(DogKey(pose: .sleep, frame: 0, facingLeft: left), breed: breed)
                    let g = DogHouseArt.peek(level: lv, door: s.door, place: s.place, together: s.together, dog: dog)
                    let d = DogHouseArt.spec(level: lv).doors[s.door]
                    var count = 0
                    for y in 0..<g.height {
                        for x in 0..<g.width where g[x, y] != .clear {
                            count += 1
                            XCTAssertTrue(DogHouseArt.isOpen(d, x, y), "\(breed) lv\(lv) #\(i) at \(x),\(y)")
                        }
                    }
                    XCTAssertGreaterThan(count, 40, "\(breed) lv\(lv) #\(i) should show a head")
                }
            }
        }
    }
}
