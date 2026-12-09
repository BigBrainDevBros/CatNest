#if WINSHIM && !os(Windows)
import Foundation
#if canImport(QuartzCore)
import QuartzCore
#endif
#if canImport(CoreGraphics)
import CoreGraphics
#endif

// =============================================================================
// 空壳后端：只在 Mac 上跑 scripts/check-windows.sh 做类型检查时用。
// 函数名、参数、返回值必须和 WinBackend.swift（真正调用 Win32 的那份）完全一样，
// 这样 Mac 上类型检查通过，就说明 WinKit 和共用代码调用后端的方式是对的。
// 这里的函数什么都不做，永远不会真的运行。
// =============================================================================

enum Backend {
    nonisolated(unsafe) static var scale: CGFloat = 1
    nonisolated(unsafe) static var onMouse: ((WinHandle, WinMouse, CGPoint, CGFloat) -> Void)?
    nonisolated(unsafe) static var onSystem: ((WinSystemEvent) -> Void)?
    nonisolated(unsafe) static var onIdle: (() -> Void)?

    static func start() -> Bool { true }
    static func runMainLoop() {}
    static func quit() -> Never { exit(0) }

    static func screens() -> [WinScreenInfo] { [] }
    static func mouseLocation() -> CGPoint { .zero }
    static func mouseButtons() -> (left: Bool, right: Bool) { (false, false) }
    static func windowUnderMouse() -> WinHandle? { nil }

    static func createWindow() -> WinHandle { 0 }
    static func setVisible(_ h: WinHandle, _ visible: Bool) {}
    static func moveWindow(_ h: WinHandle, frame: CGRect) {}
    static func setClickThrough(_ h: WinHandle, _ on: Bool) {}
    static func setTopmostOrder(_ bottomToTop: [WinHandle]) {}
    static func present(_ h: WinHandle, canvas: WinCanvas, frame: CGRect, alpha: CGFloat) {}

    static func measureText(_ s: String, style: TextStyle, maxWidth: CGFloat?) -> CGSize { .zero }
    static func drawText(_ s: String, style: TextStyle, scale: CGFloat, into canvas: inout WinCanvas,
                         x: Int, y: Int, w: Int, h: Int) {}

    static func idleSeconds() -> Double { 0 }
    static func keyDownCount() -> UInt32 { 0 }
    static func taskbarFrame() -> CGRect? { nil }
    static func windows() -> [WindowInfo] { [] }
    static func window(_ id: CGWindowID) -> WindowInfo? { nil }
    static func foregroundWindow() -> WindowInfo? { nil }

    static func setTrayIcon(pixels: [UInt32], width: Int, height: Int, tooltip: String) {}
    static func setTrayTooltip(_ tooltip: String) {}
    static func trayBalloon(title: String, text: String) {}
    static func trayIconFrame() -> CGRect? { nil }
    static func popupMenu(_ items: [WinMenuEntry], at p: CGPoint) -> Int? { nil }
    static func askText(title: String, message: String, text: String, ok: String, cancel: String) -> String? { nil }
    static func messageBox(title: String, text: String, okCancel: Bool, warning: Bool, cancelIsDefault: Bool = false) -> Bool { false }
}
#endif
