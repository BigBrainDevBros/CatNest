#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// 狗窝的规则：启动时摆出来、商店里买和升级、存档。
/// 狗窝本身在 DogHouse.swift，样子在 DogHouseArt.swift。
///
/// - 要先养了狗才能买（没狗的话狗窝空着也没用）
/// - 买：120 条小鱼干（1 级，住 1 只）；升 2 级：200 条（住 2 只）；升 3 级：300 条（住 4 只）
/// - --debug-doghouse：直接给一个 3 级狗窝，不存档
extension AppDelegate {

    // MARK: - 启动、存档

    func setupDogHouse() {
        var state = save.dogHouse
        if options.debugDogHouse {
            var s = state ?? DogHouseState()
            s.level = DogHouseRules.maxLevel
            state = s
        }
        if let state { installDogHouse(state) }
    }

    /// 把狗窝放到地上，接好回调
    private func installDogHouse(_ state: DogHouseState) {
        let house = DogHouse(room: room, state: state)
        house.onMoved = { [unowned self] in self.persist() }
        house.onRightClick = { [unowned self] rect in self.openThingMenu(.dogHouse, near: rect) }
        house.onWoke = { [unowned self] dogs in
            let names = dogs.map(\.name).joined(separator: L10n.tr(", ", "、", "、"))
            self.writeDiary(L10n.tr("Knocked on the dog house and woke up \(names)",
                                    "敲了敲狗窝，把\(names)叫醒了",
                                    "敲了敲狗窩，把\(names)叫醒了"),
                            key: "doghouse-wake", every: 1800)
        }
        room.dogHouse = house
        room.requestFrame()
    }

    /// 写进存档（persist 里调用）。测试用的狗窝不存
    func saveDogHouse() {
        guard !options.debugDogHouse, let house = room?.dogHouse else { return }
        save.dogHouse = house.state
    }

    // MARK: - 商店

    func dogHouseShopItem() -> ShopItem {
        let level: Int? = room.dogHouse?.level
        let lv = level ?? 0
        let maxLv = DogHouseRules.maxLevel
        let noDog = dogRecords.isEmpty && level == nil
        let detail: String
        let button: String
        if noDog {
            detail = L10n.tr("Adopt a puppy first.\nTired dogs nap inside.", "先领养一只小狗吧\n困了的狗会钻进去睡觉", "先領養一隻小狗吧\n睏了的狗會鑽進去睡覺")
            button = L10n.tr("Needs a dog", "要先有狗", "要先有狗")
        } else if lv == 0 {
            detail = L10n.tr("Tired dogs nap inside\nLv 1 fits 1 dog", "困了的狗会钻进去睡觉\n1 级住得下 1 只", "睏了的狗會鑽進去睡覺\n1 級住得下 1 隻")
            button = L10n.tr("Buy", "买", "買")
        } else if lv < maxLv {
            let cap = DogHouseRules.capacity(level: lv + 1)
            detail = L10n.tr("Lv \(lv) → \(lv + 1): fits \(cap) dogs\nNicer roof and comfy cushion",
                             "Lv \(lv) → \(lv + 1)：住得下 \(cap) 只\n屋顶更漂亮，还有软垫",
                             "Lv \(lv) → \(lv + 1)：住得下 \(cap) 隻\n屋頂更漂亮，還有軟墊")
            button = L10n.tr("Upgrade", "升级", "升級")
        } else {
            let cap = DogHouseRules.capacity(level: lv)
            detail = L10n.tr("Fits \(cap) dogs. Drag to move it,\nclick to wake them up",
                             "住得下 \(cap) 只。按住能拖着挪\n点一下叫醒里面的狗",
                             "住得下 \(cap) 隻。按住能拖著挪\n點一下叫醒裡面的狗")
            button = L10n.tr("Max level", "已满级", "已滿級")
        }
        let icon: CGImage?
        if let hit = shopIconCache["doghouse"] {
            icon = hit
        } else {
            icon = DogHouseArt.draw(level: 1).makeCroppedImage(palette: room.art.palette)?.image
            if let icon { shopIconCache["doghouse"] = icon }
        }
        let price: Int? = DogHouseRules.nextPrice(level: level)
        return ShopItem(id: .dogHouse, icon: icon,
                        name: L10n.tr("Dog House", "狗窝", "狗窩"), detail: detail,
                        levelText: lv > 0 ? "Lv \(lv)/\(maxLv)" : nil,
                        price: noDog ? nil : price,
                        buttonTitle: button,
                        available: !noDog && price != nil)
    }

    /// 商店里点了买 / 升级（小鱼干已经在 buy 里扣过了）
    func buyDogHouse() {
        if let house = room.dogHouse {
            house.upgrade()
            let lv = house.level
            writeDiary(L10n.tr("Upgraded the dog house to Lv \(lv)", "狗窝升到了 \(lv) 级", "狗窩升到了 \(lv) 級"))
        } else {
            installDogHouse(DogHouseState())
            room.dogHouse?.celebrate()
            writeDiary(L10n.tr("Bought a cozy dog house", "买了一个暖暖的狗窝", "買了一個暖暖的狗窩"))
        }
    }
}
