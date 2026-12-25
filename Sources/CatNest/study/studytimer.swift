import Foundation

/// 学习模式的计时：学 25 分钟 → 休息 5 分钟 → 再学 25 分钟……一直循环，直到你关掉。
///
/// 用的是真实时间（Date），所以电脑睡一会儿再醒来，时间也是对的。
/// 这里只管算时间，木牌长什么样在 StudyClock.swift，宠物怎么配合在 AppStudy.swift。
struct StudyTimer: Equatable {
    enum Phase: String {
        case ready      // 木牌挂好了，等你摇一摇才开始
        case study      // 学习中（宠物安静陪着）
        case rest       // 休息中
    }

    static let studySeconds: TimeInterval = 25 * 60
    static let restSeconds: TimeInterval = 5 * 60
    static let rewardFish = 15                      // 学完一轮奖励的小鱼干

    var studyLength: TimeInterval = studySeconds    // 一段学习多长（--debug-study 会改短）
    var restLength: TimeInterval = restSeconds      // 一段休息多长
    private(set) var phase: Phase = .ready
    private(set) var endsAt: Date?                  // 这一段几点结束（暂停时是 nil）
    private(set) var pausedLeft: TimeInterval?      // 暂停时还剩几秒
    private(set) var rounds = 0                     // 学完了几轮

    var isPaused: Bool { pausedLeft != nil }
    /// 正在学习（没暂停）：宠物要安静
    var isStudying: Bool { phase == .study && !isPaused }

    /// 这一段一共多长
    var length: TimeInterval { phase == .rest ? restLength : studyLength }

    /// 还剩几秒
    func remaining(at now: Date) -> TimeInterval {
        if let left = pausedLeft { return left }
        guard let end = endsAt else { return length }
        return max(0, end.timeIntervalSince(now))
    }

    /// 这一段走了多少（0 到 1），木牌下面的进度条用
    func progress(at now: Date) -> Double {
        guard phase != .ready else { return 0 }
        return 1 - remaining(at: now) / length
    }

    /// 摇一摇木牌：开始学习
    mutating func start(at now: Date) {
        guard phase == .ready else { return }
        phase = .study
        endsAt = now.addingTimeInterval(studyLength)
        pausedLeft = nil
    }

    mutating func pause(at now: Date) {
        guard phase != .ready, !isPaused else { return }
        pausedLeft = remaining(at: now)
        endsAt = nil
    }

    mutating func resume(at now: Date) {
        guard let left = pausedLeft else { return }
        endsAt = now.addingTimeInterval(left)
        pausedLeft = nil
    }

    /// 时间到了就换下一段。返回刚刚结束的是哪一段（没到时间返回 nil）。
    /// 电脑睡了很久也只往前走一段，不会一下子跳好几轮。
    mutating func advance(at now: Date) -> Phase? {
        guard !isPaused, let end = endsAt, now >= end else { return nil }
        let finished = phase
        switch phase {
        case .study:
            rounds += 1
            phase = .rest
            endsAt = now.addingTimeInterval(restLength)
        case .rest:
            phase = .study
            endsAt = now.addingTimeInterval(studyLength)
        case .ready:
            return nil
        }
        return finished
    }

    /// 跳过这一段（休息不想休了 / 这一轮不学了）：直接换下一段，学习没学完不算一轮
    mutating func skip(at now: Date) {
        switch phase {
        case .ready:
            start(at: now)
        case .study:
            phase = .rest
            endsAt = now.addingTimeInterval(restLength)
            pausedLeft = nil
        case .rest:
            phase = .study
            endsAt = now.addingTimeInterval(studyLength)
            pausedLeft = nil
        }
    }

    /// 木牌上要显示的东西
    func face(at now: Date, blink: Bool) -> StudyFace {
        StudyFace(phase: phase, seconds: Int(remaining(at: now).rounded(.up)), progress: progress(at: now),
                  paused: isPaused, rounds: rounds, blink: blink)
    }

    /// 菜单里显示的剩余时间，比如"12 分钟"
    func remainingLabel(at now: Date) -> String {
        let mins = Int(ceil(remaining(at: now) / 60))
        if mins <= 1 { return L10n.tr("< 1m", "不到 1 分钟", "不到 1 分鐘") }
        return L10n.tr("\(mins)m", "\(mins) 分钟", "\(mins) 分鐘")
    }
}
