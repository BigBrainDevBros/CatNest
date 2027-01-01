import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// 地上的一座建筑（爬架、狗窝、鱼缸、小家、游乐屋）：摆位置时用
struct Building {
    var id: String
    var x: Double
    var item: TidyLayout.Item
    var place: @MainActor (CGFloat, Floor) -> Void
}

/// 一次摆法的快照，用来放回原样
struct LayoutSnapshot {
    /// 地面一样宽：每样东西原来存的位置，一点不差地放回去
    var exact: @MainActor () -> Void
    /// 地面换了：按在地面上的比例放
    var scaled: @MainActor (Floor) -> Void
    var ground: Floor

    @MainActor func restore(on g: Floor) {
        if abs((g.maxX - g.minX) - (ground.maxX - ground.minX)) < 1 { exact() } else { scaled(g) }
    }
}

extension Playroom {
    /// 建筑的一格像素画多大
    var buildingPixel: CGFloat { CatCanvas.pixelSize * buildingScale }

    /// 地上所有的建筑
    var buildings: [Building] {
        var list: [Building] = []
        if tree.exists {
            // 爬架自己限制了离两边的距离（左 19 格、右 23 格），按这个算才不会被它自己挤回去
            let t: CatTree = tree, p = Double(t.ps)
            list.append(Building(id: "tree", x: Double(t.pos.x),
                                 item: .init(left: 19 * p, right: 23 * p, height: Double(t.frame.height))) { x, g in t.place(centerX: x, ground: g) })
        }
        if let h = openDogHouse {
            let w = Double(h.halfWidth)
            list.append(Building(id: "dogHouse", x: Double(h.pos.x),
                                 item: .init(left: w, right: w, height: Double(h.frame.height))) { x, g in h.place(centerX: x, ground: g) })
        }
        if let a = aquarium, !isTucked(.aquarium) {
            let w = Double(a.halfWidth)
            list.append(Building(id: "aquarium", x: Double(a.pos.x),
                                 item: .init(left: w, right: w, height: Double(a.frame.height))) { x, g in a.place(centerX: x, ground: g) })
        }
        for h in homes where !h.kind.hangs && !isTucked(.home(h.kind)) {
            let w = Double(h.halfWidth)
            list.append(Building(id: h.kind.rawValue, x: Double(h.pos.x),
                                 item: .init(left: w, right: w, height: Double(h.frame.height))) { x, g in h.place(centerX: x, ground: g) })
        }
        return list
    }

    private var isDraggingBuilding: Bool {
        tree.isDragged || dogHouse?.isDragged == true || aquarium?.isDragged == true || homes.contains(where: { !$0.kind.hangs && $0.isDragged })
    }

    /// 地面、有哪些建筑、多大：这些变了就要重新摆
    private func layoutKey(_ list: [Building]) -> String {
        let g = ground
        return "\(Int(g.minX))|\(Int(g.maxX))|\(isEnlarged)|\(neatMode)|"
            + list.map { "\($0.id):\(Int(($0.item.width / Double(buildingScale)).rounded()))" }.sorted().joined(separator: ",")
    }

    /// 每帧算好地面以后看一眼：进出全屏小屋时放大 / 缩小建筑；整理时东西变了就重新归位
    func syncLayout(previousGround old: Floor) {
        guard ground.maxX > ground.minX else { return }
        let enlarge = Desk.roomFrame != nil
        if enlarge != isEnlarged {
            if enlarge {
                if !neatMode, old.maxX > old.minX { roomRestore = snapshotLayout(on: old) }
                isEnlarged = true
            } else {
                isEnlarged = false
                buildingScale = 1
                if neatMode {
                    if let r = roomRestore { neatRestore = r }      // 在小屋里才开始整理：退出时回到桌面上的摆法
                } else {
                    roomRestore?.restore(on: ground)
                }
                roomRestore = nil
            }
            layoutDone = ""
        }
        guard isEnlarged || neatMode, !isDraggingBuilding else { return }
        var list = buildings
        let key = layoutKey(list)
        guard key != layoutDone else { return }
        layoutDone = key
        if isEnlarged {
            let k = Double(buildingScale)
            let total = list.reduce(0) { $0 + $1.item.width } / k
            let tall = (list.map(\.item.height).max() ?? 0) / k
            let ceiling = Double(Desk.roomFrame?.height ?? 0) * 0.62
            buildingScale = CGFloat(TidyLayout.roomScale(totalWidth: total, tallest: tall, ground: Double(ground.maxX - ground.minX),
                                                         ceiling: ceiling, pixel: Double(CatCanvas.pixelSize)))
            list = buildings
        }
        if neatMode { arrangeTwoSides(list) } else { arrangeEvenly(list) }
        for c in cats { c.requestFrame() }
        requestFrame()
    }

