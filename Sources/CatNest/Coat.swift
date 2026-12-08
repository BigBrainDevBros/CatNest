import Foundation

// MARK: - 颜色小工具

/// 一个 RGB 颜色，每个分量 0...1。
struct RGB: Equatable {
    var r: Double
    var g: Double
    var b: Double

    init(_ r: Double, _ g: Double, _ b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    /// 用 0xRRGGBB 十六进制写颜色，比如 RGB(hex: 0xF0A04B)
    init(hex: UInt32) {
        self.init(Double((hex >> 16) & 0xFF) / 255,
                  Double((hex >> 8) & 0xFF) / 255,
                  Double(hex & 0xFF) / 255)
    }

    /// 整体变亮 / 变暗（f < 1 变暗）
    func scaled(_ f: Double) -> RGB {
        RGB(min(r * f, 1), min(g * f, 1), min(b * f, 1))
    }

    /// 亮度，用来判断是不是深色猫
    var luminance: Double { 0.2126 * r + 0.7152 * g + 0.0722 * b }

    var bytes: (UInt8, UInt8, UInt8) {
        (UInt8((r * 255).rounded()), UInt8((g * 255).rounded()), UInt8((b * 255).rounded()))
    }
}

// MARK: - 毛色"基因"

/// 底色。rawValue（比如 "orange"）会原样写进存档 JSON，所以以后别随便改名。
enum FurColor: String, Codable, CaseIterable {
    case black, gray, orange, cream, chocolate

    var displayName: String {
        switch self {
        case .black: return L10n.tr("Black", "黑色", "黑色")
        case .gray: return L10n.tr("Blue Gray", "蓝灰色", "藍灰色")
        case .orange: return L10n.tr("Orange", "橘色", "橘色")
        case .cream: return L10n.tr("Cream", "奶油色", "奶油色")
        case .chocolate: return L10n.tr("Chocolate", "巧克力色", "巧克力色")
        }
    }

    /// 底色本身
    var rgb: RGB {
        switch self {
        case .black: return RGB(hex: 0x3D3A44)
        case .gray: return RGB(hex: 0x8D97A8)
        case .orange: return RGB(hex: 0xF0A04B)
        case .cream: return RGB(hex: 0xF4DBB0)
        case .chocolate: return RGB(hex: 0x8C5B3A)
        }
    }

    /// 虎斑条纹的颜色（比底色深一点）
    var stripeRGB: RGB {
        switch self {
        case .black: return RGB(hex: 0x2A2830)
        case .gray: return RGB(hex: 0x667085)
        case .orange: return RGB(hex: 0xC46F2A)
        case .cream: return RGB(hex: 0xDDAE76)
        case .chocolate: return RGB(hex: 0x603C25)
        }
    }
}

enum CoatPattern: String, Codable, CaseIterable {
    case solid, tabby, spotted, tuxedo, calico, colorpoint

    var displayName: String {
        switch self {
        case .solid: return L10n.tr("Solid", "纯色", "純色")
        case .tabby: return L10n.tr("Tabby", "虎斑", "虎斑")
        case .spotted: return L10n.tr("Spotted", "豹纹点点", "豹紋點點")
        case .tuxedo: return L10n.tr("Tuxedo", "礼服", "禮服")
        case .calico: return L10n.tr("Calico", "三花", "三花")
        case .colorpoint: return L10n.tr("Colorpoint", "重点色", "重點色")
        }
    }
}

enum EyeColor: String, Codable, CaseIterable {
    case standard, amber, emerald, sky, odd

    var displayName: String {
        switch self {
        case .standard: return L10n.tr("Classic", "经典", "經典")
        case .amber: return L10n.tr("Amber", "琥珀", "琥珀")
        case .emerald: return L10n.tr("Emerald", "翡翠绿", "翡翠綠")
        case .sky: return L10n.tr("Sky Blue", "天空蓝", "天空藍")
        case .odd: return L10n.tr("Odd-Eyed", "异瞳", "異瞳")
        }
    }
}

enum EarStyle: String, Codable, CaseIterable {
    case pointed, folded
}

enum TailStyle: String, Codable, CaseIterable {
    case standard, fluffy, bobtail
}

/// 一只猫的毛色参数。v0.1 只有三个"基因"，现在支持可选的 Genetics 2.0 扩展字段（向后兼容老存档）。
struct Coat: Codable, Equatable {
    var base: FurColor
    var tabby: Bool             // 是否虎斑
    var whiteSpotting: Double   // 白斑程度：0 = 没有，1 = 几乎全白
    var pattern: CoatPattern? = nil
    var eyeColor: EyeColor? = nil
    var earStyle: EarStyle? = nil
    var tailStyle: TailStyle? = nil

