import SwiftUI
import AsunderCore

/// THE SCOPE, WHOLE: its screen, its four keys and the CLARITY gauge.
///
/// HOW THE CONTROLS FIT (wireframe, Dec 20): four keys in two rows, with the
/// gauge to their right.
///   CH 1    how tall our side's wave is drawn (Volts/div, channel 1).
///   CH 2    the same for her side (channel 2).
///   FOCUS   how sharp the beam is.
///   TRIG    the level the wave must climb through before each sweep starts.
/// Each TAP moves that control one click and goes round again at the end
/// (AsunderCore/ScopePanel.swift). The big knob is gone. So is the mode
/// switch: the scope picks Waveform, XY or Picture from the phone line
/// patched into it (ScopeTuning.lineModes). Time, Position and Intensity have
/// no key now and stay where they start.
///
/// The beam is also held a little soft until you build CLARITY with the
/// joystick (AsunderCore/Clarity.swift): FOCUS sets how sharp it can get,
/// CLARITY how much of that you have.
///
/// PLACEHOLDER LOOK: plain boxes and words. The real panel (a classic bench
/// scope, cream or grey) is Evan's artwork.
///
/// Settings start fresh each time the app opens. Whether they should be
/// remembered is still an open question, so nothing is saved.
struct ScopePanel: View {
    let model: ScopeModel
    let clarity: ClarityModel
    let haptics: Haptics

    @State private var keys = ScopePanelState.initial()

    /// CLARITY is worked out many times a second, but the beam only needs
    /// redrawing when its sharpness has changed enough to see: this many steps
    /// from soft to sharp.
    private static let focusSteps = 20.0

    /// What the screen draws with: the keys, plus the mode the patched line
    /// picks and the focus CLARITY allows.
    private var panel: ScopePanelState {
        var panel = keys
        panel.mode = ScopePanelState.autoMode(line: model.line)
        let held = (clarity.state.clarity * Self.focusSteps).rounded() / Self.focusSteps
        panel.focus = ClarityState.focus(key: keys.focus, clarity: held)
        return panel
    }

    var body: some View {
        VStack(spacing: 8) {
            ScopeScreen(model: model, panel: panel)
            HStack(alignment: .top, spacing: 8) {
                // Two keys to a row.
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)],
                          spacing: 6) {
                    ForEach(ScopePanelState.keys, id: \.self) { knob in
                        // (The keys show their own settings: FOCUS is the key's, not CLARITY's.)
                        ScopeKey(name: Self.knobName(knob), value: keys.label(of: knob)) {
                            haptics.tick(strength: 0.4)
                            keys = keys.tapping(knob)
                        }
                        .accessibilityLabel(Self.knobSpoken(knob))
                        .accessibilityValue(keys.label(of: knob))
                    }
                }
                ClarityGauge(state: clarity.state)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(8)
        .background(Color(hex: 0x1b1d1f), in: RoundedRectangle(cornerRadius: 14))
    }

    /// The name printed on each key.
    static func knobName(_ knob: ScopeKnob) -> String {
        switch knob {
        case .time: return "TIME"
        case .volts1: return "CH 1"
        case .volts2: return "CH 2"
        case .positionUp: return "V POS"
        case .positionAcross: return "H POS"
        case .intensity: return "INTEN"
        case .focus: return "FOCUS"
        case .trigger: return "TRIG"
        }
    }

    /// The full name a screen reader says for each key.
    static func knobSpoken(_ knob: ScopeKnob) -> String {
        switch knob {
        case .time: return "Time per division"
        case .volts1: return "Volts per division, channel 1"
        case .volts2: return "Volts per division, channel 2"
        case .positionUp: return "Vertical position"
        case .positionAcross: return "Horizontal position"
        case .intensity: return "Intensity"
        case .focus: return "Focus"
        case .trigger: return "Trigger level"
        }
    }
}

/// One control's key: its name and value. Tap to move it one click.
private struct ScopeKey: View {
    let name: String
    let value: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(name)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Color(hex: 0xe6e6e6))
                Text(value)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Color(hex: 0x9aa1a6))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .background(Color(hex: 0x26292c), in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
    }
}
