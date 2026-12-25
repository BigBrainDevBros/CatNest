import XCTest
@testable import CatNestLib

/// 游乐屋：玩一圈的路线，和一次性的节日礼物
final class PlayhouseTests: XCTestCase {
    private func total(_ legs: [TourLeg]) -> Double { legs.reduce(0) { $0 + $1.seconds } }

    /// 每种走法：从站着的地方出发，到出口结束，中间没有一跳一跳的
    func testToursStartAtGuestEndAtExitAndNeverJump() throws {
        for style in [TourStyle.climber, .ground, .flyer] {
            for slot in 0..<4 {
                let legs = PlayTour.legs(style, slot: slot, rest: 5, start: -34)
                let first = try XCTUnwrap(PlayTour.spot(legs, at: 0))
                XCTAssertEqual(first.at.x, -34, accuracy: 0.001)
                XCTAssertEqual(first.at.y, 0, accuracy: 0.001)
                XCTAssertNil(PlayTour.spot(legs, at: total(legs) + 0.01))
                var last = first
                var t = 0.0
                while let s = PlayTour.spot(legs, at: t) {
                    let d = s.at - last.at
                    XCTAssertLessThan((d.x * d.x + d.y * d.y).squareRoot(), 3, "\(style) \(slot) 在 \(t) 秒跳了一下")
                    XCTAssertGreaterThanOrEqual(s.at.y, -0.001)
                    last = s
                    t += 1.0 / 30
                }
                XCTAssertEqual(last.at.x, PlayTour.exitX, accuracy: 1)
                XCTAssertEqual(last.at.y, 0, accuracy: 0.001)
            }
        }
    }

    /// 能爬的上二楼、坐滑梯；老虎和蛇一直在一楼
    func testClimbersSlideAndBigPetsStayDown() {
        let up = PlayTour.legs(.climber, slot: 0, rest: 5).map(\.motion)
        XCTAssertTrue(up.contains(.climb) && up.contains(.slide) && up.contains(.rest))
        XCTAssertTrue(PlayTour.legs(.flyer, slot: 0, rest: 5).map(\.motion).contains(.fly))
        for leg in PlayTour.legs(.ground, slot: 1, rest: 5) {
            XCTAssertEqual(leg.from.y, 0)
            XCTAssertEqual(leg.to.y, 0)
        }
    }

    func testCapacityGrowsWithLevel() {
        XCTAssertEqual((0...4).map { PlayTour.capacity(level: $0) }, [2, 2, 3, 4, 4])
    }

    func testHolidayGiftOnlyOnceAndNotForever() {
        let now = Date(timeIntervalSince1970: 1_798_156_800)       // 2026-12-25
        XCTAssertTrue(HolidayGift.due(received: nil, awaitingStarter: false, now: now))
        XCTAssertFalse(HolidayGift.due(received: HolidayGift.id, awaitingStarter: false, now: now))
        XCTAssertFalse(HolidayGift.due(received: nil, awaitingStarter: true, now: now), "还没选第一只宠物：先不发")
        XCTAssertFalse(HolidayGift.due(received: nil, awaitingStarter: false, now: HolidayGift.endsAt))
    }
}
