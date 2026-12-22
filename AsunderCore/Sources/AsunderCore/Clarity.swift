import Foundation

// THE CLARITY GAUGE, AS NUMBERS (wireframe, Dec 20).
//
// Two bars on the scope:
//   - CLARITY (left): rises while you hold the joystick UP and the dial is
//     locked on a transmission. The scope's beam sharpens as it rises.
//   - ENTROPY (right): starts full and drains while CLARITY is up. (Named by
//     Evan, Dec 21: it's what they are diving through. It was called HER.)
// Let go, or lose the lock, and CLARITY drains away. Pull the stick DOWN and
// it drains faster.
//
// THE FOCUS KEY (Evan's bench flow, Dec 21) locks onto the clear signal: once
// CLARITY is up to BenchTuning.focusFromClarity, press it and CLARITY stays
// where it is without the stick. ENTROPY keeps draining while it's held.
// It lets go if you press it again, tune away, pull the stick down, or her
// side runs out.
//
// WHAT'S STILL OPEN (Evan's to decide; each is a placeholder here):
//   - What happens when ENTROPY runs out. For now CLARITY just can't rise
//     any more and falls back.
//   - Whether ENTROPY refills. For now it does, slowly, once CLARITY is back
//     at zero and the stick is no longer pushed up
//     (BenchTuning.costRefillSeconds; 0 = never).
//   - Whether any of this is remembered between sessions. For now it isn't.
//
// Plain names on purpose: `clarity` and `reserve` are just two numbers.

/// Where the two bars are. Both run 0 (empty) to 1 (full).
public struct ClarityState: Equatable {
    /// The left bar.
    public var clarity: Double
    /// The right bar: what is left on ENTROPY.
    public var reserve: Double

    /// Whether the FOCUS key is holding the clarity where it is.
    public var held: Bool
    /// Whether CLARITY has reached the point where FOCUS can catch it. It stays
    /// true for a moment as CLARITY falls, so you have time to let go of the
    /// stick and press the key (BenchTuning.focusUntilClarity).
    public var ready = false

    /// The gauge as it is when the app opens: no clarity, ENTROPY full.
    public init(clarity: Double = 0, reserve: Double = 1, held: Bool = false) {
        self.clarity = clarity
        self.reserve = reserve
        self.held = held
    }

    /// Is the signal clear enough for FOCUS to catch it?
    public func canFocus(locked: Bool) -> Bool {
        locked && reserve > 0 && Self.clearEnough(clarity, wasReady: ready)
    }

    /// The FOCUS key was pressed: catch the signal, or let go if it's already
    /// held. If it isn't clear enough yet, nothing changes.
    public func pressingFocus(locked: Bool) -> ClarityState {
        var next = self
        next.held = !held && canFocus(locked: locked)
        return next
    }

    private static func clearEnough(_ clarity: Double, wasReady: Bool) -> Bool {
        clarity >= (wasReady ? BenchTuning.focusUntilClarity : BenchTuning.focusFromClarity)
    }

    /// `x` kept between 0 and 1.
    private static func unit(_ x: Double) -> Double { x < 0 ? 0 : x > 1 ? 1 : x }

    /// How much of a bar moves in `dt` seconds when the whole bar takes `seconds`. 0 seconds = never.
    private static func share(_ dt: Double, _ seconds: Double) -> Double {
        seconds > 0 ? dt / seconds : 0
    }

    /// The gauge moved on by `dt` seconds.
    /// `rawUp` is where the stick is up and down: 1 = all the way up, -1 = all
    /// the way down. `locked` is whether the dial is locked on a transmission.
    public func stepped(by dt: Double, rawUp: Double, locked: Bool) -> ClarityState {
        // Skip zero, negative or NaN time.
        guard dt > 0 else { return self }
        let t = BenchTuning.self
        let push = Stick.push(rawUp)

        // FOCUS lets go if the signal is lost or the stick is pulled down.
        let stillHeld = held && locked && push >= 0 && reserve > 0

        var clarity = self.clarity
        if push > 0 && locked && reserve > 0 {
            clarity += push * Self.share(dt, t.clarityRiseSeconds)
        } else if push < 0 {
            clarity -= -push * Self.share(dt, t.clarityPullDownSeconds) + Self.share(dt, t.clarityFallSeconds)
        } else if !stillHeld {
            clarity -= Self.share(dt, t.clarityFallSeconds)
        }
        clarity = Self.unit(clarity)

        // ENTROPY drains in step with how much clarity you are holding. It
        // refills only once the clarity is all gone AND you have stopped pushing
        // up. (Without that second part, holding up on an empty bar would refill a
        // sliver and spend it straight away, and the gauge would flicker.)
        var reserve = self.reserve
        if clarity > 0 {
            reserve -= clarity * Self.share(dt, t.costDrainSeconds)
        } else if !(push > 0) {
            reserve += Self.share(dt, t.costRefillSeconds)
        }
        reserve = Self.unit(reserve)
        var next = ClarityState(clarity: clarity, reserve: reserve, held: stillHeld && reserve > 0)
        next.ready = locked && reserve > 0 && Self.clearEnough(clarity, wasReady: ready)
        return next
    }

    /// How sharp the scope's beam is: the scope's own focus setting (0 to 1),
    /// held back until CLARITY brings it the rest of the way.
    public static func focus(key keyFocus: Double, clarity: Double) -> Double {
        let floor = BenchTuning.focusWithoutClarity
        return keyFocus * (floor + (1 - floor) * unit(clarity))
    }
}
