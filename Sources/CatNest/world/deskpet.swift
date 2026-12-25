#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

/// Unified interface for desktop companions managed by `Playroom` and `GameLoop`.
@MainActor
protocol DeskPet: AnyObject {
    var petID: UUID { get }
    var isBeingDragged: Bool { get }
    func petDesiredFPS(hidden: Bool) -> Double
    func petStep(now: CFTimeInterval, dt: CGFloat, floor: Floor)
    func petRender(now: CFTimeInterval, hidden: Bool)
}

extension Dog: DeskPet {
    var petID: UUID { id }
    var isBeingDragged: Bool { act == .dragged }
    func petDesiredFPS(hidden: Bool) -> Double { desiredFPS(hidden: hidden) }
    func petStep(now: CFTimeInterval, dt: CGFloat, floor: Floor) { step(now: now, dt: dt, floor: floor) }
    func petRender(now: CFTimeInterval, hidden: Bool) { render(now: now, hidden: hidden) }
}

extension Snake: DeskPet {
    var petID: UUID { id }
    var isBeingDragged: Bool { act == .dragged }
    func petDesiredFPS(hidden: Bool) -> Double { desiredFPS(hidden: hidden) }
    func petStep(now: CFTimeInterval, dt: CGFloat, floor: Floor) { step(now: now, dt: dt, floor: floor) }
    func petRender(now: CFTimeInterval, hidden: Bool) { render(now: now, hidden: hidden) }
}

extension Tiger: DeskPet {
    var petID: UUID { id }
    var isBeingDragged: Bool { act == .dragged }
    func petDesiredFPS(hidden: Bool) -> Double { desiredFPS }
    func petStep(now: CFTimeInterval, dt: CGFloat, floor: Floor) { step(now: now, dt: dt, floor: floor) }
    func petRender(now: CFTimeInterval, hidden: Bool) { render(now: now, hidden: hidden) }
}

extension Critter: DeskPet {
    var petID: UUID { id }
    var isBeingDragged: Bool { act == .dragged }
    func petDesiredFPS(hidden: Bool) -> Double { desiredFPS }
    func petStep(now: CFTimeInterval, dt: CGFloat, floor: Floor) { step(now: now, dt: dt, floor: floor) }
    func petRender(now: CFTimeInterval, hidden: Bool) { render(now: now, hidden: hidden) }
}
