import Foundation

// THE JOYSTICK, AS NUMBERS: what a push of the stick means.
//
// One joystick took the place of the two round knobs (wireframe, Dec 20).
// A switch beside it picks which instrument it works (StickTarget, below):
//   - ANALYZER: left/right tunes the dial. A light push creeps, a full push
//     travels. Let go near a transmission and it lands you exactly on it.
//   - SCOPE: up/down builds CLARITY (see Clarity.swift).
// No drawing here, so Evan's artwork for the stick can replace the
// placeholder picture without touching any of this. The feel numbers are in
// BenchTuning.

public enum Stick {
    /// How hard the stick is pushed along one direction, after the dead zone and
    /// the curve. `raw` is where the stick is, -1 (all the way one way) to 1 (all
    /// the way the other), 0 in the middle. Gives back -1 to 1.
    /// `curve` is how the push grows toward the edge (see BenchTuning.stickCurve).
    public static func push(_ raw: Double, curve: Double = BenchTuning.stickCurve) -> Double {
        let t = BenchTuning.self
        // A broken reading (NaN) counts as "not pushed". (Checked first: Swift's
        // min(1, NaN) would quietly give 1, a full push.)
        guard !raw.isNaN else { return 0 }
        let size = min(1, abs(raw))
        guard size > t.stickDeadZone else { return 0 }
        let pastDeadZone = (size - t.stickDeadZone) / (1 - t.stickDeadZone)
        let curved = pow(pastDeadZone, curve)
        return raw < 0 ? -curved : curved
    }

    /// How fast a sideways push tunes the dial, in notches per second.
    /// Right is up the band, left is down.
    public static func tuneSpeed(_ rawAcross: Double) -> Double {
        push(rawAcross, curve: BenchTuning.stickTuneCurve) * BenchTuning.stickNotchesPerSecond
    }

    /// The same, but held back close to a signal so you can stop on it.
    /// `notchesToSignal` is how far off the nearest one is, either way.
    public static func tuneSpeed(_ rawAcross: Double, notchesToSignal: Double) -> Double {
        let speed = tuneSpeed(rawAcross)
        guard notchesToSignal <= BenchTuning.stickSlowNotches else { return speed }
        let limit = BenchTuning.stickSpeedNearSignal
        return max(-limit, min(limit, speed))
    }
}

/// WHICH INSTRUMENT THE JOYSTICK WORKS (Evan, Dec 21). A switch beside the
/// stick picks one, and the stick then does that one thing only. Two jobs on
/// one stick with nothing to feel them apart was too easy to get wrong.
public enum StickTarget: Equatable {
    /// Left/right fine-tunes the dial. Up/down does nothing.
    case analyzer
    /// Up/down builds CLARITY on the scope. Left/right does nothing.
    case scope

    /// The other setting (what a tap on the switch changes to).
    public var other: StickTarget { self == .analyzer ? .scope : .analyzer }

    /// What gets through the switch. `across` and `up` are where the stick is,
    /// each -1 to 1; the direction this setting doesn't use comes back as 0.
    public func routed(across: Double, up: Double) -> (across: Double, up: Double) {
        self == .analyzer ? (across, 0) : (0, up)
    }
}
