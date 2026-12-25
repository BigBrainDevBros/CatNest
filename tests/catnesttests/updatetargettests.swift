import XCTest
@testable import CatNestLib

/// 一键更新时新版装到哪里
final class UpdateTargetTests: XCTestCase {
    private let home = "/Users/mimi"

    func testReplacesInPlaceWhenFolderIsWritable() {
        XCTAssertEqual(UpdateTarget.choose(appPath: "/Applications/CatNest.app", parentWritable: true, home: home),
                       "/Applications/CatNest.app")
    }

    func testReadOnlyFolderGoesToHomeApplications() {
        XCTAssertEqual(UpdateTarget.choose(appPath: "/Applications/CatNest.app", parentWritable: false, home: home),
                       "/Users/mimi/Applications/CatNest.app")
    }

    func testTranslocatedAppGoesToHomeApplications() {
        let p = "/private/var/folders/xy/abc/T/AppTranslocation/1234-ABCD/d/CatNest.app"
        XCTAssertTrue(UpdateTarget.isTranslocated(p))
        // 隔离位置哪怕显示"能写"也不能原地换：下次打开又会是另一个临时位置
        XCTAssertEqual(UpdateTarget.choose(appPath: p, parentWritable: true, home: home), "/Users/mimi/Applications/CatNest.app")
        XCTAssertFalse(UpdateTarget.isTranslocated("/Applications/CatNest.app"))
    }
}
