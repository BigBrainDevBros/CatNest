#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// AppDelegate 里和鱼缸有关的面板（扩展里不能加新的存储属性）
@MainActor
final class AquariumKeeper {
    var panel: AquariumPanelController?
    var card: SnakePanelController?         // 一只水生动物的卡片，和蛇共用一样的小卡片
    var cardID: UUID?
}

/// 鱼缸：启动时摆出来、商店里买鱼缸和水生动物、右键面板、起名字、存档。
/// 鱼缸本身在 Aquarium.swift，样子在 AquariumArt.swift，游泳的逻辑在 AquariumSim.swift。
///
/// - 买鱼缸 150 条（小，住 3 只）；升 2 级 220 条（中，住 5 只）；升 3 级 320 条（大，住 8 只）
/// - 水生动物：金鱼 30、小丑鱼 45、水母 60、六角恐龙 70、小乌龟 85（要中鱼缸）、小虎鲸 260（要大鱼缸，只能养一只）
/// - --debug-aquarium：直接给一个大鱼缸，每种动物各一只，不存档
extension AppDelegate {

    // MARK: - 启动、存档

    /// 把鱼缸摆出来（存档里有的话）。可以重复调用：已经摆好了就不再摆
    /// （开局选了鱼缸的话，选完之后再调一次就行）
    func setupAquarium() {
        // 开局选了鱼缸：选完马上把鱼缸摆出来，教程也指着它（只登记一次）
        if starterFrames[.aquarium] == nil {
            starterFrames[.aquarium] = { [unowned self] in self.room.aquarium?.frame }
            starterChosenHooks.append { [unowned self] pet in
                if pet == .aquarium { self.setupAquarium() }
            }
        }
        guard room.aquarium == nil else { return }
        var state = save.aquarium
        if options.debugAquarium {
            var s = state ?? AquariumState()
            s.level = AquariumRules.maxLevel
            let names = freshAquaNames(AquaSpecies.allCases.count)
            s.creatures = AquaSpecies.allCases.enumerated().map { i, sp in AquaCreature(name: names[i], species: sp) }
            state = s
        }
        if let state { installAquarium(state) }
    }

    /// 把鱼缸放到地上，接好回调，告诉猫这里有好看的
    private func installAquarium(_ state: AquariumState) {
        let tank = Aquarium(room: room, state: state)
        tank.onMoved = { [unowned self] in self.persist() }
        tank.onRightClick = { [unowned self] rect in self.openAquariumPanel(near: rect) }
        tank.onFed = { [unowned self] in
            self.writeDiary(L10n.tr("Sprinkled food into the fish tank", "给鱼缸撒了鱼食", "給魚缸撒了魚食"),
                            key: "aquarium-feed", every: 3600)
        }
        tank.onCatVisit = { [unowned self] cat in
            self.writeDiary(L10n.tr("\(cat.name) sat by the fish tank and watched the fish",
                                    "\(cat.name)坐在鱼缸前看了好一会儿鱼",
                                    "\(cat.name)坐在魚缸前看了好一會兒魚"),
                            key: "aquarium-cat", every: 3600)
        }
        room.aquarium = tank
        room.attractionSources.append { [weak tank] in tank?.attractions() ?? [] }
        room.requestFrame()
    }

    /// 写进存档（persist 里调用）。测试用的鱼缸不存
    func saveAquarium() {
        guard !options.debugAquarium, let tank = room?.aquarium else { return }
        save.aquarium = tank.state
    }

    // MARK: - 名字

    /// 给水里的小家伙挑一个名字：不和猫、狗、蛇、送走的宠物、鱼缸里的其他动物重名
    func freshAquaName() -> String {
        freshAquaNames(1)[0]
    }

    /// 一次挑好几个不重复的名字（开局送两条金鱼时也可以用这个）
    func freshAquaNames(_ n: Int) -> [String] {
        var used = Set(records.map(\.name) + dogRecords.map(\.name) + givenNames)
        used.formUnion((save.snakes ?? []).map(\.name))
        used.formUnion((room?.aquarium?.state ?? save.aquarium)?.creatures.map(\.name) ?? [])
        var out: [String] = []
        for i in 0..<max(n, 0) {
            let fallback = L10n.tr("Fishy \(used.count + i + 1)", "小鱼\(used.count + i + 1)", "小魚\(used.count + i + 1)")
            let name = AquariumRules.pickName(pool: AquariumRules.localizedNames, used: used, fallback: fallback)
            used.insert(name)
            out.append(name)
        }
        return out
    }

