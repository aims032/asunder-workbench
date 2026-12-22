import SwiftUI
import AsunderCore

/// THE ANALYZER AS A WHOLE INSTRUMENT: the screen and a row of keys under it.
/// The chassis and keys are PLAIN PLACEHOLDERS (Confirmed Nov 20: "screen
/// real, chassis plain"); Evan's artwork for them comes in Phase 4. Each key's
/// look is in PanelKey, apart from what it does.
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
struct AnalyzerPanel: View {
    let model: AnalyzerModel
    let switchboard: SwitchboardModel
    let mark: MarkModel
    let haptics: Haptics

    @State private var keys = AnalyzerPanelState()

    /// THE INPUT PICKS ITSELF (Dec 20: the INPUT key left the panel). Plug the
    /// analyzer's cord into a phone line on the desk and it reads that line;
    /// pull it out and it goes back to the radio band.
    private var panel: AnalyzerPanelState {
        var panel = keys
        panel.input = switchboard.board.cables[SwitchboardLayout.analyzerJack] != nil ? .line : .band
        return panel
    }

    var body: some View {
        let panel = self.panel
        VStack(spacing: 8) {
            AnalyzerScreen(model: model, panel: panel, marks: mark.marks.marks.map(\.bandPosition))
            HStack(spacing: 6) {
                PanelKey(name: "SPAN", value: AnalyzerLabels.span(panel.span),
                         lit: false) {
                    haptics.tick(strength: 0.4)
                    keys = keys.tappingSpan()
                }
                PanelKey(name: "MARK/LOCK", value: markValue, lit: mark.here != nil, lamp: true) {
                    // A firm tick when a marker goes down, a soft one when one comes off.
                    haptics.tick(strength: mark.press() ? 0.8 : 0.2)
                }
            }
        }
        .padding(8)
        // Placeholder chassis: a plain dark-gray faceplate.
        .background(Color(hex: 0x1c1e20), in: RoundedRectangle(cornerRadius: 8))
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
            return "\(currentBandDisplay.label(at: here.bandPosition)) \(currentBandDisplay.unit(at: here.bandPosition))"
        }
        // Anywhere else: how many are down (a press adds one here).
        let count = mark.marks.marks.count
        return count == 0 ? "NONE" : "\(count) SAVED"
    }
}

/// Placeholder key: a plain box with its name, and its setting under it.
/// Lit (amber edge) when something is set; `lamp` adds a small lamp in its corner.
struct PanelKey: View {
    let name: String
    let value: String
    let lit: Bool
    var lamp = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(name)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(Color(hex: 0xd9d9d9))
                Text(value)
                    .font(.system(size: 8, design: .monospaced))
                    .foregroundStyle(Color(hex: 0x8e8e93))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 2)
            .frame(maxWidth: .infinity)
            .background(Color(hex: 0x2e3134), in: RoundedRectangle(cornerRadius: 4))
            .overlay(alignment: .topLeading) {
                if lamp {
                    Circle().fill(Color(hex: 0xffb020))
                        .frame(width: 6, height: 6)
                        .opacity(lit ? 1 : 0.2)
                        .padding(6)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(lit ? Color(hex: 0xffb020) : Color(hex: 0x2e3134), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityValue(value)
    }
}
