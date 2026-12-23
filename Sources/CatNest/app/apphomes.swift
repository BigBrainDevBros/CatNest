#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

// 小家升级和游乐屋：商店里的卡片、买了之后发生什么。样子在 PetHomeDecor.swift 和 PlayhouseArt.swift
extension PetHomeKind {
    var displayName: String {
        switch self {
        case .catHouse: return L10n.tr("Cat House", "猫房子", "貓房子")
        case .terrarium: return L10n.tr("Terrarium", "饲养箱", "飼養箱")
        case .birdPerch: return L10n.tr("Hanging Bird Cage", "小鸟吊笼", "小鳥吊籠")
        case .hamsterCage: return L10n.tr("Hamster Cage", "仓鼠笼", "倉鼠籠")
        case .dogBed: return L10n.tr("Dog Bed", "狗垫", "狗墊")
        case .tigerDen: return L10n.tr("Tiger Den", "老虎窝", "老虎窩")
        case .playhouse: return L10n.tr("Playhouse", "游乐屋", "遊樂屋")
        case .branch1, .branch2, .branch3: return L10n.tr("Hanging Branch", "垂下来的树枝", "垂下來的樹枝")
        }
    }
}

extension AppDelegate {
    /// 小家现在几级（0 = 还没有游乐屋）
    func homeLevel(_ kind: PetHomeKind) -> Int {
        if let h = room.anyHome(kind) { return h.level }
        return kind == .playhouse ? (room.homeStates[kind]?.level ?? 0) : PetHomeRules.clampLevel(room.homeStates[kind]?.level ?? 1)
    }

    func homeShopItem(_ kind: PetHomeKind, id: ShopItem.ID, icon: CGImage?) -> ShopItem {
        let lv = homeLevel(kind), price = PetHomeRules.nextPrice(kind, level: lv)
        let detail: String
        if kind == .playhouse {
            detail = lv == 0
                ? L10n.tr("Every pet can come and play!\nLadder, slide and ball pit", "所有宠物都能进去玩！\n有梯子、滑梯和海洋球", "所有寵物都能進去玩！\n有梯子、滑梯和海洋球")
                : (price != nil
                    ? L10n.tr("Lv \(lv) → \(lv + 1): \(PlayTour.capacity(level: lv + 1)) pets at once\nSame size, more decorations",
                              "Lv \(lv) → \(lv + 1)：能同时玩 \(PlayTour.capacity(level: lv + 1)) 只\n更漂亮，占地不变",
                              "Lv \(lv) → \(lv + 1)：能同時玩 \(PlayTour.capacity(level: lv + 1)) 隻\n更漂亮，佔地不變")
                    : L10n.tr("\(PlayTour.capacity(level: lv)) pets can play at once", "能同时玩 \(PlayTour.capacity(level: lv)) 只", "能同時玩 \(PlayTour.capacity(level: lv)) 隻"))
        } else {
            detail = price != nil
                ? L10n.tr("Prettier and cosier\nTakes no extra space", "更漂亮，睡得更舒服\n不多占地方", "更漂亮，睡得更舒服\n不多佔地方")
                : L10n.tr("As cosy as it gets", "已经是最舒服的样子", "已經是最舒服的樣子")
        }
        return ShopItem(id: id, icon: icon, name: kind.displayName, detail: detail,
                        levelText: lv > 0 ? "Lv \(lv)/\(PetHomeRules.maxLevel)" : nil, price: price,
                        buttonTitle: lv == 0 ? L10n.tr("Buy", "买", "買") : (price != nil ? L10n.tr("Upgrade", "升级", "升級") : L10n.tr("Max level", "已满级", "已滿級")),
                        available: price != nil, hidden: kind != .playhouse && room.anyHome(kind) == nil)
    }

    /// 现在有几根树枝
    var branchCount: Int { PetHomeKind.branches.filter { room.anyHome($0) != nil }.count }

    /// 垂下来的树枝：第一根养鸟就送，再买两根
    func branchShopItem(icon: CGImage?) -> ShopItem {
        let n = branchCount, price = PetHomeRules.branchPrice(owned: n)
        return ShopItem(id: .branch, icon: icon, name: PetHomeKind.branch1.displayName,
                        detail: L10n.tr("Hangs from the top of the screen\nBirds love to sit on it", "从屏幕顶上垂下来\n小鸟会飞上去停着", "從螢幕頂上垂下來\n小鳥會飛上去停著"),
                        levelText: "\(n)/\(PetHomeKind.branches.count)", price: price,
                        buttonTitle: price != nil ? L10n.tr("Buy", "买", "買") : L10n.tr("All bought", "都有啦", "都有啦"),
                        available: price != nil, hidden: n == 0)
    }

    /// 再挂一根。扣小鱼干在 buy(_:) 里
    func buyBranch() {
        guard let kind = PetHomeKind.branches.dropFirst().first(where: { room.anyHome($0) == nil }) else { return }
        var state = room.homeStates[kind] ?? PetHomeState()
        state.level = 1
        room.homeStates[kind] = state
        room.tucked.remove(DeskThing.home(kind).key)
        room.syncHomes()
        room.anyHome(kind)?.celebrate()
        writeDiary(L10n.tr("Hung up another branch for the birds", "又给小鸟挂了一根树枝", "又給小鳥掛了一根樹枝"))
    }

    /// 买游乐屋 / 小家升一级。扣小鱼干在 buy(_:) 里
    func upgradeHome(_ kind: PetHomeKind) {
        if let h = room.anyHome(kind) {
            h.upgrade()
            room.homeStates[kind] = h.state
            writeDiary(L10n.tr("Upgraded the \(kind.displayName) to Lv \(h.level)", "\(kind.displayName)升到了 \(h.level) 级", "\(kind.displayName)升到了 \(h.level) 級"))
        } else {
            var state = room.homeStates[kind] ?? PetHomeState()
            state.level = 1
            room.homeStates[kind] = state
            room.syncHomes()
            room.anyHome(kind)?.celebrate()
            writeDiary(L10n.tr("Built a playhouse for everyone", "给大家搭了一座游乐屋", "給大家搭了一座遊樂屋"))
        }
    }
}
