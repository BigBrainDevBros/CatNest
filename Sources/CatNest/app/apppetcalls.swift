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

/// 叫的时候头上冒出来的小气泡："喵～ 水喝光了"。点击会穿过去
@MainActor
final class CallBubble {
    private var panel: PetPanel?
    private var timer: Timer?
    private var until: CFTimeInterval = 0

    /// frame：宠物现在在哪（会走动）；nil = 看不见了，收起来
    func show(_ text: String, frame: @escaping @MainActor () -> CGRect?) {
        close()
        let view = CallBubbleView(text: text)
        let p = PetPanel(size: view.frame.size, level: PetPanel.Layer.menu)
        p.contentView = view
        panel = p
        until = CACurrentMediaTime() + 7
        guard place(frame()) else { return }
        p.orderFrontRegardless()
        timer = makeTimer(0.1) { [weak self] in
            guard let self else { return }
            if CACurrentMediaTime() > self.until || !self.place(frame()) { self.close() }
        }
    }

    func close() {
        timer?.invalidate()
        timer = nil
        panel?.orderOut(nil)
        panel = nil
    }

    private func place(_ target: CGRect?) -> Bool {
        guard let panel, let t = target else { return false }
        let size = panel.frame.size
        let vf = (NSScreen.screens.first { $0.frame.contains(CGPoint(x: t.midX, y: t.midY)) } ?? NSScreen.screens.first)?.visibleFrame ?? .zero
        let x = clamp(t.midX - size.width / 2, vf.minX + 4, max(vf.minX + 4, vf.maxX - size.width - 4))
        let y = min(t.maxY + 4, vf.maxY - size.height)
        let o = NSPoint(x: x.rounded(), y: y.rounded())
        if panel.frame.origin != o { panel.setFrameOrigin(o) }
        return true
    }
}

final class CallBubbleView: NSView {
    private let text: NSAttributedString

    init(text s: String) {
        text = NSAttributedString(string: s, attributes: [.font: InfoPanelView.font(13, .bold), .foregroundColor: NSColor(rgb: 0x4A3020)])
        let t = text.size()
        super.init(frame: NSRect(x: 0, y: 0, width: (t.width + 28).rounded(.up), height: (t.height + 18).rounded(.up)))
    }

    required init?(coder: NSCoder) { fatalError("Unsupported") }

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let b = bounds, u: CGFloat = 3
        func box(_ r: NSRect, _ c: NSColor) {
            NSRect(x: r.minX + u, y: r.minY, width: r.width - 2 * u, height: r.height).paint(c)
            NSRect(x: r.minX, y: r.minY + u, width: r.width, height: r.height - 2 * u).paint(c)
        }
        box(b, NSColor(rgb: 0x2B2228))
        box(b.insetBy(dx: u, dy: u), NSColor(rgb: 0xFFF4DF))
        let s = text.size()
        text.draw(at: NSPoint(x: b.midX - s.width / 2, y: b.midY - s.height / 2))
    }
}

/// 叫声要记住的东西
@MainActor
final class PetCaller {
    var clock = CallClock(now: CACurrentMediaTime())
    let bubble = CallBubble()
    var nextCheck: CFTimeInterval = 0
}

// 宠物叫声：很少叫，每次都有原因（没水、没粮、饿了、想出门、想你了）。猫爪 → 显示 → 宠物叫声 可以关
extension AppDelegate {
    var petCallsOn: Bool { save.petCalls ?? true }

    func togglePetCalls() {
        save.petCalls = !petCallsOn
        if petCallsOn {
            audioCues.call(voice(of: room.playGuests.first), force: true)        // 打开时叫一声，知道是什么声音
        } else {
            caller.bubble.close()
        }
        persist()
    }

    /// 每 1.5 秒来一次，10 秒看一眼就够
    func petCallTick() {
        let now = CACurrentMediaTime()
        guard petCallsOn, !awaitingStarter, now >= caller.nextCheck else { return }
        caller.nextCheck = now + 10
        let hour = Calendar.current.component(.hour, from: Date())
        let quiet = !loop.isRunning || audioCues.isSilenced || CallClock.isNight(hour: hour)
        let guests = room.playGuests.filter { canTuck($0) && !room.isTucked($0.guestID) && $0.canBeGuided && !$0.touring }
        guard let wish = caller.clock.pick(wishes(of: guests), now: now, quiet: quiet),
              let g = guests.first(where: { $0.guestID == wish.pet }) else { return }
        let v = voice(of: g)
        audioCues.call(v)
        caller.bubble.show("\(v.word) \(wish.reason.text)") { [weak self, weak g] in
            guard let self, let g, self.loop.isRunning, !self.room.isTucked(g.guestID) else { return nil }
            return self.callFrame(of: g)
        }
        Log.debug("宠物叫声：\(wish.reason.rawValue)")
    }

    /// 谁有话要说，要紧的在前面。睡着的不叫
    private func wishes(of guests: [any PlayGuest]) -> [CallClock.Wish] {
        var found: [(CallReason, UUID)] = []
        let noWater = room.fountain.isEmpty, noFood = room.bowl.isEmpty
        for g in guests {
            if let c = g as? CatController, c.activity != .sleeping {
                if noWater, !hasSitter(c.id), c.needs.hydration < 0.6 { found.append((.noWater, c.id)) }
                if noFood, !hasSitter(c.id), c.needs.fullness < 0.6 { found.append((.noFood, c.id)) }
                if c.needs.mood < 0.4 { found.append((.lonely, c.id)) }
            } else if let d = g as? Dog, d.act != .sleep {
                if d.needs.isHungry { found.append((.hungry, d.id)) }
                if d.walkNeed > 0.9 { found.append((.wantsWalk, d.id)) }
            } else if let t = g as? Tiger, t.act != .sleep, t.isHungry {
                found.append((.hungry, t.id))
            } else if let s = g as? Snake, s.act != .sleep, s.isHungry {
                found.append((.hungry, s.id))
            } else if let c = g as? Critter, c.act != .sleep, c.isHungry {
                found.append((.hungry, c.id))
            }
        }
        return CallReason.allCases.flatMap { r in found.filter { $0.0 == r }.map { CallClock.Wish(pet: $0.1, reason: r) } }
    }

    private func voice(of g: (any PlayGuest)?) -> CallVoice {
        if g is Dog { return .dog }
        if g is Tiger { return .tiger }
        if g is Snake { return .snake }
        if let c = g as? Critter { return c.kind == .bird ? .bird : .hamster }
        return .cat
    }

    private func callFrame(of g: any PlayGuest) -> CGRect? {
        if let c = g as? CatController { return c.spriteFrame }
        if let d = g as? Dog { return d.isOut ? nil : d.spriteFrame }
        if let t = g as? Tiger { return t.spriteFrame }
        if let s = g as? Snake { return s.spriteFrame }
        return (g as? Critter)?.spriteFrame
    }
}
