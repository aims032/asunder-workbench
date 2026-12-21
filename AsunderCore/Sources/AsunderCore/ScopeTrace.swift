import Foundation

// THE SCOPE'S TRACE: how a window of sound becomes a line on the screen.
//
// In Waveform mode the beam sweeps left to right over time, and the sound
// moves it up and down. This file is the arithmetic for that: when a sweep
// starts (the trigger), how much time fits across the screen, and how high
// up the screen a given sample lands. Still no drawing: the app's wave trace
// view turns these numbers into the green line.
//
// THE GRID. A scope's screen is ruled into squares called divisions: 10
// across and 8 up. The knobs are marked "per division": Time/div is how much
// time one square is wide, Volts/div is how much signal one square is tall.
//
// THE TRIGGER. A scope redraws the wave many times a second. If each sweep
// started at a random moment, a repeating wave would land in a different
// place every time and smear into a blur. The trigger fixes that: each sweep
// waits to start until the wave climbs through a chosen height (the trigger
// level). A repeating wave crosses that height at the same point in every
// cycle, so every sweep lands on top of the last and the wave holds still.
// If the wave never reaches the level, the scope stops waiting and sweeps
// anyway ("Auto"), so you see a sliding wave, or the flat line when it's
// quiet, instead of a blank screen.

public enum ScopeTrace {

    /// Where in `samples` a sweep should start: the first place the wave climbs
    /// through `level` (below it at one sample, at or above it at the next).
    /// Only the first `searchLength` samples are searched. Gives back nil if the
    /// wave never climbs through the level there.
    public static func triggerIndex(_ samples: [Double], level: Double, searchLength: Int) -> Int? {
        let end = min(searchLength, samples.count)
        guard end > 1 else { return nil }
        for i in 1..<end where samples[i - 1] < level && samples[i] >= level {
            return i
        }
        return nil
    }

    /// Where the sweep the screen shows starts, on Auto: at the trigger if there
    /// is one, otherwise at the very start of the window (free-running).
    /// `visible` is how many samples fit across the screen; the search stops
    /// early enough that a full screen's worth is always left to draw.
    public static func sweepStart(_ samples: [Double], level: Double, visible: Int) -> Int {
        triggerIndex(samples, level: level, searchLength: samples.count - visible + 1) ?? 0
    }

    /// The time between one sample and the next, so that `pointsAcross` samples
    /// span the whole screen at this Time/div setting (seconds per division).
    public static func secondsPerSample(timePerDivision: Double, pointsAcross: Int) -> Double {
        (timePerDivision * ScopeTuning.gridAcross) / Double(max(1, pointsAcross - 1))
    }

    /// How far down the screen a sample is drawn: 0 = the top edge, 0.5 = the
    /// middle, 1 = the bottom edge. (Screens count downward, so a louder positive
    /// sample gives a SMALLER number.) Samples too big for the screen run off it.
    ///
    ///  - `perDivision`: the Volts/div setting, how much signal one square is tall.
    ///  - `position`: the vertical position, in squares. Positive = moved up.
    public static func depth(_ sample: Double, perDivision: Double, position: Double) -> Double {
        let squaresUp = sample / perDivision + position
        return 0.5 - squaresUp / ScopeTuning.gridUp
    }
}
