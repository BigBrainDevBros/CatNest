#if os(Windows)
import WinSDK
import Foundation

// =============================================================================
// 真正跟 Windows 打交道的地方（Win32 API）。只有这个文件在 Mac 上没法检查。
//
// 坐标换算全在这里：
//   Mac 坐标（共用代码用的）：单位"点"，原点在主屏幕左下角，y 向上
//   Windows 坐标：单位"像素"，原点在主屏幕左上角，y 向下
//   像素 = 点 × scale（scale = 系统缩放，100% 是 1，150% 是 1.5）
//
// Win32 的常量在 Swift 里导入后的类型不太统一（有的是 Int32，有的是 UInt32），
// 所以这里用到的常量都自己写在 K 里，类型写死，不容易出错。
// =============================================================================

private enum K {
    // 窗口样式
    static let WS_POPUP: DWORD = 0x8000_0000
    static let WS_CAPTION: DWORD = 0x00C0_0000
    static let WS_SYSMENU: DWORD = 0x0008_0000
    static let WS_CHILD: DWORD = 0x4000_0000
    static let WS_VISIBLE: DWORD = 0x1000_0000
    static let WS_TABSTOP: DWORD = 0x0001_0000
    static let WS_BORDER: DWORD = 0x0080_0000
    static let WS_EX_TOPMOST: DWORD = 0x0000_0008
    static let WS_EX_TRANSPARENT: DWORD = 0x0000_0020
    static let WS_EX_TOOLWINDOW: DWORD = 0x0000_0080
    static let WS_EX_APPWINDOW: DWORD = 0x0004_0000
    static let WS_EX_LAYERED: DWORD = 0x0008_0000
    static let WS_EX_NOACTIVATE: DWORD = 0x0800_0000
    static let WS_EX_DLGMODALFRAME: DWORD = 0x0000_0001
    static let GWL_EXSTYLE: Int32 = -20
    static let ES_AUTOHSCROLL: DWORD = 0x0080
    static let BS_DEFPUSHBUTTON: DWORD = 0x0001
    static let SS_LEFT: DWORD = 0x0000

    // 消息
    static let WM_NULL: UINT = 0x0000
    static let WM_CLOSE: UINT = 0x0010
    static let WM_QUERYENDSESSION: UINT = 0x0011
    static let WM_QUIT: UINT = 0x0012
    static let WM_ENDSESSION: UINT = 0x0016
    static let WM_SETTINGCHANGE: UINT = 0x001A
    static let WM_MOUSEACTIVATE: UINT = 0x0021
    static let WM_SETFONT: UINT = 0x0030
    static let WM_DISPLAYCHANGE: UINT = 0x007E
    static let WM_INPUT: UINT = 0x00FF
    static let WM_COMMAND: UINT = 0x0111
    static let WM_MOUSEMOVE: UINT = 0x0200
    static let WM_LBUTTONDOWN: UINT = 0x0201
    static let WM_LBUTTONUP: UINT = 0x0202
    static let WM_RBUTTONDOWN: UINT = 0x0204
    static let WM_RBUTTONUP: UINT = 0x0205
    static let WM_MOUSEWHEEL: UINT = 0x020A
    static let WM_CAPTURECHANGED: UINT = 0x0215
    static let WM_POWERBROADCAST: UINT = 0x0218
    static let WM_MOUSELEAVE: UINT = 0x02A3
    static let WM_TRAY: UINT = 0x8001                // WM_APP + 1：托盘图标的回调
    static let EM_SETSEL: UINT = 0x00B1

    static let MA_NOACTIVATE: LRESULT = 3
    static let MK_LBUTTON: WPARAM = 0x0001
    static let SPI_SETWORKAREA: WPARAM = 0x002F
    static let PBT_APMSUSPEND: WPARAM = 0x0004
    static let PBT_APMRESUMESUSPEND: WPARAM = 0x0007
    static let PBT_APMRESUMEAUTOMATIC: WPARAM = 0x0012
    static let PBT_POWERSETTINGCHANGE: WPARAM = 0x8013

    // SetWindowPos / ShowWindow
    static let SWP_NOSIZE: UINT = 0x0001
    static let SWP_NOMOVE: UINT = 0x0002
    static let SWP_NOZORDER: UINT = 0x0004
    static let SWP_NOACTIVATE: UINT = 0x0010
    static let SW_HIDE: Int32 = 0
    static let SW_SHOW: Int32 = 5
    static let SW_SHOWNOACTIVATE: Int32 = 4

    // 画图
    static let BI_RGB: DWORD = 0
    static let DIB_RGB_COLORS: UINT = 0
    static let AC_SRC_OVER: BYTE = 0
    static let AC_SRC_ALPHA: BYTE = 1
    static let ULW_ALPHA: DWORD = 0x0000_0002
    static let TRANSPARENT: Int32 = 1
    static let DT_CENTER: UINT = 0x0001
    static let DT_RIGHT: UINT = 0x0002
    static let DT_WORDBREAK: UINT = 0x0010
    static let DT_SINGLELINE: UINT = 0x0020
    static let DT_CALCRECT: UINT = 0x0400
    static let DT_NOPREFIX: UINT = 0x0800
    static let DT_EDITCONTROL: UINT = 0x2000
    static let DT_END_ELLIPSIS: UINT = 0x8000
    static let LOGPIXELSX: Int32 = 88
    static let SM_CYSCREEN: Int32 = 1

    // 托盘、菜单
    static let NIM_ADD: DWORD = 0
    static let NIM_MODIFY: DWORD = 1
    static let NIM_DELETE: DWORD = 2
    static let NIF_MESSAGE: UINT = 0x01
    static let NIF_ICON: UINT = 0x02
    static let NIF_TIP: UINT = 0x04
    static let NIF_INFO: UINT = 0x10
    static let NIIF_INFO: DWORD = 0x01
    static let MF_STRING: UINT = 0x0000
    static let MF_GRAYED: UINT = 0x0001
    static let MF_CHECKED: UINT = 0x0008
    static let MF_POPUP: UINT = 0x0010
    static let MF_SEPARATOR: UINT = 0x0800
    static let TPM_RIGHTBUTTON: UINT = 0x0002
    static let TPM_NONOTIFY: UINT = 0x0080
    static let TPM_RETURNCMD: UINT = 0x0100

