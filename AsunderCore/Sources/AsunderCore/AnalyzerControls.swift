import Foundation

// THE ANALYZER'S FRONT PANEL, AS NUMBERS: which settings it has, what one
// step of the knob does to each, and how each reads on screen.
// No drawing here, so Evan's artwork for the keys and the knob can replace
// the placeholder pictures without touching any of this.
//
// It works the way the Keysight's front panel does: you press a key to pick
// the "active function" (Span, RBW or Ref Level), then the knob changes it.
// Trace and View are keys that step through their choices each time you press.

/// What the knob is set to change.
public enum ActiveFunction: Equatable {
    case span, rbw, reference
}

/// What the screen shows: the trace, the spectrogram, or both stacked.
public enum AnalyzerView: CaseIterable {
    case split, trace, spectrogram

    public var name: String {
        switch self {
        case .trace: return "Trace"
        case .split: return "Split"
        case .spectrogram: return "Spectrogram"
        }
    }
}

/// What the analyzer is looking at: the radio BAND (as always), or the LINE
/// input, which is whatever phone line is patched into it on the switchboard.
public enum AnalyzerInput: Equatable {
    case band, line

    public var name: String { self == .band ? "Band" : "Line" }
}

extension TraceMode {
    /// How the TRACE key writes it.
    public var name: String {
        switch self {
        case .clearWrite: return "Clear Write"
        case .average: return "Average"
        case .maxHold: return "Max Hold"
        }
    }
}

/// The panel's settings. A value: every key press makes a new one.
public struct AnalyzerPanelState: Equatable {
    public var active: ActiveFunction = .span
    /// Which of AnalyzerTuning.spanSteps.
    public var spanIndex: Int
    /// Which of AnalyzerTuning.rbwSteps, or nil for Auto.
    public var rbwIndex: Int? = nil
    /// The level at the top of the screen, in dB.
    public var referenceDb: Double = AnalyzerTuning.startReferenceDb
    public var traceMode: TraceMode = .clearWrite
    public var view: AnalyzerView = .split
    /// BAND (the radio band) or LINE (the phone line patched in on the switchboard).
    public var input: AnalyzerInput = .band

    /// How the panel is set when the app opens.
    public init() {
        spanIndex = AnalyzerTuning.spanSteps.firstIndex(of: AnalyzerTuning.startSpan) ?? 0
    }

    public var span: Double { AnalyzerTuning.spanSteps[spanIndex] }

    public var rbw: Double {
        if let rbwIndex { return AnalyzerTuning.rbwSteps[rbwIndex] }
        return Analyzer.autoRbw(span: span)
    }

    /// What the sweep needs from the panel.
    public var sweepSettings: AnalyzerSettings {
        AnalyzerSettings(span: span, rbw: rbw, traceMode: traceMode)
    }

    /// The sweep time for the panel's span and RBW.
    public var sweepSeconds: Double { Analyzer.sweepSeconds(span: span, rbw: rbw) }

    private static func clampIndex(_ i: Int, _ count: Int) -> Int {
        max(0, min(count - 1, i))
    }

    /// One notch of the knob, `direction` +1 (clockwise) or -1. Clockwise makes
    /// things bigger the way a real panel does: a wider span, a wider RBW, a
    /// higher reference level.
    public func knobStep(_ direction: Int) -> AnalyzerPanelState {
        var next = self
        switch active {
        case .span:
            // spanSteps runs widest first, so "wider" is a smaller index.
            next.spanIndex = Self.clampIndex(spanIndex - direction, AnalyzerTuning.spanSteps.count)
        case .rbw:
            // Turning the knob takes RBW off Auto, starting from wherever Auto was.
            let steps = AnalyzerTuning.rbwSteps
            let from = rbwIndex ?? (steps.firstIndex(of: rbw) ?? -1)
            next.rbwIndex = Self.clampIndex(from + direction, steps.count)
        case .reference:
            let t = AnalyzerTuning.self
            next.referenceDb = max(t.lowestReferenceDb,
                                   min(t.highestReferenceDb, referenceDb + Double(direction) * t.referenceStepDb))
        }
        return next
    }

