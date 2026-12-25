import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// 猫窗口里那块画布的规格
enum CatCanvas {
    static let width = 36
    static let height = 34
    static let footY = 1                  // 脚底所在的行（第 0 行留给脚下的描边）
    static let centerX = 18               // 猫的"中心线"
    /// 1 个像素格 = 几 pt。默认 3（100%），可以在面板里调，所有东西一起变大变小
    static var pixelSize: CGFloat = 3
    /// 可选的大小档位（pt）和对应的百分比
    static let sizeSteps: [CGFloat] = [1.5, 2, 2.5, 3, 4, 5, 6]
    static var sizePercent: Int { Int((pixelSize / 3 * 100).rounded()) }
}

/// 姿势
enum Pose: Hashable, CaseIterable {
    case stand, walk, crouch, leap, sit, lick, loaf, sleep, eat, dangle
    case swat        // 伸爪子拍
    case sniff       // 低头闻
    case scratch     // 站起来磨爪子
    case roll        // 肚皮朝天打滚 / 抱着玩具蹬
    case stretch     // 伸懒腰：前爪往前趴，屁股撅起来
    case yawn        // 打哈欠
    case earScratch  // 后腿挠耳朵
    case beg         // 站起来，两只前爪一起作揖
    case treat       // 坐着舔猫条
    case headTilt    // 歪头好奇
    case snuggle     // 团成毛球依偎
    case happyBounce // 开心小跳
}

/// 一帧画面的"钥匙"：姿势 + 第几帧 + 是否闭眼 + 朝向。同一把钥匙永远画出同一张图，所以可以缓存。
struct SpriteKey: Hashable {
    var pose: Pose
    var frame: Int = 0
    var eyesClosed: Bool = false
    var facingLeft: Bool = false
}

enum EyeState { case open, closed }

/// 身体部位。白斑从爪子开始往上"长"：白斑参数越大，越多部位变白。
enum Region {
    case back, belly, chest, haunch, leg, paw, head, forehead, muzzle, blaze, ear, tail, tailTip

    var whiteThreshold: Double {
        switch self {
        case .paw: return 0.12
        case .chest: return 0.22
        case .muzzle: return 0.32
        case .belly: return 0.42
        case .blaze: return 0.55
        case .leg: return 0.6
        case .tailTip: return 0.66
        case .haunch: return 0.8
        case .back: return 0.88
        case .head, .forehead, .ear, .tail: return 2      // 头和尾巴永远保留底色
        }
    }
}

/// "画家"：根据毛色和体型，用代码一笔一笔画出每个姿势。
/// 坐标单位是像素格，原点在画布左下角，猫默认朝右。
struct CatArtist {
    let coat: Coat
    let dims: Dims
    var legWidth: Int           // 腿有几格宽（描边另算），默认看成长阶段，见 Growth.swift
    var bigPaws: Bool           // 脚底往前多一格，像小脚掌
    var accessory: Accessory?   // 佩戴中的饰品

    /// legWidth / bigPaws 不传就用这个成长阶段的默认值（传进来是给 --leg-compare 对比图用的）
    init(coat: Coat, dims: Dims, legWidth: Int? = nil, bigPaws: Bool? = nil, accessory: Accessory? = nil) {
        self.coat = coat
        self.dims = dims
        self.legWidth = legWidth ?? dims.legW
        self.bigPaws = bigPaws ?? dims.paws
        self.accessory = accessory
    }

    private var foot: Int { CatCanvas.footY }
    private var cx: Int { CatCanvas.centerX }

    /// 被拎起来时，鼠标抓住的那一行（后颈）
    var gripY: Int { foot + dims.legH + dims.bodyW - 4 }

    func draw(_ key: SpriteKey) -> PixelGrid {
        var g = PixelGrid(width: CatCanvas.width, height: CatCanvas.height)
        let eyes: EyeState = key.eyesClosed ? .closed : .open
        switch key.pose {
        case .stand:
            drawSide(&g, legPhase: 0, legs: .normal, tailFrame: key.frame, head: .normal(eyes))
        case .walk:
            drawSide(&g, legPhase: key.frame % 4, legs: .normal, tailFrame: key.frame / 2, head: .normal(eyes))
        case .crouch:
            drawSide(&g, legPhase: 0, legs: .crouch, tailFrame: 0, head: .normal(eyes))
        case .leap:
            drawSide(&g, legPhase: 0, legs: .leap, tailFrame: 0, head: .normal(.open))
        case .eat:
            drawSide(&g, legPhase: 0, legs: .normal, tailFrame: 0, head: .eating(bob: key.frame % 2))
        case .sit:
            drawSit(&g, tailFrame: key.frame, eyes: eyes, lickFrame: nil)
        case .lick:
            drawSit(&g, tailFrame: 0, eyes: .closed, lickFrame: key.frame % 4)
        case .stretch:
            drawStretch(&g, frame: key.frame % 2)
        case .yawn:
            drawSit(&g, tailFrame: 0, eyes: .closed, lickFrame: nil, extra: .yawn(open: key.frame % 2 == 1))
        case .earScratch:
            drawSit(&g, tailFrame: 0, eyes: .closed, lickFrame: nil, extra: .earScratch(key.frame % 2))
        case .treat:
            drawSit(&g, tailFrame: key.frame, eyes: .closed, lickFrame: nil, extra: .treat(key.frame % 2))
        case .beg:
            drawScratch(&g, frame: key.frame % 2, beg: true, eyes: eyes)
        case .loaf:
            drawLoaf(&g, tailFrame: key.frame, eyes: eyes)
        case .sleep:
            drawSleep(&g, breath: key.frame % 2)
        case .dangle:
            drawDangle(&g, swing: key.frame % 2)
        case .swat:
            drawSide(&g, legPhase: 0, legs: .normal, tailFrame: 1, head: .normal(.open), swat: key.frame % 2)
        case .sniff:
            drawSide(&g, legPhase: 0, legs: .normal, tailFrame: key.frame, head: .lowered(bob: key.frame % 2))
        case .scratch:
            drawScratch(&g, frame: key.frame % 2)
        case .roll:
            drawRoll(&g, frame: key.frame % 2)
        case .headTilt:
            drawSit(&g, tailFrame: key.frame, eyes: eyes, lickFrame: nil, extra: .headTilt(key.frame % 2))
        case .snuggle:
            drawSnuggle(&g, breath: key.frame % 2)
        case .happyBounce:
            drawHappyBounce(&g, frame: key.frame % 2)
        }
        if key.facingLeft { g.flipHorizontally() }
        return g
    }

