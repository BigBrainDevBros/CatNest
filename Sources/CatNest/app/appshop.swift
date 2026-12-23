#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif
#if canImport(QuartzCore)
import QuartzCore
#endif

/// 小鱼干商店：卖什么、多少钱、买了之后发生什么。面板的样子在 ShopPanel.swift。
///
/// - 自动喂食器：碗空了自己补粮。可以升 5 级，越升粮仓越大
/// - 大水箱：饮水机一箱水能喝更多次。可以升 3 级
/// - 猫爬架：一块一块地搭，一共 7 块，越往上越贵
/// - 猫条：补一根到架子上
/// - 猫薄荷：撒一点，所有猫疯一阵（打滚、转圈、蹦、打呼噜、疯跑）
/// - 新玩具：解锁柜子里下一个还没解锁的玩具
/// - 领养小狗：每只的品种和毛色是随机的（规则在 AppDog.swift）
/// - 改名卡：改过名的猫还能再改一次（规则在 AppRenameCard.swift）
/// - 游乐屋、小家升级（规则在 AppHomes.swift），全屏小屋的装饰（规则在 AppDecor.swift）
/// - 狗窝：困了的狗钻进去睡觉，可以升到 3 级（规则在 AppDogHouse.swift）
extension AppDelegate {

    static let feederPrices = [80, 120, 180, 260, 360]     // 买喂食器、升到 2/3/4/5 级
    static let tankPrices = [70, 120, 180]                 // 水箱升到 1/2/3 级
    static let catnipPrice = 25
    static let catnipCooldown: TimeInterval = 180          // 猫薄荷的劲儿过了才能再撒

    func openShop(near anchor: CGRect?) {
        infoPanel.close()
        shop.show(near: anchor)
    }

    // MARK: - 商店里显示什么

    func shopInfo() -> ShopInfo {
        ShopInfo(fish: save.fish ?? 0, items: ShopItem.ID.allCases.map(shopItem))
    }

