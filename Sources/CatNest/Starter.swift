import Foundation

/// 开局选的第一只动物（全新存档时选一次，只能选一个）
enum StarterPet: String, Codable, CaseIterable {
    case cat, dog, snake, aquarium
}