    // 任务栏
    static let ABM_GETSTATE: DWORD = 0x0004
    static let ABM_GETTASKBARPOS: DWORD = 0x0005
    static let ABS_AUTOHIDE: UINT_PTR = 0x0001
    static let ABE_BOTTOM: UINT = 3

    // 其他
    static let PM_REMOVE: UINT = 0x0001
    static let QS_ALLINPUT: DWORD = 0x04FF
    static let RID_INPUT: UINT = 0x1000_0003
    static let RIDEV_INPUTSINK: DWORD = 0x0000_0100
    static let RIM_TYPEKEYBOARD: DWORD = 1
    static let RI_KEY_BREAK: USHORT = 1
    static let TME_LEAVE: DWORD = 0x0000_0002
    static let VK_LBUTTON: Int32 = 0x01
    static let VK_RBUTTON: Int32 = 0x02
    static let ERROR_ALREADY_EXISTS: DWORD = 183
    static let EVENT_SYSTEM_FOREGROUND: DWORD = 0x0003
    static let WINEVENT_OUTOFCONTEXT: DWORD = 0x0000
    static let DWMWA_EXTENDED_FRAME_BOUNDS: DWORD = 9
    static let DWMWA_CLOAKED: DWORD = 14
    static let IDOK: Int = 1
    static let IDCANCEL: Int = 2
    static let ID_EDIT: Int = 100
}

/// "C 语言能调用"的回调函数不能捕获变量，所以它们用到的东西放在全局
nonisolated(unsafe) private var enumList: [HWND] = []
nonisolated(unsafe) private var monitorList: [HMONITOR] = []

private func catNestWndProc(_ hwnd: HWND?, _ msg: UINT, _ wParam: WPARAM, _ lParam: LPARAM) -> LRESULT {
    Backend.handleMessage(hwnd, msg, wParam, lParam)
}

private func enumWindowsProc(_ hwnd: HWND?, _ lParam: LPARAM) -> WindowsBool {
    if let hwnd { enumList.append(hwnd) }
    return true
}

private func enumMonitorsProc(_ mon: HMONITOR?, _ dc: HDC?, _ rect: LPRECT?, _ lParam: LPARAM) -> WindowsBool {
    if let mon { monitorList.append(mon) }
    return true
}

private func foregroundHookProc(_ hook: HWINEVENTHOOK?, _ event: DWORD, _ hwnd: HWND?, _ idObject: LONG,
                                _ idChild: LONG, _ thread: DWORD, _ time: DWORD) {
    Backend.onSystem?(.foregroundChanged)
}

/// 把 Swift 字符串变成 Windows 要的 UTF-16（结尾带 0）
private func wide(_ s: String) -> [WCHAR] { Array(s.utf16) + [0] }

private func handle(_ h: HWND?) -> WinHandle { UInt(bitPattern: h) }
private func hwnd(_ h: WinHandle) -> HWND? { HWND(bitPattern: h) }

enum Backend {
    nonisolated(unsafe) static var scale: CGFloat = 1
    nonisolated(unsafe) static var onMouse: ((WinHandle, WinMouse, CGPoint, CGFloat) -> Void)?
    nonisolated(unsafe) static var onSystem: ((WinSystemEvent) -> Void)?
    nonisolated(unsafe) static var onIdle: (() -> Void)?

    nonisolated(unsafe) private static var instance: HINSTANCE? = GetModuleHandleW(nil)
    nonisolated(unsafe) private static var className = wide("CatNestWindow")
    nonisolated(unsafe) private static var messageWindow: HWND?
    nonisolated(unsafe) private static var screenDC: HDC?
    nonisolated(unsafe) private static var measureDC: HDC?
    nonisolated(unsafe) private static var primaryHeightPx: CGFloat = 1080
    nonisolated(unsafe) private static var keyCount: UInt32 = 0
    nonisolated(unsafe) private static var captured: HWND?
    nonisolated(unsafe) private static var leaveTracked: HWND?
    nonisolated(unsafe) private static var taskbarCreatedMsg: UINT = 0
    nonisolated(unsafe) private static var trayAdded = false
    nonisolated(unsafe) private static var trayIcon: HICON?
    nonisolated(unsafe) private static var trayTip = "CatNest"
    nonisolated(unsafe) private static var fonts: [String: HFONT] = [:]
    nonisolated(unsafe) private static var surfaces: [WinHandle: Surface] = [:]
    nonisolated(unsafe) private static var askWindow: HWND?
    nonisolated(unsafe) private static var askEdit: HWND?
    nonisolated(unsafe) private static var askDone = false
    nonisolated(unsafe) private static var askResult: String?

    /// 每个窗口一块"离屏位图"，画好的像素先拷到这里，再一次性贴到屏幕上
    private final class Surface {
        var dc: HDC?
        var bitmap: HBITMAP?
        var old: HGDIOBJ?
        var bits: UnsafeMutableRawPointer?
        var width = 0
        var height = 0
    }

    // MARK: - 启动、主循环、退出