    // MARK: - 颜料选择（白斑 + 虎斑都在这里决定）

    private func fur(_ region: Region, stripe: Bool = false, far: Bool = false) -> Ink {
        if accessory == .santaSuit, let cloth = SantaSuit.ink(region, far: far) { return cloth }
        let white = min(max(coat.whiteSpotting, 0), 1)
        if white >= region.whiteThreshold { return far ? .whiteShade : .white }
        if coat.tabby && stripe { return .stripe }
        return far ? .shade : .base
    }

    // MARK: - 侧身站立（走路、蹲、跳、吃饭共用）

    private enum LegStyle { case normal, crouch, leap }
    private enum HeadStyle {
        case normal(EyeState)
        case eating(bob: Int)
        case lowered(bob: Int)      // 低头闻东西
    }

    private func drawSide(_ g: inout PixelGrid, legPhase: Int, legs: LegStyle, tailFrame: Int, head: HeadStyle,
                          swat: Int? = nil) {
        let d = dims
        let legH = legs == .crouch ? max(1, d.legH - 1) : d.legH
        let span = d.bodyW + d.headW - 3 + 2
        let bx0 = cx - span / 2 + 2
        let bx1 = bx0 + d.bodyW - 1
        let by0 = foot + legH
        let by1 = by0 + d.bodyH - 1

        // 1. 尾巴（在身体后面，最先画）
        if legs == .leap {
            drawTail(&g, from: (bx0, by1 - 1), path: Self.tailBack, sway: 0, maxLen: 6)
        } else {
            drawTail(&g, from: (bx0, by1 - 1), path: Self.tailUp, sway: tailFrame % 2 == 1 ? 1 : 0)
        }

        // 2. 四条腿的位置。走路时对角的两条腿一起前后摆动。
        var backFar: Int, backNear: Int, frontFar: Int, frontNear: Int
        if legWidth == 1 {
            // 细腿：同一对腿隔开 2 格（有小脚掌时隔 3 格，脚掌才不会粘在一起）
            let space = bigPaws ? 3 : 2
            backFar = bx0 + 1; backNear = backFar + space
            frontNear = bx1 - (bigPaws ? 1 : 0); frontFar = frontNear - space
        } else {
            let gap = d.bodyW >= 12 ? 1 : 0
            backFar = bx0; backNear = bx0 + 2 + gap
            frontFar = bx1 - 3 - gap; frontNear = bx1 - 1
        }
        var bottomA = foot, bottomB = foot     // A 组 = 后近 + 前远，B 组 = 后远 + 前近
        switch legPhase {
        case 1:
            backNear += 1; frontFar += 1; backFar -= 1; frontNear -= 1; bottomA += 1
        case 3:
            backFar += 1; frontNear += 1; backNear -= 1; frontFar -= 1; bottomB += 1
        default:
            break
        }
        if legs == .leap {          // 腾空：前腿往前伸，后腿往后蹬
            backFar = bx0 - 2; backNear = bx0
            frontFar = bx1 - 1; frontNear = bx1 + 1
            bottomA = foot + 1; bottomB = foot + 1
        }

        // 3. 远侧的两条腿（颜色暗一点）
        drawLeg(&g, x: backFar, bottom: bottomB, top: by0, far: true)
        drawLeg(&g, x: frontFar, bottom: bottomA, top: by0, far: true)

        // 4. 身体
        var body = Part()
        let bellyRows = d.bodyH >= 6 ? 2 : 1
        body.roundRect(bx0, by0, bx1, by1, radius: 2) { x, y in
            let lx = x - bx0, ly = y - by0
            if ly < bellyRows { return fur(lx >= d.bodyW - 4 ? .chest : .belly) }
            if lx >= d.bodyW - 3 && ly <= d.bodyH / 2 { return fur(.chest) }
            return fur(.back, stripe: lx % 3 == 1)
        }
        g.stamp(body, outline: .silhouette)

        // 5. 近侧的两条腿
        drawLeg(&g, x: backNear, bottom: bottomA, top: by0, far: false)
        if let s = swat {
            if s == 0 {
                // 拍之前：前爪抬起来往回收
                drawLeg(&g, x: frontNear - 2 + legWidth, bottom: foot + 2, top: by0, far: false, outline: .full)
            } else {
                // 拍出去：前爪往前伸直
                var arm = Part()
                for x in (bx1 - 1)...(bx1 + 3) {
                    for y in (by0 - legWidth + 1)...by0 { arm.add(x, y, x >= bx1 + 2 ? fur(.paw) : fur(.leg)) }
                }
                g.stamp(arm, outline: .full)
            }
        } else {
            drawLeg(&g, x: frontNear, bottom: bottomB, top: by0, far: false)
        }

        // 6. 头
        switch head {
        case .normal(let eyes):
            drawHead(&g, x0: bx1 - 2, y0: by1 - 2, eyes: eyes)
        case .eating(let bob):
            let hx0 = bx1 - 1
            drawHead(&g, x0: hx0, y0: foot + 1 + bob, eyes: .closed)
            drawBowl(&g, x0: hx0 + d.headW - 3, y0: foot)
        case .lowered(let bob):
            drawHead(&g, x0: bx1 - 1, y0: foot + 1 + bob, eyes: .open)
        }
    }

