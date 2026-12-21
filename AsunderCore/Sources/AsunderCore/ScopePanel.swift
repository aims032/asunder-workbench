import Foundation

// THE SCOPE'S FRONT PANEL, AS NUMBERS: which controls it has, what one click
// of each knob does, and how each setting reads on the panel.
//
// Modeled on a classic analog bench scope (Evan, Nov 25): a mode switch and
// a row of round knobs. Which real model it copies is still open, so this is
// behavior only. No drawing here, so Evan's artwork for the knobs can replace
// the placeholder pictures without touching any of this.
//
// On the phone, each control is a key and one big knob changes whichever
// key is picked. "Knob" below means the control.
//
// THE CONTROLS
//   Mode         how the beam draws: Waveform, XY or Picture.
//   Time/div     how much time one grid square is wide (Waveform).
//   Volts/div 1  how much signal one square is tall (Waveform); how wide
//                the drawing is in XY (channel 1 = the left sound channel).
//   Volts/div 2  how tall the drawing is in XY (channel 2 = the right one).
//   Position     slides the whole trace up/down or left/right.
//   Intensity    how bright the beam is.
//   Focus        how sharp the beam is.
//   Trigger      the height the wave must climb through before each sweep
//                starts (see ScopeTrace.swift). The scope is always on "Auto":
//                when the wave never reaches the level it sweeps anyway.
//
// Time/div and Volts/div click through fixed values in a 1-2-5 pattern
// (1, 2, 5, 10, 20, 50...), the way real scopes do. The lists, the starting
// values and every range are in ScopeTuning.

/// How the beam draws.
public enum ScopeDrawMode: String, CaseIterable {
    case waveform, xy, picture
}

/// The knobs, in the order they sit on the panel.
public enum ScopeKnob: String, CaseIterable {
    case time, volts1, volts2, positionUp, positionAcross, intensity, focus, trigger
}

/// Where every control is set.
public struct ScopePanelState: Equatable {
    public var mode: ScopeDrawMode
    /// Which of ScopeTuning.timeSteps.
    public var timeIndex: Int
    /// Which of ScopeTuning.voltsSteps, for each channel.
    public var volts1Index: Int
    public var volts2Index: Int
    /// How far the trace is moved, in grid squares. Positive = up / right.
    public var positionUp: Double
    public var positionAcross: Double
    /// 0 (dark) to 1 (full brightness).
    public var intensity: Double
    /// 0 (a soft blur) to 1 (sharp).
    public var focus: Double
    /// The trigger level, in grid squares above the middle line.
    public var triggerSquares: Double

    /// The panel as it is when the app opens. Settings aren't remembered between
    /// sessions yet (open question).
    public static func initial() -> ScopePanelState {
        let t = ScopeTuning.self
        return ScopePanelState(
            mode: .waveform,
            timeIndex: nearestIndex(t.timeSteps, t.timePerDivision),
            volts1Index: nearestIndex(t.voltsSteps, t.voltsPerDivision),
            volts2Index: nearestIndex(t.voltsSteps, t.voltsPerDivision),
            positionUp: 0,
            positionAcross: 0,
            intensity: t.startIntensity,
            focus: t.startFocus,
            triggerSquares: t.startTriggerSquares)
    }

    /// The modes the switch offers, in order. Picture is there only while
    /// ScopeTuning.keepPictureMode is true.
    public static var modes: [ScopeDrawMode] {
        ScopeTuning.keepPictureMode ? [.waveform, .xy, .picture] : [.waveform, .xy]
    }

    /// Time/div as it's set: seconds per grid square.
    public var time: Double { ScopeTuning.timeSteps[timeIndex] }

    /// Volts/div as it's set for a channel (1 or 2): signal per grid square.
    public func volts(channel: Int) -> Double {
        ScopeTuning.voltsSteps[channel == 1 ? volts1Index : volts2Index]
    }

    /// The trigger level as a signal height (the units samples come in). It's set
    /// in grid squares, so it stays at the same place on the screen when Volts/div
    /// changes, like the level marker on a real scope.
    public var triggerLevel: Double { triggerSquares * volts(channel: 1) }

    /// One click of a knob, `direction` +1 (clockwise) or -1.
    /// Clockwise on Time/div and Volts/div makes the wave BIGGER on screen (less
    /// time or signal per square), the way a real scope's knobs zoom in. On the
    /// others, clockwise is up, right, brighter, sharper, higher.
    public func turning(_ knob: ScopeKnob, by direction: Int) -> ScopePanelState {
        let t = ScopeTuning.self
        let d = Double(direction)
        var next = self
        switch knob {
        case .time:
            // timeSteps runs shortest first, so zooming in is a smaller index.
            next.timeIndex = clampInt(timeIndex - direction, 0, t.timeSteps.count - 1)
        case .volts1:
            next.volts1Index = clampInt(volts1Index - direction, 0, t.voltsSteps.count - 1)
        case .volts2:
            next.volts2Index = clampInt(volts2Index - direction, 0, t.voltsSteps.count - 1)
        case .positionUp:
            let reach = t.gridUp / 2
            next.positionUp = nudge(positionUp, d, t.positionStep, -reach, reach)
        case .positionAcross:
            let reach = t.gridAcross / 2
            next.positionAcross = nudge(positionAcross, d, t.positionStep, -reach, reach)
        case .intensity:
            next.intensity = nudge(intensity, d, t.intensityStep, t.lowestIntensity, 1)
        case .focus:
            next.focus = nudge(focus, d, t.focusStep, 0, 1)
        case .trigger:
            let reach = t.gridUp / 2
            next.triggerSquares = nudge(triggerSquares, d, t.triggerStep, -reach, reach)
        }
        return next
    }

