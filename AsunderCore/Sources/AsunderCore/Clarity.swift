import Foundation

// THE CLARITY GAUGE, AS NUMBERS (wireframe, Dec 20; ENTROPY rules, Evan, Dec 21).
//
// Two bars on the scope:
//   - CLARITY (left): rises while you hold the joystick UP and the dial is
//     locked on a transmission. The scope's beam sharpens as it rises.
//   - ENTROPY (right): starts EMPTY and climbs while CLARITY is up. Observing
//     is what raises it. (Named by Evan: it's what they are diving through.
//     It used to be called HER, and used to start full and drain.)
// Let go, or lose the lock, and CLARITY drains away. Pull the stick DOWN and
// it drains faster.
//
// WHEN ENTROPY PEAKS (reaches the top) the signal slips out of focus: FOCUS
// lets go, CLARITY can't rise, and it falls back.
//
// WHAT BRINGS ENTROPY BACK DOWN (Evan, Dec 21): not observing. Three ways.
//   1. LOOK ELSEWHERE. Tune well away from every transmission
//      (BenchTuning.entropyAwayNotches), or leave the bench for the DESK page,
//      and it falls slowly. Lingering nearby on the bench doesn't count.
//   2. TIME AWAY. Close the app (or leave it in the background) and the time
//      you were gone gives relief: seconds do almost nothing, an hour clears
//      it. It's the time away that counts, not the reopening, and coming
//      straight back again and again pays less each time (`returned`, below).
//   3. THE DAY TURNING. A new day on the band (00:00 UTC) clears it completely.
//
// THE FOCUS KEY (Evan's bench flow, Dec 21) locks onto the clear signal: once
// CLARITY is up to BenchTuning.focusFromClarity, press it and CLARITY stays
// where it is without the stick. ENTROPY keeps climbing while it's held.
// It lets go if you press it again, tune away, pull the stick down, or
// ENTROPY peaks.
//
// MORE THAN ONE TRANSMISSION: this file is the gauge for ONE of them, the
// one the dial is nearest. Each transmission has its own ENTROPY, and
// observing one disturbs the others: that is in BandEntropy.swift.
//
// Every number is a placeholder in BenchTuning for Evan to set.

/// Where the two bars are. Both run 0 (empty) to 1 (full).
public struct ClarityState: Equatable {
    /// The left bar.
    public var clarity: Double
    /// The right bar: 0 is calm, 1 is the peak.
    public var entropy: Double

    /// Whether the FOCUS key is holding the clarity where it is.
    public var held: Bool
    /// Whether CLARITY has reached the point where FOCUS can catch it. It stays
    /// true for a moment as CLARITY falls, so you have time to let go of the
    /// stick and press the key (BenchTuning.focusUntilClarity).
    public var ready = false

    /// Which day of the band this was last worked out on (AsunderClock's day
    /// number), or nil if it hasn't been yet. Used to notice the day turning.
    public var day: Int?
    /// How many times lately the app has been closed and quickly reopened
    /// while ENTROPY was up. Each one halves the relief the next return gets.
    /// It fades back to 0 when the app is left alone (see `returned`).
    public var quickReturns: Double = 0

    /// The gauge as it is the very first time the app opens: no clarity, no entropy.
    public init(clarity: Double = 0, entropy: Double = 0, held: Bool = false) {
        self.clarity = clarity
        self.entropy = entropy
        self.held = held
    }

    /// Has ENTROPY reached the top?
    public var peaked: Bool { entropy >= 1 }

