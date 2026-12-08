#if canImport(AppKit) && !WINSHIM
import AppKit

/// 调试日志：用 --debug 启动时才打印
@MainActor

/// 开发小工具：导出精灵图、导出 App 图标。不会启动桌面宠物。
enum DevTools {
    /// 把所有姿势、所有成长阶段、几种毛色画成一张大图，方便检查像素画。
    static func exportSpriteSheet(to path: String) {
        let coats: [Coat] = [
            Coat(base: .orange, tabby: true, whiteSpotting: 0.3),
            Coat(base: .black, tabby: false, whiteSpotting: 0.5),
            Coat(base: .gray, tabby: true, whiteSpotting: 0),
            Coat(base: .cream, tabby: false, whiteSpotting: 0.95),
        ]
        var frames: [SpriteKey] = [SpriteKey(pose: .stand)]
        for f in 0..<4 { frames.append(SpriteKey(pose: .walk, frame: f)) }
        frames += [
            SpriteKey(pose: .crouch), SpriteKey(pose: .leap),
            SpriteKey(pose: .sit), SpriteKey(pose: .sit, frame: 1, eyesClosed: true),
            SpriteKey(pose: .lick, frame: 0), SpriteKey(pose: .lick, frame: 1),
            SpriteKey(pose: .loaf), SpriteKey(pose: .sleep, frame: 0), SpriteKey(pose: .sleep, frame: 1),
            SpriteKey(pose: .eat, frame: 0), SpriteKey(pose: .eat, frame: 1),
            SpriteKey(pose: .dangle, frame: 0), SpriteKey(pose: .dangle, frame: 1),
            SpriteKey(pose: .swat, frame: 0), SpriteKey(pose: .swat, frame: 1), SpriteKey(pose: .sniff),
            SpriteKey(pose: .scratch, frame: 0), SpriteKey(pose: .scratch, frame: 1),
            SpriteKey(pose: .roll, frame: 0), SpriteKey(pose: .roll, frame: 1),
            SpriteKey(pose: .stretch, frame: 0), SpriteKey(pose: .stretch, frame: 1),
            SpriteKey(pose: .yawn, frame: 0), SpriteKey(pose: .yawn, frame: 1),
            SpriteKey(pose: .earScratch, frame: 0), SpriteKey(pose: .earScratch, frame: 1),
            SpriteKey(pose: .beg, frame: 0), SpriteKey(pose: .beg, frame: 1),
            SpriteKey(pose: .treat, frame: 0), SpriteKey(pose: .treat, frame: 1),
        ]

        let scale = 4
        let cellW = CatCanvas.width * scale, cellH = CatCanvas.height * scale
        var combos: [(LifeStage, Coat)] = []
        for stage in LifeStage.allCases { for coat in coats { combos.append((stage, coat)) } }

        let ctx = makeContext(width: cellW * frames.count, height: cellH * combos.count)
        ctx.interpolationQuality = .none
        for (r, combo) in combos.enumerated() {
            let artist = CatArtist(coat: combo.1, dims: combo.0.dims)
            let palette = Palette(coat: combo.1)
            for (c, key) in frames.enumerated() {
                let rect = CGRect(x: c * cellW, y: (combos.count - 1 - r) * cellH, width: cellW, height: cellH)
                let shade: CGFloat = (r + c) % 2 == 0 ? 0.86 : 0.93
                ctx.setFillColor(CGColor(gray: shade, alpha: 1))
                ctx.fill(rect)
                ctx.draw(artist.draw(key).makeImage(palette: palette), in: rect)
            }
        }
        writePNG(ctx.makeImage()!, to: URL(fileURLWithPath: path))
        print("精灵图已导出到 \(path)")
    }

