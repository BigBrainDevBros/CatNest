// Sources/CatNest/AppDog.swift — Appdog implementation.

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

/// 养狗的规则：领养、照顾、训练、遛狗、存档、家里最多养几只。
/// 小狗本身在 Dog.swift，遛狗的草地窗口在 WalkPanel.swift，右键面板在 DogPanel.swift。
extension AppDelegate {

    /// 领养第 1、2、3、4 只狗要多少小鱼干
    static let dogPrices = [150, 200, 260, 330]

    /// 一次散步多长（秒）。--debug-fast 时 40 秒
    var walkDuration: Double { options.debugFast ? 40 : 180 }

    /// 还能不能再养一只：猫随便养；狗不到 4 只就行
    func hasRoom(forCat: Bool) -> Bool {
        forCat || dogRecords.count < Household.maxDogs
    }

    var dogs: [Dog] { room.dogs }

    // MARK: - 启动、存档

    func setupDogs() {
        dogRecords = Array((save.dogs ?? []).prefix(Household.maxDogs))
        for i in dogRecords.indices {
            if (dogRecords[i].traits ?? []).isEmpty { dogRecords[i].traits = DogTrait.randomPair() }
            if (dogRecords[i].tricks ?? []).isEmpty { dogRecords[i].tricks = [.sit] }
            if dogRecords[i].needs == nil { dogRecords[i].needs = DogNeeds(walkNeed: dogRecords[i].walkNeed) }
        }
        dogPanel = DogPanelController()
        dogPanel.infoProvider = { [unowned self] in self.dogPanelInfo() }
        dogPanel.onWalk = { [unowned self] in
            if let dog = self.panelDog { self.startWalk(dog) }
        }
        dogPanel.onFeed = { [unowned self] in
            if let dog = self.panelDog { self.feedDogTreat(dog) }
        }
        dogPanel.onBrush = { [unowned self] in
            if let dog = self.panelDog { self.brushDog(dog) }
        }
        dogPanel.onBellyRub = { [unowned self] in
            if let dog = self.panelDog { self.bellyRubDog(dog) }
        }
        dogPanel.onTrick = { [unowned self] in
            if let dog = self.panelDog { self.trainDogTrick(dog) }
        }
        dogPanel.onErrand = { [unowned self] e in self.run(e, for: self.panelDog) }
        dogPanel.onRename = { [unowned self] in
            if let dog = self.panelDog { self.renameDog(dog) }
        }
        room.dogs = dogRecords.map(makeDog)
    }

    func makeDog(_ r: DogRecord) -> Dog {
        let dog = Dog(record: r, room: room)
        dog.debugFast = options.debugFast
        dog.onClick = { [unowned self] dog in
            if dog.wantsWalk && !dog.isVisitor { self.startWalk(dog) } else if !self.dogClicked(dog) { dog.pet() }   // 做客的狗不带出去散步；连点两下 = 握手
        }
        dog.onRightClick = { [unowned self] dog in
            self.openPetPanel(dog, near: dog.spriteFrame)
        }
        return dog
    }

    /// 把每只狗现在的状态写回存档记录
    func syncDogRecords() {
        for dog in dogs {
            // 回来做客的狗不在 dogRecords 里，这里自然就跳过了（它的记录存在 save.givenAway）
            if let i = dogRecords.firstIndex(where: { $0.id == dog.id }) {
                fillDogRecord(&dogRecords[i], from: dog)
            }
        }
        save.dogs = dogRecords
    }

    /// 把一只狗现在的状态抄进它的记录
    func fillDogRecord(_ r: inout DogRecord, from dog: Dog) {
        r.name = dog.name
        r.walkNeed = dog.walkNeed
        r.mood = dog.mood
        r.bond = dog.bond
        r.needs = dog.needs
        r.traits = Array(dog.traits)
        r.tricks = Array(dog.learnedTricks)
        r.affinities = dog.affinities
    }

    // MARK: - 照顾与训练

