#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// 桌面上能单独藏起来的物件（宠物用自己的 id，不在这里）
enum DeskThing: Hashable {
    case tree, dogHouse, aquarium, cabinet, bowl, fountain, treats
    case home(PetHomeKind)
    case toy(ToyKind)

    /// 存档里的名字（见 SaveData.tucked）
    var key: String {
        switch self {
        case .tree: return "tree"
        case .dogHouse: return "dogHouse"
        case .aquarium: return "aquarium"
        case .cabinet: return "cabinet"
        case .bowl: return "bowl"
        case .fountain: return "fountain"
        case .treats: return "treats"
        case .home(let k): return "home-\(k.rawValue)"
        case .toy(let k): return "toy-\(k.rawValue)"
        }
    }

    var displayName: String {
        switch self {
        case .tree: return L10n.tr("Cat Tree", "猫爬架", "貓爬架")
        case .dogHouse: return L10n.tr("Dog House", "狗窝", "狗窩")
        case .aquarium: return L10n.tr("Fish Tank", "鱼缸", "魚缸")
        case .cabinet: return L10n.tr("Toy Cabinet", "玩具柜", "玩具櫃")
        case .bowl: return L10n.tr("Food Bowl", "猫粮碗", "貓糧碗")
        case .fountain: return L10n.tr("Water Fountain", "饮水机", "飲水機")
        case .treats: return L10n.tr("Treat Shelf", "猫条架", "貓條架")
        case .home(let k): return k.displayName
        case .toy(let k): return k.displayName
        }
    }
}

// 单个隐藏：只藏一只宠物或一样东西，菜单（猫爪）里"全部显示"一次都放回来。
//
// - 宠物藏起来 = 原地休息：不走动，也不会饿
// - 爬架、狗窝、小家藏起来以后宠物不会去用；碗和饮水机藏起来照样能吃能喝
extension Playroom {
    func isTucked(_ thing: DeskThing) -> Bool { !tucked.isEmpty && tucked.contains(thing.key) }
    func isTucked(_ pet: UUID) -> Bool { !tucked.isEmpty && tucked.contains(pet.uuidString) }

    /// 看得见的狗窝（藏起来了 = nil）
    var openDogHouse: DogHouse? { isTucked(.dogHouse) ? nil : dogHouse }

    /// 现在真的藏着几样（送走的宠物、已经拆掉的东西不算）
    var tuckedCount: Int {
        guard !tucked.isEmpty else { return 0 }
        var keys = Set<String>()
        for g in playGuests { keys.insert(g.guestID.uuidString) }
        var things: [DeskThing] = [.cabinet, .bowl, .fountain, .treats]
        if tree.pieces > 0 { things.append(.tree) }
        if dogHouse != nil { things.append(.dogHouse) }
        if aquarium != nil { things.append(.aquarium) }
        things += homes.map { .home($0.kind) }
        things += toys.map { .toy($0.kind) }
        keys.formUnion(things.map(\.key))
        return tucked.intersection(keys).count
    }
}
