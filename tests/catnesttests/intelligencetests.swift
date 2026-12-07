import XCTest
@testable import CatNestLib

final class IntelligenceTests: XCTestCase {
    func testEmotionEngineTransitions() {
        var needs = Needs()
        needs.energy = 0.15
        let drowsy = EmotionEngine.evaluate(needs: needs, traits: [.playful], quirk: nil, hour: 14)
        XCTAssertEqual(drowsy.emotion, .drowsy)
        XCTAssertGreaterThan(drowsy.bias.sleep, 1.0)

        needs.energy = 0.9
        needs.mood = 0.85
        let playful = EmotionEngine.evaluate(needs: needs, traits: [.playful], quirk: .nightOwl, hour: 23)
        XCTAssertEqual(playful.emotion, .playful)
        XCTAssertGreaterThan(playful.bias.play, 1.3)

        let startled = EmotionEngine.evaluate(
            needs: needs,
            traits: [.playful],
            quirk: nil,
            hour: 14,
            recentlyStartled: true
        )
        XCTAssertEqual(startled.emotion, .startled)
        XCTAssertLessThan(startled.bias.window, 1.0)
    }

    func testAffinityTiersAndOwnerHabits() {
        XCTAssertEqual(AffinityTier.from(score: -0.3), .rival)
        XCTAssertEqual(AffinityTier.from(score: 0.0), .acquaintance)
        XCTAssertEqual(AffinityTier.from(score: 0.25), .buddy)
        XCTAssertEqual(AffinityTier.from(score: 0.6), .bestFriend)
        XCTAssertEqual(AffinityTier.from(score: 0.85), .family)
        XCTAssertEqual(AffinityTier.from(score: 0.1, isFamily: true), .family)

        var habits = OwnerHabits()
        habits.recordHour(9)
        habits.recordHour(9)
        habits.recordHour(21)
        XCTAssertEqual(habits.peakHour, 9)

        for i in 0..<12 {
            habits.recordApp("com.example.app\(i)")
        }
        XCTAssertEqual(habits.preferredApps.count, 8)
        XCTAssertEqual(habits.preferredApps.first, "com.example.app11")
    }

    func testFiveThousandTickSimulationStability() {
        var needs = Needs()
        let traits: Set<Trait> = [.curious, .collector]
        let quirk: Quirk = .windowWatcher
        for step in 0..<5000 {
            let pace: Needs.Pace = (step % 20 == 0) ? .sleeping : (step % 3 == 0 ? .active : .idle)
            needs.tick(dt: 1.0, pace: pace)
            let hour = (step / 200) % 24
            let res = EmotionEngine.evaluate(needs: needs, traits: traits, quirk: quirk, hour: hour)
            XCTAssertGreaterThan(res.bias.play, 0)
            XCTAssertGreaterThan(res.bias.sleep, 0)
            XCTAssertGreaterThanOrEqual(needs.fullness, 0.1)
            XCTAssertLessThanOrEqual(needs.mood, 1.0)
        }
    }
}
