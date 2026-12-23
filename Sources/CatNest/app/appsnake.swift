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

/// AppDelegate 里和蛇有关的东西放在这一个小盒子里（扩展里不能加新的存储属性）
@MainActor
final class SnakeKeeper {
    var panel: SnakePanelController?
    var panelSnakeID: UUID?
    var nextSpecies: SnakeSpecies = SnakeSpecies.allCases.randomElement() ?? .cornSnake   // 商店里下一条是什么蛇
    var registered = false                  // 已经把蛇登记成猫的好奇点了
}

/// 养蛇的规则：领养、喂零食、改名、存档。
/// 蛇本身在 Snake.swift，它的动作在 SnakeActs.swift，右键面板在 SnakePanel.swift。
extension AppDelegate {

    var ownedSnakes: [Snake] { room.snakes.filter { !$0.isTemporary } }

    // MARK: - 启动、存档

    func setupSnakes() {
        if !snakeKeeper.registered {
            snakeKeeper.registered = true
            // 每条蛇（和它蜕下的皮）都是猫的好奇点：猫会远远地来看
            room.attractionSources.append { [weak room] in
                room?.snakes.flatMap { $0.attractions } ?? []
            }
            // 开局选了蛇：马上把它放到桌面上，教程也指着它
            starterChosenHooks.append { [unowned self] pet in
                if pet == .snake { self.syncSnakeRecords() }
            }
            starterFrames[.snake] = { [unowned self] in self.room.snakes.first?.spriteFrame }
        }
        let panel = SnakePanelController()
        panel.infoProvider = { [unowned self] in self.snakePanelInfo() }
        panel.onFeed = { [unowned self] in
            if let snake = self.panelSnake { self.feedSnake(snake) }
        }
        panel.onErrand = { [unowned self] e in self.run(e, for: self.panelSnake) }
        panel.onPet = { [unowned self] in self.panelSnake?.pet() }
        panel.onRename = { [unowned self] in
            if let snake = self.panelSnake { self.renameSnake(snake) }
        }
        snakeKeeper.panel = panel

        let saved = Array((save.snakes ?? []).prefix(SnakeRules.maxSnakes))
        room.snakes = saved.map(makeSnake)
        // --debug-snake：每个品种临时来一条（不存档）
        if options.debugSnake {
            for species in SnakeSpecies.allCases {
                let snake = makeSnake(SnakeRecord(name: freshSnakeName(), species: species))
                snake.isTemporary = true
                snake.nextShedAt = CACurrentMediaTime() + .random(in: 30...90)
                room.snakes.append(snake)
            }
        }
        snakeKeeper.nextSpecies = SnakeRules.suggestSpecies(owned: saved.map(\.species))
    }

    func makeSnake(_ r: SnakeRecord) -> Snake {
        let snake = Snake(record: r, room: room)
        snake.onClick = { snake in snake.pet() }
        snake.onRightClick = { [unowned self] snake in
            self.infoPanel.close()
            self.shop.close()
            self.dogPanel.close()
            self.snakeKeeper.panelSnakeID = snake.id
            self.snakeKeeper.panel?.show(near: snake.spriteFrame)
        }
        snake.onShed = { [unowned self] snake in
            self.writeDiary(L10n.tr("\(snake.name) shed its skin and looks shiny and new",
                                    "\(snake.name)蜕了一次皮，亮晶晶的像新的一样",
                                    "\(snake.name)蛻了一次皮，亮晶晶的像新的一樣"),
                            key: "snake-shed-\(snake.id)", every: 1800)
        }
        return snake
    }

    /// 存档前：把桌面上的蛇写回 save.snakes。
    /// 存档里有、桌面上还没有的蛇（比如开局选了蛇）先放出来，这样别处直接改 save.snakes 也不会丢
    func syncSnakeRecords() {
        guard let room else { return }
        for r in save.snakes ?? [] where !room.snakes.contains(where: { $0.id == r.id }) {
            guard ownedSnakes.count < SnakeRules.maxSnakes else { break }
            room.snakes.append(makeSnake(r))
        }
        let list = ownedSnakes.map(\.record)
        if !(list.isEmpty && save.snakes == nil) { save.snakes = list }
    }

    // MARK: - 照顾

    func feedSnake(_ snake: Snake) {
        guard snake.feedTreat() else { return }         // 吃饱了：不要
        addFish(1)
        awardDailyCareBonusIfNeeded()
        completeWish(.pamperPet)
        writeDiary(L10n.tr("Gave \(snake.name) a tiny treat. Gulp!", "喂了\(snake.name)一小块零食，咕嘟一口吞下去了",
                           "餵了\(snake.name)一小塊零食，咕嘟一口吞下去了"),
                   key: "snake-treat-\(snake.id)", every: 1800)
        persist()
    }

