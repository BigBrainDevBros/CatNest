import Foundation

enum RoomTheme: String, Codable, CaseIterable {
    case classicWood
    case inkBamboo
    case pastelStudio
    case nightLantern
    case christmas
    case sakura
    case ocean
    case starryNight

    var displayName: String {
        switch self {
        case .classicWood: return L10n.tr("Classic Wood", "原木经典", "原木經典")
        case .inkBamboo: return L10n.tr("Ink & Bamboo", "水墨竹影", "水墨竹影")
        case .pastelStudio: return L10n.tr("Pastel Studio", "奶油画室", "奶油畫室")
        case .nightLantern: return L10n.tr("Night Lantern", "夜灯暖居", "夜燈暖居")
        case .christmas: return L10n.tr("Christmas Cabin", "圣诞小屋", "聖誕小屋")
        case .sakura: return L10n.tr("Sakura", "樱花", "櫻花")
        case .ocean: return L10n.tr("Ocean", "海洋", "海洋")
        case .starryNight: return L10n.tr("Starry Night", "星空", "星空")
        }
    }

    var price: Int {
        switch self {
        case .classicWood: return 0
        case .inkBamboo: return 120
        case .pastelStudio: return 140
        case .nightLantern: return 160
        case .christmas: return 160
        case .sakura: return 150
        case .ocean: return 150
        case .starryNight: return 180
        }
    }

    var woodHex: UInt32 {
        switch self {
        case .classicWood: return 0xB07A4F
        case .inkBamboo: return 0x5B7A5E
        case .pastelStudio: return 0xD8A7B1
        case .nightLantern: return 0x6A4C3E
        case .christmas: return 0x8E4B36
        case .sakura: return 0xC98F8A
        case .ocean: return 0x4F86A6
        case .starryNight: return 0x4C4A80
        }
    }

    var paletteOverrides: [(Ink, RGB)] {
        switch self {
        case .classicWood:
            return [
                (.wood, RGB(hex: 0xB07A4F)), (.woodDark, RGB(hex: 0x7E5131)), (.woodLight, RGB(hex: 0xD29A68)),
                (.shelf, RGB(hex: 0x4A3020)), (.shelfDark, RGB(hex: 0x2E1E14)), (.slot, RGB(hex: 0x5C3D26)),
                (.cloth, RGB(hex: 0xE8D7B0)), (.clothDark, RGB(hex: 0xB8A27A)), (.knob, RGB(hex: 0xF2C14E)),
            ]
        case .inkBamboo:
            return [
                (.wood, RGB(hex: 0x5B7A5E)), (.woodDark, RGB(hex: 0x3A5240)), (.woodLight, RGB(hex: 0x82A684)),
                (.shelf, RGB(hex: 0x29382E)), (.shelfDark, RGB(hex: 0x1B2620)), (.slot, RGB(hex: 0x35493C)),
                (.cloth, RGB(hex: 0xDDE5D5)), (.clothDark, RGB(hex: 0xAEBFA6)), (.knob, RGB(hex: 0xE5D39E)),
            ]
        case .pastelStudio:
            return [
                (.wood, RGB(hex: 0xD8A7B1)), (.woodDark, RGB(hex: 0xB07B88)), (.woodLight, RGB(hex: 0xF0CCD4)),
                (.shelf, RGB(hex: 0x7A5763)), (.shelfDark, RGB(hex: 0x593E48)), (.slot, RGB(hex: 0x916B78)),
                (.cloth, RGB(hex: 0xFFF2E6)), (.clothDark, RGB(hex: 0xE2CBB8)), (.knob, RGB(hex: 0xFFE29A)),
            ]
        case .nightLantern:
            return [
                (.wood, RGB(hex: 0x6A4C3E)), (.woodDark, RGB(hex: 0x432E25)), (.woodLight, RGB(hex: 0x8F6855)),
                (.shelf, RGB(hex: 0x2B1E1A)), (.shelfDark, RGB(hex: 0x1A1210)), (.slot, RGB(hex: 0x3D2A24)),
                (.cloth, RGB(hex: 0xE6C28A)), (.clothDark, RGB(hex: 0xB88E56)), (.knob, RGB(hex: 0xFFBC42)),
            ]
        case .christmas:
            return [
                (.wood, RGB(hex: 0x8E4B36)), (.woodDark, RGB(hex: 0x5F2E22)), (.woodLight, RGB(hex: 0xB5694D)),
                (.shelf, RGB(hex: 0x3A2019)), (.shelfDark, RGB(hex: 0x26140F)), (.slot, RGB(hex: 0x4E2C22)),
                (.cloth, RGB(hex: 0xF4E9DA)), (.clothDark, RGB(hex: 0xCDB9A2)), (.knob, RGB(hex: 0xF2C14E)),
            ]
        case .sakura:
            return [
                (.wood, RGB(hex: 0xC98F8A)), (.woodDark, RGB(hex: 0x9A6360)), (.woodLight, RGB(hex: 0xE8B8B0)),
                (.shelf, RGB(hex: 0x6B4448)), (.shelfDark, RGB(hex: 0x4A2E32)), (.slot, RGB(hex: 0x825A5E)),
                (.cloth, RGB(hex: 0xFFF0F2)), (.clothDark, RGB(hex: 0xE6C6CC)), (.knob, RGB(hex: 0xFFB7C9)),
            ]
        case .ocean:
            return [
                (.wood, RGB(hex: 0x4F86A6)), (.woodDark, RGB(hex: 0x345F7C)), (.woodLight, RGB(hex: 0x7DB3CE)),
                (.shelf, RGB(hex: 0x24465C)), (.shelfDark, RGB(hex: 0x173141)), (.slot, RGB(hex: 0x32596F)),
                (.cloth, RGB(hex: 0xE4F3F5)), (.clothDark, RGB(hex: 0xB4D2D8)), (.knob, RGB(hex: 0xFFD98A)),
            ]
        case .starryNight:
            return [
                (.wood, RGB(hex: 0x4C4A80)), (.woodDark, RGB(hex: 0x312F58)), (.woodLight, RGB(hex: 0x706DAE)),
                (.shelf, RGB(hex: 0x211F3D)), (.shelfDark, RGB(hex: 0x15142A)), (.slot, RGB(hex: 0x2E2C52)),
                (.cloth, RGB(hex: 0xDAD6F2)), (.clothDark, RGB(hex: 0xA9A3D0)), (.knob, RGB(hex: 0xFFE066)),
            ]
        }
    }
}
