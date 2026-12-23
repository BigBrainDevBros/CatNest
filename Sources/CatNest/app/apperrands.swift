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

// 右键面板上的"去玩 / 回家 / 游乐屋 / 隐藏"：现在能不能点、点了做什么。每种宠物怎么做在 PlayGuests.swift
extension AppDelegate {
    func errands(for guest: (any PlayGuest)?) -> Set<PetErrand> {
        guard let g = guest, !g.touring else { return [] }
        var out: Set<PetErrand> = canTuck(g) ? [.hide] : []
        guard g.canBeGuided else { return out }
        out.insert(.play)
        if g.canGoHome { out.insert(.home) }
        if room.anyHome(.playhouse) == nil {
            out.insert(.playhouse)                          // 还没买：点了打开商店
        } else if room.home(.playhouse) != nil, !room.neatMode, room.loop?.calmMode != true, room.playhouse.hasRoom(room), !room.playhouse.isVisiting(g) {
            out.insert(.playhouse)
        }
        return out
    }

    func run(_ errand: PetErrand, for guest: (any PlayGuest)?) {
        guard let g = guest, errands(for: g).contains(errand) else { return }
        let now = CACurrentMediaTime()
        switch errand {
        case .play: g.playNow(now)
        case .home: g.goHomeNow(now)
        case .hide: tuck(g)
        case .playhouse:
            if room.anyHome(.playhouse) == nil { openShop(near: nil) } else { room.playhouse.invite(g, room: room, now) }
        }
        loop.requestFrame()
        room.requestFrame()
    }
}
