import SwiftUI
import AsunderCore

/// THE SCOPE, WHOLE: its screen, its mode switch and its controls.
///
/// HOW THE CONTROLS FIT (Nov 25): eight separate knobs in a row were too
/// tight on a phone (Evan). So it works like the analyzer's panel: each
/// control is a KEY showing its name and value. Tap a key to pick it, then
/// turn the one big knob to change it. A real bench scope has a knob per
/// control; whether the finished art goes back to that is Evan's call.
///
/// What each control does and what one click changes is in
/// AsunderCore/ScopePanel.swift. This file only lays them out and passes the
/// settings to the screen. PLACEHOLDER LOOK: plain discs and words. The real
/// panel (a classic bench scope, cream or grey, round knobs) is Evan's
/// artwork; the knob's turning (Knob.swift) is already separate from its
/// picture so the art can drop in.
///
/// Settings start fresh each time the app opens. Whether they should be
/// remembered is still an open question, so nothing is saved.
struct ScopePanel: View {
    let model: ScopeModel
    let haptics: Haptics

    @State private var panel = ScopePanelState.initial()
    /// Which control the big knob changes right now.
    @State private var active: ScopeKnob = .time

    private static let knobSize: CGFloat = 84

    var body: some View {
        VStack(spacing: 8) {
            ScopeScreen(model: model, panel: panel)
            modes
            HStack(spacing: 10) {
                keys
                Knob(size: Self.knobSize, degreesPerStep: ScopeTuning.knobDegreesPerStep, haptics: haptics) {
                    turn(active, by: $0)
                }
            }
        }
        .padding(8)
        .background(Color(hex: 0x1b1d1f), in: RoundedRectangle(cornerRadius: 14))
    }

    private var modes: some View {
        HStack(spacing: 8) {
            ForEach(ScopePanelState.modes, id: \.self) { mode in
                let on = panel.mode == mode
                Button {
                    haptics.tick(strength: 0.4)
                    panel.mode = mode
                } label: {
                    Text(Self.modeName(mode))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(on ? Color(hex: 0xe6e6e6) : Color(hex: 0x7d858a))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(on ? Color(hex: 0x3a3d40) : Color(hex: 0x26292c),
                                    in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    /// Four keys to a row.
    private var keys: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
            ForEach(ScopeKnob.allCases, id: \.self) { knob in
                ScopeKey(name: Self.knobName(knob), value: panel.label(of: knob), lit: active == knob) {
                    haptics.tick(strength: 0.4)
                    active = knob
                }
                .accessibilityLabel(Self.knobSpoken(knob))
                .accessibilityValue(panel.label(of: knob))
                .accessibilityAdjustableAction { direction in
                    turn(knob, by: direction == .increment ? 1 : -1)
                }
            }
        }
    }

    /// One click of a control. (Knob.swift already gives a haptic tick for every click.)
    private func turn(_ knob: ScopeKnob, by direction: Int) {
        let next = panel.turning(knob, by: direction)
        if next.value(of: knob) != panel.value(of: knob) { panel = next }
    }

    /// The short name printed over each knob.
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

    /// The full name a screen reader says for each knob.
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

    static func modeName(_ mode: ScopeDrawMode) -> String {
        switch mode {
        case .waveform: return "WAVEFORM"
        case .xy: return "XY"
        case .picture: return "PICTURE"
        }
    }
}

/// One control's key: its name and value. Lit when the big knob is set to change it.
private struct ScopeKey: View {
    let name: String
    let value: String
    let lit: Bool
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
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(lit ? Color(hex: 0xf0b23a) : .clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
