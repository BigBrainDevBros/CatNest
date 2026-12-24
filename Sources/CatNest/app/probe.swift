#if canImport(AppKit) && !WINSHIM
import AppKit
extension AppDelegate {
    func startProbe() {
        guard let dir = ProcessInfo.processInfo.environment["CATNEST_PROBE"] else { return }
        func snap(_ n: String) {
            let mine = (CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? [])
                .filter { ($0[kCGWindowOwnerPID as String] as? Int32) == ProcessInfo.processInfo.processIdentifier }
            let layers = mine.map { "\($0[kCGWindowLayer as String] ?? "?")" }.joined(separator: ",")
            print("PROBE \(n): open=\(isRoomOpen) front=\(fullscreenRoom?.isInFront ?? false) away=\(fullscreenRoom?.isAway ?? false) paused=\(loop.pausedForRoom) running=\(loop.isRunning) roomFrame=\(String(describing: Desk.roomFrame)) screen=\(NSScreen.screens[0].frame) visible=\(NSScreen.screens[0].visibleFrame) cat=\(cats.first?.pos ?? .zero) layers=[\(layers)] frontApp=\(NSWorkspace.shared.frontmostApplication?.localizedName ?? "-")")
            fflush(stdout)
            let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture"); p.arguments = ["-x", "\(dir)/\(n).png"]; try? p.run()
        }
        after(8) { CGWarpMouseCursorPosition(CGPoint(x: 512, y: 300)); self.toggleFullscreenRoom() }
        after(17) { snap("1-mouse-middle") }
        after(20) { CGWarpMouseCursorPosition(CGPoint(x: 512, y: 0)); CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: CGPoint(x: 512, y: 0), mouseButton: .left)?.post(tap: .cghidEventTap) }
        after(24) { snap("2-mouse-top") }
        after(26) { CGWarpMouseCursorPosition(CGPoint(x: 512, y: 300)); CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: CGPoint(x: 512, y: 300), mouseButton: .left)?.post(tap: .cghidEventTap) }
        after(32) { snap("3-mouse-back"); self.openPlayground() }
        after(41) { snap("4-playground") }
    }
}
#endif