    /// Is the signal clear enough for FOCUS to catch it?
    public func canFocus(locked: Bool) -> Bool {
        locked && !peaked && Self.clearEnough(clarity, wasReady: ready)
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
    static func unit(_ x: Double) -> Double { x < 0 ? 0 : x > 1 ? 1 : x }

    /// How much of a bar moves in `dt` seconds when the whole bar takes `seconds`. 0 seconds = never.
    static func share(_ dt: Double, _ seconds: Double) -> Double {
        seconds > 0 ? dt / seconds : 0
    }

    /// The gauge moved on by `dt` seconds, with the app open.
    ///  - `rawUp`: where the stick is up and down. 1 = all the way up, -1 = all the way down.
    ///  - `locked`: whether the dial is locked on a transmission.
    ///  - `notchesFromSignal`: how far the dial is from the nearest transmission,
    ///    either way (a huge number if there is none, or while the bench isn't
    ///    on screen). For rule 1, looking elsewhere.
    ///  - `day`: the band's day number right now. For rule 3, the day turning.
    public func stepped(by dt: Double, rawUp: Double, locked: Bool,
                        notchesFromSignal: Double = 0, day: Int? = nil) -> ClarityState {
        // Skip zero, negative or NaN time.
        guard dt > 0 else { return self }
        let t = BenchTuning.self
        let push = Stick.push(rawUp)

        // RULE 3: the day turned since we last looked. ENTROPY starts over.
        var entropy = Self.afterDayTurn(self.entropy, from: self.day, to: day)
        let peaked = entropy >= 1

        // FOCUS lets go if the signal is lost, the stick is pulled down, or ENTROPY peaks.
        let stillHeld = held && locked && push >= 0 && !peaked

        var clarity = self.clarity
        if push > 0 && locked && !peaked {
            clarity += push * Self.share(dt, t.clarityRiseSeconds)
        } else if push < 0 {
            clarity -= -push * Self.share(dt, t.clarityPullDownSeconds) + Self.share(dt, t.clarityFallSeconds)
        } else if !stillHeld {
            clarity -= Self.share(dt, t.clarityFallSeconds)
        }
        clarity = Self.unit(clarity)

        if clarity > 0 {
            // Observing: ENTROPY climbs in step with how much clarity you are holding.
            entropy += clarity * Self.share(dt, t.entropyRiseSeconds)
        } else if abs(notchesFromSignal) >= t.entropyAwayNotches {
            // RULE 1: looking elsewhere. Well away from every transmission, it falls slowly.
            entropy -= Self.share(dt, t.entropyLookAwaySeconds)
        }
        entropy = Self.unit(entropy)

        var next = self
        next.clarity = clarity
        next.entropy = entropy
        next.held = stillHeld && entropy < 1
        next.ready = locked && entropy < 1 && Self.clearEnough(clarity, wasReady: ready)
        next.day = day ?? self.day
        return next
    }

    /// RULE 2: the gauge as it is on coming back after `seconds` with the app
    /// closed or in the background. `day` is the band's day number now.
    ///
    /// The relief is for the time away, not for reopening:
    ///  - It grows evenly with the time gone, up to clearing the whole bar after
    ///    BenchTuning.entropyClearSeconds (ten seconds: almost nothing).
    ///  - Each quick return lately halves it (`quickReturns`). A return is
    ///    "quick" if you were gone less than BenchTuning.entropyQuickReturnSeconds
    ///    while there was ENTROPY to shed.
    ///  - Leaving the app alone forgives those: after
    ///    BenchTuning.entropyForgiveSeconds they are all forgotten.
    /// Nothing can be held while the app is closed, so CLARITY and FOCUS start over.
    public func returned(after seconds: Double, day: Int? = nil) -> ClarityState {
        let away = TimeAway(seconds, quickReturns: quickReturns)

        var next = self
        next.clarity = 0
        next.held = false
        next.ready = false

        // The day turned while you were gone: it starts over (rule 3).
        next.entropy = Self.afterDayTurn(entropy, from: self.day, to: day)
        next.day = day ?? self.day

        let hadEntropy = next.entropy > 0
        next.entropy = Self.unit(next.entropy - away.relief)

        // Coming straight back while there was something to shed is a strike.
        next.quickReturns = away.strikes + (hadEntropy && away.wasQuick ? 1 : 0)
        return next
    }

    /// What a stretch with the app closed is worth (rule 2), worked out once
    /// so every transmission gets the same relief (BandEntropy.swift).
    struct TimeAway {
        /// How much comes off ENTROPY, 0 to 1.
        let relief: Double
        /// The quick returns still counted against you after this time away.
        let strikes: Double
        /// Whether this return was itself a quick one.
        let wasQuick: Bool

        /// `seconds` is how long the app was gone; `quickReturns` is the count before it.
        init(_ seconds: Double, quickReturns: Double) {
            let t = BenchTuning.self
            // A clock that went backwards, or nonsense: treat it as no time at all.
            let away = seconds.isFinite ? max(0, seconds) : 0

            // Time left alone forgives the quick returns, a share at a time.
            let forgiven = t.entropyForgiveSeconds > 0 ? min(1, away / t.entropyForgiveSeconds) : 1
            strikes = quickReturns * (1 - forgiven)

            // Relief: an even share of the bar for the time away, halved per strike.
            relief = ClarityState.unit(ClarityState.share(away, t.entropyClearSeconds)) * pow(0.5, strikes)
            wasQuick = away < t.entropyQuickReturnSeconds
        }
    }

    /// ENTROPY after a possible day turn: back to 0 if both days are known and differ.
    static func afterDayTurn(_ entropy: Double, from old: Int?, to new: Int?) -> Double {
        dayTurned(from: old, to: new) ? 0 : entropy
    }

    /// Has the band's day changed? Only if both days are known and differ.
    static func dayTurned(from old: Int?, to new: Int?) -> Bool {
        if let old, let new { return old != new }
        return false
    }

    /// How sharp the scope's beam is: the scope's own focus setting (0 to 1),
    /// held back until CLARITY brings it the rest of the way.
    public static func focus(key keyFocus: Double, clarity: Double) -> Double {
        let floor = BenchTuning.focusWithoutClarity
        return keyFocus * (floor + (1 - floor) * unit(clarity))
    }
}
