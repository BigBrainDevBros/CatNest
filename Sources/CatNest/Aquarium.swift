#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// 鱼缸里能养的水生动物
enum AquaSpecies: String, Codable, CaseIterable {
    case goldfish, clownfish, orca, axolotl
}

/// 鱼缸里的一只水生动物
struct AquaCreature: Codable {
    var id = UUID()
    var name: String
    var species: AquaSpecies
    var adoptedAt = Date()
}

/// 鱼缸的存档（nil = 还没有鱼缸）
struct AquariumState: Codable {
    var level = 1
    var offsetX: Double? = nil          // 你拖动过的话，离默认位置多远
    var creatures: [AquaCreature] = []

    /// 开局选了"鱼缸"时送的：一个小鱼缸和两条金鱼
    static func starter(names: [String]) -> AquariumState {
        let a = names.first ?? "Bubbles", b = names.dropFirst().first ?? "Goldie"
        return AquariumState(creatures: [AquaCreature(name: a, species: .goldfish),
                                         AquaCreature(name: b, species: .goldfish)])
    }
}

/// 桌面上的鱼缸（这里先只占个位置，样子和水里的动物后面补上）
@MainActor
final class Aquarium {
    unowned let room: Playroom
    var state: AquariumState

    init(room: Playroom, state: AquariumState) {
        self.room = room
        self.state = state
    }
}
