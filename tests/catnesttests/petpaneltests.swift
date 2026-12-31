import XCTest
@testable import CatNestLib
#if canImport(AppKit)
import AppKit

/// 每种宠物点开都是完整的面板
@MainActor
final class PetPanelTests: XCTestCase {
    private var app: AppDelegate!
    private var language: AppLanguage!

    override func setUp() async throws {
        language = L10n.override
        L10n.override = .en
        app = AppDelegate(options: LaunchOptions())
        app.store.isScratch = true                  // 不写任何存档
        app.save = SaveData.newCat()
        app.records = [CatRecord(name: "Momo", coat: .random(), sex: .female)]
        app.save.dogs = [DogRecord(name: "Rex", look: DogLook(breed: .husky, color: 0), adoptedAt: Date(timeIntervalSinceNow: -30.5 * 86400),
                                   treatsFed: 7, brushes: 4)]
        app.save.snakes = [SnakeRecord(name: "Noodle", species: .ballPython)]
        app.save.tigers = [TigerRecord(name: "Tora")]
        app.save.critters = [CritterRecord(kind: .bird, name: "Kiwi", look: 1), CritterRecord(kind: .hamster, name: "Nut", look: 3)]
        app.save.aquarium = AquariumState(level: 3, creatures: AquaSpecies.allCases.map {
            AquaCreature(name: "A-\($0.rawValue)", species: $0, adoptedAt: Date(timeIntervalSinceNow: -5.5 * 86400), meals: 9)
        })
        app.room = Playroom(states: nil, food: 1, water: 1)
        app.loop = GameLoop(room: app.room)
        app.loop.add(app.makeCat(app.records[0]))
        app.setupDogs()
        app.setupSnakes()
        app.setupTigers()
        app.setupCritters()
        app.setupAquarium()
    }

    override func tearDown() async throws {
        app.closePetPanels()
        app = nil
        L10n.override = language
    }

    func testDogPanelHasEverythingWeRecord() throws {
        app.panelDogID = app.dogs[0].id
        let info = try XCTUnwrap(app.dogPanel.infoProvider?())
        XCTAssertEqual(info.energy, app.dogs[0].needs.energy)
        XCTAssertEqual(info.careLine, "Home for 30d · Treats: 7 · Brushed: 4")
    }

    func testSmallPetPanelsSayWhichOneItIs() throws {
        for (critter, look) in zip(app.room.critters, ["Blue", "Cocoa"]) {
            app.critterKeeper.panelID = critter.id
            let info = try XCTUnwrap(app.critterKeeper.panel?.infoProvider?())
            XCTAssertTrue(info.summary.contains(look), info.summary)
            XCTAssertNotNil(info.errands)
        }
        app.tigerKeeper.panelTigerID = app.room.tigers[0].id
        XCTAssertEqual(app.tigerKeeper.panel?.infoProvider?()?.countLine, "At home: 1/2")
    }

    /// 右键鱼缸直接是面板，不是小菜单；点一只打开它自己的卡片
    func testTankOpensItsPanelAndEveryCreatureHasACard() throws {
        let tank = try XCTUnwrap(app.room.aquarium)
        tank.onRightClick?(tank.frame)
        let panel = try XCTUnwrap(app.aquariumKeeper.panel)
        XCTAssertTrue(panel.isVisible)
        for c in tank.state.creatures {
            panel.onOpen?(c.id)
            XCTAssertFalse(panel.isVisible)
            XCTAssertEqual(app.aquariumKeeper.card?.isVisible, true)
            let info = try XCTUnwrap(app.aquaCardInfo())
            XCTAssertEqual(info.name, c.name)
            XCTAssertEqual(info.summary, c.species.displayName)
            XCTAssertEqual(info.line, "Home for 5d · Snacks: 9")
            XCTAssertNotNil(info.portrait)
            XCTAssertEqual(info.note?.contains("Lv"), false)
            XCTAssertNil(info.mood, "水生动物没有心情，别编一个")
            XCTAssertNil(info.errands)
        }
        app.aquariumKeeper.card?.onPet?()
        XCTAssertTrue(panel.isVisible)
    }

    /// 躲在窝里的宠物自己点不到：右键那个窝能找到它，打开的是它的面板
    func testPetsInsideAHomeCanBeOpened() throws {
        let rect = CGRect(x: 100, y: 0, width: 80, height: 60)
        let dog = app.dogs[0], cat = app.cats[0], bird = app.room.critters[0]
        for p in app.room.playGuests { p.pos = CGPoint(x: 900, y: 0) }
        XCTAssertTrue(app.insideMenuActions(rect).isEmpty)
        dog.pos = CGPoint(x: 120, y: 0)
        cat.pos = CGPoint(x: 140, y: 30)
        bird.pos = CGPoint(x: 150, y: 20)
        XCTAssertEqual(app.insideMenuActions(rect).map(\.title), ["See Momo…", "See Rex…", "See Kiwi…"])
        app.insideMenuActions(rect)[1].run()
        XCTAssertTrue(app.dogPanel.isVisible)
        XCTAssertEqual(app.panelDogID, dog.id)
        app.insideMenuActions(rect)[2].run()        // 同时只开一张
        XCTAssertFalse(app.dogPanel.isVisible)
        XCTAssertEqual(app.critterKeeper.panel?.isVisible, true)
        dog.isOut = true
        app.room.tucked = [bird.id.uuidString]
        XCTAssertEqual(app.insideMenuActions(rect).count, 1)
    }

    func testLongNamesShrinkToFit() {
        let name = "超级无敌小可爱呀"
        XCTAssertEqual(InfoPanelView.fitSize("Momo", 20, .bold, min: 13, width: 120), 20)
        let size = InfoPanelView.fitSize(name, 20, .bold, min: 13, width: 120)
        XCTAssertLessThanOrEqual(NSAttributedString(string: name, attributes: [.font: InfoPanelView.font(size, .bold)]).size().width, 120)
    }
}
#endif
