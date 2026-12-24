import SwiftUI

/// ONE KEY, used by the analyzer, the scope and the tape deck: its name, and a word or
/// setting under it. What it does is up to whoever puts it on a panel.
/// PLACEHOLDER picture: a plain plate. Its states are the ones Evan's artwork needs:
///   idle      nothing lit
///   pressed   while a finger is on it (PressedKey, below)
///   ready     lamp lit: pressing it will do something
///   on        lamp lit, amber edge: it's doing its job
struct BenchKey: View {
    let name: String
    let value: String
    /// nil = this key has no lamp.
    var lamp: Lamp?
    let action: () -> Void

    enum Lamp { case off, ready, on }

    private var isLit: Bool { lamp == .ready || lamp == .on }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                HStack(spacing: 5) {
                    if lamp != nil { LampDot(brightness: isLit ? 1 : 0) }
                    Text(name).foregroundStyle(Look.label)
                        .minimumScaleFactor(0.8)
                }
                Text(value)
                    .foregroundStyle(isLit ? Look.lamp : Look.quietLabel)
                    // A last resort for a long value. Shorten the word first.
                    .minimumScaleFactor(0.6)
            }
            .font(Look.engraved)
            .lineLimit(1)
            .padding(.horizontal, 2)
            .frame(maxWidth: .infinity, minHeight: Look.touchHeight, maxHeight: .infinity)
            .background(Look.key, in: RoundedRectangle(cornerRadius: Look.keyCorner))
            .overlay(RoundedRectangle(cornerRadius: Look.keyCorner)
                .stroke(lamp == .on ? Look.lamp : .clear, lineWidth: 1))
        }
        .buttonStyle(PressedKey())
        .accessibilityLabel(name)
        .accessibilityValue(value)
    }
}

/// A small round lamp. `brightness` is 0 (dark) to 1 (fully lit).
struct LampDot: View {
    let brightness: Double

    var body: some View {
        Circle()
            .fill(Look.lamp)
            .frame(width: Look.lampSize, height: Look.lampSize)
            .opacity(Look.lampOff + (1 - Look.lampOff) * brightness)
    }
}

/// How a key looks while a finger is on it: a little darker. Plain on purpose;
/// Evan's pressed artwork goes here.
struct PressedKey: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .brightness(configuration.isPressed ? -Look.pressedDarken : 0)
    }
}
