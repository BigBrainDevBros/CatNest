#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// 蛇的品种
enum SnakeSpecies: String, Codable, CaseIterable {
    case cornSnake, ballPython, milkSnake, greenTree
}

/// 一条蛇的存档记录（新加的字段都要给默认值，老存档才读得出来）
struct SnakeRecord: Codable {
    var id = UUID()
    var name: String
    var species: SnakeSpecies
    var adoptedAt = Date()

    static func random(name: String) -> SnakeRecord {
        SnakeRecord(name: name, species: SnakeSpecies.allCases.randomElement() ?? .cornSnake)
    }
}

/// 桌面上的一条蛇（这里先只占个位置，样子和动作后面补上）
@MainActor
final class Snake {
    let id: UUID
    var name: String
    unowned let room: Playroom

    init(record: SnakeRecord, room: Playroom) {
        id = record.id
        name = record.name
        self.room = room
    }
}
