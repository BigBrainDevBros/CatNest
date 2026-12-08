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
        }
    }

    var isHeadpiece: Bool {
        switch self {
        case .tinyCrown, .leafHat, .pixelGlasses, .inkRibbon: return true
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
        case .tinyCrown: return RGB(hex: 0xFF5C7C)
        }
    }
}
