import Foundation

// THE COMB PAGE'S RULES (Evan, Dec 24): a page for hunting signals more
// precisely than the bench can.
//
// The bench's wheel moves in notches of about 0.12 MHz. That's fine for a wide
// signal, but a THIN one (SignalWidth in TransmissionSchedule.swift) is about
// 0.03 MHz across, so the wheel rolls right over it. Here the analyzer shows a
// narrow stretch of band, and dragging its glass slides the band under a
// needle that stays put:
//
//   - The trace sticks to your finger. So SPAN is the gearing: the less band on
//     the glass, the finer the drag.
//   - Under the trace is a ruler of 100 teeth. At the 1 MHz span each tooth is
//     0.01 MHz, and you feel one tick per tooth.
//   - You can only land on a thin signal once you've closed in on it
//     (CombTuning.thinCatchSpanMHz).
//   - Once you've landed on one it stays caught, on any page, until you tune away.
//
// No drawing here. The feel numbers are CombTuning in Tuning.swift.

/// What the COMB page is set to: just its SPAN.
public struct Comb: Equatable {
    /// How many teeth the ruler has across the glass.
    public static let teeth = 100

    /// Which of CombTuning.spansMHz.
    public private(set) var spanIndex: Int

    public init(spanMHz: Double = CombTuning.startSpanMHz) {
        spanIndex = CombTuning.spansMHz.firstIndex(of: spanMHz) ?? 0
    }

    /// How much band is on the glass, in MHz.
    public var spanMHz: Double { CombTuning.spansMHz[spanIndex] }
    /// The same, as a share of the whole band.
    public var span: Double { Self.share(ofMHz: spanMHz) }
    /// How far apart the ruler's teeth are, as a share of the band.
    public var tooth: Double { span / Double(Self.teeth) }

    /// One tap of the SPAN key: one step closer in, then back round to the widest.
    public func tappingSpan() -> Comb {
        var next = self
        next.spanIndex = (spanIndex + 1) % CombTuning.spansMHz.count
        return next
    }

    /// What the analyzer's sweep should use.
    public var sweepSettings: AnalyzerSettings {
        AnalyzerSettings(span: span, rbw: span / CombTuning.spanPerRbw, traceMode: .clearWrite)
    }

    /// Gears the dial for this page: a tick per tooth, and the same feel under
    /// the finger as the wheel, however much band is on the glass.
    public func gear(_ dial: inout DialPhysics) {
        dial.stop()
        dial.unit = span * CombTuning.feelShare
        dial.notch = tooth
        dial.snapReach = Self.share(ofMHz: CombTuning.snapReachMHz)
    }

    /// Gears the dial back to the bench's wheel.
    public static func ungear(_ dial: inout DialPhysics) {
        dial.stop()
        dial.unit = Tuning.detentSpacing
        dial.notch = Tuning.detentSpacing
        dial.snapReach = .infinity
    }

    /// How far a finger moving across the glass tunes the dial, as a share of the
    /// band. `across` is how far it moved, as a share of the glass's width. The
    /// band goes with the finger, so moving right tunes DOWN.
    public func drag(across: Double) -> Double { -across * span }

    /// How fast the joystick tunes here, in shares of the band per second.
    /// The same stick as the bench's, geared down. `unitsToSignal` is how far off
    /// the nearest signal is, in the dial's units.
    public func stickSpeed(_ rawAcross: Double, unitsToSignal: Double) -> Double {
        let push = Stick.tuneSpeed(rawAcross, notchesToSignal: unitsToSignal) / BenchTuning.stickNotchesPerSecond
        return push * CombTuning.stickGlassPerSecond * span
    }

    /// How close a marker counts as "under the dial" here, in the bench's notches.
    public var markReachNotches: Double { CombTuning.markReachTeeth * tooth / Tuning.detentSpacing }

    /// Can the dial land on a signal this wide? `comb` is nil on the bench.
    public static func canCatch(_ width: SignalWidth, comb: Comb?) -> Bool {
        switch width {
        case .wide: return true
        case .thin: return comb.map { $0.spanMHz <= CombTuning.thinCatchSpanMHz } ?? false
        }
    }

    // MARK: What's written on the glass

    /// The readout, with two decimals: "211.46".
    public static func label(at position: BandPosition) -> String {
        TuningIn.fixed(VHFBandDisplay().frequency(at: position) / 1e6, decimals: 2)
    }

    /// One tooth of the ruler.
    public struct Tooth: Equatable {
        /// Where it is across the glass, 0 (left edge) to 1 (right edge).
        public let across: Double
        /// 0 = a short one, 1 = every fifth, 2 = every tenth (the longest).
        public let size: Int
        /// Its number, on every other long one.
        public let label: String?
    }

    /// The ruler's teeth with the dial at `dial`. Each tooth belongs to a
    /// frequency, so they slide with the band.
    public func ruler(dial: BandPosition) -> [Tooth] {
        let lap = (1 / tooth).rounded()  // teeth in one lap of the band
        let middle = dial.value / tooth
        let half = Double(Self.teeth) / 2
        let first = Int((middle - half).rounded(.up))
        let last = Int((middle + half).rounded(.down))
        return (first...last).map { n in
            // Its place counted from the bottom of the band, whichever lap it's on.
            let place = Int(wrapUnit(Double(n) / lap) * lap + 0.5) % Int(lap)
            let size = place % 10 == 0 ? 2 : place % 5 == 0 ? 1 : 0
            return Tooth(across: (Double(n) - middle) / Double(Self.teeth) + 0.5, size: size,
                         label: place % 20 == 0 ? Self.toothLabel(place, tooth: tooth) : nil)
        }
    }

    private static func toothLabel(_ place: Int, tooth: Double) -> String {
        let band = VHFBandDisplay()
        return TuningIn.fixed((band.bottomHz + Double(place) * tooth * band.widthHz) / 1e6, decimals: 1)
    }

    private static func share(ofMHz mhz: Double) -> Double { mhz * 1e6 / VHFBandDisplay().widthHz }
}
