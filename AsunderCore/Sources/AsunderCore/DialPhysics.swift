import Foundation

/// The physics of the tuning wheel: inertia, friction, notches, and the
/// lagging needle. No drawing and no touch handling here, just the motion,
/// so it can be tested anywhere and any dial form (wheel, knob) can share it.
///
/// Positions are in band fractions and are NOT wrapped: spin forward forever
/// and `position` keeps climbing (3.25 means three laps plus a quarter).
/// That keeps the motion smooth across the seam. Use `band` / `needleBand`
/// when you want the place on the loop.
///
/// How it's driven, once per screen frame:
///     grab()            finger down: the wheel stops dead under it
///     drag(by:)         finger moved: the wheel follows it exactly, except
///                       on a signal, which holds on (Tuning.holdNotches)
///     release()         finger up: a flick keeps spinning, anything slower stays put
///     step(dt)          time passes: coast, slow down, settle into a notch
public struct DialPhysics {

    /// Where the wheel is (unwrapped band fraction).
    public private(set) var position: Double
    /// How fast it's turning (band fractions per second). 0 when held still or stopped.
    public private(set) var velocity: Double = 0
    /// Where the needle/readout is. Chases `position` with a slight lag.
    public private(set) var needle: Double
    /// True while a finger is on the wheel.
    public private(set) var isHeld = false

    /// Places the wheel snaps onto when it comes to rest nearby (feature centers).
    /// The app keeps this up to date; see Tuning.snapToFeature.
    public var snapPoints: [BandPosition] = []

    // How the wheel is geared. The bench leaves these alone; the COMB page gears
    // it down (AsunderCore/Comb.swift).
    /// How much band one detent of FEEL covers. Every feel number in Tuning that's
    /// "in detents" (flicks, holds, settling) is measured in these.
    public var unit: Double = Tuning.detentSpacing
    /// How far apart the notches are: where it ticks, and where it comes to rest.
    /// On the bench it's the same as `unit`.
    public var notch: Double = Tuning.detentSpacing
    /// The furthest a snap point ever reaches, as a band fraction, however the
    /// wheel is geared. The bench has no limit of its own.
    public var snapReach: Double = .infinity

    /// The notch the wheel is easing into after it slowed down, if any.
    private var settleTarget: Double?
    /// Finger movement since the last step, used to measure flick speed.
    private var pendingDrag: Double = 0

    // A signal holding the wheel while the finger is on it.
    /// The snap point holding it (unwrapped), or nil.
    private var heldAt: Double?
    /// How far the finger has pulled away from it so far (band fraction).
    private var pull: Double = 0
    /// False just after pulling free, so it isn't grabbed straight back.
    private var canBeHeld = true

    // Watching for the finger to rest, so that lifting it can't move the tuning.
    /// Where the finger last was when we checked it for movement.
    private var stillPlace: Double = 0
    /// How long it has stayed there, in seconds.
    private var stillFor: Double = 0
    /// The last place the finger properly rested, if it has rested since it landed.
    private var restPlace: Double?
    /// How long ago it left that place, in seconds.
    private var sinceRest: Double = 0

    public init(start: Double) {
        position = start
        needle = start
    }

    // MARK: Reading it

    public var band: BandPosition { BandPosition(position) }
    public var needleBand: BandPosition { BandPosition(needle) }

    /// Which notch the wheel is nearest. Changes halfway between notches,
    /// which is where a real detent clicks (going over the hump).
    public var detentIndex: Int { Self.detentIndex(of: position, notch: notch) }

    public static func detentIndex(of position: Double, notch: Double = Tuning.detentSpacing) -> Int {
        Int((position / notch).rounded())
    }

    /// Nothing is moving: no finger, no spin, no settling, needle caught up.
    /// The app can stop redrawing until the next touch.
    public var isAtRest: Bool {
        !isHeld && velocity == 0 && settleTarget == nil && needle == position
    }

    // MARK: Driving it

    /// Let go of everything and stand still, right here. (Used when the page
    /// changes, so a spin on one page doesn't carry on in another's gearing.)
    public mutating func stop() {
        isHeld = false
        velocity = 0
        settleTarget = nil
        pendingDrag = 0
        heldAt = nil
        pull = 0
    }