    // MARK: - 站起来磨爪子（爪子搭在前面的猫抓柱上）

    private func drawScratch(_ g: inout PixelGrid, frame: Int, beg: Bool = false, eyes: EyeState = .closed) {
        let d = dims
        let torsoH = d.legH + d.bodyH + d.legH / 2 + 1
        let haunchW = d.bodyW / 2 + 1
        let haunchH = (d.legH + d.bodyH) * 2 / 3
        let chestW = max(4, d.bodyW / 3 + 1)
        let sx0 = cx - (haunchW + 4) / 2
        let chestX1 = sx0 + haunchW + 1
        let chestX0 = chestX1 - chestW + 1

        drawTail(&g, from: (sx0, foot + 1), path: Self.tailGround, sway: frame)

        var haunch = Part()
        haunch.roundRect(sx0, foot, sx0 + haunchW - 1, foot + haunchH - 1, radius: 3) { x, y in
            y == foot ? fur(.belly) : fur(.haunch, stripe: (x - sx0) % 3 == 1)
        }
        g.stamp(haunch, outline: .silhouette)

        var chest = Part()
        chest.roundRect(chestX0, foot + 1, chestX1, foot + torsoH - 1, radius: 2) { x, y in
            x - chestX0 >= chestW - 3 ? fur(.chest) : fur(.back, stripe: (y - foot) % 3 == 1)
        }
        g.stamp(chest, outline: .silhouette)
        drawLeg(&g, x: chestX0, bottom: foot, top: foot + 2, far: false)      // 后脚站着

        let hx0 = (chestX0 + chestX1) / 2 - d.headW / 2 - 2
        let hy0 = foot + torsoH - 2
        drawHead(&g, x0: hx0, y0: hy0, eyes: eyes)

        let armBottom = foot + torsoH / 2
        if beg {
            // 作揖：两只前爪并在胸前，一起上下点
            let top = hy0 - 1 + frame
            drawLeg(&g, x: chestX1, bottom: armBottom, top: top, far: true, outline: .full, paw: false)
            drawLeg(&g, x: chestX1 + legWidth + 1, bottom: armBottom, top: top, far: false, outline: .full, paw: false)
            return
        }
        // 两只前爪往前上方伸，一高一低交替
        drawLeg(&g, x: chestX1, bottom: armBottom, top: hy0 + (frame == 0 ? 1 : 3), far: true, outline: .full, paw: false)
        drawLeg(&g, x: chestX1 + legWidth + 1, bottom: armBottom, top: hy0 + (frame == 0 ? 3 : 1), far: false, outline: .full, paw: false)
    }

    // MARK: - 肚皮朝天打滚

    private func drawRoll(_ g: inout PixelGrid, frame: Int) {
        let d = dims
        let lw = d.bodyW + 1, lh = max(3, d.bodyH - 1)
        let lx0 = cx - lw / 2 - 2
        let lx1 = lx0 + lw - 1

        drawTail(&g, from: (lx0, foot + 1), path: Self.tailGround, sway: frame)

        var body = Part()
        body.roundRect(lx0, foot, lx1, foot + lh - 1, radius: 3) { x, y in
            y - foot >= lh - 2 ? fur(.belly) : fur(.back, stripe: (x - lx0) % 3 == 1)   // 肚皮在上面
        }
        g.stamp(body, outline: .silhouette)

        // 四条腿朝天乱蹬
        let legLen = max(2, d.legH)
        let xs = [lx0 + 2, lx0 + 4 + (d.bodyW >= 12 ? 1 : 0), lx1 - 6, lx1 - 4]
        for (i, x) in xs.enumerated() {
            let up = (i + frame) % 2 == 0 ? legLen : legLen - 1
            let base = foot + lh - 1
            var leg = Part()
            for y in base...(base + up) {
                for dx in 0..<legWidth {
                    leg.add(x + dx, y, y == base + up ? fur(.paw, far: i % 2 == 0) : fur(.leg, far: i % 2 == 0))
                }
            }
            g.stamp(leg, outline: .silhouette)
        }

        drawHead(&g, x0: lx1 - d.headW / 2, y0: foot, eyes: .closed)
        g.anchor = (lx0 + lw / 2, foot + lh + 1)        // 抱着玩具的位置：肚皮上
    }

