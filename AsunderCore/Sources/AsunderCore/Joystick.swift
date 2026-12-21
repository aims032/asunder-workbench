import Foundation

// THE JOYSTICK, AS NUMBERS: what a push of the stick means.
//
// One joystick took the place of the two round knobs (wireframe, Dec 20).
//   - Left/right SEARCHES: it slides the analyzer's window along the band
//     so you can look to either side of where the dial is. It never changes
//     what the dial is tuned to (Evan, Dec 21): tuning is the wheel's job.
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

    /// How fast a sideways push slides the analyzer's window, in window-widths
    /// per second. Right looks up the band, left looks down.
    public static func searchSpeed(_ rawAcross: Double) -> Double {
        push(rawAcross) * BenchTuning.stickWindowsPerSecond
    }

    /// Where the analyzer's window is after `dt` seconds of holding the stick.
    /// `offset` is how far the middle of the window sits from the dial, as a
    /// fraction of the whole band (0 = centered on the dial); `span` is how
    /// much band the window shows. Because the speed is in window-widths, a
    /// narrow SPAN searches finely and a wide one covers ground.
    /// The window can't get further from the dial than BenchTuning.stickReachWindows.
    public static func searched(offset: Double, rawAcross: Double, span: Double, dt: Double) -> Double {
        // (Never more than half the band: past that it would be nearer the other way round the loop.)
        let reach = min(0.5, BenchTuning.stickReachWindows * span)
        let moved = offset + searchSpeed(rawAcross) * span * dt
        return min(reach, max(-reach, moved))
    }

    /// The window gliding back to the dial once the wheel is turned by hand:
    /// where `offset` is after `dt` seconds. It closes most of the gap in
    /// BenchTuning.windowReturnSeconds, and lands exactly on 0 at the end.
    public static func returned(offset: Double, span: Double, dt: Double) -> Double {
        let seconds = BenchTuning.windowReturnSeconds
        guard seconds > 0 else { return 0 }
        let left = offset * exp(-dt / seconds * 3)   // 3: about 95% of the way in `seconds`
        // Closer than a thousandth of the window: call it home.
        return abs(left) < span / 1000 ? 0 : left
    }
}