    /// 腿的粗细对比图：三种画法 × 三个成长阶段 × 几个姿势
    static func exportLegComparison(to path: String) {
        let variants: [(String, Int?, Bool?)] = [("以前：都是 2 格宽", 2, false), ("现在：按成长阶段", nil, nil)]
        let keys = [SpriteKey(pose: .stand), SpriteKey(pose: .walk, frame: 1), SpriteKey(pose: .walk, frame: 3),
                    SpriteKey(pose: .sit), SpriteKey(pose: .swat, frame: 1), SpriteKey(pose: .dangle)]
        let coat = Coat(base: .orange, tabby: true, whiteSpotting: 0.3)
        let scale = 4, label = 230
        let cellW = CatCanvas.width * scale, cellH = (CatCanvas.height - 10) * scale
        let rows = variants.count * LifeStage.allCases.count
        let w = label + keys.count * cellW, h = rows * cellH
        let ctx = makeContext(width: w, height: h)
        ctx.setFillColor(CGColor(gray: 0.95, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        for (v, variant) in variants.enumerated() {
            for (si, stage) in LifeStage.allCases.enumerated() {
                let r = v * LifeStage.allCases.count + si
                let y = h - (r + 1) * cellH
                if v % 2 == 1 {
                    ctx.setFillColor(CGColor(gray: 0.88, alpha: 1))
                    ctx.fill(CGRect(x: 0, y: y, width: w, height: cellH))
                }
                let text = si == 0 ? "\(variant.0)\n\(stage.displayName)" : stage.displayName
                (text as NSString).draw(at: CGPoint(x: 14, y: y + cellH / 2 - 18),
                                        withAttributes: [.font: NSFont.boldSystemFont(ofSize: 22), .foregroundColor: NSColor.black])
                let artist = CatArtist(coat: coat, dims: stage.dims, legWidth: variant.1, bigPaws: variant.2)
                let palette = Palette(coat: coat)
                ctx.interpolationQuality = .none
                for (c, key) in keys.enumerated() {
                    let img = artist.draw(key).makeImage(palette: palette)
                    ctx.draw(img, in: CGRect(x: label + c * cellW, y: y, width: img.width * scale, height: img.height * scale))
                }
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        writePNG(ctx.makeImage()!, to: URL(fileURLWithPath: path))
        print("腿的对比图已导出到 \(path)")
    }

    /// 用假数据把信息面板画成一张 2 倍图，检查样子用
    static func exportPanelPreview(to path: String) {
        let view = InfoPanelView(frame: NSRect(origin: .zero, size: InfoPanelView.size))
        view.info = MenuInfo(title: "", coatLine: "", companionLine: "",
                             growthLine: L10n.tr("2h 46m left to become a kitten", "再陪 2 小时 46 分钟长成小猫", "再陪 2 小時 46 分鐘長成小貓"),
                             fedLine: L10n.tr("Last fed: 3m ago", "上次喂食：3 分钟前", "上次餵食：3 分鐘前"),
                             isHidden: false,
                             name: L10n.tr("Mochi", "奶茶", "奶茶"),
                             stageName: L10n.tr("Tiny Kitten", "奶猫", "奶貓"),
                             coatSummary: L10n.tr("Cream · Heavy white", "奶油色 · 大面积白斑", "奶油色 · 大面積白斑"),
                             companionText: L10n.tr("7h 14m", "7 小时 14 分钟", "7 小時 14 分鐘"),
                             growthProgress: 0.72, feedCount: 5, cabinetOpen: false,
                             fullness: 0.62, energy: 0.85, mood: 0.7, bondLevel: 2,
                             bondLine: L10n.tr("Next: \(Needs.unlocks[2])", "下一级：\(Needs.unlocks[2])", "下一級：\(Needs.unlocks[2])"),
                             sexSymbol: "♀", canAdopt: true, canRename: true, hydration: 0.4, foodLevel: 0.75, waterLevel: 0.5, sizePercent: 100,
                             fish: 23, nextToyPrice: 20,
                             traitLine: L10n.tr("Traits: Foodie, Clingy · Fav: ???", "性格：贪吃、粘人 · 最爱：？？？", "性格：貪吃、黏人 · 最愛：？？？"))
        let coat = Coat(base: .cream, tabby: false, whiteSpotting: 0.7)
        let grid = CatArtist(coat: coat, dims: LifeStage.kitten.dims).draw(SpriteKey(pose: .sit))
        view.portrait = grid.makeCroppedImage(palette: Palette(coat: coat))?.image
        let s = InfoPanelView.size
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(s.width) * 2, pixelsHigh: Int(s.height) * 2,
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = s
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        print("面板预览已导出到 \(path)")
    }

    /// 新手教程的每一步，从上到下排成一张图
    @MainActor static func exportTutorialPreview(to path: String) {
        let steps = TutorialStep.all(catName: "奶茶")
        let s = TutorialView.size
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(s.width) * 2 * 2, pixelsHigh: Int(s.height) * 2 * ((steps.count + 1) / 2),
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = NSSize(width: s.width * 2, height: s.height * CGFloat((steps.count + 1) / 2))
        let host = NSView(frame: NSRect(origin: .zero, size: rep.size))
        for (i, step) in steps.enumerated() {
            let view = TutorialView(frame: NSRect(x: CGFloat(i % 2) * s.width, y: rep.size.height - CGFloat(i / 2 + 1) * s.height,
                                                  width: s.width, height: s.height))
            view.step = step
            view.index = i
            view.count = steps.count
            view.arrowX = 60 + CGFloat(i) * 36
            view.arrowBelowCard = i != 3
            host.addSubview(view)
        }
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        print("教程预览已导出到 \(path)")
    }

    /// 喂食碗和饮水机在不同剩余量时的样子
    @MainActor static func exportStations(to path: String) {
        let palette = ToyArtBook().palette
        let scale = 6
        let ctx = makeContext(width: 16 * scale * 16, height: 22 * scale)
        ctx.interpolationQuality = .none
        ctx.setFillColor(CGColor(gray: 0.9, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: 16 * scale * 16, height: 22 * scale))
        // 猫条架子（满的、剩一根）、躺着 / 竖着的猫条、嘴边越吃越短的三截
        let treatGrids = [TreatArt.shelf(count: 3), TreatArt.shelf(count: 1), TreatArt.stick(lying: true), TreatArt.stick(lying: false),
                          TreatArt.mouthStick(step: 0, facingLeft: false), TreatArt.mouthStick(step: 1, facingLeft: false),
                          TreatArt.mouthStick(step: 2, facingLeft: true)]
        var tx = 16 * scale * 9
        for grid in treatGrids {
            let img = grid.makeImage(palette: palette)
            ctx.draw(img, in: CGRect(x: tx, y: 0, width: img.width * scale, height: img.height * scale))
            tx += (img.width + 1) * scale
        }
        let shots: [(Station.Kind, Int)] = [(.food, 0), (.food, 1), (.food, 2), (.food, 3), (.water, 0), (.water, 3), (.water, 6), (.water, 9), (.water, 11)]
        for (i, shot) in shots.enumerated() {
            let img = Station.draw(shot.0, step: shot.1).makeImage(palette: palette)
            ctx.draw(img, in: CGRect(x: i * 16 * scale, y: 0, width: img.width * scale, height: img.height * scale))
        }
        writePNG(ctx.makeImage()!, to: URL(fileURLWithPath: path))
    }

    /// 把所有玩具、柜子、置物架、小特效画成一张图
    static func exportToySheet(to path: String) {
        let book = ToyArtBook()
        var keys: [ToyKey] = []
        for kind in ToyKind.allCases {
            keys.append(ToyKey(kind: kind))
            switch kind {
            case .yarn: keys += [ToyKey(kind: kind, frame: 1), ToyKey(kind: kind, frame: 2)]
            case .bell, .mouse, .fish, .scratcher: keys.append(ToyKey(kind: kind, frame: 1))
            case .wand: keys += [ToyKey(kind: kind, frame: 0, variant: .held), ToyKey(kind: kind, frame: 2, variant: .held)]
            case .laser: keys.append(ToyKey(kind: kind, variant: .on))
            case .box: keys += [ToyKey(kind: kind, variant: .boxBack), ToyKey(kind: kind, variant: .boxFront)]
            case .bubbles: keys.append(ToyKey(kind: kind, frame: 1, variant: .on))
            default: break
            }
        }
        let scale = 4
        let cell = 36 * scale
        let tall = 72 * scale
        let ctx = makeContext(width: cell * 8, height: tall * 3 + cell)
        ctx.interpolationQuality = .none
        ctx.setFillColor(CGColor(gray: 0.9, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: cell * 8, height: tall * 3 + cell))
        for (i, key) in keys.enumerated() {
            let img = book.sprite(key).image
            let x = (i % 8) * cell, y = tall * 3 + cell - (i / 8 + 1) * tall
            ctx.draw(img, in: CGRect(x: x, y: y, width: img.width * scale, height: img.height * scale))
        }
        // 最下面一行：柜子（关 / 开）、置物架、小特效
        let closed = book.cabinet(open: false, stored: 8), opened = book.cabinet(open: true, stored: 8)
        ctx.draw(closed, in: CGRect(x: 0, y: 0, width: closed.width * scale, height: closed.height * scale))
        ctx.draw(opened, in: CGRect(x: cell, y: 0, width: opened.width * scale, height: opened.height * scale))
        ctx.draw(book.shelf, in: CGRect(x: cell * 2, y: 0, width: book.shelf.width * 2, height: book.shelf.height * 2))
        let kinds: [Particle.Kind] = [.heart, .zzz, .note, .leaf, .sparkle, .bubble, .bigBubble, .pop, .laserDot]
        for (i, k) in kinds.enumerated() {
            let img = book.particle(k)
            ctx.draw(img, in: CGRect(x: cell * 4 + i * 40, y: 20, width: img.width * scale, height: img.height * scale))
        }
        writePNG(ctx.makeImage()!, to: URL(fileURLWithPath: path))
        print("玩具图已导出到 \(path)")
    }

    /// 生成 macOS 图标需要的 10 张 PNG（之后用 iconutil 打包成 .icns）
    static func exportIconset(to dir: String) {
        let folder = URL(fileURLWithPath: dir, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let coat = Coat(base: .orange, tabby: true, whiteSpotting: 0.3)
        let grid = CatArtist(coat: coat, dims: LifeStage.adult.dims).draw(SpriteKey(pose: .sit))
        let box = grid.boundingBox!
        let full = grid.makeImage(palette: Palette(coat: coat))
        // CGImage 裁剪用的是"左上角原点"坐标
        let crop = CGRect(x: box.minX, y: CatCanvas.height - 1 - box.maxY, width: box.width, height: box.height)
        let cat = full.cropping(to: crop)!

        let specs: [(String, Int)] = [
            ("icon_16x16", 16), ("icon_16x16@2x", 32), ("icon_32x32", 32), ("icon_32x32@2x", 64),
            ("icon_128x128", 128), ("icon_128x128@2x", 256), ("icon_256x256", 256),
            ("icon_256x256@2x", 512), ("icon_512x512", 512), ("icon_512x512@2x", 1024),
        ]
        for (name, size) in specs {
            let s = CGFloat(size)
            let ctx = makeContext(width: size, height: size)
            // 圆角方形底板 + 渐变
            let inset = s * 0.1
            let plate = CGRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
            ctx.saveGState()
            ctx.addPath(CGPath(roundedRect: plate, cornerWidth: plate.width * 0.225,
                               cornerHeight: plate.width * 0.225, transform: nil))
            ctx.clip()
            let colors = [CGColor(red: 0.80, green: 0.91, blue: 0.97, alpha: 1),
                          CGColor(red: 0.56, green: 0.78, blue: 0.91, alpha: 1)] as CFArray
            let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors, locations: [0, 1])!
            ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: plate.maxY), end: CGPoint(x: 0, y: plate.minY), options: [])
            // 猫窝（一个扁扁的椭圆）
            ctx.setFillColor(CGColor(red: 0.66, green: 0.43, blue: 0.27, alpha: 1))
            ctx.fillEllipse(in: CGRect(x: plate.minX + plate.width * 0.12, y: plate.minY + plate.height * 0.1,
                                       width: plate.width * 0.76, height: plate.height * 0.22))
            ctx.setFillColor(CGColor(red: 0.84, green: 0.62, blue: 0.42, alpha: 1))
            ctx.fillEllipse(in: CGRect(x: plate.minX + plate.width * 0.17, y: plate.minY + plate.height * 0.15,
                                       width: plate.width * 0.66, height: plate.height * 0.13))
            // 猫：尽量用整数倍放大，像素才清楚
            let fit = plate.width * 0.62 / CGFloat(max(box.width, box.height))
            let k = fit >= 1 ? floor(fit) : fit
            let w = CGFloat(box.width) * k, h = CGFloat(box.height) * k
            ctx.interpolationQuality = .none
            ctx.draw(cat, in: CGRect(x: (s - w) / 2, y: plate.minY + plate.height * 0.2, width: w, height: h))
            ctx.restoreGState()
            writePNG(ctx.makeImage()!, to: folder.appendingPathComponent("\(name).png"))
        }
        print("图标素材已导出到 \(dir)")
    }

    /// 猫爬架搭到第 1~7 块的样子，加上喂食器 1~5 级、水箱 0~3 级
    @MainActor static func exportTreeSheet(to path: String) {
        let palette = ToyArtBook().palette
        let scale = 4
        let (tw, th) = CatTree.canvas
        var grids: [PixelGrid] = []
        for n in 1...CatTree.maxPieces {
            var g = CatTree.draw(pieces: n, eyes: n == 2 ? 1 : (n == 3 ? 2 : 0), sway: n == 3 ? 1 : 0)
            if n >= 4 {                                 // 毛球：第 4 张不动，后面的荡起来
                let b = CatTree.ballGrid(angle: n == 4 ? 0 : 0.5)
                for y in 0..<b.height {
                    for x in 0..<b.width where b[x, y] != .clear {
                        g[CatTree.ballAnchor.x - CatTree.ballBox / 2 + x, CatTree.ballAnchor.y - CatTree.ballBox + 1 + y] = b[x, y]
                    }
                }
            }
            grids.append(g)
        }
        for lv in 1...5 { grids.append(Station.draw(.food, step: lv % 4, upgrade: lv, stockStep: lv * 3)) }
        for lv in 0...3 { grids.append(Station.draw(.water, step: Station.tankRows(lv) / 2, upgrade: lv)) }
        let width = grids.reduce(0) { $0 + $1.width + 2 } * scale
        let ctx = makeContext(width: width, height: th * scale)
        ctx.interpolationQuality = .none
        ctx.setFillColor(CGColor(gray: 0.92, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: th * scale))
        var x = 0
        for g in grids {
            let img = g.makeImage(palette: palette)
            ctx.draw(img, in: CGRect(x: x, y: 0, width: img.width * scale, height: img.height * scale))
            x += (g.width + 2) * scale
        }
        _ = tw
        writePNG(ctx.makeImage()!, to: URL(fileURLWithPath: path))
    }

    /// 商店面板的样子（假数据）
    @MainActor static func exportShopPreview(to path: String) {
        let book = ToyArtBook()
        func icon(_ g: PixelGrid) -> CGImage? { g.makeCroppedImage(palette: book.palette)?.image }
        let items = [
            ShopItem(id: .feeder, icon: icon(Station.draw(.food, step: 3, upgrade: 2, stockStep: 6)),
                     name: L10n.tr("Auto Feeder", "自动喂食器", "自動餵食器"),
                     detail: L10n.tr("Lv 2 → 3: stores 12 bowls\nNow 5 left", "Lv 2 → 3：能存 12 碗\n现在还剩 5 碗", "Lv 2 → 3：能存 12 碗\n現在還剩 5 碗"),
                     levelText: "Lv 2/5", price: 180, buttonTitle: L10n.tr("Upgrade", "升级", "升級"), available: true),
            ShopItem(id: .tank, icon: icon(Station.draw(.water, step: 9, upgrade: 1)),
                     name: L10n.tr("Big Water Tank", "大水箱", "大水箱"),
                     detail: L10n.tr("Bigger water tank\n12 drinks per fill", "饮水机的水箱变大\n一箱能喝 12 次", "飲水機的水箱變大\n一箱能喝 12 次"),
                     levelText: nil, price: 70, buttonTitle: L10n.tr("Buy", "买", "買"), available: true),
            ShopItem(id: .tree, icon: icon(CatTree.draw(pieces: 2)),
                     name: L10n.tr("Cat Tree", "猫爬架", "貓爬架"),
                     detail: L10n.tr("Next piece: hammock deck\nBuilt one piece at a time", "下一块：吊床平台\n一块一块往上搭", "下一塊：吊床平台\n一塊一塊往上搭"),
                     levelText: "2/7", price: 120, buttonTitle: L10n.tr("Add a piece", "加一块", "加一塊"), available: true),
            ShopItem(id: .treat, icon: icon(TreatArt.stick(lying: false)),
                     name: L10n.tr("Cat Treat", "猫条", "貓條"),
                     detail: L10n.tr("Puts one on the shelf\nShelf: 3/3", "补一根到架子上\n架子上：3/3", "補一根到架子上\n架子上：3/3"),
                     levelText: nil, price: 30, buttonTitle: L10n.tr("Shelf is full", "架子是满的", "架子是滿的"), available: false),
            ShopItem(id: .catnip, icon: book.cropped(ToyKey(kind: .catnip)).image,
                     name: L10n.tr("Catnip", "猫薄荷", "貓薄荷"),
                     detail: L10n.tr("Sprinkle some and every cat\ngoes wild for a while", "撒一点，所有猫\n会疯一阵子", "撒一點，所有貓\n會瘋一陣子"),
                     levelText: nil, price: 25, buttonTitle: L10n.tr("Sprinkle", "撒", "撒"), available: true),
            ShopItem(id: .toy, icon: book.cropped(ToyKey(kind: .laser)).image,
                     name: L10n.tr("New Toy", "新玩具", "新玩具"),
                     detail: L10n.tr("Unlock: Laser pointer\nIt goes in the toy cabinet", "解锁：激光笔\n放进玩具柜里", "解鎖：激光筆\n放進玩具櫃裡"),
                     levelText: "7/10", price: 60, buttonTitle: L10n.tr("Unlock", "解锁", "解鎖"), available: true),
            ShopItem(id: .dog, icon: DogArtBook(look: DogLook(breed: .shiba, color: 0), base: book.palette).portrait(),
                     name: L10n.tr("Adopt a Puppy", "领养小狗", "領養小狗"),
                     detail: L10n.tr("This one: Shiba Inu · Red\nTake it for walks!", "这一只：柴犬 · 赤色\n记得带它出去散步", "這一隻：柴犬 · 赤色\n記得帶牠出去散步"),
                     levelText: "1/4", price: 200, buttonTitle: L10n.tr("Adopt", "领养", "領養"), available: true),
        ]
        ShopPanelView.exportPreview(info: ShopInfo(fish: 150, items: items), to: path)
    }

    /// 每个品种、每种毛色一行，横着排出主要姿势（最后一格朝左）
    static func exportDogSheet(to path: String) {
        let base = ToyArtBook().palette
        let scale = ProcessInfo.processInfo.environment["DOG_SCALE"].flatMap(Int.init) ?? 4
        let cw = DogArtist.width * scale, ch = DogArtist.height * scale
        let keys: [DogKey] = [DogKey(pose: .stand), DogKey(pose: .walk, frame: 1), DogKey(pose: .run, frame: 3), DogKey(pose: .sit),
                              DogKey(pose: .lie), DogKey(pose: .sleep), DogKey(pose: .sniff), DogKey(pose: .bark, frame: 1),
                              DogKey(pose: .leash), DogKey(pose: .carry), DogKey(pose: .stand, facingLeft: true)]
        var looks: [DogLook] = []
        for breed in DogBreed.allCases {
            for c in 0..<breed.colors.count { looks.append(DogLook(breed: breed, color: c)) }
        }
        let w = cw * keys.count, h = ch * looks.count
        let ctx = makeContext(width: w, height: h)
        ctx.interpolationQuality = .none
        ctx.setFillColor(CGColor(red: 0.62, green: 0.83, blue: 0.96, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        for (r, look) in looks.enumerated() {
            let book = DogArtBook(look: look, base: base)
            for (i, key) in keys.enumerated() {
                ctx.draw(book.sprite(key).image, in: CGRect(x: i * cw, y: h - (r + 1) * ch, width: cw, height: ch))
            }
        }
        writePNG(ctx.makeImage()!, to: URL(fileURLWithPath: path))
        print("小狗图已导出到 \(path)")
    }

    private static func makeContext(width: Int, height: Int) -> CGContext {
        CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    }

    private static func writePNG(_ image: CGImage, to url: URL) {
        let rep = NSBitmapImageRep(cgImage: image)
        guard let data = rep.representation(using: .png, properties: [:]) else { return }
        try? data.write(to: url)
    }
}
#endif