    // MARK: - 坐着（舔毛也是坐姿）

    private enum SitExtra {
        case none
        case yawn(open: Bool)
        case earScratch(Int)
        case treat(Int)
        case headTilt(Int)
    }

    private func drawSit(_ g: inout PixelGrid, tailFrame: Int, eyes: EyeState, lickFrame: Int?, extra: SitExtra = .none) {
        let d = dims
        let torsoH = d.legH + d.bodyH
        let haunchW = d.bodyW / 2 + 2
        let haunchH = torsoH * 2 / 3 + 1
        let chestW = max(4, d.bodyW / 3 + 1)
        let sx0 = cx - (haunchW + 2) / 2
        let chestX1 = sx0 + haunchW + 1
        let chestX0 = chestX1 - chestW + 1

        // 尾巴放在地上，尾尖翘起来摇
        drawTail(&g, from: (sx0, foot + 1), path: Self.tailGround, sway: tailFrame % 2 == 1 ? 1 : 0)

        // 屁股（圆圆的一团）
        var haunch = Part()
        haunch.roundRect(sx0, foot, sx0 + haunchW - 1, foot + haunchH - 1, radius: 3) { x, y in
            let lx = x - sx0, ly = y - foot
            return ly == 0 ? fur(.belly) : fur(.haunch, stripe: lx % 3 == 1)
        }
        g.stamp(haunch, outline: .silhouette)

        // 胸口（竖着的）
        var chest = Part()
        chest.roundRect(chestX0, foot, chestX1, foot + torsoH - 1, radius: 2) { x, y in
            if x - chestX0 >= chestW - 3 { return fur(.chest) }
            return fur(.back, stripe: (y - foot) % 3 == 1)
        }
        g.stamp(chest, outline: .silhouette)

        // 头
        let licking = lickFrame != nil
        var bob = (lickFrame ?? 1) % 2 == 0 ? -1 : 0      // 舔的时候头一点一点
        var mouth = Mouth.closed
        var headShiftX = 0
        var tiltDir = 0
        switch extra {
        case .yawn(let open): if open { bob = 1; mouth = .open }     // 打哈欠：仰头张大嘴
        case .earScratch(let f): bob = f == 0 ? 0 : -1
        case .treat(let f): bob = f == 0 ? -1 : 0; mouth = f == 0 ? .tongue : .closed
        case .headTilt(let f): headShiftX = f == 0 ? 1 : -1; tiltDir = f == 0 ? 1 : -1
        case .none: break
        }
        let hx0 = (chestX0 + chestX1) / 2 + 1 - d.headW / 2 + headShiftX
        let hy0 = foot + torsoH - 2 + bob
        let c = hx0 + d.headW / 2

        if licking {
            // 远侧前腿撑地
            drawLeg(&g, x: chestX1 - legWidth + 1, bottom: foot, top: foot + torsoH / 2, far: true)
            drawHead(&g, x0: hx0, y0: hy0, eyes: .closed)
            // 近侧前爪抬到嘴边（4 帧有轻微高低起伏 + 舌头节奏）
            let lf = lickFrame ?? 0
            let pawLift = (lf == 2) ? 1 : 0
            var paw = Part()
            let armBottom = max(foot + torsoH / 2, hy0 - 3 + pawLift)
            for y in armBottom...(hy0 + pawLift) {
                for x in (c + 1)...(c + legWidth) {
                    paw.add(x, y, y >= hy0 - 1 + pawLift ? fur(.paw) : fur(.leg))
                }
            }
            g.stamp(paw, outline: .full)
            if lf == 0 || lf == 2 { g[c, hy0] = .tongue }
        } else {
            drawLeg(&g, x: chestX1 - legWidth + 1, bottom: foot, top: foot + torsoH / 2, far: false, outline: .full)
            drawHead(&g, x0: hx0, y0: hy0, eyes: eyes, mouth: mouth, tilt: tiltDir)
        }
        if case .earScratch(let f) = extra {
            // 后腿从屁股那里抬起来，够到脸旁边，一上一下地挠
            var leg = Part()
            let x0 = sx0 + haunchW / 2, y0 = foot + haunchH - 1
            let x1 = hx0 - 1, y1 = hy0 + d.headH / 2 - 1 + f
            leg.line(x0, y0, x1, y1, fur(.leg))
            if legWidth > 1 { leg.line(x0, y0 - 1, x1, y1 - 1, fur(.leg)) }
            leg.add(x1, y1, fur(.paw))
            leg.add(x1, y1 + 1, fur(.paw))
            g.stamp(leg, outline: .full)
        }
    }

    // MARK: - 伸懒腰（前低后高）