    /// One TAP of the SPAN key (Dec 20 wireframe: the knob is gone): one step
    /// narrower (a closer look), and from the narrowest back round to the whole band.
    public func tappingSpan() -> AnalyzerPanelState {
        var next = self
        // spanSteps runs widest first, so "narrower" is a bigger index.
        next.spanIndex = (spanIndex + 1) % AnalyzerTuning.spanSteps.count
        return next
    }

    /// Did a step actually change anything? (No tick at the end of a range.)
    public func knobChanged(from other: AnalyzerPanelState) -> Bool {
        spanIndex != other.spanIndex || rbwIndex != other.rbwIndex || referenceDb != other.referenceDb
    }

    /// Pressing Span, RBW or Ref Level. Pressing RBW again while it's active flips Auto on and off.
    public func pressing(_ key: ActiveFunction) -> AnalyzerPanelState {
        var next = self
        if key == .rbw && active == .rbw {
            next.rbwIndex = rbwIndex == nil ? AnalyzerTuning.rbwSteps.firstIndex(of: rbw) : nil
        } else {
            next.active = key
        }
        return next
    }

    private static let traceModes: [TraceMode] = [.clearWrite, .average, .maxHold]

    public func nextTraceMode() -> AnalyzerPanelState {
        var next = self
        let i = Self.traceModes.firstIndex(of: traceMode) ?? 0
        next.traceMode = Self.traceModes[(i + 1) % Self.traceModes.count]
        return next
    }

    public func nextView() -> AnalyzerPanelState {
        var next = self
        let all = AnalyzerView.allCases
        let i = all.firstIndex(of: view) ?? 0
        next.view = all[(i + 1) % all.count]
        return next
    }

    /// Pressing INPUT: flips between the band and the patched phone line.
    public func nextInput() -> AnalyzerPanelState {
        var next = self
        next.input = input == .band ? .line : .band
        return next
    }
}

// MARK: How things read on screen

public enum AnalyzerLabels {
    /// A frequency (or a width) in Hz as the Keysight writes it: three or four
    /// significant digits and a unit, from Hz up to THz. "1.25 MHz", "730 Hz".
    public static func hz(_ hz: Double) -> String {
        guard hz > 0 else { return "0 Hz" }
        let units = ["Hz", "kHz", "MHz", "GHz", "THz"]
        var u = 0
        var value = hz
        while value >= 1000 && u < units.count - 1 {
            value /= 1000
            u += 1
        }
        let decimals = value < 10 ? 2 : value < 100 ? 1 : 0
        return "\(TuningIn.fixed(value, decimals: decimals)) \(units[u])"
    }

    /// How many Hz a stretch of band `width` wide covers, centered on `center`.
    /// The band is log-spaced, so the same width is more Hz higher up.
    /// The whole loop has no single width in Hz, so it gives back infinity.
    public static func bandWidthHz(center: BandPosition, width: Double) -> Double {
        guard width < 1 else { return .infinity }
        let display = currentBandDisplay
        let f = display.frequency(at: center)
        let ratio = display.frequency(at: BandPosition(0.999999)) / display.frequency(at: BandPosition(0))
        return f * (pow(ratio, width / 2) - pow(ratio, -width / 2))
    }

    /// A span as the screen writes it. The whole band reads "Full", like a real analyzer's Full Span key.
    public static func span(center: BandPosition, span: Double) -> String {
        span >= 1 ? "Full" : hz(bandWidthHz(center: center, width: span))
    }

    /// "61 ms", "2.0 s".
    public static func seconds(_ seconds: Double) -> String {
        seconds < 1 ? "\(Int((seconds * 1000).rounded())) ms" : "\(TuningIn.fixed(seconds, decimals: 1)) s"
    }
}
