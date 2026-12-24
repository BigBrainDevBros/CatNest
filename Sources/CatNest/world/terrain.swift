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

#if canImport(AppKit) && !WINSHIM
/// 找 Dock 的真实位置。
///
/// macOS 没有公开 API 能拿到 Dock 有多宽（Dock 的窗口是铺满整个屏幕的透明窗口）。
/// 这里用 WindowServer 的私有函数 `SLSGetDockRectWithReason`（窗口管理器 yabai 也在用）。
/// 私有函数随时可能被苹果改掉，所以用 dlsym 在运行时查找：找不到就返回 nil，
/// 调用方退回"整条屏幕底边都是 Dock"的旧逻辑，不会崩溃。
@MainActor
enum DockLocator {
    // @convention(c)：这是一个 C 函数指针的类型
    private typealias ConnectionFn = @convention(c) () -> Int32
    private typealias DockRectFn = @convention(c) (Int32, UnsafeMutablePointer<CGRect>, UnsafeMutablePointer<Int32>) -> Int32

    /// 第一次用到时才去查找函数（static let 是懒加载的，而且只执行一次）
    private static let functions: (connection: ConnectionFn, dockRect: DockRectFn)? = {
        guard let sky = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY),
              let c = dlsym(sky, "SLSMainConnectionID"),
              let r = dlsym(sky, "SLSGetDockRectWithReason") else { return nil }
        return (unsafeBitCast(c, to: ConnectionFn.self), unsafeBitCast(r, to: DockRectFn.self))
    }()

    private static var cached: CGRect?
    private static var cachedAt: CFTimeInterval = -100

    /// Dock 的矩形（Cocoa 坐标）。打开 / 退出 App 时 Dock 会变宽变窄，所以每 2 秒重新查一次
    /// （这个函数要问 WindowServer，一次大约 3 毫秒，不能每帧都查）。
    static func dockFrame() -> CGRect? {
        let now = CACurrentMediaTime()
        if now - cachedAt < 2 { return cached }
        cachedAt = now
        cached = nil
        guard let fns = functions else { return nil }
        var rect = CGRect.zero
        var reason: Int32 = 0
        guard fns.dockRect(fns.connection(), &rect, &reason) == 0, rect.width > 0, rect.height > 0 else { return nil }
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        cached = CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
        return cached
    }
}
#else
/// Windows 版：没有 Dock，地面就是任务栏顶上。
/// 任务栏在屏幕底边、而且没有设成"自动隐藏"时才算；在侧边、顶上或者自动隐藏，就落到屏幕最底边。
@MainActor
enum DockLocator {
    private static var cached: CGRect?
    private static var cachedAt: CFTimeInterval = -100

    /// 任务栏的矩形（Mac 坐标）。每 2 秒重新查一次
    static func dockFrame() -> CGRect? {
        let now = CACurrentMediaTime()
        if now - cachedAt < 2 { return cached }
        cachedAt = now
        cached = Backend.taskbarFrame()
        return cached
    }
}

#endif

/// 桌面上所有猫共用的信息
@MainActor
enum Desk {
    /// 正被全屏 App 占着的屏幕。全屏时那块屏幕没有 Dock，猫会落到屏幕最底边。
    static var fullscreenFrames: [CGRect] = []
    /// 全屏小屋开着的那块屏幕（见 FullscreenRoom.swift）；nil = 没开。
    /// 开着的时候，地面是小屋的地板，整条屏幕都能走
    static var roomFrame: CGRect?
    /// 小屋地板的高度（Mac 的全屏空间里没有 Dock，自己定一个）；nil = 任务栏上沿
    static var roomFloorY: CGFloat?
    /// 游乐场窗口里的"地面"（见 Playground.swift）：minY = 草地顶，minX / maxX = 两边的围栏；nil = 没开。
    /// 开着的时候，所有宠物、建筑、玩具都住在里面，桌面上空出来
    static var playgroundFloor: CGRect?
}

/// 一块屏幕的"地形"。
/// 主界面：地面就是 Dock 顶，而且猫只在 Dock 的真实宽度范围里活动（不会悬在 Dock 旁边的半空中）。
/// 全屏 / Dock 自动隐藏 / Dock 在侧边：没有 Dock，地面是屏幕最底边，整条都能走。
struct Terrain {
    let floorY: CGFloat     // 屏幕最底边
    let minX: CGFloat       // 屏幕左右边界
    let maxX: CGFloat
    let dock: CGRect?       // Dock；没有的时候为 nil

    /// 地面高度
    var groundY: CGFloat { dock?.maxY ?? floorY }

