import SwiftUI
import AsunderCore

/// THE SCOPE, WHOLE: its screen, its four keys and the CLARITY gauge.
///
/// HOW THE CONTROLS FIT (wireframe, Dec 20): four keys in two rows, with the
/// gauge to their right.
///   CH 1    how tall our side's wave is drawn (Volts/div, channel 1).
///   CH 2    the same for her side (channel 2).
///   FOCUS   locks onto the signal once it's clear, so CLARITY stays up
///           without the joystick (AsunderCore/Clarity.swift).
///   TRIG/REC  plays what FOCUS is holding; again to stop. When there's nothing
///           to play it arms the recorder on the dial's frequency; again to
///           switch it off (Trigger.swift, Recorder.swift).
/// Each tap of CH 1 or CH 2 moves it one click and goes round again at the
/// end (AsunderCore/ScopePanel.swift). The scope picks Waveform, XY or Picture
/// from the phone line patched into it (ScopeTuning.lineModes). Everything
/// else about the beam stays where it starts.
///
/// The beam is held a little soft until you build CLARITY with the joystick.
///
/// PLACEHOLDER LOOK: plain boxes and words. The real panel (a classic bench
/// scope, cream or grey) is Evan's artwork.
///
/// Settings start fresh each time the app opens. Whether they should be
/// remembered is still an open question, so nothing is saved.
struct ScopePanel: View {
    let model: ScopeModel
    let clarity: ClarityModel
    let trigger: TriggerModel
    let recorder: RecorderModel
    /// The joystick's switch, so FOCUS can say when the stick is on the other instrument.
    let stickSwitch: StickSwitchModel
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
                        ScopeKey(name: Self.knobName(knob), value: keys.label(of: knob)) {
                            haptics.tick(strength: 0.4)
                            keys = keys.tapping(knob)
                        }
                        .accessibilityLabel(Self.knobSpoken(knob))
                        .accessibilityValue(keys.label(of: knob))
                    }
                    ScopeKey(name: "FOCUS", value: focusValue, lamp: focusLamp) {
                        // The lock pulse when it catches the signal, a soft tick when it doesn't.
                        if clarity.pressFocus() { haptics.lock() } else { haptics.tick(strength: 0.2) }
                    }
                    ScopeKey(name: "TRIG/REC", value: triggerValue, lamp: triggerLamp) {
                        trigger.press()
                        haptics.tick(strength: 0.8)
                    }
                }
                ClarityGauge(state: clarity.state)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(8)
        .background(Color(hex: 0x1b1d1f), in: RoundedRectangle(cornerRadius: 14))
        // A firm tap the moment FOCUS becomes ready, so you don't have to be looking.
        .onChange(of: clarity.canFocus) { _, ready in
            if ready && !clarity.state.held { haptics.tick(strength: 1) }
        }
    }

    /// What the FOCUS key says under its name. PLACEHOLDER words.
    private var focusValue: String {
        if clarity.state.held { return "HELD" }
        if clarity.canFocus { return "READY" }
        // What's missing: a locked signal, the joystick switched to SCOPE, or enough CLARITY.
        if !clarity.locked { return "NO LOCK" }
        return stickSwitch.target == .scope ? "HOLD UP" : "SET SCOPE"
    }

    private var focusLamp: ScopeKey.Lamp {
        clarity.state.held ? .on : clarity.canFocus ? .ready : .off
    }

    private var triggerLamp: ScopeKey.Lamp {
        switch trigger.action {
        case .play: return .ready
        case .stop, .disarm: return .on
        case .arm: return .off
        }
    }

    /// What the TRIG key says under its name. PLACEHOLDER words.
    private var triggerValue: String {
        switch trigger.action {
        case .play: return "READY"
        case .stop: return "PLAYING"
        case .disarm: return recorder.isRecording ? "RECORDING" : "ARMED \(recorder.armedLabel ?? "")"
        // A recording nobody has played yet is waiting on the desk.
        case .arm: return recorder.recorder.unplayedCount > 0 ? "TAPE ON DESK" : "ARM REC"
        }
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

/// One key: its name, and a word or setting under it. FOCUS and TRIG also have
/// a lamp (the tape deck on the desk uses these keys too): dark, lit (ready to press), or lit with an amber edge (doing its job).
struct ScopeKey: View {
    let name: String
    let value: String
    /// nil = this key has no lamp.
    var lamp: Lamp?
    let action: () -> Void

    enum Lamp { case off, ready, on }

    private static let amber = Color(hex: 0xffb020)
    private var isLit: Bool { lamp == .ready || lamp == .on }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                HStack(spacing: 5) {
                    if lamp != nil {
                        Circle().fill(Self.amber)
                            .frame(width: 9, height: 9)
                            .opacity(isLit ? 1 : 0.15)
                    }
                    Text(name)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Color(hex: 0xe6e6e6))
                }
                Text(value)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(isLit ? Self.amber : Color(hex: 0x9aa1a6))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .background(Color(hex: 0x26292c), in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6)
                .stroke(lamp == .on ? Self.amber : .clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
