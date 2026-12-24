import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

enum Accessory: String, Codable, CaseIterable {
    case redCollar
    case goldBell
    case bowTie
    case bandana
    case tinyCrown
    case knitScarf
    case leafHat
    case pixelGlasses
    case inkRibbon
    case santaSuit          // 圣诞限定：不卖，2026 年圣诞期间每人免费领一套（见 AppGift.swift）

    /// 限定的：商店里买不到，没领到就看不见
    var isLimited: Bool { self == .santaSuit }
    static var forSale: [Accessory] { allCases.filter { !$0.isLimited } }

    var displayName: String {
        switch self {
        case .redCollar: return L10n.tr("Red Collar", "红项圈", "紅項圈")
        case .goldBell: return L10n.tr("Gold Bell", "金铃铛", "金鈴鐺")
        case .bowTie: return L10n.tr("Bow Tie", "小领结", "小領結")
        case .bandana: return L10n.tr("Bandana", "三角巾", "三角巾")
        case .tinyCrown: return L10n.tr("Tiny Crown", "小皇冠", "小皇冠")
        case .knitScarf: return L10n.tr("Knit Scarf", "针织围巾", "針織圍巾")
        case .leafHat: return L10n.tr("Leaf Hat", "树叶帽", "樹葉帽")
        case .pixelGlasses: return L10n.tr("Pixel Glasses", "像素墨镜", "像素墨鏡")
        case .inkRibbon: return L10n.tr("Ink Ribbon", "水墨发带", "水墨髮帶")
        case .santaSuit: return L10n.tr("Santa Suit (Limited)", "圣诞服（限定）", "聖誕服（限定）")
        }
    }

    var price: Int {
        switch self {
        case .redCollar: return 35
        case .goldBell: return 45
        case .bowTie: return 55
        case .bandana: return 60
        case .leafHat: return 70
        case .knitScarf: return 80
        case .pixelGlasses: return 95
        case .inkRibbon: return 100
        case .tinyCrown: return 140
        case .santaSuit: return 0
        }
    }

    var isHeadpiece: Bool {
        switch self {
        case .tinyCrown, .leafHat, .pixelGlasses, .inkRibbon, .santaSuit: return true
        default: return false
        }
    }

    var primaryRGB: RGB {
        switch self {
        case .redCollar, .bowTie: return RGB(hex: 0xD94B5A)
        case .goldBell, .tinyCrown: return RGB(hex: 0xF2C14E)
        case .bandana: return RGB(hex: 0x4E8CD6)
        case .knitScarf: return RGB(hex: 0xE67E45)
        case .leafHat: return RGB(hex: 0x5DAE52)
        case .pixelGlasses: return RGB(hex: 0x262933)
        case .inkRibbon: return RGB(hex: 0x3D4652)
        case .santaSuit: return RGB(hex: 0xD6303C)
        }
    }

    var accentRGB: RGB {
        switch self {
        case .redCollar, .goldBell: return RGB(hex: 0xFFE27A)
        case .bowTie: return RGB(hex: 0xFAF0E6)
        case .bandana: return RGB(hex: 0x9BC7F5)
        case .knitScarf: return RGB(hex: 0xF7C68E)
        case .leafHat: return RGB(hex: 0x9EE08A)
        case .pixelGlasses: return RGB(hex: 0x8ED8F8)
        case .inkRibbon: return RGB(hex: 0xD8E1EB)
        case .santaSuit: return RGB(hex: 0xFFFFFF)
        case .tinyCrown: return RGB(hex: 0xFF5C7C)
        }
    }
}

/// 圣诞服的画法：身子和腿换成红衣服、白毛边，头上戴一顶帽子。每个姿势都用同一套，所以走路睡觉都穿着
enum SantaSuit {
    /// 这个部位穿的是什么；nil = 露出来的毛（头、耳朵、尾巴、脚掌）
    static func ink(_ region: Region, far: Bool) -> Ink? {
        switch region {
        case .chest, .belly: return .accessoryAccent
        case .back, .haunch, .leg: return far ? .yarnDark : .accessoryPrimary
        default: return nil
        }
    }

    /// 帽子：白毛边压在额头上，红帽子往一边耷拉，尖上一个白毛球。top = 头顶那一行
    static func drawHat(_ g: inout PixelGrid, c: Int, top: Int, big: Bool) {
        var hat = Part()
        let half = big ? 3 : 2
        let rows: [(ClosedRange<Int>, Int)] = big
            ? [((-2)...2, 1), ((-1)...3, 2), (0...4, 3), (2...5, 4)] : [((-1)...2, 1), (0...3, 2)]
        for (xs, dy) in rows { for x in xs { hat.add(c + x, top + dy, .accessoryPrimary) } }
        let tip = big ? (5, 2) : (4, 1)
        for dx in 0...1 { for dy in 0...1 { hat.add(c + tip.0 + dx, top + tip.1 + dy, .accessoryAccent) } }
        for x in -half...half { hat.add(c + x, top, .accessoryAccent) }
        g.stamp(hat, outline: .full)
    }
}
