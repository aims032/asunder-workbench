import SwiftUI
import AsunderCore

/// THE CLARITY GAUGE on the scope (wireframe, Dec 20): two upright bars.
///   Left  (CLR): rises the longer you hold the joystick up on a transmission.
///   Right (ENT): ENTROPY (Evan, Dec 21; it was labeled HER). Starts empty and
///                climbs while CLARITY is up. At the top, the signal slips
///                out of focus. Not observing brings it back down.
/// What moves them is in AsunderCore/Clarity.swift. PLACEHOLDER LOOK: plain
/// bars. The gauge's body is fixed artwork (Evan's); the two fills are what
/// the app draws.
struct ClarityGauge: View {
    let state: ClarityState

    var body: some View {
        HStack {
            VStack(spacing: 4) {
                Bar(amount: state.clarity, color: Look.lamp)
                Text("CLR")
            }
            Spacer(minLength: 0)
            VStack(spacing: 4) {
                Bar(amount: state.entropy, color: Look.metal)
                Text("ENT")
            }
        }
        .font(Look.engraved)
        .foregroundStyle(Look.quietLabel)
        .padding(8)
        .frame(width: 68)
        .frame(maxHeight: .infinity)
        .background(Look.key, in: RoundedRectangle(cornerRadius: Look.keyCorner))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Clarity gauge")
        .accessibilityValue("Clarity \(Int((state.clarity * 100).rounded())) percent. "
                            + "Entropy \(Int((state.entropy * 100).rounded())) percent.")
    }

    /// One upright bar, filled from the bottom by `amount` (0 to 1).
    private struct Bar: View {
        let amount: Double
        let color: Color

        var body: some View {
            GeometryReader { geo in
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    Rectangle().fill(color).frame(height: geo.size.height * amount)
                }
            }
            .frame(width: 10)
            .background(Look.recess)
            .clipShape(RoundedRectangle(cornerRadius: 2))
        }
    }
}