    // MARK: - 右键面板

    private var aquariumPanel: AquariumPanelController {
        if let p = aquariumKeeper.panel { return p }
        let p = AquariumPanelController()
        p.infoProvider = { [unowned self] in self.aquariumPanelInfo() }
        p.onFeed = { [unowned self] in self.room.aquarium?.feed() }
        p.onShop = { [unowned self] in self.openShop(near: self.room.aquarium?.frame) }
        p.onHide = { [unowned self] in self.tuck(.aquarium) }
        p.onOpen = { [unowned self] id in self.openAquaCard(id) }
        aquariumKeeper.panel = p
        return p
    }

    func openAquariumPanel(near rect: CGRect) {
        closePetPanels()
        aquariumPanel.show(near: rect)
    }

    private var aquaCard: SnakePanelController {
        if let p = aquariumKeeper.card { return p }
        let p = SnakePanelController(size: SnakePanelView.aquaSize)
        p.infoProvider = { [unowned self] in self.aquaCardInfo() }
        p.onFeed = { [unowned self] in self.room.aquarium?.feed() }
        p.onPet = { [unowned self] in                   // 水里的摸不到：中间那个按钮是"回鱼缸"
            if let tank = self.room.aquarium { self.openAquariumPanel(near: tank.frame) }
        }
        p.onRename = { [unowned self] in
            if let id = self.aquariumKeeper.cardID { self.renameAquaCreature(id) }
        }
        aquariumKeeper.card = p
        return p
    }

    /// 打开一只水生动物的卡片
    func openAquaCard(_ id: UUID) {
        guard let tank = room.aquarium else { return }
        closePetPanels()
        aquariumKeeper.cardID = id
        aquaCard.show(near: tank.frame)
    }

    func aquaCardInfo() -> SnakePanelInfo? {
        guard let tank = room.aquarium, let c = tank.state.creatures.first(where: { $0.id == aquariumKeeper.cardID }) else { return nil }
        let days = max(0, Int(Date().timeIntervalSince(c.adoptedAt) / 86400))
        let since: String = days == 0 ? L10n.tr("Moved in today", "今天搬来的", "今天搬來的")
            : L10n.tr("Home for \(days)d", "来家里 \(days) 天", "來家裡 \(days) 天")
        let meals = c.meals ?? 0, same = tank.state.count(of: c.species)
        return SnakePanelInfo(name: c.name, summary: c.species.displayName,
                              line: "\(since) · " + L10n.tr("Snacks: \(meals)", "吃过 \(meals) 口", "吃過 \(meals) 口"),
                              countLine: L10n.tr("In the tank: \(same)", "鱼缸里有 \(same) 只", "魚缸裡有 \(same) 隻"),
                              note: c.species.habit,
                              portrait: aquaIcon(c.species),
                              feedTitle: L10n.tr("Feed", "撒鱼食", "撒魚食"),
                              petTitle: L10n.tr("Tank", "回鱼缸", "回魚缸"))
    }

    func aquariumPanelInfo() -> AquariumPanelInfo? {
        guard let tank = room.aquarium else { return nil }
        let names: [String] = [L10n.tr("Small", "小", "小"), L10n.tr("Medium", "中", "中"), L10n.tr("Large", "大", "大")]
        let size = names[AquariumRules.clampLevel(tank.level) - 1]
        let title = L10n.tr("\(size) Fish Tank · Lv \(tank.level)", "\(size)鱼缸 · Lv \(tank.level)", "\(size)魚缸 · Lv \(tank.level)")
        let n = tank.state.creatures.count, cap = tank.capacity
        let count = L10n.tr("\(n)/\(cap) friends · click one to see its card",
                            "住了 \(n)/\(cap) 只 · 点一只看它的卡片",
                            "住了 \(n)/\(cap) 隻 · 點一隻看牠的卡片")
        let rows: [AquariumPanelInfo.Row] = tank.state.creatures.map { c in
            AquariumPanelInfo.Row(id: c.id, name: c.name, species: c.species.displayName,
                                  icon: aquaIcon(c.species))
        }
        return AquariumPanelInfo(title: title, countLine: count, rows: rows)
    }