    /// 整理时：往两边归位
    private func arrangeTwoSides(_ list: [Building]) {
        let xs = TidyLayout.twoSides(list.map(\.item), minX: Double(ground.minX), maxX: Double(ground.maxX),
                                     gap: Double(4 * CatCanvas.pixelSize))
        for (b, x) in zip(list, xs) { b.place(CGFloat(x), ground) }
        neatGap = NeatBeds.widestGap(zip(list, xs).map { ($1 - $0.item.left, $1 + $0.item.right) },
                                     minX: Double(ground.minX), maxX: Double(ground.maxX))
    }

    /// 菜单里的"整理"：建筑摆整齐，地上的玩具收进柜子。摆好就一直这样，不会自己放回去
    func tidyUp() {
        guard ground.maxX > ground.minX, !isDraggingBuilding else { return }
        toysToStore = toys.filter { !$0.inCabinet && !$0.isTucked }
        neatToys = []                               // 安静模式收进去的也留在柜子里
        neatStored = []
        if isEnlarged {
            layoutDone = ""                         // 全屏小屋有自己的摆法：下一帧重新排
        } else {
            arrangeTwoSides(buildings)
            if neatMode { neatRestore = snapshotLayout(on: ground) }
        }
        let hanging = homes.filter { $0.kind.hangs && $0.placed && !isTucked(.home($0.kind)) }.sorted { $0.pos.x < $1.pos.x }
        let items = hanging.map { TidyLayout.Item(left: Double($0.halfWidth), right: Double($0.halfWidth)) }
        if let top = hanging.first?.ground, let xs = TidyLayout.centers(items, minX: Double(top.minX), maxX: Double(top.maxX)) {
            for (h, x) in zip(hanging, xs) { h.place(centerX: CGFloat(x), ground: top) }
        }
        requestFrame()
        Log.debug("整理：建筑摆整齐，收 \(toysToStore.count) 个玩具")
    }

    /// 把要收的玩具放进柜子。有宠物正在玩的等它玩完（每帧看一眼）；你拿起来的就不收了
    func storeTidiedToys() {
        toysToStore.removeAll { toy in
            if toy.inCabinet || toy.heldByUser || toy.isTucked { return true }
            guard toy.isOnFloor, !toy.occupied, toy.claimedBy == nil else { return false }
            store(toy, slot: nil)
            return true
        }
    }

    /// 全屏小屋：按现在的左右顺序均匀排开
    private func arrangeEvenly(_ list: [Building]) {
        let sorted = list.sorted { $0.x < $1.x }
        let items = sorted.map(\.item)
        let lo = Double(ground.minX), hi = Double(ground.maxX)
        guard let xs = TidyLayout.centers(items, minX: lo, maxX: hi) else {
            arrangeTwoSides(list)                       // 放不下：往两边叠一点
            return
        }
        for (b, x) in zip(sorted, xs) { b.place(CGFloat(x), ground) }
    }

    /// 现在每样东西在哪
    func snapshotLayout(on from: Floor) -> LayoutSnapshot {
        let spots = buildings.map { ($0, NeatRules.fraction(of: CGFloat($0.x), on: from)) }
        let t: CatTree = tree, treeAt = t.offset
        let house = dogHouse, houseAt = house?.state.offsetX
        let tank = aquarium, tankAt = tank?.state.offsetX
        let homeAt = homes.filter { !$0.kind.hangs }.map { ($0, $0.state.offsetX) }
        return LayoutSnapshot(exact: {
            t.offset = treeAt
            house?.state.offsetX = houseAt
            tank?.state.offsetX = tankAt
            for (h, x) in homeAt { h.state.offsetX = x }
        }, scaled: { g in
            guard g.maxX > g.minX else { return }
            for (b, f) in spots { b.place(NeatRules.x(at: f, on: g), g) }
        }, ground: from)
    }

    /// 存档时用：建筑先当作还在原来的地方，存完马上换回来（中间不会画，屏幕上看不出来）
    func withOriginalLayout(_ save: () -> Void) {
        guard let original = neatRestore ?? roomRestore else { save(); return }
        let now = snapshotLayout(on: ground)
        original.exact()
        save()
        now.exact()
    }
}