    /// 准备好一切。返回 false = 已经有一个 CatNest 在运行了
    static func start() -> Bool {
        // 只允许开一个。调大小时程序会重启自己，旧的那个还没退出，所以最多等 3 秒
        let mutex = CreateMutexW(nil, false, wide("Local\\CatNestSingleInstance"))
        let r = WaitForSingleObject(mutex, 3000)
        if r != 0 && r != 0x80 { return false }         // 0 = 拿到了，0x80 = 上一个异常退出了也算拿到

        // 告诉 Windows 我们自己处理缩放（不然它会把像素画放大得模模糊糊）
        _ = SetProcessDPIAware()
        screenDC = GetDC(nil)
        scale = max(1, CGFloat(GetDeviceCaps(screenDC, K.LOGPIXELSX)) / 96)
        primaryHeightPx = CGFloat(GetSystemMetrics(K.SM_CYSCREEN))
        measureDC = CreateCompatibleDC(screenDC)

        // 动画要准时：把系统计时器精度调到 1 毫秒（winmm.dll 里的 timeBeginPeriod）
        if let winmm = LoadLibraryW(wide("winmm.dll")), let f = GetProcAddress(winmm, "timeBeginPeriod") {
            typealias Fn = @convention(c) (UINT) -> UINT
            _ = unsafeBitCast(f, to: Fn.self)(1)
        }

        var wc = WNDCLASSEXW()
        wc.cbSize = UINT(MemoryLayout<WNDCLASSEXW>.size)
        wc.lpfnWndProc = catNestWndProc
        wc.hInstance = instance
        wc.hCursor = LoadCursorW(nil, UnsafePointer<WCHAR>(bitPattern: 32512))      // IDC_ARROW
        className.withUnsafeBufferPointer { p in
            wc.lpszClassName = p.baseAddress
            _ = RegisterClassExW(&wc)
        }

        // 一个永远不显示的窗口：收系统消息（睡眠、显示器变化）、托盘图标的点击、键盘计数
        messageWindow = CreateWindowExW(K.WS_EX_TOOLWINDOW, className, wide("CatNest"), K.WS_POPUP,
                                        0, 0, 0, 0, nil, nil, instance, nil)
        taskbarCreatedMsg = RegisterWindowMessageW(wide("TaskbarCreated"))

        // 键盘计数：Raw Input 只告诉我们"按了一下键"，不需要装全局钩子，也不知道是哪个键
        var rid = RAWINPUTDEVICE(usUsagePage: 0x01, usUsage: 0x06, dwFlags: K.RIDEV_INPUTSINK, hwndTarget: messageWindow)
        _ = RegisterRawInputDevices(&rid, 1, UINT(MemoryLayout<RAWINPUTDEVICE>.size))

        // 显示器熄屏 / 亮屏
        var displayState = GUID(Data1: 0x6FE6_9556, Data2: 0x704A, Data3: 0x47A0,
                                Data4: (0x8F, 0x24, 0xC2, 0x8D, 0x93, 0x6F, 0xDA, 0x47))
        _ = RegisterPowerSettingNotification(UnsafeMutableRawPointer(messageWindow), &displayState, 0)

        // 换了前台程序（判断全屏）
        _ = SetWinEventHook(K.EVENT_SYSTEM_FOREGROUND, K.EVENT_SYSTEM_FOREGROUND, nil, foregroundHookProc,
                            0, 0, K.WINEVENT_OUTOFCONTEXT)
        return true
    }

    /// 主循环：处理窗口消息，同时让 Foundation 的计时器照常走。直到收到退出消息才返回
    static func runMainLoop() {
        var msg = MSG()
        while true {
            // 1. 到点的计时器（猫的动画）、主线程上排队的任务
            _ = RunLoop.main.limitDate(forMode: .default)
            _ = RunLoop.main.run(mode: .default, before: Date())
            // 2. 所有窗口消息（鼠标、系统通知……）
            while PeekMessageW(&msg, nil, 0, 0, K.PM_REMOVE) {
                if msg.message == K.WM_QUIT { return }
                TranslateMessage(&msg)
                DispatchMessageW(&msg)
            }
            // 3. 把这一轮要重画的窗口画出来
            onIdle?()
            // 4. 睡到下一个计时器到点，或者来了新消息（最多 50 毫秒，主线程任务也能及时跑）
            var waitMs = 50.0
            if let next = RunLoop.main.limitDate(forMode: .default) {
                waitMs = min(waitMs, max(0, next.timeIntervalSinceNow * 1000))
            }
            _ = MsgWaitForMultipleObjects(0, nil, false, DWORD(waitMs), K.QS_ALLINPUT)
        }
    }

    static func quit() -> Never {
        removeTray()
        exit(0)
    }

    // MARK: - 坐标

    private static func toPoints(x: Int32, y: Int32) -> CGPoint {
        CGPoint(x: CGFloat(x) / scale, y: (primaryHeightPx - CGFloat(y)) / scale)
    }

    private static func toPoints(_ r: RECT) -> CGRect {
        CGRect(x: CGFloat(r.left) / scale, y: (primaryHeightPx - CGFloat(r.bottom)) / scale,
               width: CGFloat(r.right - r.left) / scale, height: CGFloat(r.bottom - r.top) / scale)
    }

    /// Mac 坐标的矩形 → Windows 像素的左上角
    private static func topLeftPx(_ f: CGRect) -> (x: Int32, y: Int32) {
        (Int32((f.minX * scale).rounded()), Int32((primaryHeightPx - f.maxY * scale).rounded()))
    }

    // MARK: - 屏幕、鼠标

    static func screens() -> [WinScreenInfo] {
        monitorList.removeAll()
        _ = EnumDisplayMonitors(nil, nil, enumMonitorsProc, 0)
        var found: [(primary: Bool, monitor: RECT, work: RECT)] = []
        for mon in monitorList {
            var mi = MONITORINFO()
            mi.cbSize = DWORD(MemoryLayout<MONITORINFO>.size)
            guard GetMonitorInfoW(mon, &mi) else { continue }
            let primary = (mi.dwFlags & 1) != 0                 // MONITORINFOF_PRIMARY
            if primary { primaryHeightPx = CGFloat(mi.rcMonitor.bottom - mi.rcMonitor.top) }
            found.append((primary, mi.rcMonitor, mi.rcWork))
        }
        // 主屏幕排第一（共用代码默认第一块是有任务栏的主屏幕）；主屏幕高度确定以后再换算坐标
        return found.sorted { $0.primary && !$1.primary }
            .map { WinScreenInfo(frame: toPoints($0.monitor), visible: toPoints($0.work), scale: scale) }
    }