    /// 某种动物的小图（商店和面板共用）
    private func aquaIcon(_ species: AquaSpecies) -> CGImage? {
        let key = "aqua-\(species.rawValue)"
        if let hit = shopIconCache[key] { return hit }
        let pal = AquariumArt.palette(base: room.art.palette)
        let grid = AquariumArt.creature(AquaSpriteKey(species: species, frame: 0, pose: .normal, facingLeft: false))
        var img = grid.makeCroppedImage(palette: pal)?.image
        // 太宽的（虎鲸）切掉一点尾巴尖，这样图标能放大两倍，看得清楚
        if let full = img, full.width > 21 {
            img = full.cropping(to: CGRect(x: full.width - 21, y: 0, width: 21, height: full.height)) ?? full
        }
        if let img { shopIconCache[key] = img }
        return img
    }

    private func renameAquaCreature(_ id: UUID) {
        guard let tank = room.aquarium, let c = tank.state.creatures.first(where: { $0.id == id }) else { return }
        let typed = askText(
            title: L10n.tr("Rename \(c.name)", "给 \(c.name) 改名", "給 \(c.name) 改名"),
            message: L10n.tr("Up to 12 characters.", "最多 8 个字。", "最多 8 個字。"),
            text: c.name,
            ok: L10n.tr("Rename", "改名", "改名"),
            cancel: L10n.tr("Cancel", "取消", "取消"))
        guard let typed else { return }
        let name = String(typed.trimmingCharacters(in: .whitespacesAndNewlines).prefix(L10n.isEnglish ? 12 : 8))
        guard !name.isEmpty, name != c.name else { return }
        Log.debug("\(c.species.displayName)「\(c.name)」改名叫 \(name)")
        tank.rename(id, to: name)
        persist()
    }

    // MARK: - 商店

    func aquariumShopItem(_ id: ShopItem.ID) -> ShopItem {
        if let species = AquaSpecies(shopID: id) { return aquaCreatureShopItem(id, species) }
        let level: Int? = room.aquarium?.level
        let lv = level ?? 0
        let maxLv = AquariumRules.maxLevel
        let detail: String
        let button: String
        if lv == 0 {
            let cap = AquariumRules.capacity(level: 1)
            detail = L10n.tr("A little glass tank for fish\nLv 1 holds \(cap) friends",
                             "放在地上的玻璃鱼缸\n1 级住得下 \(cap) 只",
                             "放在地上的玻璃魚缸\n1 級住得下 \(cap) 隻")
            button = L10n.tr("Buy", "买", "買")
        } else if lv < maxLv {
            let cap = AquariumRules.capacity(level: lv + 1)
            let extra = lv + 1 >= 3 ? L10n.tr("Big enough for an orca!", "大到能养小虎鲸！", "大到能養小虎鯨！")
                                    : L10n.tr("Room for a little turtle", "能养小乌龟了", "能養小烏龜了")
            detail = L10n.tr("Lv \(lv) → \(lv + 1): holds \(cap)\n\(extra)",
                             "Lv \(lv) → \(lv + 1)：住得下 \(cap) 只\n\(extra)",
                             "Lv \(lv) → \(lv + 1)：住得下 \(cap) 隻\n\(extra)")
            button = L10n.tr("Upgrade", "升级", "升級")
        } else {
            let cap = AquariumRules.capacity(level: lv)
            detail = L10n.tr("Holds \(cap). Click the water to feed,\ntap the glass low, right-click for names",
                             "住得下 \(cap) 只。点水面撒鱼食\n点下面敲玻璃，右键看名字",
                             "住得下 \(cap) 隻。點水面撒魚食\n點下面敲玻璃，右鍵看名字")
            button = L10n.tr("Max level", "已满级", "已滿級")
        }
        let shown = max(1, lv)
        let iconKey = "aquarium-\(shown)"
        var icon: CGImage? = shopIconCache[iconKey]
        if icon == nil {
            icon = AquariumArt.icon(level: shown).makeCroppedImage(palette: AquariumArt.palette(base: room.art.palette))?.image
            if let icon { shopIconCache[iconKey] = icon }
        }
        let price: Int? = AquariumRules.nextPrice(level: level)
        return ShopItem(id: id, icon: icon, name: L10n.tr("Fish Tank", "鱼缸", "魚缸"), detail: detail,
                        levelText: lv > 0 ? "Lv \(lv)/\(maxLv)" : nil,
                        price: price, buttonTitle: button, available: price != nil)
    }

