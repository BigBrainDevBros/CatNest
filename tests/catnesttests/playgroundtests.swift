import XCTest
@testable import CatNestLib

/// 游乐场窗口：第一次打开多大、院子里的地面在哪
final class PlaygroundTests: XCTestCase {
    func testFirstFrameFitsTheScreenAndIsBigEnough() {
        let vf = CGRect(x: 0, y: 80, width: 1512, height: 870)
        let f = PlaygroundLayout.firstFrame(visible: vf)
        XCTAssertTrue(vf.contains(f), "不超出屏幕")
        XCTAssertGreaterThanOrEqual(f.width, PlaygroundLayout.minSize.width)
        XCTAssertGreaterThanOrEqual(f.height, PlaygroundLayout.minSize.height)
        XCTAssertEqual(f.midX, vf.midX, accuracy: 0.5, "左右居中")
    }

    func testFirstFrameOnATinyScreenStaysOnScreen() {
        let vf = CGRect(x: 0, y: 0, width: 500, height: 300)
        let f = PlaygroundLayout.firstFrame(visible: vf)
        XCTAssertLessThanOrEqual(f.width, vf.width)
        XCTAssertLessThanOrEqual(f.maxY, vf.maxY)
    }

    func testFloorIsTheTopOfTheGrass() {
        let content = CGRect(x: 100, y: 200, width: 800, height: 500)
        let fl = PlaygroundLayout.floor(content: content, pixel: 3)
        XCTAssertEqual(fl.minY, 200 + PlaygroundLayout.grassCells * 3)
        XCTAssertEqual(fl.minX, 106)
        XCTAssertEqual(fl.maxX, 894)
        XCTAssertEqual(fl.maxY, content.maxY)
    }
}