    /// 猫中心点能活动的横向范围
    func walkRange(halfWidth h: CGFloat) -> ClosedRange<CGFloat> {
        var lo = minX + h, hi = maxX - h
        if let d = dock {                       // 有 Dock：只在 Dock 上方，允许稍微探出边缘一点
            lo = max(lo, d.minX + h * 0.3)
            hi = min(hi, d.maxX - h * 0.3)
        }
        if hi < lo {
            let mid = (lo + hi) / 2
            return mid...mid
        }
        return lo...hi
    }

    /// 从 x 附近落地 / 跳回来时瞄准的位置：活动范围里离 x 最近、再往里收一点的点（免得正好卡在边上）
    func landingX(near x: CGFloat, halfWidth h: CGFloat) -> CGFloat {
        let r = walkRange(halfWidth: h)
        let inset = min(8, (r.upperBound - r.lowerBound) / 2)
        return clamp(x, r.lowerBound + inset, r.upperBound - inset)
    }

    /// Safe horizontal range for perching on top of a window, excluding macOS titlebar traffic-light buttons (left 84pt).
    static func safePerchRange(windowFrame: CGRect, visibleFrame: CGRect, halfWidth: CGFloat) -> ClosedRange<CGFloat>? {
        let lo = max(windowFrame.minX + 84, visibleFrame.minX + halfWidth + 4)
        let hi = min(windowFrame.maxX, visibleFrame.maxX) - halfWidth - 4
        guard hi > lo else { return nil }
        return lo...hi
    }

    /// Finds an adjacent display sharing vertical overlap in the requested horizontal direction.
    static func adjacentScreen(from current: CGRect, screens: [CGRect], movingRight: Bool) -> CGRect? {
        let candidates = screens.filter { other in
            guard other != current else { return false }
            let overlapY = min(current.maxY, other.maxY) - max(current.minY, other.minY)
            guard overlapY > 40 else { return false }
            return movingRight ? other.minX >= current.maxX - 4 : other.maxX <= current.minX + 4
        }
        return movingRight
            ? candidates.min { $0.minX < $1.minX }
            : candidates.max { $0.maxX < $1.maxX }
    }
}

extension Desk {
    /// 全屏小屋开着时，那块屏幕上别的程序的窗口都被小屋挡住了：猫不能再跳上去
    @MainActor static func hidingRoomWindows(_ list: [WindowInfo]) -> [WindowInfo] {
        if playgroundFloor != nil { return [] }         // 游乐场开着：大家都待在院子里，不去别的窗口上
        guard let r = roomFrame else { return list }
        return list.filter { !$0.frame.intersects(r) }
    }
}

extension Terrain {
    /// 算出某块屏幕现在的地形（不需要猫：没有猫的时候，柜子和狗也要知道地面在哪）
    @MainActor
    static func of(_ screen: NSScreen) -> Terrain {
        let f = screen.frame, vf = screen.visibleFrame
        if let p = Desk.playgroundFloor {
            // 游乐场：不管在哪块屏幕上，地面都是院子里的草地（大家会跳进去）
            return Terrain(floorY: p.minY, minX: p.minX, maxX: p.maxX, dock: nil)
        }
        if let room = Desk.roomFrame, f.contains(room) {
            // 全屏小屋：左右整条都能走
            if let y = Desk.roomFloorY { return Terrain(floorY: y, minX: room.minX, maxX: room.maxX, dock: nil) }
            return Terrain(floorY: vf.minY, minX: vf.minX, maxX: vf.maxX, dock: nil)
        }
        var dock: CGRect?
        let fullscreen = Desk.fullscreenFrames.contains(f)     // 全屏时没有 Dock
        let dockReserved = vf.minY - f.minY >= 20              // Dock 在底部而且没有自动隐藏
        if !fullscreen && dockReserved {
            if let d = DockLocator.dockFrame() {
                // 横放、贴着这块屏幕底边的才算
                if d.width > d.height, abs(d.minY - f.minY) < 4, d.midX >= f.minX, d.midX <= f.maxX {
                    dock = d
                }
            } else {
                // 拿不到 Dock 的真实大小：退回旧逻辑，整条底边都当作 Dock
                dock = CGRect(x: f.minX, y: f.minY, width: f.width, height: vf.minY - f.minY)
            }
        }
        return Terrain(floorY: f.minY, minX: vf.minX, maxX: vf.maxX, dock: dock)
    }
}

extension CatController {
    /// 算出某块屏幕现在的地形
    func terrain(_ screen: NSScreen) -> Terrain { Terrain.of(screen) }

    var currentTerrain: Terrain {
        guard let screen = screenUnder(pos) else {
            return Terrain(floorY: 0, minX: 0, maxX: 800, dock: nil)
        }
        return terrain(screen)
    }
}