    private func shopItem(_ id: ShopItem.ID) -> ShopItem {
        let palette = room.art.palette
        func cachedIcon(_ key: String, _ make: () -> PixelGrid) -> CGImage? {
            if let hit = shopIconCache[key] { return hit }
            let img = make().makeCroppedImage(palette: palette)?.image
            if let img { shopIconCache[key] = img }
            return img
        }
        if let kind = id.home {
            let lv = max(1, homeLevel(kind))
            return homeShopItem(kind, id: id, icon: cachedIcon("home-\(kind.rawValue)-\(lv)") { PetHomeArt.draw(kind, level: lv) })
        }
        if let d = id.decor { return decorShopItem(d, id: id, icon: cachedIcon("decor-\(d.rawValue)") { d.draw() }) }
        switch id {
        case .feeder:
            let lv = room.bowl.upgrade, maxLv = Station.maxUpgrade(.food)
            let cap = Station.feederCapacity
            let detail: String
            if lv == 0 {
                detail = L10n.tr("Refills the bowl by itself\nStores \(cap[1]) bowls", "碗空了会自己补粮\n粮仓能存 \(cap[1]) 碗", "碗空了會自己補糧\n糧倉能存 \(cap[1]) 碗")
            } else if lv < maxLv {
                detail = L10n.tr("Lv \(lv) → \(lv + 1): stores \(cap[lv + 1]) bowls\nNow \(Int(room.bowl.stock.rounded())) left",
                                 "Lv \(lv) → \(lv + 1)：能存 \(cap[lv + 1]) 碗\n现在还剩 \(Int(room.bowl.stock.rounded())) 碗",
                                 "Lv \(lv) → \(lv + 1)：能存 \(cap[lv + 1]) 碗\n現在還剩 \(Int(room.bowl.stock.rounded())) 碗")
            } else {
                detail = L10n.tr("Stores \(cap[lv]) bowls. Click the bowl\nto top it up.", "能存 \(cap[lv]) 碗。点一下碗\n就把粮仓也装满", "能存 \(cap[lv]) 碗。點一下碗\n就把糧倉也裝滿")
            }
            return ShopItem(id: id, icon: cachedIcon("feeder-\(max(1, lv))") { Station.draw(.food, step: 3, upgrade: max(1, lv), stockStep: 6) },
                            name: L10n.tr("Auto Feeder", "自动喂食器", "自動餵食器"), detail: detail,
                            levelText: lv > 0 ? "Lv \(lv)/\(maxLv)" : nil,
                            price: lv < maxLv ? Self.feederPrices[lv] : nil,
                            buttonTitle: lv == 0 ? L10n.tr("Buy", "买", "買") : (lv < maxLv ? L10n.tr("Upgrade", "升级", "升級") : L10n.tr("Max level", "已满级", "已滿級")),
                            available: lv < maxLv)
        case .tank:
            let lv = room.fountain.upgrade, maxLv = Station.maxUpgrade(.water)
            let detail = lv < maxLv
                ? L10n.tr("Bigger water tank\n\(6 * (lv + 2)) drinks per fill", "饮水机的水箱变大\n一箱能喝 \(6 * (lv + 2)) 次", "飲水機的水箱變大\n一箱能喝 \(6 * (lv + 2)) 次")
                : L10n.tr("\(6 * (lv + 1)) drinks per fill", "一箱能喝 \(6 * (lv + 1)) 次", "一箱能喝 \(6 * (lv + 1)) 次")
            let shown = min(maxLv, max(1, lv))
            return ShopItem(id: id, icon: cachedIcon("tank-\(shown)") { Station.draw(.water, step: Station.tankRows(shown) - 3, upgrade: shown) },
                            name: L10n.tr("Big Water Tank", "大水箱", "大水箱"), detail: detail,
                            levelText: lv > 0 ? "Lv \(lv)/\(maxLv)" : nil,
                            price: lv < maxLv ? Self.tankPrices[lv] : nil,
                            buttonTitle: lv < maxLv ? (lv == 0 ? L10n.tr("Buy", "买", "買") : L10n.tr("Upgrade", "升级", "升級")) : L10n.tr("Max level", "已满级", "已滿級"),
                            available: lv < maxLv)
        case .tree:
            let n = room.tree.pieces
            let detail = n < CatTree.maxPieces
                ? L10n.tr("Next piece: \(CatTree.pieceName(n))\nBuilt one piece at a time", "下一块：\(CatTree.pieceName(n))\n一块一块往上搭", "下一塊：\(CatTree.pieceName(n))\n一塊一塊往上搭")
                : L10n.tr("All built! Drag it to move it.\nRight-click it to take it down.", "全搭好啦！按住能拖着挪\n右键它可以拆掉", "全搭好啦！按住能拖著挪\n右鍵它可以拆掉")
            return ShopItem(id: id, icon: cachedIcon("tree") { CatTree.draw(pieces: 2) },
                            name: L10n.tr("Cat Tree", "猫爬架", "貓爬架"), detail: detail,
                            levelText: "\(n)/\(CatTree.maxPieces)",
                            price: room.tree.nextPrice,
                            buttonTitle: n == 0 ? L10n.tr("Start building", "开始搭", "開始搭") : (n < CatTree.maxPieces ? L10n.tr("Add a piece", "加一块", "加一塊") : L10n.tr("Complete", "已搭满", "已搭滿")),
                            available: n < CatTree.maxPieces)
        case .treat:
            let missing = room.treats.missing
            let left = TreatShelf.perDay - missing
            return ShopItem(id: id, icon: cachedIcon("treat") { TreatArt.stick(lying: false) },
                            name: L10n.tr("Cat Treat", "猫条", "貓條"),
                            detail: L10n.tr("Puts one on the shelf\nShelf: \(left)/\(TreatShelf.perDay)", "补一根到架子上\n架子上：\(left)/\(TreatShelf.perDay)", "補一根到架子上\n架子上：\(left)/\(TreatShelf.perDay)"),
                            levelText: nil, price: TreatShelf.price,
                            buttonTitle: missing > 0 ? L10n.tr("Buy", "买", "買") : L10n.tr("Shelf is full", "架子是满的", "架子是滿的"),
                            available: missing > 0)
        case .catnip:
            let wait = catnipUntil.timeIntervalSinceNow
            return ShopItem(id: id, icon: room.art.cropped(ToyKey(kind: .catnip)).image,
                            name: L10n.tr("Catnip", "猫薄荷", "貓薄荷"),
                            detail: L10n.tr("Sprinkle some and every cat\ngoes wild for a while", "撒一点，所有猫\n会疯一阵子", "撒一點，所有貓\n會瘋一陣子"),
                            levelText: nil, price: Self.catnipPrice,
                            buttonTitle: wait > 0 ? L10n.tr("Wait \(Int(wait.rounded(.up)))s", "等 \(Int(wait.rounded(.up))) 秒", "等 \(Int(wait.rounded(.up))) 秒") : L10n.tr("Sprinkle", "撒", "撒"),
                            available: wait <= 0 && !cats.isEmpty)
        case .dog:
            return dogShopItem()
        case .dogHouse:
            return dogHouseShopItem()
        case .snake:
            return snakeShopItem()                          // 领养小蛇（见 AppSnake.swift）
        case .bird:
            return critterShopItem(.bird)                   // 小鸟和仓鼠（见 AppCritter.swift）
        case .hamster:
            return critterShopItem(.hamster)
        case .tiger:
            return tigerShopItem()                          // 领养小老虎（见 AppTiger.swift）
        case .renameCard:
            return renameCardShopItem(icon: cachedIcon("renameCard") { RenameCard.draw() })
        case .aquarium, .aquaGoldfish, .aquaClownfish, .aquaJellyfish, .aquaAxolotl, .aquaTurtle, .aquaOrca:
            return aquariumShopItem(id)                     // 鱼缸和水生动物（见 AppAquarium.swift）
        case .playhouse, .catHouse, .terrarium, .birdPerch, .hamsterCage, .dogBed, .tigerDen,
             .fireplace, .bookshelf, .gallery, .christmasTree, .stringLights:
            return ShopItem(id: id, name: "", detail: "", buttonTitle: "", available: false, hidden: true)     // 上面已经处理过了，走不到这里
        case .branch:
            return branchShopItem(icon: cachedIcon("branch") { PetHomeArt.draw(.branch1) })      // 见 AppHomes.swift
        case .toy:
            let next = room.toys.filter(\.locked).min { ($0.slot ?? 99) < ($1.slot ?? 99) }
            let iconKind = next?.kind ?? .yarn
            return ShopItem(id: id, icon: room.art.cropped(ToyKey(kind: iconKind)).image,
                            name: L10n.tr("New Toy", "新玩具", "新玩具"),
                            detail: next.map { L10n.tr("Unlock: \($0.kind.displayName)\nIt goes in the toy cabinet", "解锁：\($0.kind.displayName)\n放进玩具柜里", "解鎖：\($0.kind.displayName)\n放進玩具櫃裡") }
                                ?? L10n.tr("Every toy is unlocked", "玩具全都解锁了", "玩具全都解鎖了"),
                            levelText: "\(room.unlockedKinds.count)/\(room.toys.count)",
                            price: room.nextToyPrice,
                            buttonTitle: next == nil ? L10n.tr("All unlocked", "全解锁了", "全解鎖了") : L10n.tr("Unlock", "解锁", "解鎖"),
                            available: next != nil)
        }
    }

