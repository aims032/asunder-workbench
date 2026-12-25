import SwiftUI
import AsunderCore

/// THE ANALYZER AS A WHOLE INSTRUMENT: the screen and a row of keys under it.
/// The chassis and keys are PLAIN PLACEHOLDERS (Confirmed Nov 20: "screen
/// real, chassis plain"); Evan's artwork for them comes in Phase 4. Each key's
/// look is in BenchKey, apart from what it does.
///
/// THE KEYS (wireframe, Dec 21): two, each one tap.
///   SPAN   how wide a slice of the band the screen shows. Each tap is one
///          step closer in, then back round to the whole band.
///   MARK   puts a saved marker on the band where the dial is. On a transmission
///          you're locked on, it also opens a closer view of it on the scope
///          (BenchControls/MarkModel.swift).
/// The big knob is gone: the joystick beside the readout tunes instead
/// (Knob.swift is kept for when it comes back). RES BW, REF, TRACE, VIEW and
/// INPUT have no key now. All but INPUT stay where they start; the input follows
/// the cord board (see below).
///
/// ON COMB it's the same instrument with a different screen (Comb/CombGlass.swift):
/// SPAN works COMB's own span, and MUTE joins the keys.
struct AnalyzerPanel: View {
    let bench: Bench
    /// True while the bench is turned into COMB.
    let isComb: Bool

    private var model: AnalyzerModel { bench.analyzer }
    private var mark: MarkModel { bench.mark }
    private var haptics: Haptics { bench.haptics }
    private var markPositions: [BandPosition] { mark.marks.marks.map(\.bandPosition) }

    /// THE INPUT PICKS ITSELF (Dec 20: the INPUT key left the panel). Plug the
    /// analyzer's cord into a phone line on the desk and it reads that line;
    /// pull it out and it goes back to the radio band.
    private var panel: AnalyzerPanelState {
        var panel = model.keys
        panel.input = bench.switchboard.board.cables[SwitchboardLayout.analyzerJack] != nil ? .line : .band
        return panel
    }

    var body: some View {
        let panel = self.panel
        VStack(spacing: 8) {
            // The two screens fade into each other while the instrument grows or shrinks.
            ZStack {
                if isComb {
                    CombGlass(comb: bench.comb.comb, model: bench.comb.analyzer, dial: bench.dial,
                              lock: bench.tuneIn.status, marks: markPositions)
                } else {
                    AnalyzerScreen(model: model, panel: panel, marks: markPositions)
                }
            }
            HStack(spacing: 6) {
                BenchKey(name: "SPAN", value: isComb ? "\(Int(bench.comb.comb.spanMHz)) MHz" : AnalyzerLabels.span(panel.span)) {
                    haptics.tick(strength: 0.4)
                    if isComb { bench.comb.tapSpan() } else { model.keys = model.keys.tappingSpan() }
                }
                BenchKey(name: "MARK/LOCK", value: markValue, lamp: mark.here != nil ? .on : .off) {
                    // A firm tick when a marker goes down, a soft one when one comes off.
                    haptics.tick(strength: mark.press() ? 0.8 : 0.2)
                }
                // On the bench it's beside the frequency window.
                if isComb { MuteKey(model: bench.mute) { haptics.tick() } }
            }
            // Keys stretch to fill what they're given; here the screen gets the room.
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(8)
        // Placeholder chassis: a plain dark-gray faceplate.
        .background(Look.faceplate, in: RoundedRectangle(cornerRadius: Look.faceplateCorner))
        // Whenever the keys or the input change, hand the sweep its new settings.
        .onChange(of: panel, initial: true) { _, panel in
            model.settings = panel.sweepSettings
            model.input = panel.input
        }
    }

    /// What the MARK key says under its name. PLACEHOLDER words.
    private var markValue: String {
        // On a marker: its frequency (and the lamp is lit; a press takes it off).
        if let here = mark.here {
            if isComb { return Comb.label(at: here.bandPosition) }
            return "\(currentBandDisplay.label(at: here.bandPosition)) \(currentBandDisplay.unit(at: here.bandPosition))"
        }
        // Anywhere else: how many are down (a press adds one here).
        let count = mark.marks.marks.count
        return count == 0 ? "NONE" : "\(count) SAVED"
    }
}