    public mutating func grab() {
        isHeld = true
        velocity = 0
        settleTarget = nil
        pendingDrag = 0
        stillPlace = position
        stillFor = 0
        restPlace = nil
        sinceRest = 0
        // Picked up while sitting on a signal: it holds on from the start.
        heldAt = snapPoint(near: position, within: 0.01)
        pull = 0
        canBeHeld = true
    }

    /// The finger moved by `delta` (band fraction). The wheel tracks it exactly,
    /// unless a signal has hold of it.
    public mutating func drag(by delta: Double) {
        pendingDrag += delta  // the finger's own speed, held or not
        guard Tuning.holdNotches > 0 else {
            position += delta
            return
        }
        if heldAt != nil {
            pullAway(delta)
        } else if let point = snapPointReached(by: delta) {
            let past = position + delta - point  // how far beyond it this move went
            position = point
            heldAt = point
            pull = 0
            // Stopping short of it isn't pulling away, only going past is.
            if past * delta > 0 { pullAway(past) }
        } else {
            position += delta
            if snapPoint(near: position, within: Tuning.holdReach) == nil { canBeHeld = true }
        }
    }

    /// The finger moved while a signal has the wheel. It stays put until the
    /// finger has gone holdNotches, then carries on from there, with no jump.
    private mutating func pullAway(_ delta: Double) {
        pull += delta
        let limit = Tuning.holdNotches * unit
        guard abs(pull) > limit else { return }
        position += pull > 0 ? pull - limit : pull + limit
        heldAt = nil
        pull = 0
        canBeHeld = false
    }

    /// The snap point this move would cross, or come within holdReach of.
    private func snapPointReached(by delta: Double) -> Double? {
        if let crossed = snapPointCrossed(moving: delta) { return crossed }
        return canBeHeld ? snapPoint(near: position + delta, within: Tuning.holdReach) : nil
    }

    public mutating func release() {
        isHeld = false
        pendingDrag = 0
        let limit = Tuning.maxFlickSpeed * unit
        velocity = min(max(velocity, -limit), limit)

        // Too slow to be a flick: the hand was placing it, so it stays put.
        if abs(velocity) < Tuning.flickSpeed * unit {
            velocity = 0
            undoLift()
            beginSettle(towards: nil)
        } else if heldAt != nil && abs(velocity) < (Tuning.flickSpeed + Tuning.catchSpeed) * unit {
            // On a signal, and not flicked hard enough to leave it.
            velocity = 0
        } else {
            // A flick only spins with the speed it has ABOVE flickSpeed. So a swipe
            // just fast enough barely rolls, instead of leaping a dozen notches.
            let kept = abs(velocity) - Tuning.flickSpeed * unit
            velocity = velocity < 0 ? -kept : kept
        }
    }

    /// Let go without coasting: stop where it is and settle, pulled onto a
    /// feature if one is within `snapNotches`. (How the joystick lets go.)
    public mutating func stopAndSettle(snapNotches: Double) {
        isHeld = false
        pendingDrag = 0
        velocity = 0
        beginSettle(towards: nil, snapNotches: snapNotches)
    }

    /// Advance time by `dt` seconds.
    public mutating func step(_ elapsed: Double) {
        let dt = min(elapsed, Tuning.maxFrameStep)
        guard dt > 0 else { return }

        if isHeld {
            // Measure how fast the finger is moving, smoothed, so that on
            // release the wheel carries on at that speed. A finger that stops
            // and then lifts reads ~0, so it doesn't flick.
            // (The real time, not the capped one: if the phone drops frames, the
            // capped one would make a slow drag look like a flick.)
            let instant = pendingDrag / elapsed
            velocity += (instant - velocity) * ease(elapsed, over: Tuning.flickSmoothing)
            pendingDrag = 0
            watchForRest(dt)

        } else if let target = settleTarget {
            // Seating into a notch.
            position += (target - position) * ease(dt, over: 1 / Tuning.settleRate)
            if abs(target - position) < unit * 0.001 {
                position = target
                settleTarget = nil
            }

        } else if velocity != 0 {
            // Coasting: friction takes away a fixed share of speed each second.
            velocity *= exp(-Tuning.coastFriction * dt)
            let moved = velocity * dt
            if let caught = signalPassed(moving: moved) {
                // Rolling slowly over a signal: it catches the wheel.
                velocity = 0
                settleTarget = caught
                position += moved
            } else {
                position += moved
            }
            if velocity != 0 && abs(velocity) < Tuning.settleSpeed * unit {
                let direction = velocity
                velocity = 0
                beginSettle(towards: direction)
            }
        }

        // The needle chases the wheel.
        needle += (position - needle) * ease(dt, over: Tuning.needleLag)
        if !isHeld && abs(position - needle) < unit * 0.001 {
            needle = position
        }
    }