    /// --debug-shop：每样东西买一遍，再把碗清空，看喂食器会不会自己补
    func runShopDemo() {
        addFish(2000)
        openShop(near: nil)
        for id in ShopItem.ID.allCases {
            let before = save.fish ?? 0
            buy(id)
            Log.debug("[商店演示] \(id.rawValue)：花了 \(before - (save.fish ?? 0)) 条")
        }
        buy(.feeder)
        buy(.tree)
        Log.debug("[商店演示] 喂食器 \(room.bowl.upgrade) 级、粮仓 \(room.bowl.stock) 碗；水箱 \(room.fountain.upgrade) 级；爬架 \(room.tree.pieces) 块；架子上猫条缺 \(room.treats.missing) 根")
        room.bowl.level = 0.1
        room.bowl.consume()
        Log.debug("[商店演示] 把碗吃空了，等喂食器补粮")
    }

    // MARK: - 拆掉猫爬架

    /// 右键猫爬架 → 确认后整个拆掉。花掉的小鱼干不退；以后可以在商店里从第一块重新搭。
    func removeCatTree() {
        guard room.tree.exists, !options.debugTree else { return }
        let n = room.tree.pieces
        guard confirm(
            title: L10n.tr("Remove the cat tree?", "要拆掉猫爬架吗？", "要拆掉貓爬架嗎？"),
            message: L10n.tr(
                "All \(n) pieces will be taken down. The fish treats you spent on it are not refunded.\nYou can build a new one in the shop any time.",
                "\(n) 块会全部拆掉，买爬架花的小鱼干不会退。\n以后想要可以在商店里重新搭。",
                "\(n) 塊會全部拆掉，買爬架花的小魚乾不會退。\n以後想要可以在商店裡重新搭。"),
            ok: L10n.tr("Remove", "拆掉", "拆掉"),
            cancel: L10n.tr("Keep It", "留着", "留著"), safeDefault: true) else { return }
        guard room.tree.exists else { return }               // 确认框开着时情况可能变了
        // 正往爬架上去的猫：别去了。已经在爬架上 / 猫窝里的猫，脚下没东西会自己掉下来
        for c in cats where c.treeGoal != nil || c.pendingTreeWalk { c.dropPlans() }
        room.tree.setPieces(0)
        room.tree.offset = nil                               // 以后重新搭时放回默认位置
        writeDiary(L10n.tr("Took down the cat tree", "把猫爬架拆掉了", "把貓爬架拆掉了"))
        Log.debug("拆掉了猫爬架（原来 \(n) 块）")
        persist()
    }

