import Foundation

/// Personality traits tailored for dogs, driving autonomous choices and social style.
enum DogTrait: String, Codable, CaseIterable, Hashable {
    case loyal
    case goofy
    case energetic
    case gentle
    case curious
    case foodie
    case protective
    case cuddly

    var displayName: String {
        switch self {
        case .loyal: return L10n.tr("Loyal", "忠诚", "忠誠")
        case .goofy: return L10n.tr("Goofy", "憨萌", "憨萌")
        case .energetic: return L10n.tr("Energetic", "活力四射", "活力四射")
        case .gentle: return L10n.tr("Gentle", "温柔", "溫柔")
        case .curious: return L10n.tr("Curious", "好奇宝宝", "好奇寶寶")
        case .foodie: return L10n.tr("Foodie", "小吃货", "小吃貨")
        case .protective: return L10n.tr("Protective", "小卫士", "小衛士")
        case .cuddly: return L10n.tr("Cuddly", "爱贴贴", "愛貼貼")
        }
    }

    static func randomPair() -> [DogTrait] {
        Array(allCases.shuffled().prefix(2))
    }
}

/// Tricks a dog can learn and perform as bond grows.
enum DogTrick: String, Codable, CaseIterable, Hashable {
    case sit
    case paw
    case spin
    case playBow
    case rollOver

    var displayName: String {
        switch self {
        case .sit: return L10n.tr("Sit", "坐下", "坐下")
        case .paw: return L10n.tr("Shake Paw", "握手", "握手")
        case .spin: return L10n.tr("Spin", "转圈圈", "轉圈圈")
        case .playBow: return L10n.tr("Play Bow", "行礼鞠躬", "行禮鞠躬")
        case .rollOver: return L10n.tr("Roll Over", "翻肚皮", "翻肚皮")
        }
    }

    var requiredBond: Double {
        switch self {
        case .sit: return 0
        case .paw: return 5
        case .spin: return 15
        case .playBow: return 30
        case .rollOver: return 50
        }
    }

    var pose: DogPose {
        switch self {
        case .sit: return .sit
        case .paw: return .trickPaw
        case .spin: return .spin
        case .playBow: return .playBow
        case .rollOver: return .bellyUp
        }
    }
}

/// Distinct dog care needs. Non-punishing design with gentle floors.
struct DogNeeds: Codable, Equatable {
    var fullness = 0.8
    var energy = 0.85
    var hygiene = 0.8
    var play = 0.75
    var walkNeed = 0.8

    enum Pace { case sleeping, active, idle }

    var isHungry: Bool { fullness < 0.3 }
    var isTired: Bool { energy < 0.25 }
    var needsBrush: Bool { hygiene < 0.35 }
    var wantsPlay: Bool { play < 0.35 }
    var wantsWalk: Bool { walkNeed >= 0.7 }
    var isHyper: Bool { energy > 0.75 && play > 0.4 }

    init(fullness: Double = 0.8, energy: Double = 0.85, hygiene: Double = 0.8, play: Double = 0.75, walkNeed: Double = 0.8) {
        self.fullness = fullness
        self.energy = energy
        self.hygiene = hygiene
        self.play = play
        self.walkNeed = walkNeed
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        fullness = try c.decodeIfPresent(Double.self, forKey: .fullness) ?? fullness
        energy = try c.decodeIfPresent(Double.self, forKey: .energy) ?? energy
        hygiene = try c.decodeIfPresent(Double.self, forKey: .hygiene) ?? hygiene
        play = try c.decodeIfPresent(Double.self, forKey: .play) ?? play
        walkNeed = try c.decodeIfPresent(Double.self, forKey: .walkNeed) ?? walkNeed
    }