    /// How many notches away the nearest snap point is (infinity if there are none).
    public var notchesToSnapPoint: Double {
        snapPoints.map { abs(band.distance(to: $0)) }.min().map { $0 / unit } ?? .infinity
    }

    // MARK: Helpers

    /// The snap point the wheel is about to roll over in this step, if it's going
    /// slowly enough to be caught (Tuning.catchSpeed). Unwrapped, like snapPoint.
    private func signalPassed(moving delta: Double) -> Double? {
        guard abs(velocity) < Tuning.catchSpeed * unit else { return nil }
        return snapPointCrossed(moving: delta)
    }

    /// The first snap point between here and `delta` further on, if there is one.
    private func snapPointCrossed(moving delta: Double) -> Double? {
        for point in snapPoints {
            let gap = band.distance(to: point)
            // Ahead of the wheel (same direction), and no further than this step goes.
            if gap * delta > 0 && abs(gap) <= abs(delta) { return position + gap }
        }
        return nil
    }

    /// Called every step while a finger is on the wheel: notes where it rests.
    private mutating func watchForRest(_ dt: Double) {
        sinceRest += dt
        if abs(position - stillPlace) <= Tuning.restWobble * unit {
            stillFor += dt
            return
        }
        // It moved. If it had been resting until now, remember where.
        if stillFor >= Tuning.restTime {
            restPlace = stillPlace
            sinceRest = 0
        }
        stillPlace = position
        stillFor = 0
    }

    /// A fingertip rolls a little as it leaves the glass, which turns the wheel.
    /// If the finger was resting just before it lifted, go back to that spot.
    private mutating func undoLift() {
        if stillFor >= Tuning.restTime {
            // Resting right up to the lift. Only a last-instant jump needs undoing.
            if abs(position - stillPlace) > Tuning.restWobble * unit {
                position = stillPlace
            }
        } else if let restPlace, sinceRest <= Tuning.liftTime {
            position = restPlace
        }
    }

    /// Start easing into a notch after a coast: the next notch ahead, so there's
    /// no backwards jerk. With no direction (it was let go, not flicked) it
    /// stays exactly where it was left, between notches or not.
    /// But if a feature's center is close to where the wheel is, settle on the
    /// feature instead (lock-on snap).
    /// Does nothing when notches are turned off (settleRate = 0).
    private mutating func beginSettle(towards direction: Double?, snapNotches: Double = Tuning.snapToFeature) {
        guard Tuning.settleRate > 0 else { return }
        if let feature = snapPoint(near: position, within: snapNotches) {
            settleTarget = feature
            return
        }
        guard let direction else { return }
        let inDetents = position / notch
        let place = direction > 0 ? inDetents.rounded(.up) : inDetents.rounded(.down)
        settleTarget = place * notch
    }

    /// The nearest snap point to `place`, if one is within that many notches.
    /// Returned unwrapped, on the same lap as `place`, so the wheel doesn't spin round to it.
    private func snapPoint(near place: Double, within notches: Double) -> Double? {
        let reach = min(notches * unit, snapReach)
        var best: Double?
        var bestGap = Double.infinity
        for point in snapPoints {
            let gap = BandPosition(place).distance(to: point)   // the short way round
            if abs(gap) <= reach && abs(gap) < bestGap {
                best = place + gap
                bestGap = abs(gap)
            }
        }
        return best
    }

    /// The share of the remaining gap to close in `dt`, for a smooth chase
    /// that takes about `tau` seconds. Same feel at 60 or 120 frames a second.
    private func ease(_ dt: Double, over tau: Double) -> Double {
        tau <= 0 ? 1 : 1 - exp(-dt / tau)
    }
}
