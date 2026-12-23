#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// 要画的一张小图
struct DrawItem {
    var image: CGImage
    var x: CGFloat          // 左下角位置，单位：像素格
    var y: CGFloat
    var scale: CGFloat = 1  // 1 = 图片的一个像素占一个格子
    var alpha: CGFloat = 1
}

/// 收到鼠标事件的对象要实现这几个方法（protocol = "协议"，相当于一份约定好的方法清单）
@MainActor
protocol PixelMouseHandler: AnyObject {
    func pixelMouseDown(_ view: PixelView, at p: CGPoint)
    func pixelMouseDragged(_ view: PixelView, to p: CGPoint)
    func pixelMouseUp(_ view: PixelView, at p: CGPoint)
    func pixelRightMouseDown(_ view: PixelView, with event: NSEvent)
    func pixelScroll(_ view: PixelView, deltaY: CGFloat)
}

extension PixelMouseHandler {
    /// 默认什么都不做：只有猫关心滚轮（揉肚皮），玩具和柜子不用写这个方法
    func pixelScroll(_ view: PixelView, deltaY: CGFloat) {}
}

/// 根据最近一小段鼠标轨迹估算"甩出去"的速度（猫和玩具共用）
struct DragTracker {
    private var samples: [(t: CFTimeInterval, p: CGPoint)] = []

    mutating func reset(_ p: CGPoint, _ now: CFTimeInterval) { samples = [(now, p)] }

    mutating func add(_ p: CGPoint, _ now: CFTimeInterval) {
        samples.append((now, p))
        samples.removeAll { now - $0.t > 0.12 }
    }

    var velocity: CGVector {
        guard let first = samples.first, let last = samples.last, last.t - first.t > 0.01 else { return .zero }
        let dt = CGFloat(last.t - first.t)
        return CGVector(dx: (last.p.x - first.p.x) / dt, dy: (last.p.y - first.p.y) / dt)
    }

    /// 被甩出去时实际用的速度（打个折，再限制一下上限）
    var throwVelocity: CGVector {
        let v = velocity
        return CGVector(dx: clamp(v.dx * 0.6, -700, 700), dy: clamp(v.dy * 0.5, -300, 700))
    }
}

/// 穿透模式状态：开启后所有宠物/玩具窗口完全忽略鼠标点击并轻微半透明，绝不打断桌面工作流
@MainActor
enum GhostMode {
    static var enabled = false
    static let alpha: CGFloat = 0.55
}

/// 透明小窗口要不要接收点击（Mac 和 Windows 的 PetPanel 共用这段逻辑）
@MainActor
extension PetPanel {
    /// 一格像素画多大变了（进出全屏小屋时建筑会放大）：窗口跟着变大变小，重画一次
    func fit(_ view: PixelView, cells: (w: Int, h: Int), pixel: CGFloat) {
        guard view.pixelScale != pixel else { return }
        view.pixelScale = pixel
        setFrame(NSRect(origin: frame.origin, size: NSSize(width: CGFloat(cells.w) * pixel, height: CGFloat(cells.h) * pixel)), display: false)
        view.needsDisplay = true
    }

    /// 根据"鼠标是不是在东西上"决定要不要接收点击（其他地方的点击穿透到下面的窗口）
    /// origin：画布左下角在屏幕上的位置（窗口比画布大时要传，比如猫的窗口）；不传就是窗口左下角
    func updatePassThrough(hitBox: GridBox?, offsetY: CGFloat = 0, origin: CGPoint? = nil, force: Bool = false) {
        if GhostMode.enabled {
            if !ignoresMouseEvents { ignoresMouseEvents = true }
            #if canImport(AppKit) && !WINSHIM
            if alphaValue != GhostMode.alpha { alphaValue = GhostMode.alpha }
            #endif
            return
        }
        #if canImport(AppKit) && !WINSHIM
        if alphaValue != 1 { alphaValue = 1 }
        #endif
        let ps = CatCanvas.pixelSize
        let m = NSEvent.mouseLocation
        let o = origin ?? frame.origin
        let gx = Int(floor((m.x - o.x) / ps))
        let gy = Int(floor((m.y - o.y) / ps - offsetY))
        let over = force || (isVisible && (hitBox?.contains(gx, gy, margin: 1) ?? false))
        if ignoresMouseEvents == over { ignoresMouseEvents = !over }
    }

    /// 同上，但一格一格地判断（猫爬架又高又空，用外框的话会挡住后面一大片窗口）。
    /// hit(x, y) 返回 true = 这一格上有东西
    func updatePassThrough(force: Bool = false, pixel: CGFloat? = nil, hit: (Int, Int) -> Bool) {
        if GhostMode.enabled {
            if !ignoresMouseEvents { ignoresMouseEvents = true }
            #if canImport(AppKit) && !WINSHIM
            if alphaValue != GhostMode.alpha { alphaValue = GhostMode.alpha }
            #endif
            return
        }
        #if canImport(AppKit) && !WINSHIM
        if alphaValue != 1 { alphaValue = 1 }
        #endif
        let ps = pixel ?? CatCanvas.pixelSize
        let m = NSEvent.mouseLocation
        let gx = Int(floor((m.x - frame.minX) / ps))
        let gy = Int(floor((m.y - frame.minY) / ps))
        var over = force
        if !over && isVisible {
            // 鼠标周围 1 格也算，免得边缘点不中
            outer: for dy in -1...1 {
                for dx in -1...1 where hit(gx + dx, gy + dy) {
                    over = true
                    break outer
                }
            }
        }
        if ignoresMouseEvents == over { ignoresMouseEvents = !over }
    }
}
