#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// 右键面板上叫宠物去做的三件事
enum PetErrand: CaseIterable {
    case play, home, playhouse

    var title: String {
        switch self {
        case .play: return L10n.tr("🎾 Play", "🎾 去玩", "🎾 去玩")
        case .home: return L10n.tr("🏠 Go Home", "🏠 回家", "🏠 回家")
        case .playhouse: return L10n.tr("🎪 Playhouse", "🎪 游乐屋", "🎪 遊樂屋")
        }
    }
}

/// 三个面板（猫、狗、蛇和其他小动物）共用的一排按钮：去玩 / 回家 / 游乐屋。面板都是 isFlipped，y 向下
struct ErrandRow {
    static let height: CGFloat = 32
    /// 加了这一排，面板要高出多少
    static let extra: CGFloat = 40

    var x: CGFloat
    var y: CGFloat
    var width: CGFloat

    func rect(_ e: PetErrand) -> NSRect {
        let i = CGFloat(PetErrand.allCases.firstIndex(of: e) ?? 0)
        let w = (width - 12) / 3
        return NSRect(x: x + i * (w + 6), y: y, width: w, height: Self.height)
    }

    func errand(at p: NSPoint, enabled: Set<PetErrand>) -> PetErrand? {
        PetErrand.allCases.first { enabled.contains($0) && rect($0).contains(p) }
    }

    @MainActor
    func draw(enabled: Set<PetErrand>, pressed: PetErrand?) {
        let u: CGFloat = 3
        for e in PetErrand.allCases {
            let r = rect(e), on = enabled.contains(e), down = on && pressed == e
            NSColor(rgb: 0x2B2228).setFill()
            NSRect(x: r.minX + u, y: r.minY, width: r.width - 2 * u, height: r.height).fill()
            NSRect(x: r.minX, y: r.minY + u, width: r.width, height: r.height - 2 * u).fill()
            let inner = r.insetBy(dx: u, dy: u)
            inner.paint(NSColor(rgb: !on ? 0xE4D3B6 : (down ? 0xAFD58C : 0xCDE8AF)))
            if !down { NSRect(x: inner.minX, y: inner.maxY - u, width: inner.width, height: u).paint(NSColor(rgb: on ? 0xA3C884 : 0xD2BE9C)) }
            let t = NSAttributedString(string: e.title, attributes: [.font: InfoPanelView.font(12, .bold),
                                                                     .foregroundColor: NSColor(rgb: on ? 0x4A3020 : 0x93714F)])
            let s = t.size()
            t.draw(at: NSPoint(x: r.midX - s.width / 2, y: r.midY - s.height / 2 + (down ? 1 : -1.5)))
        }
    }
}
