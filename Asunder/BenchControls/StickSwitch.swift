import SwiftUI
import Observation
import AsunderCore

/// THE JOYSTICK'S SWITCH (Evan, Dec 21): picks which instrument the joystick
/// works. The stick does one thing at a time, and the switch says which:
///   ANLZ   left/right fine-tunes the dial, to find a signal on the analyzer.
///   SCOPE  up/down builds CLARITY, to see what's on that signal more clearly.
/// What each setting lets through is decided in AsunderCore/Joystick.swift
/// (StickTarget).
///
/// Kept in a class of its own (made once in Bench.swift) so the scope's FOCUS
/// key can read it too.
@Observable
final class StickSwitchModel {
    /// Which instrument the joystick is working. Opens on the analyzer,
    /// because you have to find a signal before there's anything to make clear.
    var target: StickTarget = .analyzer
}

/// Placeholder picture of the switch: two small labels, one above the other,
/// each with a lamp. The lit one is what the joystick works. Tap anywhere on
/// it to flip. Evan's artwork replaces this in Phase 4.
struct StickSwitch: View {
    let model: StickSwitchModel
    /// Called after the switch flips, so the bench can let go of whatever the
    /// stick was doing for the other instrument.
    let onFlip: () -> Void

    var body: some View {
        Button {
            model.target = model.target.other
            onFlip()
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                row("ANLZ", lit: model.target == .analyzer)
                row("SCOPE", lit: model.target == .scope)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 6)
            .background(Look.key, in: RoundedRectangle(cornerRadius: Look.keyCorner))
        }
        .buttonStyle(PressedKey())
        .accessibilityLabel("Joystick switch")
        .accessibilityValue(model.target == .analyzer ? "Analyzer: the joystick tunes the dial"
                                                      : "Scope: the joystick sets clarity")
    }

    private func row(_ name: String, lit: Bool) -> some View {
        HStack(spacing: 5) {
            LampDot(brightness: lit ? 1 : 0)
            Text(name)
                .font(Look.engraved)
                .foregroundStyle(lit ? Look.label : Look.quietLabel)
        }
    }
}

/// The same switch as two keys, one above the other, for beside the joystick
/// (on COMB, for one): the lit one is what the joystick works. PLACEHOLDER words under the names.
struct StickKeys: View {
    let model: StickSwitchModel
    let onFlip: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            key("ANLZ", "TUNE", .analyzer)
            key("SCOPE", "CLARITY", .scope)
        }
    }

    private func key(_ name: String, _ job: String, _ target: StickTarget) -> some View {
        BenchKey(name: name, value: job, lamp: model.target == target ? .on : .off) {
            guard model.target != target else { return }
            model.target = target
            onFlip()
        }
    }
}
