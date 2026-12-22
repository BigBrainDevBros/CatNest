import XCTest
@testable import CatNestLib

/// 改名卡：第一次免费，之后一次一张
final class RenameCardTests: XCTestCase {
    func testFirstRenameIsFree() {
        XCTAssertTrue(RenameCard.canRename(renamed: false, cards: 0))
        XCTAssertEqual(RenameCard.cardsLeft(renamed: false, cards: 2), 2)
    }

    func testLaterRenamesUseOneCard() {
        XCTAssertFalse(RenameCard.canRename(renamed: true, cards: 0))
        XCTAssertTrue(RenameCard.canRename(renamed: true, cards: 1))
        XCTAssertEqual(RenameCard.cardsLeft(renamed: true, cards: 2), 1)
        XCTAssertEqual(RenameCard.cardsLeft(renamed: true, cards: 0), 0)
    }

    func testCostsFifty() {
        XCTAssertEqual(RenameCard.price, 50)
    }
}