    var effectivePattern: CoatPattern {
        pattern ?? (tabby ? .tabby : .solid)
    }

    static func random() -> Coat {
        let isTabby = Bool.random()
        let pat: CoatPattern = isTabby ? ([.tabby, .spotted].randomElement() ?? .tabby) : ([.solid, .tuxedo, .calico, .colorpoint].randomElement() ?? .solid)
        return Coat(base: FurColor.allCases.randomElement()!,
                    tabby: isTabby,
                    whiteSpotting: [0, 0, 0, 0.15, 0.3, 0.5, 0.7, 0.9].randomElement()!,
                    pattern: pat,
                    eyeColor: EyeColor.allCases.randomElement(),
                    earStyle: Double.random(in: 0..<1) < 0.18 ? .folded : .pointed,
                    tailStyle: Double.random(in: 0..<1) < 0.2 ? [.fluffy, .bobtail].randomElement() : .standard)
    }

    /// 遗传：小猫的毛色从爸爸妈妈那里来，带一点随机变异。
    static func inherit(_ a: Coat, _ b: Coat) -> Coat {
        var base = Bool.random() ? a.base : b.base
        if Double.random(in: 0..<1) < 0.1 { base = FurColor.allCases.randomElement()! }
        let tabbyChance = (a.tabby && b.tabby) ? 0.9 : ((a.tabby || b.tabby) ? 0.5 : 0.1)
        let isTabby = Double.random(in: 0..<1) < tabbyChance
        let white = min(1, max(0, (a.whiteSpotting + b.whiteSpotting) / 2 + .random(in: -0.15...0.15)))
        let pat = Bool.random() ? a.effectivePattern : b.effectivePattern
        let eye = Bool.random() ? (a.eyeColor ?? .standard) : (b.eyeColor ?? .standard)
        let ear = Bool.random() ? (a.earStyle ?? .pointed) : (b.earStyle ?? .pointed)
        let tail = Bool.random() ? (a.tailStyle ?? .standard) : (b.tailStyle ?? .standard)
        return Coat(base: base, tabby: isTabby, whiteSpotting: (white * 100).rounded() / 100,
                    pattern: pat, eyeColor: eye, earStyle: ear, tailStyle: tail)
    }

    /// 给人看的描述，比如"橘色虎斑 · 少量白斑"
    var summary: String {
        let pat = effectivePattern
        var s = base.displayName + (pat == .solid ? "" : (L10n.isEnglish ? " \(pat.displayName)" : pat.displayName))
        let w = whiteSpotting
        if w >= 0.85 {
            s += L10n.tr(" · Almost White", " · 几乎全白", " · 幾乎全白")
        } else if w >= 0.55 {
            s += L10n.tr(" · Heavy White", " · 大面积白斑", " · 大面積白斑")
        } else if w >= 0.3 {
            s += L10n.tr(" · Medium White", " · 中等白斑", " · 中等白斑")
        } else if w >= 0.1 {
            s += L10n.tr(" · Light White", " · 少量白斑", " · 少量白斑")
        }
        return s
    }
}

// MARK: - 调色板

/// 把"颜料编号"(Ink) 翻译成真正的颜色。
/// 像素图里只记录"这里是底色 / 条纹 / 白色……"，换毛色时只要换调色板。
struct Palette {
    private var table: [RGB]

