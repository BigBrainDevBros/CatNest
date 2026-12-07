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

/// 养狗的规则：领养、摸、遛、存档、家里最多养几只。
/// 小狗本身在 Dog.swift，遛狗的草地窗口在 WalkPanel.swift，右键面板在 DogPanel.swift。
extension AppDelegate {

    /// 领养第 1、2、3、4 只狗要多少小鱼干
    static let dogPrices = [150, 200, 260, 330]

    /// 一次散步多长（秒）。--debug-fast 时 40 秒
    var walkDuration: Double { options.debugFast ? 40 : 180 }

    var petCount: Int { records.count + dogRecords.count }

    /// 还能不能再养一只：这一种不到 4 只，而且猫狗加起来不到 6 只
    func hasRoom(forCat: Bool) -> Bool {
        (forCat ? records.count : dogRecords.count) < Household.maxPerKind && petCount < Household.maxPets
    }

    var dogs: [Dog] { room.dogs }

    // MARK: - 启动、存档

    func setupDogs() {
        dogRecords = Array((save.dogs ?? []).prefix(Household.maxPerKind))
        dogPanel = DogPanelController()
        dogPanel.infoProvider = { [unowned self] in self.dogPanelInfo() }
        dogPanel.onWalk = { [unowned self] in
            if let dog = self.panelDog { self.startWalk(dog) }
        }
        dogPanel.onRename = { [unowned self] in
            if let dog = self.panelDog { self.renameDog(dog) }
        }
        room.dogs = dogRecords.map(makeDog)
    }

    func makeDog(_ r: DogRecord) -> Dog {
        let dog = Dog(record: r, room: room)
        dog.debugFast = options.debugFast
        dog.onClick = { [unowned self] dog in
            if dog.wantsWalk { self.startWalk(dog) } else { dog.pet() }
        }
        dog.onRightClick = { [unowned self] dog in
            self.infoPanel.close()
            self.shop.close()
            self.panelDogID = dog.id
            self.dogPanel.show(near: dog.spriteFrame)
        }
        return dog
    }

    /// 把每只狗现在的状态写回存档记录
    func syncDogRecords() {
        for dog in dogs {
            if let i = dogRecords.firstIndex(where: { $0.id == dog.id }) {
                dogRecords[i].name = dog.name
                dogRecords[i].walkNeed = dog.walkNeed
                dogRecords[i].mood = dog.mood
                dogRecords[i].bond = dog.bond
            }
        }
        save.dogs = dogRecords
    }

    // MARK: - 领养

    var nextDogPrice: Int? {
        dogRecords.count < Self.dogPrices.count ? Self.dogPrices[dogRecords.count] : nil
    }

    func adoptDog() {
        guard hasRoom(forCat: false), let price = nextDogPrice, (save.fish ?? 0) >= price else { return }
        addFish(-price)
        let r = DogRecord(name: freshName(), look: nextDogLook)
        nextDogLook = .random()                     // 商店里换一只新的给你看
        dogRecords.append(r)
        let dog = makeDog(r)
        room.dogs.append(dog)
        writeDiary(L10n.tr("You adopted a puppy: \(r.name) (\(r.look.summary))",
                           "你领养了一只小狗：\(r.name)（\(r.look.summary)）",
                           "你領養了一隻小狗：\(r.name)（\(r.look.summary)）"))
        Log.debug("领养了小狗 \(r.name)（\(r.look.summary)），现在 \(records.count) 只猫、\(dogRecords.count) 只狗")
        statusBar.refresh()
        persist()
        room.requestFrame()
    }

    // MARK: - 遛狗

    /// 最想出门的那只（菜单栏 / 托盘里的"去散步"用）
    var dogMostWantingWalk: Dog? { dogs.filter { !$0.isOut }.max { $0.walkNeed < $1.walkNeed } }

    func startWalk(_ dog: Dog) {
        guard walk == nil, !dog.isOut else { return }
        infoPanel.close()
        shop.close()
        dogPanel.close()
        walkNeedAtStart = dog.walkNeed
        dog.isOut = true
        let w = WalkController(dogName: dog.name, book: dog.book, base: room.art.palette, duration: walkDuration)
        w.onFinish = { [unowned self, unowned dog] result in self.finishWalk(dog, result) }
        walk = w
        w.show()
        if options.debugWalk { w.startAutoplay() }
        Log.debug("带 \(dog.name) 去散步（想出门 \(Int(dog.walkNeed * 100))%）")
        statusBar.refresh()
        room.requestFrame()
    }