    private func drawStretch(_ g: inout PixelGrid, frame: Int) {
        let d = dims
        let span = d.bodyW + d.headW - 3 + 2
        let bx0 = cx - span / 2 + 1
        let bx1 = bx0 + d.bodyW - 1
        let by0 = foot + d.legH
        let dropMax = d.legH + frame                    // 胸口比屁股低多少；第二帧压得更低

        drawTail(&g, from: (bx0, by0 + d.bodyH - 2), path: Self.tailUp, sway: frame)

        // 后腿站直
        let backFar = legWidth == 1 ? bx0 + 1 : bx0
        drawLeg(&g, x: backFar, bottom: foot, top: by0, far: true)
        drawLeg(&g, x: backFar + (legWidth == 1 ? (bigPaws ? 3 : 2) : 2), bottom: foot, top: by0, far: false)

        // 身体：一列一列画，越往前越低，就成了一条斜线
        var body = Part()
        for x in bx0...bx1 {
            let lx = x - bx0
            let drop = lx * dropMax / max(1, d.bodyW - 1)
            let y0 = max(foot, by0 - drop), y1 = by0 + d.bodyH - 1 - drop
            guard y1 >= y0 else { continue }
            for y in y0...y1 {
                if (lx == 0 || lx == d.bodyW - 1) && (y == y0 || y == y1) { continue }      // 圆角
                body.add(x, y, y == y0 ? fur(lx >= d.bodyW - 4 ? .chest : .belly) : fur(.back, stripe: lx % 3 == 1))
            }
        }
        g.stamp(body, outline: .silhouette)

        // 前腿贴着地面往前伸直
        let hx0 = bx1 - 2
        var arms = Part()
        let armEnd = hx0 + d.headW + 1
        for x in (bx1 - 1)...armEnd {
            for dy in 0..<legWidth { arms.add(x, foot + dy, x >= armEnd - 1 ? fur(.paw) : fur(.leg)) }
        }
        g.stamp(arms, outline: .full)

        drawHead(&g, x0: hx0, y0: foot + legWidth, eyes: .closed)
    }

    // MARK: - 趴着（"揣手手"）

    private func drawLoaf(_ g: inout PixelGrid, tailFrame: Int, eyes: EyeState) {
        let d = dims
        let lw = d.bodyW + 1, lh = d.bodyH
        let span = 3 + lw + d.headW / 2
        let lx0 = cx - span / 2 + 3
        let lx1 = lx0 + lw - 1

        drawTail(&g, from: (lx0, foot + 1), path: Self.tailGround, sway: tailFrame % 2 == 1 ? 1 : 0)

        var body = Part()
        body.roundRect(lx0, foot, lx1, foot + lh - 1, radius: 3) { x, y in
            let lx = x - lx0, ly = y - foot
            if ly == 0 { return fur(.belly) }
            if lx >= lw - 4 && ly < lh / 2 { return fur(.chest) }
            return fur(.back, stripe: lx % 3 == 1)
        }
        g.stamp(body, outline: .silhouette)

        // 前爪露在前面
        var paws = Part()
        for x in (lx1 - 1)...(lx1 + 2) { paws.add(x, foot, fur(.paw)) }
        g.stamp(paws, outline: .full)

        drawHead(&g, x0: lx1 - d.headW / 2 - 1, y0: foot + lh - 3, eyes: eyes)
    }

    // MARK: - 睡觉（缩成一团，身体随呼吸起伏）

    private func drawSleep(_ g: inout PixelGrid, breath: Int) {
        let d = dims
        let lw = d.bodyW + 1, lh = d.bodyH - 1 + breath
        let span = 3 + lw + d.headW / 2
        let lx0 = cx - span / 2 + 3
        let lx1 = lx0 + lw - 1

        drawTail(&g, from: (lx0, foot + 1), path: Self.tailGround, sway: 0)

        var body = Part()
        body.roundRect(lx0, foot, lx1, foot + lh - 1, radius: 3) { x, y in
            let lx = x - lx0, ly = y - foot
            if ly == 0 { return fur(.belly) }
            return fur(.back, stripe: lx % 3 == 1)
        }
        g.stamp(body, outline: .silhouette)

        drawHead(&g, x0: lx1 - d.headW / 2 - 1, y0: foot, eyes: .closed)
    }

    // MARK: - 依偎团成一团

    private func drawSnuggle(_ g: inout PixelGrid, breath: Int) {
        let d = dims
        let lw = d.bodyW, lh = d.bodyH + breath
        let lx0 = cx - lw / 2
        let lx1 = lx0 + lw - 1

        drawTail(&g, from: (lx0, foot + 1), path: Self.tailGround, sway: 0, maxLen: 6)
        var body = Part()
        body.roundRect(lx0, foot, lx1, foot + lh - 1, radius: 3) { x, y in
            let lx = x - lx0, ly = y - foot
            if ly == 0 { return fur(.belly) }
            return fur(.back, stripe: lx % 3 == 1)
        }
        g.stamp(body, outline: .silhouette)
        drawHead(&g, x0: lx1 - d.headW / 2 - 2, y0: foot + 1, eyes: .closed)
    }

    // MARK: - 开心小跳

