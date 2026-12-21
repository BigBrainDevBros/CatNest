// Sources/CatNest/FocusTimer.swift — Focustimer implementation.

import Foundation

/// Workflow-safe Pomodoro deep-work session state machine.
/// Keeps pets calm and silent during focus blocks without stealing window focus.
struct FocusSession: Equatable {
    static let defaultDurationSeconds: TimeInterval = 25 * 60
    static let rewardFish: Int = 15

    var isActive: Bool = false
    var durationSeconds: TimeInterval = defaultDurationSeconds
    var remainingSeconds: TimeInterval = 0
    var completedCount: Int = 0

    mutating func start(minutes: Int = 25) {
        let clamped = max(1, min(180, minutes))
        durationSeconds = TimeInterval(clamped * 60)
        remainingSeconds = durationSeconds
        isActive = true
    }

    mutating func stop() {
        isActive = false
        remainingSeconds = 0
    }

    /// Advances the focus timer by `dt` seconds. Returns `true` on the tick that finishes the session.
    @discardableResult
    mutating func tick(dt: TimeInterval) -> Bool {
        guard isActive, dt > 0 else { return false }
        remainingSeconds = max(0, remainingSeconds - dt)
        if remainingSeconds <= 0 {
            isActive = false
            completedCount += 1
            return true
        }
        return false
    }

    var remainingLabel: String? {
        guard isActive else { return nil }
        let mins = Int(ceil(remainingSeconds / 60))
        if mins <= 1 {
            return L10n.tr("< 1m", "不到 1 分钟", "不到 1 分鐘")
        }
        return L10n.tr("\(mins)m", "\(mins) 分钟", "\(mins) 分鐘")
    }
}