    init(coat: Coat, accessory: Accessory? = nil) {
        let base = coat.base.rgb
        let dark = base.luminance < 0.35          // 深色猫：眼睛用亮黄色才看得见
        var t = [RGB](repeating: RGB(0, 0, 0), count: Ink.allCases.count)
        func set(_ ink: Ink, _ c: RGB) { t[Int(ink.rawValue)] = c }

        set(.outline, dark ? RGB(hex: 0x16131A) : RGB(hex: 0x2B2228))
        set(.base, base)
        set(.stripe, coat.base.stripeRGB)
        set(.shade, base.scaled(0.84))            // 远处的腿稍微暗一点，有立体感
        set(.white, RGB(hex: 0xFAF7F2))
        set(.whiteShade, RGB(hex: 0xDCD6CC))
        set(.eye, dark ? RGB(hex: 0xE9C46A) : RGB(hex: 0x2B2228))
        set(.lid, dark ? RGB(hex: 0x8A8494) : RGB(hex: 0x2B2228))
        set(.nose, RGB(hex: 0xE7849A))
        set(.innerEar, RGB(hex: 0xEFA3B0))
        set(.blush, RGB(hex: 0xF5B3BC))
        set(.tongue, RGB(hex: 0xF0617F))
        set(.bowl, RGB(hex: 0x4F86C6))
        set(.bowlDark, RGB(hex: 0x3866A3))
        set(.bowlRim, RGB(hex: 0x8DB6E6))
        set(.food, RGB(hex: 0xA8642E))
        set(.foodLight, RGB(hex: 0xD08A48))
        set(.heart, RGB(hex: 0xFF5C7C))
        set(.heartLight, RGB(hex: 0xFFC2CE))
        set(.zzz, RGB(hex: 0xD6DEF7))
        // 玩具和家具（不随毛色变化）
        let fixed: [(Ink, UInt32)] = [
            (.yarn, 0xE5677D), (.yarnDark, 0xB9445C), (.yarnLight, 0xF6A3B2),
            (.gold, 0xF2C14E), (.goldDark, 0xC48A1E), (.goldLight, 0xFFE9A6),
            (.mouseGray, 0x9C9AA5), (.mouseDark, 0x6E6C78), (.pink, 0xF29BB0),
            (.wood, 0xB07A4F), (.woodDark, 0x7E5131), (.woodLight, 0xD29A68), (.knob, 0xF2C14E),
            (.feather1, 0x8E6CE0), (.feather2, 0x4CC3B5), (.feather3, 0xF06A9B),
            (.laserBody, 0x3A3F4B), (.laserRed, 0xFF3B3B), (.laserGlow, 0xFF9A9A),
            (.cardboard, 0xC99B62), (.cardboardDark, 0x9C7244), (.cardboardLight, 0xE2BE8A),
            (.sisal, 0xD8C29A), (.sisalDark, 0xA88F63),
            (.fishBlue, 0x5AA9E6), (.fishOrange, 0xF39A3D), (.fishLight, 0xCFE8FA),
            (.leaf, 0x6FBF5B), (.leafDark, 0x3E8A3A), (.cloth, 0xE8D7B0), (.clothDark, 0xB8A27A),
            (.plastic, 0x57A0D3), (.plasticDark, 0x3A73A0), (.bubble, 0xBFE9FF), (.bubbleShine, 0xFFFFFF),
            (.shelf, 0x4A3020), (.shelfDark, 0x2E1E14), (.slot, 0x5C3D26), (.sparkle, 0xFFE066), (.note, 0x6A5AD0),
            // 小狗（白色博美）
            (.fur, 0xFFFBF3), (.furShade, 0xEADCC6), (.furCream, 0xF6DDB8), (.dogNose, 0x4A3530),
            (.collar, 0xE0414F), (.collarTag, 0xF2C14E),
            // 遛狗的草地
            (.sky, 0x9FD4F5), (.skyLight, 0xC9E8FA), (.cloud, 0xFFFFFF), (.cloudShade, 0xDCEEFA),
            (.hill, 0x8CCB7A), (.hillDark, 0x6CB264), (.grass, 0x79C25B), (.grassDark, 0x58A447), (.grassLight, 0x9AD872),
            (.dirt, 0xD8B98A), (.dirtDark, 0xBF9C6C), (.flowerY, 0xFFD447), (.flowerW, 0xFFF8F0), (.flowerP, 0xF59AC0),
            (.trunk, 0x8A5A3B), (.trunkDark, 0x6A4129), (.ball, 0xD7F05A), (.ballLine, 0xF8FFE0),
        ]
        for (ink, hex) in fixed { set(ink, RGB(hex: hex)) }
        set(.accessoryPrimary, accessory?.primaryRGB ?? RGB(hex: 0xD94B5A))
        set(.accessoryAccent, accessory?.accentRGB ?? RGB(hex: 0xF2C14E))
        table = t
    }

    func color(_ ink: Ink) -> RGB { table[Int(ink.rawValue)] }

    /// 复制一份，换掉其中几种颜料的颜色（每只小狗的毛色不一样，就是这样做出来的）
    func with(_ changes: [(Ink, RGB)]) -> Palette {
        var p = self
        for (ink, c) in changes { p.table[Int(ink.rawValue)] = c }
        return p
    }
}
