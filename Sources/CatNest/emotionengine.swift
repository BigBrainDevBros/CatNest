import Foundation

enum Emotion: String, Codable, CaseIterable {
    case content
    case curious
    case playful
    case affectionate
    case drowsy
    case mischievous
    case startled
    case proud

    var displayName: String {
        switch self {
        case .content: return L10n.tr("Content", "惬意", "愜意")
        case .curious: return L10n.tr("Curious", "好奇", "好奇")
        case .playful: return L10n.tr("Playful", "贪玩", "貪玩")
        case .affectionate: return L10n.tr("Affectionate", "依恋", "依戀")
        case .drowsy: return L10n.tr("Drowsy", "犯困", "犯睏")
        case .mischievous: return L10n.tr("Mischievous", "调皮", "調皮")
        case .startled: return L10n.tr("Startled", "受惊", "受驚")
        case .proud: return L10n.tr("Proud", "得意", "得意")
        }
    }
}

enum Quirk: String, Codable, CaseIterable {
    case nightOwl
    case earlyBird
    case windowWatcher
    case boxObsessed
    case sunSeeker
    case keyboardSupervisor

    var displayName: String {
        switch self {
        case .nightOwl: return L10n.tr("Night Owl", "夜猫子", "夜貓子")
        case .earlyBird: return L10n.tr("Early Bird", "早起鸟", "早起鳥")
        case .windowWatcher: return L10n.tr("Window Watcher", "窗台哨兵", "窗台哨兵")
        case .boxObsessed: return L10n.tr("Box Obsessed", "纸箱狂热", "紙箱狂熱")
        case .sunSeeker: return L10n.tr("Sun Seeker", "追光者", "追光者")
        case .keyboardSupervisor: return L10n.tr("Keyboard Supervisor", "键盘监工", "鍵盤監工")
        }
    }
}

enum AffinityTier: String, Equatable {
    case rival
    case acquaintance
    case buddy
    case bestFriend
    case family

    var displayName: String {
        switch self {
        case .rival: return L10n.tr("Frenemy", "欢喜冤家", "歡喜冤家")
        case .acquaintance: return L10n.tr("Acquaintance", "点头之交", "點頭之交")
        case .buddy: return L10n.tr("Buddy", "好伙伴", "好夥伴")
        case .bestFriend: return L10n.tr("Best Friend", "挚友", "摯友")
        case .family: return L10n.tr("Family", "家人", "家人")
        }
    }

    static func from(score: Double, isFamily: Bool = false) -> AffinityTier {
        if isFamily || score >= 0.75 { return .family }
        if score >= 0.5 { return .bestFriend }
        if score >= 0.2 { return .buddy }
        if score < -0.15 { return .rival }
        return .acquaintance
    }
}

struct OwnerHabits: Codable, Equatable {
    var hourlyActivity: [Int] = Array(repeating: 0, count: 24)
    var strokeCount: Int = 0
    var bellyRubCount: Int = 0
    var tapCount: Int = 0
    var preferredApps: [String] = []

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let hours = try c.decodeIfPresent([Int].self, forKey: .hourlyActivity) ?? []
        hourlyActivity = hours.count == 24 ? hours : Array(repeating: 0, count: 24)
        strokeCount = try c.decodeIfPresent(Int.self, forKey: .strokeCount) ?? 0
        bellyRubCount = try c.decodeIfPresent(Int.self, forKey: .bellyRubCount) ?? 0
        tapCount = try c.decodeIfPresent(Int.self, forKey: .tapCount) ?? 0
        preferredApps = try c.decodeIfPresent([String].self, forKey: .preferredApps) ?? []
    }

    mutating func recordHour(_ hour: Int) {
        guard (0..<24).contains(hour) else { return }
        hourlyActivity[hour] += 1
    }

    mutating func recordApp(_ bundleID: String) {
        guard !bundleID.isEmpty else { return }
        if let idx = preferredApps.firstIndex(of: bundleID) {
            preferredApps.remove(at: idx)
        }
        preferredApps.insert(bundleID, at: 0)
        if preferredApps.count > 8 { preferredApps.removeLast(preferredApps.count - 8) }
    }

    var peakHour: Int? {
        guard let maxVal = hourlyActivity.max(), maxVal > 0 else { return nil }
        return hourlyActivity.firstIndex(of: maxVal)
    }

    var prefersBellyRub: Bool { bellyRubCount > strokeCount + tapCount }
    var prefersStroke: Bool { strokeCount >= bellyRubCount && strokeCount >= tapCount && strokeCount > 0 }
}

struct BehaviorBias {
    var play: Double = 1.0
    var sleep: Double = 1.0
    var social: Double = 1.0
    var window: Double = 1.0
    var curiosity: Double = 1.0
}

enum EmotionEngine {
    static func evaluate(
        needs: Needs,
        traits: Set<Trait>,
        quirk: Quirk?,
        hour: Int,
        recentlyStartled: Bool = false,
        recentlyPraised: Bool = false
    ) -> (emotion: Emotion, bias: BehaviorBias) {
        var bias = BehaviorBias()

        if quirk == .nightOwl && (hour >= 21 || hour < 4) {
            bias.play *= 1.35
            bias.sleep *= 0.65
        } else if quirk == .earlyBird && (5...10).contains(hour) {
            bias.play *= 1.3
            bias.sleep *= 0.7
        }
        if quirk == .windowWatcher { bias.window *= 1.5 }
        if quirk == .keyboardSupervisor { bias.curiosity *= 1.4 }

        if traits.contains(.curious) { bias.curiosity *= 1.4; bias.window *= 1.25 }
        if traits.contains(.independent) { bias.social *= 0.6; bias.window *= 1.3 }
        if traits.contains(.zen) { bias.sleep *= 1.25; bias.play *= 0.85 }
        if traits.contains(.collector) { bias.play *= 1.25 }

        let emotion: Emotion
        if recentlyStartled {
            emotion = .startled
            bias.sleep *= 0.7
            bias.window *= 0.5
        } else if needs.isSleepy {
            emotion = .drowsy
            bias.sleep *= 1.4
            bias.play *= 0.5
        } else if recentlyPraised {
            emotion = .proud
            bias.social *= 1.3
        } else if needs.isHyper && (traits.contains(.playful) || traits.contains(.lively)) {
            emotion = .playful
            bias.play *= 1.45
        } else if needs.mood > 0.78 && (traits.contains(.clingy) || needs.level >= 3) {
            emotion = .affectionate
            bias.social *= 1.4
            bias.curiosity *= 1.25
        } else if traits.contains(.curious) || quirk == .windowWatcher {
            emotion = .curious
            bias.curiosity *= 1.3
        } else if needs.isHyper && traits.contains(.lively) {
            emotion = .mischievous
            bias.play *= 1.3
        } else {
            emotion = .content
        }

        return (emotion, bias)
    }
}
