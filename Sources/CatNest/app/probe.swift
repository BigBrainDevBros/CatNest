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
        after(8) { snap("1-desktop"); self.toggleFullscreenRoom() }
        after(17) { snap("2-room"); self.openSettings() }
        after(19) { snap("2b-settings") }
        after(20) { NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == "com.apple.finder" }?.activate(options: [.activateIgnoringOtherApps, .activateAllWindows]) }
        after(27) { snap("3-away"); print("PROBE menu: \(self.roomMenuAction().title)"); self.toggleFullscreenRoom() }
        after(35) { snap("4-back"); self.toggleFullscreenRoom() }
        after(42) { snap("5-closed"); self.toggleFullscreenRoom(); self.toggleFullscreenRoom() }
        after(50) { snap("6-quick-close") }
    }
}
#endif
