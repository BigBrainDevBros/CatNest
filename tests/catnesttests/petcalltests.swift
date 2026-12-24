import XCTest
@testable import CatNestLib

/// 宠物叫声：很少叫、有原因才叫、能合成出声音
final class PetCallTests: XCTestCase {
    private let a = CallClock.Wish(pet: UUID(), reason: .noWater)
    private let b = CallClock.Wish(pet: UUID(), reason: .lonely)

    func testNoReasonNoCall() {
        var c = CallClock(now: 0)
        for t in stride(from: 0.0, to: 86400, by: 10) { XCTAssertNil(c.pick([], now: t, quiet: false)) }
    }

    func testWaitsAfterLaunchAndForPatience() {
        var c = CallClock(now: 0)
        XCTAssertNil(c.pick([a], now: 0, quiet: false))
        XCTAssertNil(c.pick([a], now: 599, quiet: false), "刚打开不叫")
        XCTAssertEqual(c.pick([a], now: 600, quiet: false), a)
        var d = CallClock(now: 0)
        XCTAssertNil(d.pick([a], now: 1000, quiet: false), "刚没水，先等等")
        XCTAssertNil(d.pick([], now: 1100, quiet: false), "加了水：重新计时")
        XCTAssertNil(d.pick([a], now: 1200, quiet: false))
        XCTAssertEqual(d.pick([a], now: 1380, quiet: false), a)
    }

    func testCallsAreRare() {
        var c = CallClock(now: 0), times: [Double] = []
        for t in stride(from: 0.0, to: 86400, by: 10) where c.pick([a, b], now: t, quiet: false) != nil { times.append(t) }
        XCTAssertLessThanOrEqual(times.count, 18)
        for (x, y) in zip(times, times.dropFirst()) { XCTAssertGreaterThanOrEqual(y - x, CallClock.gap.lowerBound) }
    }

    func testQuietMeansSilent() {
        var c = CallClock(now: 0)
        for t in stride(from: 0.0, to: 7200, by: 10) { XCTAssertNil(c.pick([a], now: t, quiet: true)) }
        XCTAssertTrue(CallClock.isNight(hour: 23) && CallClock.isNight(hour: 3))
        XCTAssertFalse(CallClock.isNight(hour: 8) || CallClock.isNight(hour: 21))
    }

    func testEveryVoiceMakesASoftEdgedSound() {
        for v in CallVoice.allCases {
            let s = CallSynth.samples(v)
            XCTAssertGreaterThan(s.count, 2000, "\(v)")
            XCTAssertLessThan(Double(s.count) / CallSynth.sampleRate, 1.0, "\(v)")
            XCTAssertGreaterThan(s.map(abs).max()!, 0.3, "\(v)")
            XCTAssertLessThanOrEqual(s.map(abs).max()!, 0.91, "\(v)")
            XCTAssertLessThan(abs(s.first!), 0.02, "\(v) 开头不能有爆音")
            XCTAssertLessThan(abs(s.last!), 0.05, "\(v) 结尾不能有爆音")
        }
    }

    func testWavHeader() {
        let w = CallSynth.wav([0, 1, -1], volume: 1)
        XCTAssertEqual(w.count, 50)
        XCTAssertEqual(Array(w[0..<4]), Array("RIFF".utf8))
        XCTAssertEqual(Array(w[36..<40]), Array("data".utf8))
        XCTAssertEqual(Array(w[40..<44]), [6, 0, 0, 0])
        XCTAssertEqual(Array(w[46..<48]), [0xFF, 0x7F])
    }

    func testPetCallsSetting() throws {
        XCTAssertNil(try JSONDecoder().decode(SaveData.self, from: Data("{}".utf8)).petCalls)
        XCTAssertEqual(try JSONDecoder().decode(SaveData.self, from: Data(#"{"petCalls": false}"#.utf8)).petCalls, false)
    }
}
