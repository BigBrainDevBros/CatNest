import Foundation

/// 身体各部分的尺寸，单位是"像素格"。
struct Dims {
    let bodyW: Int     // 身体长度
    let bodyH: Int     // 身体高度
    let legH: Int      // 腿长
    let headW: Int     // 头宽（用奇数，脸才能左右对称）
    let headH: Int     // 头高
    let tailLen: Int   // 尾巴长度
    let legW: Int      // 腿有几格宽（描边另算）
    let paws: Bool     // 脚底往前多一格，像小脚掌
}

/// 成长阶段。按"陪伴时长"决定：奶猫 0–10 小时，小猫 10–40 小时，成年 40 小时以上。
enum LifeStage: Int, CaseIterable {
    case kitten, young, adult

    init(companionSeconds seconds: TimeInterval) {
        let hours = seconds / 3600
        if hours < 10 {
            self = .kitten
        } else if hours < 40 {
            self = .young
        } else {
            self = .adult
        }
    }

    /// 解析命令行参数 --preview-stage kitten|young|adult
    init?(argument: String) {
        switch argument {
        case "kitten": self = .kitten
        case "young": self = .young
        case "adult": self = .adult
        default: return nil
        }
    }

    var displayName: String {
        switch self {
        case .kitten: return L10n.tr("Kitten", "奶猫", "奶貓")
        case .young: return L10n.tr("Young", "小猫", "小貓")
        case .adult: return L10n.tr("Adult", "成年猫", "成年貓")
        }
    }

    var next: LifeStage? { LifeStage(rawValue: rawValue + 1) }

    /// 长到下一阶段需要的累计陪伴小时数
    var nextStageHours: Double? {
        switch self {
        case .kitten: return 10
        case .young: return 40
        case .adult: return nil
        }
    }

    /// 体型逐级变大：奶猫头大身子小，成年猫身体更长、腿更长
    var dims: Dims {
        switch self {
        // 奶猫和小猫腿细、带小脚掌；成年猫身子大，腿粗一点（2 格）比例才对
        case .kitten: return Dims(bodyW: 9, bodyH: 5, legH: 2, headW: 9, headH: 7, tailLen: 5, legW: 1, paws: true)
        case .young: return Dims(bodyW: 12, bodyH: 6, legH: 3, headW: 9, headH: 7, tailLen: 7, legW: 1, paws: true)
        case .adult: return Dims(bodyW: 16, bodyH: 7, legH: 4, headW: 11, headH: 8, tailLen: 9, legW: 2, paws: false)
        }
    }

    /// 走路速度（点/秒）
    var walkSpeed: CGFloat {
        switch self {
        case .kitten: return 38
        case .young: return 46
        case .adult: return 52
        }
    }

    /// 有多爱睡觉（行为随机选择时的权重）。奶猫最能睡。
    var sleepiness: Double {
        switch self {
        case .kitten: return 16
        case .young: return 11
        case .adult: return 9
        }
    }
}
