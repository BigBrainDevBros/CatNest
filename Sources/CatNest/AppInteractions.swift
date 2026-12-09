#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// 菜单里的小功能
extension AppDelegate {
    func setupInteractions() {
        setupFullscreenRoom()
    }

    /// "一起玩"子菜单
    func playMenuActions() -> [MenuAction] { [] }

    /// 菜单里的开关
    func topMenuActions() -> [MenuAction] {
        [starterMenuAction(), awaitingStarter ? nil : roomMenuAction()].compactMap { $0 }
    }
}