    static func mouseLocation() -> CGPoint {
        var p = POINT()
        _ = GetCursorPos(&p)
        return toPoints(x: p.x, y: p.y)
    }

    static func mouseButtons() -> (left: Bool, right: Bool) {
        ((UInt16(bitPattern: GetAsyncKeyState(K.VK_LBUTTON)) & 0x8000) != 0,
         (UInt16(bitPattern: GetAsyncKeyState(K.VK_RBUTTON)) & 0x8000) != 0)
    }

    static func windowUnderMouse() -> WinHandle? {
        var p = POINT()
        _ = GetCursorPos(&p)
        guard let h = WindowFromPoint(p) else { return nil }
        return handle(h)
    }

    // MARK: - 我们自己的透明窗口

    static func createWindow() -> WinHandle {
        let ex = K.WS_EX_LAYERED | K.WS_EX_TOPMOST | K.WS_EX_TOOLWINDOW | K.WS_EX_NOACTIVATE
        let h = CreateWindowExW(ex, className, nil, K.WS_POPUP, 0, 0, 1, 1, nil, nil, instance, nil)
        return handle(h)
    }

    static func setVisible(_ h: WinHandle, _ visible: Bool) {
        _ = ShowWindow(hwnd(h), visible ? K.SW_SHOWNOACTIVATE : K.SW_HIDE)
    }

    static func moveWindow(_ h: WinHandle, frame: CGRect) {
        let p = topLeftPx(frame)
        _ = SetWindowPos(hwnd(h), nil, p.x, p.y, 0, 0, K.SWP_NOSIZE | K.SWP_NOZORDER | K.SWP_NOACTIVATE)
    }

    /// on = 点击穿透到下面的窗口
    static func setClickThrough(_ h: WinHandle, _ on: Bool) {
        let w = hwnd(h)
        var ex = DWORD(truncatingIfNeeded: GetWindowLongPtrW(w, K.GWL_EXSTYLE))
        if on { ex |= K.WS_EX_TRANSPARENT } else { ex &= ~K.WS_EX_TRANSPARENT }
        _ = SetWindowLongPtrW(w, K.GWL_EXSTYLE, LONG_PTR(ex))
    }

    /// 从下到上依次放到"置顶"的最上面，最后一个就在最前
    static func setTopmostOrder(_ bottomToTop: [WinHandle]) {
        let topmost = HWND(bitPattern: -1)                      // HWND_TOPMOST
        for h in bottomToTop {
            _ = SetWindowPos(hwnd(h), topmost, 0, 0, 0, 0, K.SWP_NOMOVE | K.SWP_NOSIZE | K.SWP_NOACTIVATE)
        }
    }

    /// 把画好的像素贴到窗口上（带透明度的"分层窗口"）
    static func present(_ h: WinHandle, canvas: WinCanvas, frame: CGRect, alpha: CGFloat) {
        let s = surface(h, width: canvas.width, height: canvas.height)
        guard let bits = s.bits else { return }
        canvas.pixels.withUnsafeBytes { src in
            bits.copyMemory(from: src.baseAddress!, byteCount: canvas.width * canvas.height * 4)
        }
        let tl = topLeftPx(frame)
        var dst = POINT(x: tl.x, y: tl.y)
        var size = SIZE(cx: LONG(canvas.width), cy: LONG(canvas.height))
        var src = POINT(x: 0, y: 0)
        var blend = BLENDFUNCTION(BlendOp: K.AC_SRC_OVER, BlendFlags: 0,
                                  SourceConstantAlpha: BYTE(max(0, min(255, (alpha * 255).rounded()))),
                                  AlphaFormat: K.AC_SRC_ALPHA)
        _ = UpdateLayeredWindow(hwnd(h), screenDC, &dst, &size, s.dc, &src, 0, &blend, K.ULW_ALPHA)
    }

    private static func surface(_ h: WinHandle, width: Int, height: Int) -> Surface {
        if let s = surfaces[h], s.width == width, s.height == height { return s }
        if let old = surfaces[h] {
            _ = SelectObject(old.dc, old.old)
            _ = DeleteObject(UnsafeMutableRawPointer(old.bitmap))
            _ = DeleteDC(old.dc)
        }
        let s = Surface()
        s.width = width
        s.height = height
        s.dc = CreateCompatibleDC(screenDC)
        var bits: UnsafeMutableRawPointer?
        s.bitmap = makeDIB(width: width, height: height, bits: &bits)
        s.bits = bits
        s.old = SelectObject(s.dc, UnsafeMutableRawPointer(s.bitmap))
        surfaces[h] = s
        return s
    }

    /// 一块 32 位、从上往下排的位图，bits 指向它的像素
    private static func makeDIB(width: Int, height: Int, bits: inout UnsafeMutableRawPointer?) -> HBITMAP? {
        var bmi = BITMAPINFO()
        bmi.bmiHeader.biSize = DWORD(MemoryLayout<BITMAPINFOHEADER>.size)
        bmi.bmiHeader.biWidth = LONG(width)
        bmi.bmiHeader.biHeight = -LONG(height)          // 负数 = 第 0 行在最上面
        bmi.bmiHeader.biPlanes = 1
        bmi.bmiHeader.biBitCount = 32
        bmi.bmiHeader.biCompression = K.BI_RGB
        return CreateDIBSection(screenDC, &bmi, K.DIB_RGB_COLORS, &bits, nil, 0)
    }

    // MARK: - 文字（GDI）

    private static func font(sizePx: Int, weight: Int) -> HFONT? {
        let key = "\(sizePx)-\(weight)"
        if let f = fonts[key] { return f }
        let f = CreateFontW(-Int32(sizePx), 0, 0, 0, Int32(weight), 0, 0, 0,
                            1,      // DEFAULT_CHARSET
                            0, 0,
                            4,      // ANTIALIASED_QUALITY：灰度抗锯齿，画在透明位图上不会有彩边
                            0, wide("Microsoft YaHei UI"))
        if let f { fonts[key] = f }
        return f
    }