    // MARK: - 买

    func buy(_ id: ShopItem.ID) {
        let item = shopItem(id)
        guard item.available, let price = item.price else { return }
        let have = save.fish ?? 0
        guard have >= price else { return }                 // 面板上按钮已经是"还差 N 条"了，点了也没用
        let now = CACurrentMediaTime()
        switch id {
        case .feeder:
            addFish(-price)
            room.bowl.upgrade += 1
            room.bowl.didUpgrade()
            let lv = room.bowl.upgrade
            writeDiary(lv == 1 ? L10n.tr("Bought an auto feeder", "买了自动喂食器", "買了自動餵食器")
                               : L10n.tr("Upgraded the auto feeder to Lv \(lv)", "自动喂食器升到了 \(lv) 级", "自動餵食器升到了 \(lv) 級"))
            cats.forEach { $0.noticeRefill(room.bowl, now) }
        case .tank:
            addFish(-price)
            room.fountain.upgrade += 1
            room.fountain.didUpgrade()
            writeDiary(L10n.tr("Upgraded the water tank to Lv \(room.fountain.upgrade)", "饮水机的水箱升到了 \(room.fountain.upgrade) 级", "飲水機的水箱升到了 \(room.fountain.upgrade) 級"))
        case .tree:
            addFish(-price)
            room.tree.addPiece()
            let piece = room.tree.pieces - 1
            writeDiary(L10n.tr("Added to the cat tree: \(CatTree.pieceName(piece))", "猫爬架加了一块：\(CatTree.pieceName(piece))", "貓爬架加了一塊：\(CatTree.pieceName(piece))"))
            // 一只闲着的猫好奇地跑过去，试试新的这一层
            let newSpots = CatTree.allSpots.filter { $0.piece == piece && $0.kind != .condo }
            let target = newSpots.first?.id ?? (piece == 1 ? CatTree.condoID : nil)
            if let target, let cat = cats.filter({ $0.isIdle && $0.surface == .ground }).randomElement() {
                cat.dropPlans()
                cat.spawnHearts(2)
                cat.climbTree(to: target, now)
            }
        case .treat:
            guard buyTreats(1) else { return }
            room.treats.restock(1)
        case .catnip:
            addFish(-price)
            sprinkleCatnip(now)
        case .toy:
            guard let toy = room.toys.filter(\.locked).min(by: { ($0.slot ?? 99) < ($1.slot ?? 99) }) else { return }
            room.tryUnlock(toy)                              // 扣小鱼干、记日记都在 unlock(_:) 里
        case .dog:
            adoptDog()                                       // 扣小鱼干、记日记都在 adoptDog() 里
        case .dogHouse:
            addFish(-price)
            buyDogHouse()                                    // 买 / 升级狗窝（见 AppDogHouse.swift）
        case .snake:
            adoptSnake()                                     // 扣小鱼干、记日记都在 adoptSnake() 里
        case .bird:
            adoptCritter(.bird)                              // 扣小鱼干、记日记都在 adoptCritter(_:) 里
        case .hamster:
            adoptCritter(.hamster)
        case .tiger:
            adoptTiger()                                     // 扣小鱼干、记日记都在 adoptTiger() 里
        case .renameCard:
            addFish(-price)
            buyRenameCard()                                  // 见 AppRenameCard.swift
        case .aquarium, .aquaGoldfish, .aquaClownfish, .aquaJellyfish, .aquaAxolotl, .aquaTurtle, .aquaOrca:
            addFish(-price)
            buyAquarium(id)                                  // 买 / 升级鱼缸、领养水生动物（见 AppAquarium.swift）
        case .playhouse, .catHouse, .terrarium, .birdPerch, .hamsterCage, .dogBed, .tigerDen:
            guard let kind = id.home else { return }
            addFish(-price)
            upgradeHome(kind)                                // 见 AppHomes.swift
        case .branch:
            addFish(-price)
            buyBranch()                                      // 见 AppHomes.swift
        case .fireplace, .bookshelf, .gallery, .christmasTree, .stringLights:
            guard let d = id.decor else { return }
            addFish(-price)
            buyDecor(d)                                      // 见 AppDecor.swift
        }
        Log.debug("商店：买了 \(id.rawValue)，还剩 \(save.fish ?? 0) 条小鱼干")
        persist()
        if let thing = id.thing { untuck(thing) }           // 藏着的东西升级了：放出来看看
        infoPanel.refreshIfVisible()
        room.requestFrame()
    }