    private func drawHappyBounce(_ g: inout PixelGrid, frame: Int) {
        let d = dims
        let lift = frame == 1 ? 2 : 0
        let span = d.bodyW + d.headW - 3 + 2
        let bx0 = cx - span / 2 + 2
        let bx1 = bx0 + d.bodyW - 1
        let by0 = foot + d.legH + lift
        let by1 = by0 + d.bodyH - 1

        drawTail(&g, from: (bx0, by1 - 1), path: Self.tailUp, sway: frame)
        drawLeg(&g, x: bx0 + 1, bottom: foot + lift, top: by0, far: true)
        drawLeg(&g, x: bx1 - legWidth, bottom: foot + lift, top: by0, far: true)
        var body = Part()
        body.roundRect(bx0, by0, bx1, by1, radius: 2) { x, y in
            let lx = x - bx0, ly = y - by0
            if ly < 2 { return fur(lx >= d.bodyW - 4 ? .chest : .belly) }
            return fur(.back, stripe: lx % 3 == 1)
        }
        g.stamp(body, outline: .silhouette)
        drawLeg(&g, x: bx0 + 2, bottom: foot + lift, top: by0, far: false)
        drawLeg(&g, x: bx1 - legWidth - 1, bottom: foot + lift + (frame == 1 ? 1 : 0), top: by0, far: false)
        drawHead(&g, x0: bx1 - 2, y0: by1 - 2 + (frame == 1 ? 1 : 0), eyes: .closed)
    }

    // MARK: - 被拎起来（正面，四肢下垂）

    private func drawDangle(_ g: inout PixelGrid, swing: Int) {
        let d = dims
        let vw = d.bodyH, vh = d.bodyW - 3
        let vx0 = cx - vw / 2, vx1 = vx0 + vw - 1
        let vy0 = foot + d.legH, vy1 = vy0 + vh - 1

        drawTail(&g, from: (vx0, vy0 + 2), path: Self.tailHang, sway: swing)

        // 后腿晃来晃去
        drawLeg(&g, x: vx0 + swing + (legWidth == 1 ? 1 : 0), bottom: foot, top: vy0 + 1, far: false, paw: false)
        drawLeg(&g, x: vx1 - legWidth + 1 + swing - (legWidth == 1 ? 1 : 0), bottom: foot, top: vy0 + 1, far: false, paw: false)

        var body = Part()
        body.roundRect(vx0, vy0, vx1, vy1, radius: 2) { x, y in
            let center = abs(2 * x - (vx0 + vx1)) <= vw / 2
            return center ? fur(.belly) : fur(.back, stripe: (y - vy0) % 3 == 1)
        }
        g.stamp(body, outline: .silhouette)

        // 前腿垂在身体两侧
        let armTop = vy1 - 2, armBottom = vy1 - 3 - d.legH
        drawLeg(&g, x: vx0 - 1, bottom: armBottom, top: armTop, far: false, outline: .full, paw: false)
        drawLeg(&g, x: vx1 + 2 - legWidth, bottom: armBottom, top: armTop, far: false, outline: .full, paw: false)

        drawHead(&g, x0: cx - d.headW / 2, y0: vy1 - 1, eyes: .open)
    }

    // MARK: - 零件

    /// 尾巴路径：相对尾巴根部的偏移量，一格一格往外长
    private static let tailUp: [(Int, Int)] = [(-1, 0), (-2, 1), (-2, 2), (-3, 3), (-3, 4), (-3, 5), (-2, 6), (-2, 7), (-1, 8)]
    private static let tailBack: [(Int, Int)] = [(-1, 0), (-2, 0), (-3, 1), (-4, 1), (-5, 1), (-6, 2)]
    private static let tailGround: [(Int, Int)] = [(-1, 0), (-2, 0), (-3, 0), (-4, 0), (-5, 1), (-5, 2), (-5, 3), (-4, 4), (-4, 5)]
    private static let tailHang: [(Int, Int)] = [(-1, 0), (-2, -1), (-2, -2), (-3, -3), (-3, -4), (-4, -4), (-5, -4), (-6, -3), (-7, -3)]

    private func drawTail(_ g: inout PixelGrid, from base: (Int, Int), path: [(Int, Int)], sway: Int, maxLen: Int = 99) {
        var p = Part()
        let n = min(dims.tailLen, path.count, maxLen)
        for i in 0..<n {
            var (dx, dy) = path[i]
            if i >= n / 2 { dx += sway }               // 尾巴后半段左右摆
            let region: Region = i >= n - 2 ? .tailTip : .tail
            let ink = fur(region, stripe: i % 2 == 1)
            p.add(base.0 + dx, base.1 + dy, ink)
            if dims.bodyW >= 14 {                       // 成年猫尾巴更蓬松毛茸茸
                p.add(base.0 + dx, base.1 + dy + 1, ink)
                if i == n - 1 { p.add(base.0 + dx - 1, base.1 + dy, ink) }
            }
        }
        g.stamp(p, outline: .silhouette)
    }

