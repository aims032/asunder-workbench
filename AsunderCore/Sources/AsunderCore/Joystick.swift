import Foundation

// THE JOYSTICK, AS NUMBERS: what a push of the stick means.
//
// One joystick took the place of the two round knobs (wireframe, Dec 20).
//   - Left/right fine-tunes the dial: the big wheel gets you close, the
//     stick lands you exactly on a transmission.
//   - Up/down builds CLARITY (see Clarity.swift).
// No drawing here, so Evan's artwork for the stick can replace the
// placeholder picture without touching any of this. The feel numbers are in
// BenchTuning.

public enum Stick {
    /// How hard the stick is pushed along one direction, after the dead zone and
    /// the curve. `raw` is where the stick is, -1 (all the way one way) to 1 (all
    /// the way the other), 0 in the middle. Gives back -1 to 1.
    public static func push(_ raw: Double) -> Double {
        let t = BenchTuning.self
        // A broken reading (NaN) counts as "not pushed". (Checked first: Swift's
        // min(1, NaN) would quietly give 1, a full push.)
        guard !raw.isNaN else { return 0 }
        let size = min(1, abs(raw))
        guard size > t.stickDeadZone else { return 0 }
        let pastDeadZone = (size - t.stickDeadZone) / (1 - t.stickDeadZone)
        let curved = pow(pastDeadZone, t.stickCurve)
        return raw < 0 ? -curved : curved
    }

    /// How fast a sideways push tunes the dial, in notches per second.
    /// Right is up the band, left is down.
    public static func tuneSpeed(_ rawAcross: Double) -> Double {
        push(rawAcross) * BenchTuning.stickNotchesPerSecond
    }
}