    func feedDogTreat(_ dog: Dog) {
        dog.feedTreat()
        addFish(1)
        awardDailyCareBonusIfNeeded()
        completeWish(.pamperPet)
        if let i = dogRecords.firstIndex(where: { $0.id == dog.id }) {
            dogRecords[i].treatsFed = (dogRecords[i].treatsFed ?? 0) + 1
        }
        writeDiary(L10n.tr("Gave \(dog.name) a crunchy dog treat", "喂了\(dog.name)一块小零食", "餵了\(dog.name)一塊小零食"),
                   key: "dog-treat-\(dog.id)", every: 1800)
        persist()
    }

    func brushDog(_ dog: Dog) {
        dog.brushCoat()
        addFish(1)
        awardDailyCareBonusIfNeeded()
        completeWish(.pamperPet)
        if let i = dogRecords.firstIndex(where: { $0.id == dog.id }) {
            dogRecords[i].brushes = (dogRecords[i].brushes ?? 0) + 1
        }
        audioCues.play(.purr)
        writeDiary(L10n.tr("Brushed \(dog.name)'s coat until fluffy", "给\(dog.name)梳了毛，变得毛茸茸的", "給\(dog.name)梳了毛，變得毛茸茸的"),
                   key: "dog-brush-\(dog.id)", every: 1800)
        persist()
    }

    func bellyRubDog(_ dog: Dog) {
        dog.bellyRub()
        addFish(1)
        awardDailyCareBonusIfNeeded()
        completeWish(.pamperPet)
        writeDiary(L10n.tr("Gave \(dog.name) a happy belly rub", "给\(dog.name)揉了肚皮，尾巴摇个不停", "給\(dog.name)揉了肚皮，尾巴搖個不停"),
                   key: "dog-belly-\(dog.id)", every: 1800)
        persist()
    }

    func trainDogTrick(_ dog: Dog) {
        let result = dog.practiceTrick()
        addFish(result.newlyLearned ? 5 : 2)
        awardDailyCareBonusIfNeeded()
        completeWish(.pamperPet)
        audioCues.play(result.newlyLearned ? .chime : .bell)
        if result.newlyLearned {
            writeDiary(L10n.tr("\(dog.name) learned a new trick: \(result.trick.displayName)!",
                               "\(dog.name)学会了新技能：\(result.trick.displayName)！",
                               "\(dog.name)學會了新技能：\(result.trick.displayName)！"))
        } else {
            writeDiary(L10n.tr("\(dog.name) showed off \(result.trick.displayName)",
                               "\(dog.name)表演了\(result.trick.displayName)",
                               "\(dog.name)表演了\(result.trick.displayName)"),
                       key: "dog-trick-\(dog.id)", every: 1800)
        }
        checkMilestones()
        persist()
    }

    // MARK: - 领养

    var nextDogPrice: Int? {
        dogRecords.count < Self.dogPrices.count ? Self.dogPrices[dogRecords.count] : nil
    }