    /// 撒猫薄荷：在地上的猫打滚、转圈、蹦、打呼噜，最后疯跑一阵；在高处的猫就地踩奶打呼噜
    func sprinkleCatnip(_ now: CFTimeInterval) {
        catnipUntil = Date().addingTimeInterval(Self.catnipCooldown)
        writeDiary(L10n.tr("Sprinkled catnip. Everyone went wild", "撒了猫薄荷，大家都疯了", "撒了貓薄荷，大家都瘋了"))
        for cat in cats where cat.isShowing {
            switch cat.activity {
            case .airborne, .dragged, .treating: continue
            default: break
            }
            if cat.inCondo { cat.leaveCondo(now) }
            cat.dropPlans()
            cat.cleanupPlay()
            cat.needs.cheer(0.3)
            cat.happyUntil = now + 8
            for i in 0..<5 {
                cat.particles.append(Particle(kind: .leaf, x: CGFloat(CatCanvas.centerX) + .random(in: -8...8), y: .random(in: 14...20),
                                              vx: .random(in: -3...3), vy: .random(in: -4...(-1)), age: -CGFloat(i) * 0.15, life: 1.6))
            }
            if cat.surface == .ground {
                cat.actQueue = [.spin, .hop, .purr, .zoom]
                cat.setActivity(.rolling, now, duration: 3)
            } else {
                cat.actQueue = [.purr]
                cat.startAct(.knead, now)
            }
        }
        Log.debug("撒了猫薄荷")
    }