    private static func format(_ style: TextStyle) -> UINT {
        var f = K.DT_NOPREFIX
        f |= style.wrap ? (K.DT_WORDBREAK | K.DT_EDITCONTROL) : K.DT_SINGLELINE
        if style.ellipsis { f |= K.DT_END_ELLIPSIS }
        switch style.alignment {
        case .center: f |= K.DT_CENTER
        case .right: f |= K.DT_RIGHT
        default: break
        }
        return f
    }

    static func measureText(_ s: String, style: TextStyle, maxWidth: CGFloat?) -> CGSize {
        guard !s.isEmpty else { return .zero }
        let px = Int((style.size * scale).rounded())
        _ = SelectObject(measureDC, UnsafeMutableRawPointer(font(sizePx: px, weight: style.weight)))
        var rc = RECT(left: 0, top: 0, right: LONG(((maxWidth ?? 10000) * scale).rounded()), bottom: 0)
        var w = wide(s)
        _ = DrawTextW(measureDC, &w, -1, &rc, format(style) | K.DT_CALCRECT)
        return CGSize(width: CGFloat(rc.right - rc.left) / scale, height: CGFloat(rc.bottom - rc.top) / scale)
    }

    /// 把文字画到画布的像素矩形 (x, y, w, h) 里
    static func drawText(_ s: String, style: TextStyle, scale: CGFloat, into canvas: inout WinCanvas,
                         x: Int, y: Int, w: Int, h: Int) {
        guard !s.isEmpty, w > 0, h > 0 else { return }
        var bits: UnsafeMutableRawPointer?
        guard let dib = makeDIB(width: w, height: h, bits: &bits), let bits else { return }
        let dc = CreateCompatibleDC(screenDC)
        let oldBmp = SelectObject(dc, UnsafeMutableRawPointer(dib))
        let px = bits.bindMemory(to: UInt32.self, capacity: w * h)
        // 把底下已经画好的东西拷过来（文字是叠在上面的）
        for row in 0..<h {
            let cy = y + row
            for col in 0..<w {
                let cx = x + col
                px[row * w + col] = (cx >= 0 && cx < canvas.width && cy >= 0 && cy < canvas.height)
                    ? canvas.pixels[cy * canvas.width + cx] : 0
            }
        }
        let size = Int((style.size * scale).rounded())
        let oldFont = SelectObject(dc, UnsafeMutableRawPointer(font(sizePx: size, weight: style.weight)))
        _ = SetBkMode(dc, K.TRANSPARENT)
        _ = SetTextColor(dc, style.color.colorRef)
        var rc = RECT(left: 0, top: 0, right: LONG(w), bottom: LONG(h))
        var ws = wide(s)
        _ = DrawTextW(dc, &ws, -1, &rc, format(style))
        _ = GdiFlush()
        // 拷回去。GDI 画字会把透明度清成 0，所以透明度用原来的
        for row in 0..<h {
            let cy = y + row
            guard cy >= 0 && cy < canvas.height else { continue }
            for col in 0..<w {
                let cx = x + col
                guard cx >= 0 && cx < canvas.width else { continue }
                let i = cy * canvas.width + cx
                let a = canvas.pixels[i] & 0xFF00_0000
                canvas.pixels[i] = a | (px[row * w + col] & 0x00FF_FFFF)
            }
        }
        _ = SelectObject(dc, oldFont)
        _ = SelectObject(dc, oldBmp)
        _ = DeleteObject(UnsafeMutableRawPointer(dib))
        _ = DeleteDC(dc)
    }

    // MARK: - 你在不在电脑前

    static func idleSeconds() -> Double {
        var lii = LASTINPUTINFO()
        lii.cbSize = UINT(MemoryLayout<LASTINPUTINFO>.size)
        guard GetLastInputInfo(&lii) else { return 0 }
        return Double(GetTickCount() &- lii.dwTime) / 1000
    }

    static func keyDownCount() -> UInt32 { keyCount }

    // MARK: - 任务栏和别的窗口

    static func taskbarFrame() -> CGRect? {
        var abd = APPBARDATA()
        abd.cbSize = DWORD(MemoryLayout<APPBARDATA>.size)
        let state = SHAppBarMessage(K.ABM_GETSTATE, &abd)
        if (UINT_PTR(state) & K.ABS_AUTOHIDE) != 0 { return nil }         // 自动隐藏：当它不存在
        guard SHAppBarMessage(K.ABM_GETTASKBARPOS, &abd) != 0, abd.uEdge == K.ABE_BOTTOM else { return nil }
        return toPoints(abd.rc)
    }

    private typealias DwmGetAttr = @convention(c) (HWND?, DWORD, UnsafeMutableRawPointer?, DWORD) -> HRESULT
    nonisolated(unsafe) private static let dwmGetAttribute: DwmGetAttr? = {
        guard let lib = LoadLibraryW(wide("dwmapi.dll")), let f = GetProcAddress(lib, "DwmGetWindowAttribute") else { return nil }
        return unsafeBitCast(f, to: DwmGetAttr.self)
    }()

    private static func className(of h: HWND) -> String {
        var buf = [WCHAR](repeating: 0, count: 256)
        let n = GetClassNameW(h, &buf, 256)
        return String(decoding: buf.prefix(Int(max(0, n))), as: UTF16.self)
    }

    private static let shellClasses: Set<String> = ["Progman", "WorkerW", "Shell_TrayWnd", "Shell_SecondaryTrayWnd"]