    func adoptDog() {
        guard hasRoom(forCat: false), let price = nextDogPrice, (save.fish ?? 0) >= price else { return }
        addFish(-price)
        let r = DogRecord(name: freshName(), look: nextDogLook)
        nextDogLook = .random()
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
    var dogMostWantingWalk: Dog? { dogs.filter { !$0.isOut && !$0.isVisitor }.max { $0.walkNeed < $1.walkNeed } }

    func startWalk(_ dog: Dog) {
        guard walk == nil, !dog.isOut, !dog.isVisitor else { return }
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
        dog.needs.finishWalk(fraction: part, completed: result.completed, fetches: result.fetches)
        dog.mood = min(1, dog.mood + 0.35 * part + 0.05 * Double(result.fetches))
        dog.bond = min(100, dog.bond + (result.completed ? 4 : 2 * part) + Double(min(result.fetches, 3)))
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
        checkMilestones()
        statusBar.refresh()
        persist()
        room.requestFrame()
    }

    // MARK: - 面板

    var panelDog: Dog? { dogs.first { $0.id == panelDogID } }

    private func bestFriendName(for dog: Dog) -> String? {
        guard let best = dog.affinities.max(by: { $0.value < $1.value }), best.value >= 0.2 else { return nil }
        if let cat = cats.first(where: { $0.id.uuidString == best.key }) { return cat.name }
        if let otherDog = dogs.first(where: { $0.id.uuidString == best.key }) { return otherDog.name }
        return nil
    }

    private func dogPanelInfo() -> DogPanelInfo? {
        guard let dog = panelDog else { return nil }
        // 自己家的狗在 dogRecords 里；回来做客的狗，记录临时放在 giveaway.visit 里
        let visitorRecord: DogRecord? = dog.isVisitor ? giveaway.visit?.dogRecord : nil
        guard let r = dogRecords.first(where: { $0.id == dog.id }) ?? visitorRecord else { return nil }
        let last = r.lastWalkAt.map { L10n.tr("last: \(Format.ago($0))", "上次：\(Format.ago($0))", "上次：\(Format.ago($0))") }
            ?? L10n.tr("never walked yet", "还没出去过", "還沒出去過")
        let traitsStr = dog.traits.map(\.displayName).sorted().joined(separator: L10n.isEnglish ? ", " : "、")
        let trickPart = L10n.tr("Tricks \(dog.learnedTricks.count)/\(DogTrick.allCases.count)",
                                "技能 \(dog.learnedTricks.count)/\(DogTrick.allCases.count)",
                                "技能 \(dog.learnedTricks.count)/\(DogTrick.allCases.count)")
        let friendLine = bestFriendName(for: dog).map {
            L10n.tr("Best pal: \($0)", "好朋友：\($0)", "好朋友：\($0)")
        }
        let walksLine: String = dog.isVisitor
            ? visitLine
            : L10n.tr("Walks: \(r.walks) · \(last)", "散过 \(r.walks) 次步 · \(last)", "散過 \(r.walks) 次步 · \(last)")
        let days = max(0, Int(Date().timeIntervalSince(r.adoptedAt) / 86400))
        let since: String = days == 0 ? L10n.tr("Moved in today", "今天搬来的", "今天搬來的")
            : L10n.tr("Home for \(days)d", "来家里 \(days) 天", "來家裡 \(days) 天")
        let fed = r.treatsFed ?? 0, brushed = r.brushes ?? 0
        let careLine = "\(since) · " + L10n.tr("Treats: \(fed) · Brushed: \(brushed)", "零食 \(fed) 次 · 梳毛 \(brushed) 次", "零食 \(fed) 次 · 梳毛 \(brushed) 次")
        return DogPanelInfo(name: dog.name, summary: "\(dog.look.summary) · \(dog.emotion.displayName)",
                            traitLine: "\(traitsStr) · \(trickPart)",
                            portrait: dog.book.portrait(),
                            walkNeed: dog.walkNeed, fullness: dog.needs.fullness,
                            play: dog.needs.play, hygiene: dog.needs.hygiene, energy: dog.needs.energy,
                            mood: dog.mood, bond: dog.bond,
                            walksLine: walksLine, careLine: careLine,
                            friendLine: friendLine,
                            canWalk: walk == nil && !dog.isOut && !dog.isVisitor,
                            errands: errands(for: dog),
                            canCare: walk == nil && !dog.isOut,
                            isVisitor: dog.isVisitor,
                            canGiveAway: GiveAwayRules.dogBlock(isVisitor: dog.isVisitor, isOut: dog.isOut,
                                                                residentPets: residentPetCount) == nil,
                            canTakeBack: dog.isVisitor && hasRoom(forCat: false))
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
        if full {
            detail = L10n.tr("You already have 4 dogs\n(at most 4 dogs)", "已经有 4 只狗了\n（狗最多 4 只）", "已經有 4 隻狗了\n（狗最多 4 隻）")
        } else {
            detail = L10n.tr("This one: \(nextDogLook.summary)\nWalk, train tricks & play!", "这一只：\(nextDogLook.summary)\n散步、梳毛、学技能都超开心", "這一隻：\(nextDogLook.summary)\n散步、梳毛、學技能都超開心")
        }
        return ShopItem(id: .dog, icon: DogArtBook(look: nextDogLook, base: room.art.palette).portrait(),
                        name: L10n.tr("Adopt a Puppy", "领养小狗", "領養小狗"), detail: detail,
                        levelText: "\(dogRecords.count)/\(Household.maxDogs)",
                        price: full ? nil : nextDogPrice,
                        buttonTitle: full ? L10n.tr("Home is full", "家里满了", "家裡滿了") : L10n.tr("Adopt", "领养", "領養"),
                        available: !full && nextDogPrice != nil)
    }

    // MARK: - 测试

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