    /// 画一条腿。paw = 允许画小脚掌（正面吊着、举起来的腿不画）
    private func drawLeg(_ g: inout PixelGrid, x: Int, bottom: Int, top: Int, far: Bool,
                         outline: OutlineMode = .silhouette, paw: Bool = true) {
        guard top >= bottom else { return }
        var p = Part()
        for y in bottom...top {
            let ly = y - bottom
            for dx in 0..<legWidth {
                let ink = ly == 0 ? fur(.paw, far: far) : fur(.leg, stripe: ly % 2 == 0, far: far)
                p.add(x + dx, y, ink)
            }
        }
        if bigPaws && paw { p.add(x + legWidth, bottom, fur(.paw, far: far)) }     // 脚掌往前多一格
        g.stamp(p, outline: outline)
    }

    /// 头：正脸，两只耳朵，眼睛，粉鼻子，腮红
    private enum Mouth { case closed, open, tongue }

    private func drawHead(_ g: inout PixelGrid, x0: Int, y0: Int, eyes: EyeState, mouth: Mouth = .closed, tilt: Int = 0) {
        let w = dims.headW, h = dims.headH
        let c = x0 + w / 2                 // 脸的中线
        let gap = w / 2 - 2                // 眼睛离中线的距离
        let eyeY = y0 + h / 2 - 1
        let noseY = eyeY - 1
        let isPlushAdult = h >= 9

        var p = Part()
        p.roundRect(x0, y0, x0 + w - 1, y0 + h - 1, radius: 2) { x, y in
            let ly = y - y0, dxc = abs(x - c)
            if y <= noseY && dxc <= 1 { return fur(.muzzle) }
            if dxc == 0 && y > noseY && ly < h - 1 { return fur(.blaze) }
            let forehead = ly >= h - 2
            let stripe = (ly == h - 1 && dxc % 2 == 0 && dxc <= 2) || (ly == h - 2 && dxc == 1)
                || (ly == h / 2 && (x == x0 || x == x0 + w - 1))
            return fur(forehead ? .forehead : .head, stripe: stripe)
        }
        // 成年猫圆润脸颊绒毛（让大猫看起来毛茸茸、更可爱）
        if isPlushAdult {
            p.add(x0 - 1, noseY, fur(.head))
            p.add(x0 - 1, noseY + 1, fur(.head))
            p.add(x0 + w, noseY, fur(.head))
            p.add(x0 + w, noseY + 1, fur(.head))
        }
        // 耳朵：底宽 2~3 格的小三角；歪头时一只耳朵微微立起
        let earBase = w >= 11 ? 3 : 2
        let leftLift = tilt < 0 ? 1 : 0
        let rightLift = tilt > 0 ? 1 : 0
        for r in 0..<earBase {
            for i in 0..<(earBase - r) {
                p.add(x0 + 1 + i, y0 + h + r + leftLift, fur(.ear))
                p.add(x0 + w - 2 - i, y0 + h + r + rightLift, fur(.ear))
            }
        }
        g.stamp(p, outline: .full)

        g[x0 + 2, y0 + h + leftLift] = .innerEar
        g[x0 + w - 3, y0 + h + rightLift] = .innerEar

        switch eyes {
        case .open:
            if isPlushAdult {
                // 成年猫圆亮大眼 + 白色眼神高光
                let leftX = c - gap
                let rightX = c + gap - 1
                for ex in [leftX, rightX] {
                    g[ex, eyeY] = .eye
                    g[ex + 1, eyeY] = .eye
                    g[ex, eyeY + 1] = .white
                    g[ex + 1, eyeY + 1] = .eye
                }
            } else {
                for ex in [c - gap, c + gap] {
                    g[ex, eyeY] = .eye
                    g[ex, eyeY + 1] = .eye
                }
            }
        case .closed:
            for ex in [c - gap - 1, c - gap, c + gap, c + gap + 1] { g[ex, eyeY] = .lid }
        }
        g[c, noseY] = .nose
        switch mouth {
        case .closed: break
        case .tongue:                                   // 吐一点舌头
            g[c, max(y0, noseY - 1)] = .tongue
        case .open:                                     // 张大嘴：鼻子下面一块粉红
            for y in max(y0, noseY - 2)..<max(y0 + 1, noseY) {
                for x in (c - 1)...(c + 1) { g[x, y] = .tongue }
            }
        }
        g[c - gap - 1, noseY] = .blush
        g[c + gap + 1, noseY] = .blush
        if isPlushAdult {
            g[c - gap - 2, noseY] = .blush
            g[c + gap + 2, noseY] = .blush
        }
        if let accessory {
            drawAccessory(&g, accessory, x0: x0, y0: y0, w: w, h: h, c: c, gap: gap, eyeY: eyeY)
        }
        g.anchor = (c, y0)          // 记下嘴的位置（叼玩具用）
    }

