import XCTest
@testable import CatNestLib
#if canImport(AppKit)
import AppKit
#endif

final class DogActionTests: XCTestCase {
    /// 设置环境变量 DOG_SHEET_DIR 时，把每个品种的所有姿势画成 PNG（看像素画用）
    func testDumpDogSheetsWhenAsked() throws {
        #if canImport(AppKit)
        guard let dir = ProcessInfo.processInfo.environment["DOG_SHEET_DIR"] else { return }
        let base = ToyArtBook().palette
        let scale = ProcessInfo.processInfo.environment["DOG_SHEET_SCALE"].flatMap(Int.init) ?? 4
        let cw = DogArtist.width * scale, ch = DogArtist.height * scale
        // DOG_SHEET_FROM=dangle：只画这个姿势和它后面的（看新姿势时图小一点）
        var poses = DogPose.allCases
        if let from = ProcessInfo.processInfo.environment["DOG_SHEET_FROM"],
           let i = poses.firstIndex(where: { "\($0)" == from }) {
            poses = Array(poses[i...])
        }
        if let n = ProcessInfo.processInfo.environment["DOG_SHEET_COUNT"].flatMap(Int.init) {
            poses = Array(poses.prefix(n))
        }
        let frames = ProcessInfo.processInfo.environment["DOG_SHEET_FRAMES"].flatMap(Int.init) ?? 4
        let only = ProcessInfo.processInfo.environment["DOG_SHEET_BREEDS"]?.split(separator: ",").map(String.init)
        for breed in DogBreed.allCases where only?.contains(breed.rawValue) ?? true {
            let book = DogArtBook(look: DogLook(breed: breed, color: 0), base: base)
            let w = cw * frames * 2, h = ch * poses.count
            let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.interpolationQuality = .none
            ctx.setFillColor(CGColor(red: 0.62, green: 0.83, blue: 0.96, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
            for (r, pose) in poses.enumerated() {
                for f in 0..<(frames * 2) {
                    let key = DogKey(pose: pose, frame: f % frames, facingLeft: f >= frames)
                    let rect = CGRect(x: f * cw, y: h - (r + 1) * ch, width: cw, height: ch)
                    ctx.setFillColor(CGColor(red: 0.55, green: 0.76, blue: 0.9, alpha: 1))
                    if (r + f) % 2 == 0 { ctx.fill(rect) }
                    ctx.draw(book.sprite(key).image, in: rect)
                }
            }
            let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
            let data = rep.representation(using: .png, properties: [:])!
            try data.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(breed.rawValue).png"))
        }
        #endif
    }

    // MARK: - 动作 → 姿势

    @MainActor
    func testEveryActMapsToAPose() {
        let times: [Double] = [0, 0.3, 0.7, 1.2, 2.0, 2.9]
        for act in Dog.Act.allCases {
            for t in times {
                for moving in [false, true] {
                    let key = Dog.spriteKey(act: act, t: t, duration: 3, now: 100 + t, facingLeft: false, moving: moving)
                    XCTAssertTrue(DogPose.allCases.contains(key.pose), "\(act) 没有对应的姿势")
                    XCTAssertGreaterThanOrEqual(key.frame, 0)
                    XCTAssertLessThan(key.frame, 4)
                }
            }
        }
        // 几个关键的对应关系
        let k = { (a: Dog.Act, moving: Bool) in
            Dog.spriteKey(act: a, t: 0.1, duration: 3, now: 0.1, facingLeft: false, moving: moving).pose
        }
        XCTAssertEqual(k(.dragged, false), .dangle)
        XCTAssertEqual(k(.falling, false), .dangle)
        XCTAssertEqual(k(.carry, true), .carryToy)
        XCTAssertEqual(k(.drink, false), .drink)
        XCTAssertEqual(k(.zoomies, true), .zoom)
        XCTAssertEqual(k(.follow, true), .walk)
        XCTAssertEqual(k(.follow, false), .wagSit)
        XCTAssertEqual(k(.howl, false), .howl)
        XCTAssertEqual(k(.beg, false), .beg)
    }

    @MainActor
    func testEveryNewPoseIsUsedByAnAct() {
        var used = Set<DogPose>()
        for act in Dog.Act.allCases {
            for i in 0..<40 {
                let t = Double(i) * 0.1
                for moving in [false, true] {
                    used.insert(Dog.spriteKey(act: act, t: t, duration: 4, now: t, facingLeft: false, moving: moving).pose)
                }
            }
        }
        // .carry（叼着网球）只在散步面板里用
        for pose in DogPose.allCases where pose != .carry {
            XCTAssertTrue(used.contains(pose), "姿势 \(pose) 没有任何动作会用到")
        }
    }

    @MainActor
    func testRollOverFlipsHalfwayAndSpinToggles() {
        let start = Dog.spriteKey(act: .rollOver, t: 0.1, duration: 2.5, now: 0, facingLeft: false, moving: false)
        let end = Dog.spriteKey(act: .rollOver, t: 2.4, duration: 2.5, now: 0, facingLeft: false, moving: false)
        XCTAssertEqual(start.pose, .lie)
        XCTAssertFalse(start.facingLeft)
        XCTAssertTrue(end.facingLeft, "滚完一圈应该换了个方向")
        let middle = Dog.spriteKey(act: .rollOver, t: 1.25, duration: 2.5, now: 0, facingLeft: false, moving: false)
        XCTAssertEqual(middle.pose, .bellyUp)
    }

    // MARK: - 像素画

    func testEveryBreedPoseAndFacingRendersSaneSprite() {
        for breed in DogBreed.allCases {
            for pose in DogPose.allCases {
                for frame in 0..<4 {
                    let right = DogArtist.draw(DogKey(pose: pose, frame: frame, facingLeft: false), breed: breed)
                    let left = DogArtist.draw(DogKey(pose: pose, frame: frame, facingLeft: true), breed: breed)
                    guard let r = right.boundingBox, let l = left.boundingBox else {
                        XCTFail("\(breed) \(pose) 第 \(frame) 帧是空的")
                        continue
                    }
                    let label = "\(breed) \(pose) #\(frame)"
                    // 大小合理：不会只剩几个点，也不会撑满整张画布
                    XCTAssertGreaterThanOrEqual(r.width, 10, label)
                    XCTAssertGreaterThanOrEqual(r.height, 6, label)
                    XCTAssertLessThan(r.width, DogArtist.width, label)
                    // 头顶没被画布切掉
                    XCTAssertTrue(edgeIsOutline(right, r), "\(label) 被画布切掉了一块")
                    // 朝左就是朝右的镜像：外框一样大
                    XCTAssertEqual(r.width, l.width, label)
                    XCTAssertEqual(r.height, l.height, label)
                    XCTAssertEqual(r.minX, DogArtist.width - 1 - l.maxX, label)
                    // 嘴的位置在画布里面
                    if let m = right.anchor {
                        XCTAssertTrue(right.contains(m.x, m.y), "\(label) 嘴在画布外面")
                    } else {
                        XCTFail("\(label) 没有记嘴的位置")
                    }
                    // 站在地上的姿势：脚要碰到地面那一行
                    if pose != .dangle && pose != .hop && pose != .spin && pose != .zoom && pose != .run {
                        XCTAssertLessThanOrEqual(r.minY, DogArtist.foot + 1, "\(label) 脚没着地")
                    }
                }
            }
        }
    }

    func testDangleGripIsOnTheDog() {
        let g = DogArtist.dangleGrip
        for breed in DogBreed.allCases {
            let grid = DogArtist.draw(DogKey(pose: .dangle), breed: breed)
            var hit = false
            for dy in -1...1 {
                for dx in -1...1 where grid[g.x + dx, g.y + dy] != .clear { hit = true }
            }
            XCTAssertTrue(hit, "\(breed) 被拎着时，鼠标抓的地方应该在狗身上")
        }
    }

    func testNewPosesLookDifferentFromStanding() {
        // 每个新姿势至少有一帧和普通站姿 / 坐姿画出来不一样
        let newPoses: [DogPose] = [.dangle, .yawn, .scratch, .shake, .sneeze, .tailChase, .zoom, .wagSit,
                                   .howl, .pant, .beg, .nudge, .drink, .carryToy, .rollSide]
        for breed in DogBreed.allCases {
            let stand = DogArtist.draw(DogKey(pose: .stand), breed: breed)
            let sit = DogArtist.draw(DogKey(pose: .sit), breed: breed)
            for pose in newPoses {
                let g = DogArtist.draw(DogKey(pose: pose, frame: 1), breed: breed)
                XCTAssertFalse(sameCells(g, stand), "\(breed) \(pose) 和站着一模一样")
                XCTAssertFalse(sameCells(g, sit), "\(breed) \(pose) 和坐着一模一样")
            }
        }
    }

    /// 最上面一行没有露出毛色（露出来说明耳朵被画布顶上切掉了）
    private func edgeIsOutline(_ g: PixelGrid, _ b: GridBox) -> Bool {
        let fur: Set<Ink> = [.fur, .furShade, .furCream, .innerEar]
        for x in b.minX...b.maxX where fur.contains(g[x, b.maxY]) { return false }
        return true
    }

    private func sameCells(_ a: PixelGrid, _ b: PixelGrid) -> Bool {
        for y in 0..<a.height {
            for x in 0..<a.width where a[x, y] != b[x, y] { return false }
        }
        return true
    }

    // MARK: - 挑选动作

    @MainActor
    func testChoiceWeightsFollowContextAndBreed() {
        let bias = DogDecisionBias()
        let needs = DogNeeds(energy: 0.8)
        func weight(_ act: Dog.Act, breed: DogBreed = .shiba, needs: DogNeeds = DogNeeds(energy: 0.8),
                    traits: Set<DogTrait> = [], context: DogChoiceContext = DogChoiceContext()) -> Double {
            let list = Dog.choiceWeights(needs: needs, traits: traits, bias: bias, learned: [.sit],
                                         breed: breed, hour: 14, context: context)
            return list.filter { $0.1 == act }.map(\.0).reduce(0, +)
        }
        // 哈士奇更爱嚎
        XCTAssertGreaterThan(weight(.howl, breed: .husky), weight(.howl, breed: .corgi) * 3)
        // 没有玩具、狗窝、猫、饮水机时，相关的事不会被挑中
        XCTAssertEqual(weight(.nudge), 0)
        XCTAssertEqual(weight(.carry), 0)
        XCTAssertEqual(weight(.inHouse), 0)
        XCTAssertEqual(weight(.greet), 0)
        XCTAssertEqual(weight(.drink), 0)
        var ctx = DogChoiceContext()
        ctx.toyNearby = true
        ctx.catNearby = true
        ctx.fountainFree = true
        XCTAssertGreaterThan(weight(.nudge, context: ctx), 0)
        XCTAssertGreaterThan(weight(.greet, context: ctx), 0)
        XCTAssertGreaterThan(weight(.drink, context: ctx), 0)
        // 跑完了更想喝水
        var ran = ctx
        ran.justRan = true
        XCTAssertGreaterThan(weight(.drink, context: ran), weight(.drink, context: ctx))
        // 有狗窝：累了才去
        var house = DogChoiceContext()
        house.houseFree = true
        XCTAssertEqual(weight(.inHouse, needs: needs, context: house), 0)
        XCTAssertGreaterThan(weight(.inHouse, needs: DogNeeds(energy: 0.2), context: house), 0)
        // 没力气了不会疯跑
        XCTAssertEqual(weight(.zoomies, needs: DogNeeds(energy: 0.3)), 0)
        XCTAssertGreaterThan(weight(.zoomies, needs: DogNeeds(energy: 0.9, play: 0.6)), 0)
        // 憨憨更爱追尾巴
        XCTAssertGreaterThan(weight(.chaseTail, traits: [.goofy]), weight(.chaseTail))
        // 权重都是正常的数
        let all = Dog.choiceWeights(needs: needs, traits: [.energetic, .foodie], bias: bias, learned: Set(DogTrick.allCases),
                                    breed: .husky, hour: 22, context: ran)
        for (w, a) in all {
            XCTAssertTrue(w.isFinite && w >= 0, "\(a) 的权重不对：\(w)")
        }
    }

    @MainActor
    func testDurationsAndFrameRates() {
        for act in Dog.Act.allCases {
            let d = Dog.defaultDuration(act)
            XCTAssertGreaterThan(d, 0, "\(act)")
            XCTAssertGreaterThan(DogDebug.seconds(act), 0, "\(act)")
            let fps = Dog.baseFPS(act, moving: false)
            XCTAssertGreaterThan(fps, 0, "\(act)")
            XCTAssertLessThanOrEqual(fps, 30, "\(act) 帧率太高")
        }
        // 闲着的时候帧率要低
        for act: Dog.Act in [.stand, .sit, .sniff, .leash, .headTilt, .beg, .yawn] {
            XCTAssertLessThanOrEqual(Dog.baseFPS(act, moving: false), 6, "\(act)")
        }
        for act: Dog.Act in [.lie, .sleep, .cuddle] {
            XCTAssertLessThanOrEqual(Dog.baseFPS(act, moving: false), 3, "\(act)")
        }
        XCTAssertEqual(Dog.baseFPS(.inHouse, moving: false), 2)
        XCTAssertGreaterThanOrEqual(Dog.baseFPS(.walk, moving: true), 24)
        XCTAssertGreaterThan(Dog.speed(.zoomies), Dog.speed(.run))
        XCTAssertGreaterThan(Dog.speed(.run), Dog.speed(.walk))
    }

    func testDebugDogActsFlagParses() {
        XCTAssertEqual(LaunchOptions.parse(["CatNest", "--debug-dog-acts"])?.debugDogActs, true)
        XCTAssertEqual(LaunchOptions.parse(["CatNest"])?.debugDogActs, false)
    }

    @MainActor
    func testDogWindowSlackOnlyOnMac() {
        #if canImport(AppKit) && !WINSHIM
        XCTAssertGreaterThan(Dog.slack.width, 0)
        XCTAssertGreaterThan(Dog.slack.height, 0)
        #else
        XCTAssertEqual(Dog.slack.width, 0)
        #endif
    }
}