    /// 一种水生动物的卡片。还没有鱼缸时不显示
    private func aquaCreatureShopItem(_ id: ShopItem.ID, _ species: AquaSpecies) -> ShopItem {
        let state = room.aquarium?.state
        let block = AquariumRules.adoptBlock(species, state: state)
        let button: String
        switch block {
        case .none: button = L10n.tr("Adopt", "领养", "領養")
        case .noTank: button = L10n.tr("Needs a tank", "要先有鱼缸", "要先有魚缸")
        case .needsLevel(let n): button = L10n.tr("Needs Lv \(n) tank", "要 \(n) 级鱼缸", "要 \(n) 級魚缸")
        case .full: button = L10n.tr("Tank is full", "鱼缸满了", "魚缸滿了")
        case .onlyOne: button = L10n.tr("Already has one", "已经有一只啦", "已經有一隻啦")
        }
        let have = state?.count(of: species) ?? 0
        return ShopItem(id: id, icon: aquaIcon(species), name: species.displayName, detail: species.blurb,
                        levelText: have > 0 ? "×\(have)" : nil,
                        price: species.price, buttonTitle: button, available: block == nil,
                        hidden: state == nil)
    }

    /// 商店里点了买 / 升级 / 领养（小鱼干已经在 buy 里扣过了）
    func buyAquarium(_ id: ShopItem.ID) {
        if let species = AquaSpecies(shopID: id) {
            guard let tank = room.aquarium else { return }
            let c = AquaCreature(name: freshAquaName(), species: species)
            tank.adopt(c)
            writeDiary(L10n.tr("Welcomed a \(species.displayName.lowercased()) named \(c.name) into the tank",
                               "鱼缸里来了一只\(species.displayName)，叫\(c.name)",
                               "魚缸裡來了一隻\(species.displayName)，叫\(c.name)"))
            return
        }
        if let tank = room.aquarium {
            tank.upgrade()
            let lv = tank.level
            writeDiary(L10n.tr("Upgraded the fish tank to Lv \(lv)", "鱼缸升到了 \(lv) 级", "魚缸升到了 \(lv) 級"))
        } else {
            installAquarium(AquariumState())
            room.aquarium?.celebrate()
            writeDiary(L10n.tr("Set up a sparkly new fish tank", "摆好了一个亮晶晶的新鱼缸", "擺好了一個亮晶晶的新魚缸"))
        }
    }
}

extension AquaSpecies {
    /// 商店卡片对应哪种动物（鱼缸本身是 nil）
    init?(shopID id: ShopItem.ID) {
        switch id {
        case .aquaGoldfish: self = .goldfish
        case .aquaClownfish: self = .clownfish
        case .aquaOrca: self = .orca
        case .aquaAxolotl: self = .axolotl
        case .aquaTurtle: self = .turtle
        case .aquaJellyfish: self = .jellyfish
        default: return nil
        }
    }

    /// 卡片上的介绍：排成一行，去掉括号里"要几级鱼缸"这种买之前才用看的
    var habit: String {
        let text = blurb.prefix { $0 != "(" && $0 != "（" }.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.replacingOccurrences(of: "\n", with: L10n.isEnglish ? " " : "，")
    }

    /// 每种动物的一句介绍
    var blurb: String {
        switch self {
        case .goldfish:
            return L10n.tr("Swims in loose little groups\nand nibbles the plants", "喜欢三三两两一起游\n还会啃啃水草", "喜歡三三兩兩一起遊\n還會啃啃水草")
        case .clownfish:
            return L10n.tr("Hides in the anemone\nwhen a cat comes to look", "猫来看的时候\n会躲进海葵里", "貓來看的時候\n會躲進海葵裡")
        case .jellyfish:
            return L10n.tr("Drifts and pulses gently\nlike a little umbrella", "一收一放慢慢飘\n像一把小伞", "一收一放慢慢飄\n像一把小傘")
        case .axolotl:
            return L10n.tr("Walks on the gravel, always\nsmiling, wiggles its gills", "在沙子上慢慢走，一直在笑\n外鳃一晃一晃", "在沙子上慢慢走，一直在笑\n外鰓一晃一晃")
        case .turtle:
            return L10n.tr("Paddles up for air, hides\nin its shell (Lv 2 tank)", "会浮上去换气，被吓到就缩壳\n（要 2 级鱼缸）", "會浮上去換氣，被嚇到就縮殼\n（要 2 級魚缸）")
        case .orca:
            return L10n.tr("Jumps, rolls and blows spouts\n(Lv 3 tank, only one)", "会跳出水面、翻身、喷水\n（要 3 级鱼缸，只能养一只）", "會跳出水面、翻身、噴水\n（要 3 級魚缸，只能養一隻）")
        }
    }
}
