#if canImport(AppKit) && !WINSHIM
import AppKit

/// Mac 上的小屋窗口：用系统的"原生全屏"，自己占一个独立的空间，不盖在桌面上。
/// 触控板左右滑（或 Ctrl + 方向键）可以在小屋、桌面和别的 App 之间来回切。
/// 系统进出全屏有一段动画，这里记着走到哪一步了，免得动画没做完又去开关。
final class RoomWindow: NSWindow, NSWindowDelegate {
    enum Phase { case closed, entering, inside, leaving }

    private(set) var phase = Phase.closed
    /// 系统不让全屏时的老办法：铺满屏幕
    private var isCovering = false
    private var wantsOut = false            // 还在进场就要关：进完马上出来
    private let home: NSRect                // 那块屏幕的大小

    var onEntered: (() -> Void)?            // 进来了，画面稳定了
    var onLeaving: (() -> Void)?            // 开始退出
    var onClosed: (() -> Void)?             // 退完了
    var onResized: (() -> Void)?
    var onSeenChange: (() -> Void)?

    /// 小屋的空间现在显示着（有好几块屏幕时，键盘焦点在别的屏幕上也算）
    var isSeen: Bool { isOnActiveSpace || occlusionState.contains(.visible) }

    init(screen: NSScreen) {
        home = screen.frame
        let start = screen.visibleFrame.insetBy(dx: screen.visibleFrame.width * 0.1, dy: screen.visibleFrame.height * 0.1)
        super.init(contentRect: start, styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
                   backing: .buffered, defer: false)
        title = L10n.tr("CatNest Room", "CatNest 小屋", "CatNest 小屋")
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        collectionBehavior = [.fullScreenPrimary, .managed]
        isRestorable = false
        delegate = self
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { leave() } else { super.keyDown(with: event) }
    }
    override func cancelOperation(_ sender: Any?) { leave() }

    func enter() {
        guard phase == .closed else { return }
        phase = .entering
        NSApp.activate(ignoringOtherApps: true)
        makeKeyAndOrderFront(nil)
        toggleFullScreen(nil)
    }

    func leave() {
        switch phase {
        case .closed, .leaving: return
        case .entering: wantsOut = true
        case .inside:
            guard !isCovering else { startLeaving(); finish(); return }
            toggleFullScreen(nil)
        }
    }

    private func startLeaving() {
        guard phase != .leaving else { return }
        phase = .leaving
        onLeaving?()
    }

    private func finish() {
        guard phase != .closed else { return }
        phase = .closed
        orderOut(nil)
        onClosed?()
    }

    private func entered() {
        phase = .inside
        guard wantsOut else { onEntered?(); return }
        wantsOut = false
        leaveSoon(tries: 5)
    }

    /// 刚进完全屏的那一刻，系统会忽略退出的请求：稍等再退，没退成就再试
    private func leaveSoon(tries: Int) {
        after(0.5) { [weak self] in
            guard let self, self.phase == .inside else { return }
            guard tries > 0 else { self.onEntered?(); return }
            self.leave()
            self.leaveSoon(tries: tries - 1)
        }
    }

    // MARK: 系统告诉我们全屏动画走到哪了

    func windowDidEnterFullScreen(_ notification: Notification) { entered() }
    func windowWillExitFullScreen(_ notification: Notification) { startLeaving() }
    func windowDidExitFullScreen(_ notification: Notification) { finish() }

    func windowDidFailToEnterFullScreen(_ window: NSWindow) {
        Log.debug("系统没让小屋全屏，改成铺满屏幕")
        isCovering = true
        styleMask = [.borderless]
        setFrame(home, display: true)
        entered()
    }

    func windowDidFailToExitFullScreen(_ window: NSWindow) {
        phase = .inside
        onEntered?()
    }

    func windowDidResize(_ notification: Notification) {
        if phase == .inside { onResized?() }
    }

    func windowDidChangeOcclusionState(_ notification: Notification) {
        if phase == .inside { onSeenChange?() }
    }

    /// 标题栏上的红点：先退出全屏，再关
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        leave()
        return false
    }
}
#endif