    /// 一个窗口的信息。strict = 只要"正经的程序窗口"（有标题、不是工具窗口、没被系统藏起来）
    private static func info(_ h: HWND, strict: Bool) -> WindowInfo? {
        guard IsWindowVisible(h), !IsIconic(h) else { return nil }
        if shellClasses.contains(className(of: h)) { return nil }
        let ex = DWORD(truncatingIfNeeded: GetWindowLongPtrW(h, K.GWL_EXSTYLE))
        if strict {
            if (ex & K.WS_EX_TOOLWINDOW) != 0 && (ex & K.WS_EX_APPWINDOW) == 0 { return nil }
            if GetWindowTextLengthW(h) == 0 { return nil }
            if let dwm = dwmGetAttribute {
                var cloaked: DWORD = 0
                if dwm(h, K.DWMWA_CLOAKED, &cloaked, DWORD(MemoryLayout<DWORD>.size)) == 0 && cloaked != 0 { return nil }
            }
        }
        var rc = RECT()
        var gotDwm = false
        if strict, let dwm = dwmGetAttribute {
            gotDwm = dwm(h, K.DWMWA_EXTENDED_FRAME_BOUNDS, &rc, DWORD(MemoryLayout<RECT>.size)) == 0   // 不含看不见的阴影边
        }
        if !gotDwm { _ = GetWindowRect(h, &rc) }
        var pid: DWORD = 0
        _ = GetWindowThreadProcessId(h, &pid)
        return WindowInfo(id: CGWindowID(truncatingIfNeeded: UInt(bitPattern: h)),
                          ownerPID: pid_t(bitPattern: pid),
                          layer: (ex & K.WS_EX_TOPMOST) != 0 ? 3 : 0,
                          alpha: 1,
                          isOnScreen: true,
                          frame: toPoints(rc))
    }

    /// 屏幕上的窗口，从最前到最后
    static func windows() -> [WindowInfo] {
        enumList.removeAll()
        _ = EnumWindows(enumWindowsProc, 0)
        return enumList.compactMap { info($0, strict: true) }
    }

    static func window(_ id: CGWindowID) -> WindowInfo? {
        guard let h = HWND(bitPattern: UInt(id)), IsWindow(h) else { return nil }
        return info(h, strict: true)
    }

    static func foregroundWindow() -> WindowInfo? {
        guard let h = GetForegroundWindow() else { return nil }
        return info(h, strict: false)
    }

    // MARK: - 托盘图标和菜单

    static func setTrayIcon(pixels: [UInt32], width: Int, height: Int, tooltip: String) {
        var bits: UnsafeMutableRawPointer?
        guard let color = makeDIB(width: width, height: height, bits: &bits), let bits else { return }
        pixels.withUnsafeBytes { bits.copyMemory(from: $0.baseAddress!, byteCount: width * height * 4) }
        let mask = CreateBitmap(Int32(width), Int32(height), 1, 1, nil)
        var ii = ICONINFO(fIcon: true, xHotspot: 0, yHotspot: 0, hbmMask: mask, hbmColor: color)
        trayIcon = CreateIconIndirect(&ii)
        _ = DeleteObject(UnsafeMutableRawPointer(color))
        _ = DeleteObject(UnsafeMutableRawPointer(mask))
        trayTip = tooltip
        addTray()
    }

    static func setTrayTooltip(_ tooltip: String) {
        guard tooltip != trayTip else { return }
        trayTip = tooltip
        var nid = trayData()
        nid.uFlags = K.NIF_TIP
        _ = Shell_NotifyIconW(K.NIM_MODIFY, &nid)
    }

    /// 从托盘图标冒一个气泡提醒（Windows 10/11 会显示成右下角的通知）
    static func trayBalloon(title: String, text: String) {
        guard trayAdded else { return }
        var nid = trayData()
        nid.uFlags = K.NIF_INFO
        nid.dwInfoFlags = K.NIIF_INFO
        let body = Array(text.utf16.prefix(255)) + [0]
        withUnsafeMutableBytes(of: &nid.szInfo) { raw in
            let p = raw.bindMemory(to: UInt16.self)
            for (i, c) in body.enumerated() where i < p.count { p[i] = c }
        }
        let head = Array(title.utf16.prefix(63)) + [0]
        withUnsafeMutableBytes(of: &nid.szInfoTitle) { raw in
            let p = raw.bindMemory(to: UInt16.self)
            for (i, c) in head.enumerated() where i < p.count { p[i] = c }
        }
        _ = Shell_NotifyIconW(K.NIM_MODIFY, &nid)
    }

    private static func trayData() -> NOTIFYICONDATAW {
        var nid = NOTIFYICONDATAW()
        nid.cbSize = DWORD(MemoryLayout<NOTIFYICONDATAW>.size)
        nid.hWnd = messageWindow
        nid.uID = 1
        nid.uCallbackMessage = K.WM_TRAY
        nid.hIcon = trayIcon
        let tip = Array(trayTip.utf16.prefix(127)) + [0]
        withUnsafeMutableBytes(of: &nid.szTip) { raw in
            let p = raw.bindMemory(to: UInt16.self)
            for (i, c) in tip.enumerated() where i < p.count { p[i] = c }
        }
        return nid
    }

    private static func addTray() {
        var nid = trayData()
        nid.uFlags = K.NIF_MESSAGE | K.NIF_ICON | K.NIF_TIP
        trayAdded = Shell_NotifyIconW(trayAdded ? K.NIM_MODIFY : K.NIM_ADD, &nid) || trayAdded
    }

    private static func removeTray() {
        guard trayAdded else { return }
        var nid = trayData()
        _ = Shell_NotifyIconW(K.NIM_DELETE, &nid)
        trayAdded = false
    }

    static func trayIconFrame() -> CGRect? {
        var id = NOTIFYICONIDENTIFIER()
        id.cbSize = DWORD(MemoryLayout<NOTIFYICONIDENTIFIER>.size)
        id.hWnd = messageWindow
        id.uID = 1
        var rc = RECT()
        guard Shell_NotifyIconGetRect(&id, &rc) == 0 else { return nil }
        return toPoints(rc)
    }

