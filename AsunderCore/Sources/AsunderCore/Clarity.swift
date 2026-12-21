import Foundation

// THE CLARITY GAUGE, AS NUMBERS (wireframe, Dec 20).
//
// Two bars on the scope:
//   - CLARITY (left): rises while you hold the joystick UP and the dial is
//     locked on a transmission. The scope's beam sharpens as it rises.
//   - HER SIDE (right): starts full and drains while CLARITY is up. Looking
//     closely costs her something.
// Let go, or lose the lock, and CLARITY drains away. Pull the stick DOWN and
// it drains faster.
//
// WHAT'S STILL OPEN (Evan's to decide; each is a placeholder here):
//   - What happens when her side runs out. For now CLARITY just can't rise
//     any more and falls back.
//   - Whether her side refills. For now it does, slowly, once CLARITY is back
//     at zero and the stick is no longer pushed up
//     (BenchTuning.costRefillSeconds; 0 = never).
//   - Whether any of this is remembered between sessions. For now it isn't.
//
// Plain names on purpose: `clarity` and `reserve` are just two numbers.

/// Where the two bars are. Both run 0 (empty) to 1 (full).
public struct ClarityState: Equatable {
    /// The left bar.
    public var clarity: Double
    /// The right bar: what is left on her side.
    public var reserve: Double

    /// The gauge as it is when the app opens: no clarity, her side full.
    public init(clarity: Double = 0, reserve: Double = 1) {
        self.clarity = clarity
        self.reserve = reserve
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

        var clarity = self.clarity
        if push > 0 && locked && reserve > 0 {
            clarity += push * Self.share(dt, t.clarityRiseSeconds)
        } else if push < 0 {
            clarity -= -push * Self.share(dt, t.clarityPullDownSeconds) + Self.share(dt, t.clarityFallSeconds)
        } else {
            clarity -= Self.share(dt, t.clarityFallSeconds)
        }
        clarity = Self.unit(clarity)

        // Her side drains in step with how much clarity you are holding. It
        // refills only once the clarity is all gone AND you have stopped pushing
        // up. (Without that second part, holding up on an empty bar would refill a
        // sliver and spend it straight away, and the gauge would flicker.)
        var reserve = self.reserve
        if clarity > 0 {
            reserve -= clarity * Self.share(dt, t.costDrainSeconds)
        } else if !(push > 0) {
            reserve += Self.share(dt, t.costRefillSeconds)
        }
        return ClarityState(clarity: clarity, reserve: Self.unit(reserve))
    }

    /// How sharp the scope's beam is: what the FOCUS key is set to (0 to 1),
    /// held back until CLARITY brings it the rest of the way.
    public static func focus(key keyFocus: Double, clarity: Double) -> Double {
        let floor = BenchTuning.focusWithoutClarity
        return keyFocus * (floor + (1 - floor) * unit(clarity))
    }
}
