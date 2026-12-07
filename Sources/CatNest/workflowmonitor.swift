import Foundation
#if canImport(AppKit) && !WINSHIM
import AppKit
#endif

enum WorkflowMode: String, Codable, CaseIterable {
    case normal
    case calm
    case hidden

    var displayName: String {
        switch self {
        case .normal: return L10n.tr("Normal", "正常", "正常")
        case .calm: return L10n.tr("Calm Corner", "安静模式", "安靜模式")
        case .hidden: return L10n.tr("Hidden", "隐藏", "隱藏")
        }
    }
}

enum WorkflowContext: Equatable {
    case normal
    case meeting
    case presentation
    case gaming
    case focus
    case quietHours

    var displayName: String {
        switch self {
        case .normal: return L10n.tr("Normal", "正常", "正常")
        case .meeting: return L10n.tr("Meeting", "会议中", "會議中")
        case .presentation: return L10n.tr("Presentation", "演示中", "簡報中")
        case .gaming: return L10n.tr("Gaming", "游戏中", "遊戲中")
        case .focus: return L10n.tr("Focus", "专注中", "專注中")
        case .quietHours: return L10n.tr("Quiet Hours", "夜间免打扰", "夜間免打擾")
        }
    }
}

struct WorkflowConfig: Codable, Equatable {
    var autoQuietMeetings: Bool = true
    var autoQuietPresentations: Bool = true
    var autoQuietGaming: Bool = true
    var quietAction: WorkflowMode = .calm
    var quietHoursEnabled: Bool = false
    var quietStartHour: Int = 23
    var quietEndHour: Int = 7
    var appRules: [String: WorkflowMode] = [:]

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        autoQuietMeetings = try c.decodeIfPresent(Bool.self, forKey: .autoQuietMeetings) ?? true
        autoQuietPresentations = try c.decodeIfPresent(Bool.self, forKey: .autoQuietPresentations) ?? true
        autoQuietGaming = try c.decodeIfPresent(Bool.self, forKey: .autoQuietGaming) ?? true
        quietAction = try c.decodeIfPresent(WorkflowMode.self, forKey: .quietAction) ?? .calm
        quietHoursEnabled = try c.decodeIfPresent(Bool.self, forKey: .quietHoursEnabled) ?? false
        quietStartHour = try c.decodeIfPresent(Int.self, forKey: .quietStartHour) ?? 23
        quietEndHour = try c.decodeIfPresent(Int.self, forKey: .quietEndHour) ?? 7
        appRules = try c.decodeIfPresent([String: WorkflowMode].self, forKey: .appRules) ?? [:]
    }
}

/// Evaluates macOS workflow context without requiring Accessibility or Screen Recording permissions.
enum WorkflowMonitor {
    static let meetingBundleIDs: Set<String> = [
        "us.zoom.xos",
        "com.microsoft.teams",
        "com.microsoft.teams2",
        "com.apple.FaceTime",
        "com.cisco.webexmeetingsapp",
        "com.obsproject.obs-studio",
        "com.apple.QuickTimePlayerX",
        "com.tencent.meeting",
        "com.bytedance.feishu.meeting"
    ]

    static let presentationBundleIDs: Set<String> = [
        "com.apple.iWork.Keynote",
        "com.microsoft.Powerpoint"
    ]

    static func isQuietHour(_ hour: Int, start: Int, end: Int) -> Bool {
        if start == end { return false }
        if start < end {
            return hour >= start && hour < end
        }
        return hour >= start || hour < end
    }

    static func evaluate(
        frontmostBundleID: String?,
        runningBundleIDs: Set<String>,
        hasFullscreen: Bool,
        hour: Int,
        config: WorkflowConfig,
        manualCalm: Bool
    ) -> (context: WorkflowContext, mode: WorkflowMode) {
        if manualCalm {
            return (.focus, .calm)
        }
        if let front = frontmostBundleID, let custom = config.appRules[front] {
            return (custom == .normal ? .normal : .focus, custom)
        }
        if config.autoQuietPresentations,
           let front = frontmostBundleID,
           presentationBundleIDs.contains(front),
           hasFullscreen {
            return (.presentation, config.quietAction == .normal ? .calm : config.quietAction)
        }
        if config.autoQuietMeetings,
           !meetingBundleIDs.isDisjoint(with: runningBundleIDs) {
            return (.meeting, config.quietAction == .normal ? .calm : config.quietAction)
        }
        if config.autoQuietGaming, hasFullscreen {
            return (.gaming, config.quietAction == .normal ? .calm : config.quietAction)
        }
        if config.quietHoursEnabled, isQuietHour(hour, start: config.quietStartHour, end: config.quietEndHour) {
            return (.quietHours, config.quietAction == .normal ? .calm : config.quietAction)
        }
        return (.normal, .normal)
    }

    @MainActor
    static func currentState(
        hasFullscreen: Bool,
        config: WorkflowConfig,
        manualCalm: Bool
    ) -> (context: WorkflowContext, mode: WorkflowMode, frontmostBundleID: String?) {
        #if canImport(AppKit) && !WINSHIM
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        let running = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        #else
        let front: String? = nil
        let running: Set<String> = []
        #endif
        let hour = Calendar.current.component(.hour, from: Date())
        let res = evaluate(
            frontmostBundleID: front,
            runningBundleIDs: running,
            hasFullscreen: hasFullscreen,
            hour: hour,
            config: config,
            manualCalm: manualCalm
        )
        return (res.context, res.mode, front)
    }
}
