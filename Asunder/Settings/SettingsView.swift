import SwiftUI

/// THE SETTINGS PAGE. PLACEHOLDER look and words: plain keys on a plain plate.
struct SettingsView: View {
    let model: SettingsModel
    let haptics: Haptics
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text("SETTINGS").foregroundStyle(Look.label)
                Spacer()
                Button { dismiss() } label: {
                    Text("DONE")
                        .foregroundStyle(Look.lamp)
                        .padding(16)
                        .contentShape(Rectangle())
                        .padding(-16)
                }
                .buttonStyle(.plain)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("JOYSTICK").foregroundStyle(Look.quietLabel)
                HStack(spacing: 6) {
                    sideKey("LEFT", "LEFT-HANDED", .left)
                    sideKey("RIGHT", "RIGHT-HANDED", .right)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .font(Look.engraved)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .presentationDetents([.height(200)])
        .presentationBackground(Look.faceplate)
        .preferredColorScheme(.dark)
    }

    private func sideKey(_ name: String, _ hand: String, _ side: StickSide) -> some View {
        BenchKey(name: name, value: hand, lamp: model.stickSide == side ? .on : .off) {
            haptics.tick()
            withAnimation(.easeInOut) { model.stickSide = side }
        }
    }
}