    /// The value a knob is set to, as one number (used to tell whether a click changed anything).
    public func value(of knob: ScopeKnob) -> Double {
        switch knob {
        case .time: return Double(timeIndex)
        case .volts1: return Double(volts1Index)
        case .volts2: return Double(volts2Index)
        case .positionUp: return positionUp
        case .positionAcross: return positionAcross
        case .intensity: return intensity
        case .focus: return focus
        case .trigger: return triggerSquares
        }
    }

    /// The controls whose key steps through settings, in the order they sit.
    /// The rest have no such key now and stay where they start; their code is
    /// kept so they can come back. (The panel's FOCUS and TRIG keys do other
    /// jobs since Dec 21: see Clarity.swift and Trigger.swift.)
    public static let keys: [ScopeKnob] = [.volts1, .volts2]

    /// One TAP of a control's key: one click clockwise, and from the end of its
    /// range back round to the other end (so a key alone reaches every value).
    public func tapping(_ knob: ScopeKnob) -> ScopePanelState {
        let t = ScopeTuning.self
        let clicked = turning(knob, by: 1)
        if clicked.value(of: knob) != value(of: knob) { return clicked }
        // It was already at the clockwise end: go round to the other end.
        var next = self
        switch knob {
        case .time: next.timeIndex = t.timeSteps.count - 1
        case .volts1: next.volts1Index = t.voltsSteps.count - 1
        case .volts2: next.volts2Index = t.voltsSteps.count - 1
        case .positionUp: next.positionUp = -t.gridUp / 2
        case .positionAcross: next.positionAcross = -t.gridAcross / 2
        case .intensity: next.intensity = t.lowestIntensity
        case .focus: next.focus = 0
        case .trigger: next.triggerSquares = -t.gridUp / 2
        }
        return next
    }

    /// How the scope draws the phone line patched into it (nil = nothing
    /// patched). Set per line in ScopeTuning.lineModes; anything not listed, or
    /// a mode that is switched off, draws as a waveform.
    public static func autoMode(line: String?) -> ScopeDrawMode {
        guard let line, let wanted = ScopeTuning.lineModes[line], modes.contains(wanted) else { return .waveform }
        return wanted
    }

    /// Flip the mode switch to the next position (round again at the end).
    public func nextMode() -> ScopePanelState {
        let modes = Self.modes
        let i = modes.firstIndex(of: mode) ?? -1
        var next = self
        next.mode = modes[(i + 1) % modes.count]
        return next
    }

    /// What a knob shows under its name.
    public func label(of knob: ScopeKnob) -> String {
        switch knob {
        case .time: return ScopePanelState.timeLabel(time)
        case .volts1: return tidy(volts(channel: 1))
        case .volts2: return tidy(volts(channel: 2))
        case .positionUp: return tidy(positionUp)
        case .positionAcross: return tidy(positionAcross)
        case .intensity: return tidy(intensity * 10)
        case .focus: return tidy(focus * 10)
        case .trigger: return tidy(triggerSquares)
        }
    }

    /// A time as a scope writes it: "2 ms", "100 µs", "0.5 s".
    public static func timeLabel(_ seconds: Double) -> String {
        if seconds >= 1 { return "\(tidy(seconds)) s" }
        if seconds >= 0.001 { return "\(tidy(seconds * 1000)) ms" }
        return "\(tidy(seconds * 1_000_000)) µs"
    }
}

/// The place in `steps` closest to `value`.
private func nearestIndex(_ steps: [Double], _ value: Double) -> Int {
    var best = 0
    for i in steps.indices where abs(steps[i] - value) < abs(steps[best] - value) {
        best = i
    }
    return best
}

/// `x` kept between `low` and `high`.
private func clampInt(_ x: Int, _ low: Int, _ high: Int) -> Int {
    x < low ? low : x > high ? high : x
}

/// `value` moved by one `step` in `direction` and kept in range. Rounded to
/// the nearest whole step so many small moves never drift (0.1 + 0.2 is not
/// exactly 0.3 on a computer).
private func nudge(_ value: Double, _ direction: Double, _ step: Double, _ low: Double, _ high: Double) -> Double {
    let x = roundHalfUp((value + direction * step) / step) * step
    return x < low ? low : x > high ? high : x
}

/// A number with no more decimals than it needs: 2, 0.5, 1.25.
private func tidy(_ x: Double) -> String {
    shortNumber(roundHalfUp(x * 100) / 100)
}
