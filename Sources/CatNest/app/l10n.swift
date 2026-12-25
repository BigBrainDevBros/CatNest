// Sources/CatNest/L10n.swift — L10N implementation.

import Foundation

/// Supported UI languages for CatNest. `.auto` follows the system locale.
enum AppLanguage: String, Codable, CaseIterable {
    case auto = "auto"
    case en = "en"
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"

    var menuTitle: String {
        switch self {
        case .auto: return L10n.tr("Follow System", "跟随系统", "跟隨系統")
        case .en: return "English"
        case .zhHans: return "简体中文"
        case .zhHant: return "繁體中文"
        }
    }
}

/// Centralized localization helper with automatic OS locale detection and manual override support.
enum L10n {
    private static let defaultsKey = "CatNest.language"

    /// Manual user override. When `.auto`, `active` resolves from the operating system locale.
    static var override: AppLanguage = {
        if let raw = UserDefaults.standard.string(forKey: defaultsKey),
           let parsed = AppLanguage(rawValue: raw) {
            return parsed
        }
        return .auto
    }() {
        didSet {
            UserDefaults.standard.set(override.rawValue, forKey: defaultsKey)
        }
    }

    /// Effective display language (`.en`, `.zhHans`, or `.zhHant`).
    static var active: AppLanguage {
        override == .auto ? resolveSystemLanguage() : override
    }

    static var isEnglish: Bool { active == .en }

    /// Resolves the best matching language from system locale identifiers.
    /// Chinese (`zh*`) maps to `.zhHant` (Taiwan/Hong Kong/Macau/Hant) or `.zhHans`;
    /// all other locales fall back to `.en`.
    static func resolveSystemLanguage(
        preferredLanguages: [String] = Locale.preferredLanguages,
        currentIdentifier: String = Locale.current.identifier
    ) -> AppLanguage {
        let candidates = preferredLanguages.isEmpty ? [currentIdentifier] : preferredLanguages
        for raw in candidates {
            let norm = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
                .replacingOccurrences(of: "_", with: "-")
            guard !norm.isEmpty else { continue }
            if norm == "zh" || norm.hasPrefix("zh-") {
                if norm.contains("hant") || norm.contains("-tw") || norm.contains("-hk") || norm.contains("-mo") {
                    return .zhHant
                }
                return .zhHans
            }
            return .en
        }
        return .en
    }

    static func tr(_ en: String, _ zhHans: String, _ zhHant: String? = nil) -> String {
        switch active {
        case .en: return en
        case .zhHans, .auto: return zhHans
        case .zhHant: return zhHant ?? zhHans
        }
    }
}
