#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

// 跨平台的小工具：Mac 和 Windows 都用这里的函数，具体怎么做由各自的平台决定。

/// 每隔 interval 秒在主线程做一次 body（repeats = false 就只做一次）。
/// 以前用的是 Timer(target:selector:)，那个要靠 Objective-C，Windows 上没有，所以统一换成闭包写法。
@MainActor
@discardableResult
func makeTimer(_ interval: TimeInterval, repeats: Bool = true, tolerance: TimeInterval = 0,
               _ body: @escaping @MainActor () -> Void) -> Timer {
    let t = Timer(timeInterval: interval, repeats: repeats) { _ in
        MainActor.assumeIsolated { body() }
    }
    t.tolerance = tolerance
    RunLoop.main.add(t, forMode: .common)       // .common：菜单打开时也照样走
    return t
}

/// 过 seconds 秒以后在主线程做一次 body
@MainActor
func after(_ seconds: Double, _ body: @escaping @MainActor () -> Void) {
    makeTimer(seconds, repeats: false, body)
}

/// 读"你在不在电脑前"：多久没碰鼠标键盘、一共按了多少次键。
/// 只读数字，不知道你按了什么键，也不需要任何权限。
@MainActor
enum SystemInput {
    /// 多少秒没碰鼠标键盘了
    static func idleSeconds() -> Double {
        #if canImport(AppKit) && !WINSHIM
        guard let anyInput = CGEventType(rawValue: ~0) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        #else
        return Backend.idleSeconds()
        #endif
    }

    /// 开机以来一共按了多少次键（只用来算"打字快不快"，会绕回 0）
    static func keyDownCount() -> UInt32 {
        #if canImport(AppKit) && !WINSHIM
        return CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown)
        #else
        return Backend.keyDownCount()
        #endif
    }
}