    private func drawAccessory(_ g: inout PixelGrid, _ accessory: Accessory,
                               x0: Int, y0: Int, w: Int, h: Int, c: Int, gap: Int, eyeY: Int) {
        switch accessory {
        case .redCollar:
            for x in (c - 2)...(c + 2) { g[x, y0] = .accessoryPrimary }
            g[c, y0] = .accessoryAccent
        case .goldBell:
            for x in (c - 2)...(c + 2) { g[x, y0] = .accessoryPrimary }
            g[c, max(0, y0 - 1)] = .accessoryAccent
        case .bowTie:
            for x in (c - 2)...(c + 2) { g[x, y0] = .accessoryPrimary }
            g[c, y0] = .accessoryAccent
            g[c - 2, max(0, y0 - 1)] = .accessoryPrimary
            g[c + 2, max(0, y0 - 1)] = .accessoryPrimary
        case .bandana:
            for x in (c - 2)...(c + 2) { g[x, y0] = .accessoryPrimary }
            for x in (c - 1)...(c + 1) { g[x, max(0, y0 - 1)] = .accessoryPrimary }
            g[c, max(0, y0 - 1)] = .accessoryAccent
        case .knitScarf:
            for x in (c - 3)...(c + 3) { g[x, y0] = (x - c) % 2 == 0 ? .accessoryPrimary : .accessoryAccent }
            g[c + 2, max(0, y0 - 1)] = .accessoryPrimary
            g[c + 2, max(0, y0 - 2)] = .accessoryAccent
        case .tinyCrown:
            let top = y0 + h
            for x in (c - 2)...(c + 2) { g[x, top] = .accessoryPrimary }
            g[c - 2, top + 1] = .accessoryPrimary
            g[c, top + 1] = .accessoryPrimary
            g[c + 2, top + 1] = .accessoryPrimary
            g[c, top] = .accessoryAccent
        case .leafHat:
            let top = y0 + h
            g[c - 1, top] = .accessoryPrimary
            g[c, top] = .accessoryAccent
            g[c + 1, top] = .accessoryPrimary
            g[c, top + 1] = .accessoryPrimary
            g[c + 1, top + 1] = .accessoryAccent
        case .pixelGlasses:
            for ex in [c - gap, c + gap] {
                g[ex - 1, eyeY + 1] = .accessoryPrimary
                g[ex, eyeY + 1] = .accessoryPrimary
                g[ex + 1, eyeY + 1] = .accessoryPrimary
                g[ex, eyeY] = .accessoryPrimary
                g[ex - 1, eyeY] = .accessoryAccent
            }
            g[c, eyeY + 1] = .accessoryPrimary
        case .santaSuit:
            SantaSuit.drawHat(&g, c: c, top: y0 + h - 1, big: h >= 9)
        case .inkRibbon:
            let top = y0 + h
            for x in (c - 2)...(c + 2) { g[x, top] = .accessoryPrimary }
            g[c, top] = .accessoryAccent
            g[c - 3, top - 1] = .accessoryPrimary
            g[c + 3, top - 1] = .accessoryPrimary
        }
    }

    private func drawBowl(_ g: inout PixelGrid, x0: Int, y0: Int) {
        var p = Part()
        for x in (x0 + 1)...(x0 + 4) { p.add(x, y0, .bowlDark) }
        for x in x0...(x0 + 5) {
            p.add(x, y0 + 1, .bowl)
            p.add(x, y0 + 2, .bowlRim)
        }
        for x in (x0 + 1)...(x0 + 4) { p.add(x, y0 + 3, x % 2 == 0 ? .food : .foodLight) }
        g.stamp(p, outline: .full)
    }
}

// MARK: - 精灵图缓存

/// 一帧画好的图 + 猫实际占据的范围（用来判断鼠标有没有点到猫）
struct Sprite {
    let image: CGImage
    let box: GridBox
    var anchor: CGPoint? = nil      // 锚点（像素格坐标，格子中心）
}

/// 画过的帧都存起来，下次直接用，不用重画（带容量上限的 LRU 缓存）。
final class SpriteBook {
    static let maxCacheEntries = 128
    private var cache: [SpriteKey: Sprite] = [:]
    private var order: [SpriteKey] = []
    private(set) var artist: CatArtist
    private var palette: Palette

    let heart: CGImage
    let zzz: CGImage

    init(artist: CatArtist) {
        self.artist = artist
        palette = Palette(coat: artist.coat, accessory: artist.accessory)
        heart = PixelGrid.fromRows([".#.#.", "#o###", "#####", ".###.", "..#.."],
                                   main: .heart, highlight: .heartLight).makeImage(palette: palette)
        zzz = PixelGrid.fromRows(["####", "..#.", ".#..", "####"],
                                 main: .zzz, highlight: .zzz).makeImage(palette: palette)
    }

    var cacheCount: Int { cache.count }

    /// 换毛色、饰品或长大时调用：清空缓存
    func update(artist: CatArtist) {
        self.artist = artist
        palette = Palette(coat: artist.coat, accessory: artist.accessory)
        cache.removeAll()
        order.removeAll()
    }

    func sprite(_ key: SpriteKey) -> Sprite {
        if let s = cache[key] {
            if order.last != key, let idx = order.firstIndex(of: key) {
                order.remove(at: idx)
                order.append(key)
            }
            return s
        }
        let grid = artist.draw(key)
        let box = grid.boundingBox ?? GridBox(minX: 0, minY: 0, maxX: 0, maxY: 0)
        let anchor = grid.anchor.map { CGPoint(x: Double($0.x) + 0.5, y: Double($0.y) + 0.5) }
        let s = Sprite(image: grid.makeImage(palette: palette), box: box, anchor: anchor)
        cache[key] = s
        order.append(key)
        if order.count > Self.maxCacheEntries {
            let evicted = order.removeFirst()
            cache.removeValue(forKey: evicted)
        }
        return s
    }
}