    /// 给蛇改名
    func renameSnake(_ snake: Snake) {
        let typed = askText(
            title: L10n.tr("Rename \(snake.name)", "给 \(snake.name) 改名", "給 \(snake.name) 改名"),
            message: L10n.tr("Up to 12 characters.", "最多 8 个字。", "最多 8 個字。"),
            text: snake.name,
            ok: L10n.tr("Rename", "改名", "改名"),
            cancel: L10n.tr("Cancel", "取消", "取消"))
        guard let typed else { return }
        let name = String(typed.trimmingCharacters(in: .whitespacesAndNewlines).prefix(L10n.isEnglish ? 12 : 8))
        guard !name.isEmpty, name != snake.name else { return }
        Log.debug("蛇 \(snake.name) 改名叫 \(name)")
        snake.name = name
        snake.pet()
        persist()
    }

    // MARK: - 面板

    var panelSnake: Snake? { room.snakes.first { $0.id == snakeKeeper.panelSnakeID } }

    private func snakePanelInfo() -> SnakePanelInfo? {
        guard let snake = panelSnake else { return nil }
        let days = max(0, Int(Date().timeIntervalSince(snake.adoptedAt) / 86400))
        let since: String = days == 0 ? L10n.tr("Adopted today", "今天领养的", "今天領養的")
            : L10n.tr("Adopted \(days)d ago", "领养了 \(days) 天", "領養了 \(days) 天")
        let line = "\(since) · " + L10n.tr("Treats: \(snake.treatsFed) · Sheds: \(snake.sheds)",
                                          "零食 \(snake.treatsFed) 次 · 蜕皮 \(snake.sheds) 次",
                                          "零食 \(snake.treatsFed) 次 · 蛻皮 \(snake.sheds) 次")
        let count = ownedSnakes.count
        let countLine = L10n.tr("Snakes at home: \(count)/\(SnakeRules.maxSnakes)", "家里的蛇：\(count)/\(SnakeRules.maxSnakes)",
                                "家裡的蛇：\(count)/\(SnakeRules.maxSnakes)")
        return SnakePanelInfo(name: snake.name, summary: "\(snake.species.displayName) · \(snake.moodText)",
                              line: line, countLine: countLine, portrait: snake.book.portrait(),
                              mood: snake.mood, fullness: snake.fullness, bond: snake.bond,
                              errands: errands(for: snake))
    }

    // MARK: - 领养

    /// 起一个没人用过的名字（猫、狗、别的蛇、送走的宠物都不重名）
    func freshSnakeName() -> String {
        var used = Set(records.map(\.name) + dogRecords.map(\.name))
        used.formUnion(room.snakes.map(\.name))
        used.formUnion((save.snakes ?? []).map(\.name))
        used.formUnion(givenNames)
        used.formUnion((save.tigers ?? []).map(\.name) + room.critters.map(\.name))
        if let n = stray?.record.name { used.insert(n) }
        let pool = SaveData.localizedNames
        let n = room.snakes.count + 1
        return pool.filter { !used.contains($0) }.randomElement()
            ?? L10n.tr("Noodle \(n)", "小面条\(n)", "小麵條\(n)")
    }

    func adoptSnake() {
        let owned = ownedSnakes.count
        guard let price = SnakeRules.price(owned: owned), (save.fish ?? 0) >= price else { return }
        addFish(-price)
        let r = SnakeRecord(name: freshSnakeName(), species: snakeKeeper.nextSpecies)
        room.snakes.append(makeSnake(r))
        snakeKeeper.nextSpecies = SnakeRules.suggestSpecies(owned: ownedSnakes.map(\.species))
        writeDiary(L10n.tr("You adopted a little snake: \(r.name) (\(r.species.displayName))",
                           "你领养了一条小蛇：\(r.name)（\(r.species.displayName)）",
                           "你領養了一條小蛇：\(r.name)（\(r.species.displayName)）"))
        Log.debug("领养了小蛇 \(r.name)（\(r.species.displayName)），现在 \(ownedSnakes.count) 条")
        statusBar.refresh()
        persist()
        room.requestFrame()
    }

    /// 商店里的"领养小蛇"卡片
    func snakeShopItem() -> ShopItem {
        let owned = ownedSnakes.count
        let price = SnakeRules.price(owned: owned)
        let full = price == nil
        let next = snakeKeeper.nextSpecies
        let detail: String = full
            ? L10n.tr("You already have \(SnakeRules.maxSnakes) snakes", "已经有 \(SnakeRules.maxSnakes) 条蛇了", "已經有 \(SnakeRules.maxSnakes) 條蛇了")
            : L10n.tr("This one: \(next.displayName)\nCoils up, naps & flicks its tongue",
                      "这一条：\(next.displayName)\n会盘起来睡觉、吐小舌头",
                      "這一條：\(next.displayName)\n會盤起來睡覺、吐小舌頭")
        // 商店开着时每秒刷新一次：图标画一次就记住
        let iconKey = "snake-\(next.rawValue)"
        let icon = shopIconCache[iconKey] ?? SnakeArtBook(species: next, base: room.art.palette).portrait()
        if let icon { shopIconCache[iconKey] = icon }
        return ShopItem(id: .snake, icon: icon,
                        name: L10n.tr("Adopt a Snake", "领养小蛇", "領養小蛇"), detail: detail,
                        levelText: "\(owned)/\(SnakeRules.maxSnakes)",
                        price: price,
                        buttonTitle: full ? L10n.tr("Home is full", "家里满了", "家裡滿了") : L10n.tr("Adopt", "领养", "領養"),
                        available: !full)
    }
}