    private static func buildMenu(_ items: [WinMenuEntry]) -> HMENU? {
        let menu = CreatePopupMenu()
        var boldIndex: UINT?
        for (i, it) in items.enumerated() {
            if it.id == 0 && it.title.isEmpty {
                _ = AppendMenuW(menu, K.MF_SEPARATOR, 0, nil)
                continue
            }
            var flags = K.MF_STRING
            if !it.enabled { flags |= K.MF_GRAYED }
            if it.checked { flags |= K.MF_CHECKED }
            if it.bold && boldIndex == nil { boldIndex = UINT(i) }
            var title = wide(it.title)
            if !it.children.isEmpty, let sub = buildMenu(it.children) {
                _ = AppendMenuW(menu, flags | K.MF_POPUP, UINT_PTR(UInt(bitPattern: sub)), &title)
            } else {
                _ = AppendMenuW(menu, flags, UINT_PTR(max(0, it.id)), &title)
            }
        }
        if let b = boldIndex { _ = SetMenuDefaultItem(menu, b, 1) }       // "默认项"会显示成粗体
        return menu
    }

    /// 弹出菜单，等你选好。返回选中项的 id，什么都没选返回 nil
    static func popupMenu(_ items: [WinMenuEntry], at p: CGPoint) -> Int? {
        guard let menu = buildMenu(items) else { return nil }
        var cursor = POINT()
        _ = GetCursorPos(&cursor)
        _ = SetForegroundWindow(messageWindow)           // 不先这样做，点菜单外面菜单不会消失（Windows 的老规矩）
        let r = TrackPopupMenu(menu, K.TPM_RETURNCMD | K.TPM_RIGHTBUTTON | K.TPM_NONOTIFY,
                               cursor.x, cursor.y, 0, messageWindow, nil)
        _ = PostMessageW(messageWindow, K.WM_NULL, 0, 0)
        _ = DestroyMenu(menu)
        let chosen = Int(unsafeBitCast(r, to: Int32.self))   // 带 TPM_RETURNCMD 时返回值就是选中项的 id
        return chosen > 0 ? chosen : nil
    }

    // MARK: - 系统自带的提示框

    /// okCancel = true：有"确定 / 取消"两个按钮，点确定返回 true
    static func messageBox(title: String, text: String, okCancel: Bool, warning: Bool, cancelIsDefault: Bool = false) -> Bool {
        let MB_OKCANCEL: UINT = 0x1, MB_ICONQUESTION: UINT = 0x20, MB_ICONWARNING: UINT = 0x30,
            MB_ICONINFORMATION: UINT = 0x40, MB_SETFOREGROUND: UINT = 0x10000, MB_TOPMOST: UINT = 0x40000
        let MB_DEFBUTTON2: UINT = 0x100     // 默认按钮是第二个（"取消"）
        var flags = MB_SETFOREGROUND | MB_TOPMOST
        if cancelIsDefault { flags |= MB_DEFBUTTON2 }
        flags |= okCancel ? MB_OKCANCEL : 0
        flags |= warning ? MB_ICONWARNING : (okCancel ? MB_ICONQUESTION : MB_ICONINFORMATION)
        return Int(MessageBoxW(nil, wide(text), wide(title), flags)) == K.IDOK
    }

    // MARK: - 改名的输入框

    static func askText(title: String, message: String, text: String, ok: String, cancel: String) -> String? {
        let s = scale
        func px(_ v: CGFloat) -> Int32 { Int32((v * s).rounded()) }
        let w = px(380), h = px(190)
        let sw = GetSystemMetrics(0), sh = GetSystemMetrics(1)       // 主屏幕宽高
        let style = K.WS_POPUP | K.WS_CAPTION | K.WS_SYSMENU
        askWindow = CreateWindowExW(K.WS_EX_TOPMOST | K.WS_EX_DLGMODALFRAME, className, wide(title), style,
                                    (sw - w) / 2, (sh - h) / 2, w, h, nil, nil, instance, nil)
        guard let dlg = askWindow else { return nil }
        let uiFont = font(sizePx: Int((13 * s).rounded()), weight: 400)
        func child(_ cls: String, _ text: String, _ st: DWORD, _ x: CGFloat, _ y: CGFloat, _ cw: CGFloat, _ ch: CGFloat,
                   id: Int, ex: DWORD = 0) -> HWND? {
            let c = CreateWindowExW(ex, wide(cls), wide(text), K.WS_CHILD | K.WS_VISIBLE | st,
                                    px(x), px(y), px(cw), px(ch), dlg, HMENU(bitPattern: UInt(id)), instance, nil)
            _ = SendMessageW(c, K.WM_SETFONT, WPARAM(UInt(bitPattern: uiFont)), 1)
            return c
        }
        _ = child("STATIC", message, K.SS_LEFT, 16, 12, 340, 56, id: 0)
        askEdit = child("EDIT", text, K.WS_TABSTOP | K.WS_BORDER | K.ES_AUTOHSCROLL, 16, 74, 340, 28, id: K.ID_EDIT)
        _ = child("BUTTON", ok, K.WS_TABSTOP | K.BS_DEFPUSHBUTTON, 176, 116, 86, 30, id: K.IDOK)
        _ = child("BUTTON", cancel, K.WS_TABSTOP, 270, 116, 86, 30, id: K.IDCANCEL)
        _ = ShowWindow(dlg, K.SW_SHOW)
        _ = SetForegroundWindow(dlg)
        _ = SetFocus(askEdit)
        _ = SendMessageW(askEdit, K.EM_SETSEL, 0, -1)                       // 全选，直接打字就替换

        askDone = false
        askResult = nil
        var msg = MSG()
        while !askDone && GetMessageW(&msg, nil, 0, 0) {
            if !IsDialogMessageW(dlg, &msg) {                    // 回车 = 确定，Esc = 取消，Tab 换输入框
                TranslateMessage(&msg)
                DispatchMessageW(&msg)
            }
        }
        _ = DestroyWindow(dlg)
        askWindow = nil
        askEdit = nil
        return askResult
    }

