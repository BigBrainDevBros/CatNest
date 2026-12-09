#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif
#if canImport(QuartzCore)
import QuartzCore
#endif

/// 蛇蜕下来的皮：淡淡的一条躺在地上，过 3 分钟就不见了。
/// 猫觉得它很好玩，会走过去拍一拍（登记成猫的"好奇点"，见 Attraction.swift）
@MainActor
final class SnakeSkin {
    static let life: Double = 180           // 在地上留多久（秒）

    let id = UUID()
    var pos: CGPoint                        // 底边中点（屏幕坐标）
    let born: CFTimeInterval
    let image: CGImage
    var wiggleUntil: CFTimeInterval = 0
    private let panel: PetPanel
    private let view: PixelView
    private var shown = ""

    init(x: CGFloat, floorY: CGFloat, image: CGImage, now: CFTimeInterval) {
        pos = CGPoint(x: x, y: floorY)
        born = now
        self.image = image
        let ps = CatCanvas.pixelSize
        let size = NSSize(width: CGFloat(image.width) * ps, height: CGFloat(image.height + 2) * ps)
        panel = PetPanel(size: size, level: PetPanel.Layer.toys)        // 不接收点击（默认就是穿透的）
        view = PixelView(frame: NSRect(origin: .zero, size: size))
        panel.contentView = view
    }

    func isGone(_ now: CFTimeInterval) -> Bool { now - born > Self.life }

    /// 猫眼里的好奇点：走过去坐着看，伸爪子拍
    var attraction: Attraction {
        Attraction(id: "snake-skin-\(id.uuidString)", x: pos.x, kind: .watch, weight: 6,
                   onVisit: { [weak self] _ in self?.batted() })
    }

    /// 被猫拍了一下：抖一抖，往旁边挪一点
    func batted() {
        wiggleUntil = CACurrentMediaTime() + 1.2
        pos.x += .random(in: -9...9)
    }

    func render(now: CFTimeInterval, hidden: Bool) {
        guard !hidden else {
            if panel.isVisible { panel.orderOut(nil) }
            return
        }
        let ps = CatCanvas.pixelSize
        let left = Self.life - (now - born)
        let alpha = CGFloat(max(0, min(1, left / 12)))          // 最后 12 秒慢慢变淡
        let hop: CGFloat = now < wiggleUntil && Int(now * 10) % 2 == 0 ? 1 : 0
        let origin = NSPoint(x: (pos.x - CGFloat(image.width) * ps / 2).rounded(),
                             y: (pos.y - CGFloat(SnakeArtist.foot) * ps).rounded())
        if panel.frame.origin != origin { panel.setFrameOrigin(origin) }
        let signature = "\(hop)|\(Int(alpha * 20))"
        if signature != shown {
            view.items = [DrawItem(image: image, x: 0, y: hop, alpha: alpha)]
            view.needsDisplay = true
            shown = signature
        }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    func remove() {
        panel.orderOut(nil)
    }
}
