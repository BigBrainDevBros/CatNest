#if os(Windows)
import WinSDK

extension Backend {
    /// 放到所有普通窗口的最前面，但不置顶：别的程序的窗口之后还能盖住它。
    /// 已经不置顶的窗口再设一次"不置顶"不会动，所以先置顶、再取消
    static func raiseAsNormal(_ h: WinHandle) {
        let flags: UInt32 = 0x0001 | 0x0002 | 0x0010            // SWP_NOSIZE | SWP_NOMOVE | SWP_NOACTIVATE
        for order in [-1, -2] {                                 // HWND_TOPMOST，HWND_NOTOPMOST
            _ = SetWindowPos(HWND(bitPattern: h), HWND(bitPattern: order), 0, 0, 0, 0, flags)
        }
    }
}
#elseif WINSHIM
extension Backend {
    static func raiseAsNormal(_ h: WinHandle) {}
}
#endif