    /// 散步回来：想出门的劲儿消了、心情好了、更亲你了；路上捡的小鱼干算你的
    private func finishWalk(_ dog: Dog, _ result: WalkResult) {
        walk = nil
        dog.isOut = false
        let part = min(1, result.seconds / walkDuration)
        dog.walkNeed = result.completed ? 0 : max(0, dog.walkNeed - part)
        dog.mood = min(1, dog.mood + 0.35 * part + 0.05 * Double(result.fetches))
        dog.bond = min(100, dog.bond + (result.completed ? 4 : 2 * part) + Double(min(result.fetches, 3)))
        // 走满了、而且它本来就挺想出去：多给 5 条小鱼干
        let bonus = result.completed && walkNeedAtStart >= 0.4 ? 5 : 0
        let fish = result.fish + bonus
        if fish > 0 { addFish(fish) }
        if let i = dogRecords.firstIndex(where: { $0.id == dog.id }) {
            dogRecords[i].walks += 1
            dogRecords[i].lastWalkAt = Date()
        }
        dog.welcomeHome()
        let minutes = max(1, Int((result.seconds / 60).rounded()))
        if result.seconds >= 20 {
            writeDiary(fish > 0
                       ? L10n.tr("Walked \(dog.name) for \(minutes) min and found \(fish) fish treats",
                                 "和\(dog.name)散了 \(minutes) 分钟步，捡到 \(fish) 条小鱼干",
                                 "和\(dog.name)散了 \(minutes) 分鐘步，撿到 \(fish) 條小魚乾")
                       : L10n.tr("Walked \(dog.name) for \(minutes) min", "和\(dog.name)散了 \(minutes) 分钟步", "和\(dog.name)散了 \(minutes) 分鐘步"))
        }
        Log.debug(String(format: "散步回来：%@ 走了 %.0f 秒，%@，捡了 %d 条小鱼干（奖励 %d），扔球 %d 次",
                         dog.name, result.seconds, result.completed ? "走满了" : "提前回家", result.fish, bonus, result.fetches))
        statusBar.refresh()
        persist()
        room.requestFrame()
    }

    // MARK: - 面板

    private var panelDog: Dog? { dogs.first { $0.id == panelDogID } }

    private func dogPanelInfo() -> DogPanelInfo? {
        guard let dog = panelDog, let r = dogRecords.first(where: { $0.id == dog.id }) else { return nil }
        let last = r.lastWalkAt.map { L10n.tr("last: \(Format.ago($0))", "上次：\(Format.ago($0))", "上次：\(Format.ago($0))") }
            ?? L10n.tr("never walked yet", "还没出去过", "還沒出去過")
        return DogPanelInfo(name: dog.name, summary: dog.look.summary, portrait: dog.book.portrait(),
                            walkNeed: dog.walkNeed, mood: dog.mood, bond: dog.bond,
                            walksLine: L10n.tr("Walks: \(r.walks) · \(last)", "散过 \(r.walks) 次步 · \(last)", "散過 \(r.walks) 次步 · \(last)"),
                            canWalk: walk == nil && !dog.isOut)
    }

    /// 给狗改名（狗不限次数）
    private func renameDog(_ dog: Dog) {
        let typed = askText(
            title: L10n.tr("Rename \(dog.name)", "给 \(dog.name) 改名", "給 \(dog.name) 改名"),
            message: L10n.tr("Up to 12 characters.", "最多 8 个字。", "最多 8 個字。"),
            text: dog.name,
            ok: L10n.tr("Rename", "改名", "改名"),
            cancel: L10n.tr("Cancel", "取消", "取消"))
        guard let typed else { return }
        let name = String(typed.trimmingCharacters(in: .whitespacesAndNewlines).prefix(L10n.isEnglish ? 12 : 8))
        guard !name.isEmpty, name != dog.name else { return }
        Log.debug("小狗 \(dog.name) 改名叫 \(name)")
        dog.name = name
        dog.pet()
        persist()
    }

    // MARK: - 商店里的"领养小狗"

    func dogShopItem() -> ShopItem {
        let full = !hasRoom(forCat: false)
        let detail: String
        if dogRecords.count >= Household.maxPerKind {
            detail = L10n.tr("You already have 4 dogs\n(at most 4 of each kind)", "已经有 4 只狗了\n（每种最多 4 只）", "已經有 4 隻狗了\n（每種最多 4 隻）")
        } else if full {
            detail = L10n.tr("Your home is full\n(at most 6 pets)", "家里满了\n（猫狗加起来最多 6 只）", "家裡滿了\n（貓狗加起來最多 6 隻）")
        } else {
            detail = L10n.tr("This one: \(nextDogLook.summary)\nTake it for walks!", "这一只：\(nextDogLook.summary)\n记得带它出去散步", "這一隻：\(nextDogLook.summary)\n記得帶牠出去散步")
        }
        return ShopItem(id: .dog, icon: DogArtBook(look: nextDogLook, base: room.art.palette).portrait(),
                        name: L10n.tr("Adopt a Puppy", "领养小狗", "領養小狗"), detail: detail,
                        levelText: "\(dogRecords.count)/\(Household.maxPerKind)",
                        price: full ? nil : nextDogPrice,
                        buttonTitle: full ? L10n.tr("Home is full", "家里满了", "家裡滿了") : L10n.tr("Adopt", "领养", "領養"),
                        available: !full && nextDogPrice != nil)
    }

    // MARK: - 测试

    /// --debug-walk：没有狗就先送一只（会写进存档，测试前先备份），3 秒后带它出去，自动扔球、捡小鱼干
    func runWalkDemo() {
        if dogs.isEmpty {
            if hasRoom(forCat: false) {
                addFish(Self.dogPrices[0])
                adoptDog()
            } else {
                Log.debug("[遛狗演示] 家里满了，没法领养小狗")
                return
            }
        }
        after(3) { [unowned self] in
            if let dog = self.dogs.first { self.startWalk(dog) }
        }
    }
}