    func redeemPromoCode() {
        let typed = askText(
            title: L10n.tr("Redeem Promo Code", "输入兑换码", "輸入兌換碼"),
            message: L10n.tr(
                "Enter a promo code to claim bonus fish treats.",
                "输入兑换码领取小鱼干和猫条奖励。",
                "輸入兌換碼領取小魚乾與貓條獎勵。"
            ),
            text: "",
            ok: L10n.tr("Redeem", "兑换", "兌換"),
            cancel: L10n.tr("Cancel", "取消", "取消"))
        guard let typed else { return }

        let local = PromoStore.redeem(typed, alreadyRedeemed: Set(save.redeemedPromos ?? []))
        if local == .invalid {
            // App 里没有这个码：联网看看是不是新加的在线兑换码（见 promoonline.swift）
            PromoStore.fetchOnline { [unowned self] online in
                guard let online else {
                    self.notify(title: L10n.tr("Can't Check The Code", "没法核对兑换码", "沒法核對兌換碼"),
                                message: L10n.tr(
                                    "CatNest couldn't reach the internet to check this code. Please connect and try again.",
                                    "连不上网，没法核对这个兑换码。请联网后再试一次。",
                                    "連不上網，沒法核對這個兌換碼。請連網後再試一次。"
                                ), warning: true)
                    return
                }
                // 等网的时候存档可能变了，重新读一遍领过哪些
                self.finishRedeem(PromoStore.redeem(typed, alreadyRedeemed: Set(self.save.redeemedPromos ?? []), entries: online))
            }
            return
        }
        finishRedeem(local)
    }

    /// 告诉玩家兑换结果；兑换成功就发奖励、存档
    private func finishRedeem(_ result: PromoStore.Result) {
        switch result {
        case .empty:
            return
        case .invalid:
            notify(title: L10n.tr("Invalid Code", "兑换码无效", "兌換碼無效"),
                   message: L10n.tr(
                       "Please double-check the code and try again.",
                       "请检查兑换码是否正确后再试。",
                       "請檢查兌換碼是否正確後再試。"
                   ), warning: true)
        case .alreadyRedeemed:
            notify(title: L10n.tr("Already Redeemed", "已经兑换过啦", "已經兌換過啦"),
                   message: L10n.tr(
                       "This promo code has already been claimed on this save.",
                       "这个兑换码已经在这个存档里领过奖励了。",
                       "這個兌換碼已經在這個存檔裡領過獎勵了。"
                   ))
        case .redeemed(let id, let fishReward, let treatReward):
            var list = save.redeemedPromos ?? []
            list.append(id)
            save.redeemedPromos = list
            addFish(fishReward)
            if treatReward > 0 && room.treats.missing > 0 {
                room.treats.restock(min(treatReward, room.treats.missing))
            }
            writeDiary(L10n.tr("Redeemed a secret gift (+\(fishReward) fish)", "兑换了神秘礼物（+\(fishReward) 小鱼干）", "兌換了神秘禮物（+\(fishReward) 小魚乾）"))
            cats.forEach { $0.celebrate() }
            statusBar.refresh()
            infoPanel.refreshIfVisible()
            shop.refreshIfVisible()
            persist()
            notify(title: L10n.tr("Code Redeemed!", "兑换成功！", "兌換成功！"),
                   message: L10n.tr(
                       "Received +\(fishReward) fish treats.",
                       "已获得 +\(fishReward) 条小鱼干奖励。",
                       "已獲得 +\(fishReward) 條小魚乾獎勵。"
                   ))
        }
    }
}
