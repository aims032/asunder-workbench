import Foundation

// THE SCOPE'S XY MODE: pictures drawn by sound.
//
// Evan, Nov 25: "XY mode to draw her form." In XY mode there is no time
// axis. The LEFT sound channel moves the beam sideways and the RIGHT channel
// moves it up and down, so a stereo sound IS a drawing. Play a sine wave on
// the left and the same sine a quarter-cycle later on the right, and the
// beam goes round in a circle. Artists make whole animated pictures this way
// ("oscilloscope music"), and you can hear the picture as well as see it.
//
// This file answers "where is the beam, moment by moment?" as two rows of
// samples, one per channel. The app's XY beam view draws them.
//
// THE FIGURE IS A PLACEHOLDER. The real XY sounds are Evan's to make or
// choose. Until then every patched line carries one plain test figure (a
// slowly turning figure-eight, the classic scope test pattern) while the
// tape runs. When real stereo recordings exist, only `stereoLeft` and
// `stereoRight` change.

public enum ScopeXY {

    /// The LEFT channel of the placeholder figure at this moment (seconds from
    /// the start of the transmission): a plain sine wave.
    public static func stereoLeft(at atSeconds: Double) -> Double {
        let t = ScopeTuning.self
        return t.xyFigureLevel * sin(2 * Double.pi * t.xyFigureHz * atSeconds)
    }

    /// The RIGHT channel of the placeholder figure: a sine at xyFigureRatio times
    /// the left one's pitch. (Twice the pitch draws a figure-eight; the same
    /// pitch draws a circle or an oval.) Its timing against the left channel
    /// drifts slowly, which is what makes the figure appear to turn.
    public static func stereoRight(at atSeconds: Double) -> Double {
        let t = ScopeTuning.self
        let drift = 2 * Double.pi * t.xyFigureTurnsPerSecond * atSeconds
        return t.xyFigureLevel * sin(2 * Double.pi * t.xyFigureHz * t.xyFigureRatio * atSeconds + drift)
    }

    /// Fills `left` and `right` with the window of stereo samples the scope
    /// should draw in XY mode, and gives back true if the input is idle.
    /// The arguments match ScopeSignal.window.
    ///
    /// Idle: every sample is 0 (the beam rests in the middle).
    /// Off the signal: fuzz on both channels, so the beam jitters in a cloud.
    /// Tuning in: the cloud tightens into the figure.
    @discardableResult
    public static func window(left: inout [Double], right: inout [Double], line: String?, playing: Bool,
                              startSeconds: Double, secondsPerSample: Double, clarity: Double) -> Bool {
        let n = min(left.count, right.count)
        if ScopeSignal.inputIsIdle(line: line, playing: playing) {
            for i in 0..<n {
                left[i] = 0
                right[i] = 0
            }
            return true
        }
        let amount = ScopeSignal.amount(clarity: clarity)
        let fuzz = (1 - amount) * ScopeTuning.signalFuzz
        for i in 0..<n {
            let at = startSeconds + Double(i) * secondsPerSample
            let grain = (at * ScopeTuning.signalGrainHz).rounded(.down)
            // Different noise on each channel (13 and 17 just keep them apart).
            left[i] = stereoLeft(at: at) * amount + (fuzz > 0 ? hashSigned(grain, 13) * fuzz : 0)
            right[i] = stereoRight(at: at) * amount + (fuzz > 0 ? hashSigned(grain, 17) * fuzz : 0)
        }
        return false
    }

    /// How far across the screen a left-channel sample puts the beam: 0 = the
    /// left edge, 0.5 = the middle, 1 = the right edge.
    ///
    ///  - `perDivision`: channel 1's Volts/div, how much signal one square is wide.
    ///  - `position`: the horizontal position, in squares. Positive = moved right.
    public static func across(_ sample: Double, perDivision: Double, position: Double) -> Double {
        0.5 + (sample / perDivision + position) / ScopeTuning.gridAcross
    }

    /// How bright the beam is while it covers `squares` grid squares between one
    /// sample and the next, 0 to 1. A real tube glows where the beam lingers: a
    /// slow beam piles up light, a fast one spreads it thin. So the turning
    /// points of a figure are bright and its long fast strokes are dim.
    public static func beamBrightness(squares: Double) -> Double {
        let t = ScopeTuning.self
        let brightness = 1 / (1 + abs(squares) / t.xyDwellSquares)
        return brightness < t.xyDimmest ? t.xyDimmest : brightness
    }

    /// Which of `levels` brightness steps a stroke falls in: 0 = the dimmest,
    /// levels - 1 = the brightest. (The screen draws each step as its own layer.)
    public static func beamLevel(squares: Double, levels: Int) -> Int {
        let t = ScopeTuning.self
        let b = (beamBrightness(squares: squares) - t.xyDimmest) / (1 - t.xyDimmest)
        let level = Int((b * Double(levels)).rounded(.down))
        return level >= levels ? levels - 1 : level < 0 ? 0 : level
    }
}
