// Sources/CatNest/themes.swift — Themes implementation.

import Foundation

enum RoomTheme: String, Codable, CaseIterable {
    case classicWood
    case inkBamboo
    case pastelStudio
    case nightLantern

    var displayName: String {
        switch self {
        case .classicWood: return L10n.tr("Classic Wood", "原木经典", "原木經典")
        case .inkBamboo: return L10n.tr("Ink & Bamboo", "水墨竹影", "水墨竹影")
        case .pastelStudio: return L10n.tr("Pastel Studio", "奶油画室", "奶油畫室")
        case .nightLantern: return L10n.tr("Night Lantern", "夜灯暖居", "夜燈暖居")
        }
    }

    var price: Int {
        switch self {
        case .classicWood: return 0
        case .inkBamboo: return 120
        case .pastelStudio: return 140
        case .nightLantern: return 160
        }
    }

    var woodHex: UInt32 {
        switch self {
        case .classicWood: return 0xB07A4F
        case .inkBamboo: return 0x5B7A5E
        case .pastelStudio: return 0xD8A7B1
        case .nightLantern: return 0x6A4C3E
        }
    }
}