    private static func readAskText() -> String {
        guard let e = askEdit else { return "" }
        let n = GetWindowTextLengthW(e)
        var buf = [WCHAR](repeating: 0, count: Int(n) + 1)
        let got = GetWindowTextW(e, &buf, n + 1)
        return String(decoding: buf.prefix(Int(max(0, got))), as: UTF16.self)
    }

    // MARK: - 窗口消息

    static func handleMessage(_ h: HWND?, _ msg: UINT, _ wParam: WPARAM, _ lParam: LPARAM) -> LRESULT {
        // 改名输入框
        if let dlg = askWindow, h == dlg {
            switch msg {
            case K.WM_COMMAND:
                let id = Int(wParam & 0xFFFF)
                if id == K.IDOK {
                    askResult = readAskText()
                    askDone = true
                } else if id == K.IDCANCEL {
                    askDone = true
                }
                return 0
            case K.WM_CLOSE:
                askDone = true
                return 0
            default:
                return DefWindowProcW(h, msg, wParam, lParam)
            }
        }

        // 收系统消息的隐藏窗口
        if let mw = messageWindow, h == mw {
            switch msg {
            case K.WM_INPUT:
                var raw = RAWINPUT()
                var size = UINT(MemoryLayout<RAWINPUT>.size)
                let got = GetRawInputData(HRAWINPUT(bitPattern: UInt(bitPattern: Int(lParam))), K.RID_INPUT, &raw, &size,
                                          UINT(MemoryLayout<RAWINPUTHEADER>.size))
                if got != UINT.max && raw.header.dwType == K.RIM_TYPEKEYBOARD
                    && (raw.data.keyboard.Flags & K.RI_KEY_BREAK) == 0 {
                    keyCount &+= 1
                }
                return DefWindowProcW(h, msg, wParam, lParam)
            case K.WM_TRAY:
                let mouse = UINT(lParam & 0xFFFF)
                if mouse == K.WM_LBUTTONUP || mouse == K.WM_RBUTTONUP { onSystem?(.trayClick) }
                return 0
            case K.WM_POWERBROADCAST:
                switch wParam {
                case K.PBT_APMSUSPEND: onSystem?(.willSleep)
                case K.PBT_APMRESUMESUSPEND, K.PBT_APMRESUMEAUTOMATIC: onSystem?(.didWake)
                case K.PBT_POWERSETTINGCHANGE:
                    // POWERBROADCAST_SETTING：GUID(16 字节) + 长度(4 字节) + 数据。数据 0 = 熄屏，1 = 亮，2 = 变暗
                    if let p = UnsafeRawPointer(bitPattern: Int(lParam)) {
                        let v = p.load(fromByteOffset: 20, as: UInt8.self)
                        onSystem?(v == 0 ? .displayOff : .displayOn)
                    }
                default: break
                }
                return 1
            case K.WM_DISPLAYCHANGE:
                primaryHeightPx = CGFloat(GetSystemMetrics(K.SM_CYSCREEN))
                onSystem?(.displaysChanged)
                return 0
            case K.WM_SETTINGCHANGE:
                if wParam == K.SPI_SETWORKAREA { onSystem?(.displaysChanged) }      // 任务栏挪了 / 变大了
                return DefWindowProcW(h, msg, wParam, lParam)
            case K.WM_QUERYENDSESSION:
                return 1
            case K.WM_ENDSESSION:
                if wParam != 0 {
                    onSystem?(.endSession)
                    removeTray()
                }
                return 0
            default:
                if msg == taskbarCreatedMsg && taskbarCreatedMsg != 0 {      // 资源管理器重启了：托盘图标要重新放
                    trayAdded = false
                    addTray()
                    return 0
                }
                return DefWindowProcW(h, msg, wParam, lParam)
            }
        }

        // 猫、玩具、面板的窗口
        let wh = handle(h)
        func send(_ kind: WinMouse, _ delta: CGFloat = 0) {
            onMouse?(wh, kind, mouseLocation(), delta)
        }
        switch msg {
        case K.WM_MOUSEACTIVATE:
            return K.MA_NOACTIVATE                              // 点我们的窗口不抢焦点
        case K.WM_LBUTTONDOWN:
            captured = h
            _ = SetCapture(h)                                   // 拖出窗口外也能继续收到鼠标消息
            send(.leftDown)
            return 0
        case K.WM_LBUTTONUP:
            let was = captured
            captured = nil
            _ = ReleaseCapture()
            if was != nil { send(.leftUp) }
            return 0
        case K.WM_CAPTURECHANGED:
            if captured != nil {                                // 被别人抢走了：当作松手
                captured = nil
                send(.leftUp)
            }
            return 0
        case K.WM_RBUTTONDOWN:
            send(.rightDown)
            return 0
        case K.WM_MOUSEMOVE:
            if leaveTracked != h {
                leaveTracked = h
                var tme = TRACKMOUSEEVENT(cbSize: DWORD(MemoryLayout<TRACKMOUSEEVENT>.size), dwFlags: K.TME_LEAVE,
                                          hwndTrack: h, dwHoverTime: 0)
                _ = TrackMouseEvent(&tme)
            }
            send(captured == h && (wParam & K.MK_LBUTTON) != 0 ? .dragged : .moved)
            return 0
        case K.WM_MOUSELEAVE:
            if leaveTracked == h { leaveTracked = nil }
            send(.exited)
            return 0
        case K.WM_MOUSEWHEEL:
            let delta = Int16(truncatingIfNeeded: (wParam >> 16) & 0xFFFF)
            send(.scroll, CGFloat(delta) / 120 * 4)              // 一格滚轮 ≈ Mac 上滚一下
            return 0
        default:
            return DefWindowProcW(h, msg, wParam, lParam)
        }
    }
}
#endif