    mutating func tick(dt: Double, pace: Pace, traits: Set<DogTrait>, debugFast: Bool = false) {
        let hungerRate = traits.contains(.foodie) ? 1.25 : 1.0
        let walkRate = traits.contains(.energetic) ? 1.25 : (traits.contains(.gentle) ? 0.85 : 1.0)
        let playRate = traits.contains(.goofy) || traits.contains(.energetic) ? 1.2 : 1.0

        fullness = max(0.1, fullness - (dt * hungerRate) / (7 * 3600))
        hygiene = max(0.15, hygiene - dt / (14 * 3600))
        play = max(0.1, play - (dt * playRate) / (5 * 3600))
        walkNeed = min(1.0, walkNeed + (dt * walkRate) / (debugFast ? 90 : 5 * 3600))

        switch pace {
        case .sleeping:
            energy = min(1.0, energy + dt / (7 * 60))
        case .active:
            energy = max(0.05, energy - dt / (14 * 60))
        case .idle:
            energy = max(0.05, energy - dt / (95 * 60))
        }
    }

    mutating func feedTreat() {
        fullness = min(1.0, fullness + 0.42)
        energy = min(1.0, energy + 0.08)
    }

    mutating func brushCoat() {
        hygiene = min(1.0, hygiene + 0.5)
    }

    mutating func playSession(amount: Double = 0.35) {
        play = min(1.0, play + amount)
        energy = max(0.08, energy - 0.06)
    }

    mutating func finishWalk(fraction: Double, completed: Bool, fetches: Int) {
        walkNeed = completed ? 0.0 : max(0.0, walkNeed - fraction)
        play = min(1.0, play + 0.35 * fraction + 0.08 * Double(fetches))
        energy = max(0.15, energy - 0.18 * fraction)
        hygiene = max(0.2, hygiene - 0.08 * fraction)
    }
}

struct DogDecisionBias: Equatable {
    var play: Double = 1.0
    var rest: Double = 1.0
    var social: Double = 1.0
    var curiosity: Double = 1.0
    var trick: Double = 1.0
}

enum DogEmotionEngine {
    static func evaluate(
        needs: DogNeeds,
        mood: Double,
        traits: Set<DogTrait>,
        hour: Int
    ) -> (emotion: Emotion, bias: DogDecisionBias) {
        var bias = DogDecisionBias()
        let phase = DayPhase.from(hour: hour)

        switch phase {
        case .dawn:
            bias.play *= 1.2
            bias.curiosity *= 1.15
        case .morning:
            bias.play *= 1.15
            bias.curiosity *= 1.1
        case .midday:
            bias.social *= 1.1
        case .afternoon:
            bias.play *= 1.1
            bias.social *= 1.15
        case .dusk:
            bias.play *= 1.15
            bias.social *= 1.2
        case .lateNight:
            bias.rest *= 1.5
            bias.play *= 0.65
        }

        if traits.contains(.energetic) {
            bias.play *= 1.4
            bias.rest *= 0.75
        }
        if traits.contains(.goofy) {
            bias.play *= 1.3
            bias.trick *= 1.35
        }
        if traits.contains(.gentle) {
            bias.rest *= 1.25
            bias.social *= 1.2
        }
        if traits.contains(.curious) {
            bias.curiosity *= 1.45
        }
        if traits.contains(.cuddly) || traits.contains(.loyal) {
            bias.social *= 1.35
        }

        if needs.isTired {
            bias.rest *= 2.0
            bias.play *= 0.35
            return (.drowsy, bias)
        }
        if needs.wantsWalk || needs.wantsPlay || needs.isHyper {
            bias.play *= 1.35
            return (.playful, bias)
        }
        if mood > 0.82 && (traits.contains(.cuddly) || traits.contains(.loyal)) {
            bias.social *= 1.3
            return (.affectionate, bias)
        }
        if traits.contains(.curious) && mood > 0.55 {
            return (.curious, bias)
        }
        if mood > 0.75 && traits.contains(.protective) {
            return (.proud, bias)
        }
        return (.content, bias)
    }

    /// Selects the next trick a dog can learn given its bond, or returns nil if all eligible tricks are learned.
    static func nextLearnableTrick(bond: Double, learned: Set<DogTrick>) -> DogTrick? {
        DogTrick.allCases.first { !learned.contains($0) && bond >= $0.requiredBond }
    }
}
