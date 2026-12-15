#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// 别的 App 的一个窗口（我们只读位置，不碰它）
struct WindowInfo {
    let id: CGWindowID
    let ownerPID: pid_t
    let layer: Int          // 0 = 普通窗口；数字越大越靠上（浮动面板、Dock、菜单栏……）
    let alpha: Double
    let isOnScreen: Bool
    let frame: CGRect       // 已经换算成 Cocoa 坐标（原点在主屏幕左下角）

    /// "普通窗口"：普通层级、不透明、不是一像素的隐形小窗口
    var isNormal: Bool { layer == 0 && alpha > 0.05 && frame.width >= 80 && frame.height >= 50 }
    /// 够大，猫可以趴在它顶上
    var canBePerch: Bool { isNormal && frame.width >= 140 && frame.height >= 60 }
}
