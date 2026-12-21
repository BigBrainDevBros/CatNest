// Sources/CatNest/CompanionClock.swift — Companionclock implementation.

import Foundation

/// 陪伴时长计时器：只在"App 开着 + Mac 没睡眠"时走。
///
/// 用的是 `systemUptime`（系统清醒时间）：Mac 睡眠时这个时钟本身就停着，
/// 所以就算漏掉了睡眠通知，也不会把睡觉的时间算进去。
final class CompanionClock {
    private var banked: TimeInterval = 0
    private var runningSince: TimeInterval?

    private var uptime: TimeInterval { ProcessInfo.processInfo.systemUptime }

    func start(from seconds: TimeInterval) {
        banked = seconds
        runningSince = uptime
    }

    /// Mac 要睡了：把这一段结算掉，暂停
    func pause() {
        banked = total
        runningSince = nil
    }

    /// Mac 醒了：重新开始计
    func resume() {
        if runningSince == nil { runningSince = uptime }
    }

    var total: TimeInterval {
        banked + (runningSince.map { max(0, uptime - $0) } ?? 0)
    }
}
