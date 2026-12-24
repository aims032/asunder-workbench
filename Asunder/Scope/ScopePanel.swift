import SwiftUI
import Observation
import AsunderCore

/// THE SCOPE: its screen, its four keys and the CLARITY gauge, with the joystick
/// beside them (Evan, Dec 23). On the bench it's two parts of the rack, the
/// screen and the plate with the joystick, and `layout` says which this is.
///
/// HOW THE CONTROLS FIT (wireframe, Dec 20): four keys in two rows, with the
/// gauge to their right and the joystick after that.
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
    /// Made by the bench, which decides what it works. Here it's only given a place.
    let joystick: Joystick
    /// Where its keys are set. Shared, so they read the same on both pages.
    let settings: ScopeKeys
    /// Which of its parts to show.
    let layout: Layout
    /// For the layouts that have the joystick's switch in them: called when it's flipped.
    var onFlip: () -> Void = {}

    enum Layout {
        /// The rack: the screen, with the gauge and the CH keys beside it or not, and
        /// the rest of its keys below it if the joystick's plate isn't there to hold them.
        case screen(gauge: Bool, channels: Bool, keysBelow: Bool)
        /// The rack: the joystick, and whatever is on the plate around it.
        case stick(Rack.StickPanel)
        /// The COMB page: all of it.
        case comb
    }

    private var keys: ScopePanelState { settings.state }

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
        switch layout {
        case .screen(let gauge, let channels, false):
            faceplate { screenRow(gauge: gauge, channels: channels) }
        case .screen(let gauge, let channels, true):
            faceplate {
                screenRow(gauge: gauge, channels: channels)
                HStack(spacing: 6) {
                    if !channels { channelKeys }
                    focusKey
                    triggerKey
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .tapsWhenReady(clarity, haptics)
        case .stick(let around):
            stickRow(around).tapsWhenReady(clarity, haptics)
        case .comb:
            faceplate {
                screenRow(gauge: true, channels: true)
                stickRow(.switchKeys)
            }
            .tapsWhenReady(clarity, haptics)
        }
    }

    private func faceplate(@ViewBuilder _ parts: () -> some View) -> some View {
        VStack(spacing: 8, content: parts)
            .padding(8)
            .background(Look.faceplate, in: RoundedRectangle(cornerRadius: Look.tubeCorner))
    }

    /// The screen, with the gauge and CH keys standing beside it if they're there.
    private func screenRow(gauge: Bool, channels: Bool) -> some View {
        HStack(spacing: 8) {
            ScopeScreen(model: model, panel: panel)
            if gauge || channels {
                VStack(spacing: 6) {
                    if gauge { ClarityGauge(state: clarity.state) }
                    if channels { channelKeys.fixedSize(horizontal: false, vertical: true) }
                }
                .frame(width: Self.gaugeWidth)
            }
        }
    }

    /// The joystick and the plate around it.
    private func stickRow(_ around: Rack.StickPanel) -> some View {
        HStack(spacing: 8) {
            switch around {
            case .scopeKeys:
                // As found: the four keys, the gauge, then the joystick.
                fourKeys
                ClarityGauge(state: clarity.state)
                joystick
            case .switchKeys:
                // The joystick is in the middle, so either thumb reaches it. FOCUS
                // and TRIG are on its left, and the halves of its switch on its right.
                VStack(spacing: 6) {
                    focusKey
                    triggerKey
                }
                joystick
                StickKeys(model: stickSwitch, onFlip: onFlip)
            case .everything:
                fourKeys
                joystick
                StickKeys(model: stickSwitch, onFlip: onFlip).frame(width: 78)
            }
        }
        .frame(height: joystick.size)
    }

    /// The gauge's own width.
    private static let gaugeWidth: CGFloat = 62

    /// Two keys to a row, stretched to the joystick's height.
    private var fourKeys: some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            GridRow { channelKeys }
            GridRow {
                focusKey
                triggerKey
            }
        }
    }

    /// CH 1 and CH 2.
    private var channelKeys: some View {
        ForEach(ScopePanelState.keys, id: \.self) { knob in
            BenchKey(name: Self.knobName(knob), value: keys.label(of: knob)) {
                haptics.tick(strength: 0.4)
                settings.state = keys.tapping(knob)
            }
            .accessibilityLabel(Self.knobSpoken(knob))
            .accessibilityValue(keys.label(of: knob))
        }
    }

    private var focusKey: some View {
        BenchKey(name: "FOCUS", value: focusValue, lamp: focusLamp) {
            // The lock pulse when it catches the signal, a soft tick when it doesn't.
            if clarity.pressFocus() { haptics.lock() } else { haptics.tick(strength: 0.2) }
        }
    }

    private var triggerKey: some View {
        BenchKey(name: "TRIG/REC", value: triggerValue, lamp: triggerLamp) {
            trigger.press()
            haptics.tick(strength: 0.8)
        }
    }

    /// What the FOCUS key says under its name. PLACEHOLDER words.
    private var focusValue: String {
        if clarity.state.held { return "HELD" }
        if clarity.canFocus { return "READY" }
        // What's missing: a locked signal, the joystick switched to SCOPE, or enough CLARITY.
        if clarity.scopeInDrawer { return "NO SCOPE" }
        if !clarity.locked { return "NO LOCK" }
        return stickSwitch.target == .scope ? "HOLD UP" : "SET SCOPE"
    }

    private var focusLamp: BenchKey.Lamp {
        clarity.state.held ? .on : clarity.canFocus ? .ready : .off
    }

    private var triggerLamp: BenchKey.Lamp {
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

/// How the scope's CH keys are set. Kept in a class of its own (made once in
/// Bench.swift) because the scope is on two pages, and it's the same scope.
@Observable
final class ScopeKeys {
    var state = ScopePanelState.initial()
}

private extension View {
    /// A firm tap the moment FOCUS becomes ready, so you don't have to be looking.
    /// It goes on whichever part has the FOCUS key, so it only happens once.
    func tapsWhenReady(_ clarity: ClarityModel, _ haptics: Haptics) -> some View {
        onChange(of: clarity.canFocus) { _, ready in
            if ready && !clarity.state.held { haptics.tick(strength: 1) }
        }
    }
}
