import SwiftUI
import Observation

/// THE MUTE KEY (Evan, Dec 21): silences the radio so the static isn't always
/// on. Only the sound stops. The dial, the instruments, the taps and ENTROPY
/// all carry on as normal, and Bess still prints.
///
/// It stays how you left it the next time the app opens. While muted the app
/// gives the speaker back, so music from another app can play.
/// (With no sound playing, iOS pauses the app when the screen is off. That
/// counts as time away for ENTROPY, like closing it.)
@Observable
final class MuteModel {
    private(set) var muted: Bool

    @ObservationIgnored private let audio: ReceiverAudio
    /// The name the setting is saved under on the phone.
    private static let savedAs = "radioMuted"

    init(audio: ReceiverAudio) {
        self.audio = audio
        muted = UserDefaults.standard.bool(forKey: Self.savedAs)
        audio.muted = muted
    }

    /// The key was pressed: mute, or bring the sound back.
    func press() {
        muted.toggle()
        audio.muted = muted
        UserDefaults.standard.set(muted, forKey: Self.savedAs)
    }
}

/// Placeholder picture of the key: a small plate with a lamp that's lit while
/// the radio is muted. Evan's artwork replaces this in Phase 4.
struct MuteKey: View {
    let model: MuteModel
    /// Called after a press, so the bench can tap the phone.
    let onPress: () -> Void

    var body: some View {
        Button {
            model.press()
            onPress()
        } label: {
            HStack(spacing: 5) {
                LampDot(brightness: model.muted ? 1 : 0)
                Text("MUTE")
                    .font(Look.engraved)
                    .foregroundStyle(model.muted ? Look.label : Look.quietLabel)
            }
            .padding(.horizontal, 8)
            .frame(minHeight: Look.touchHeight, maxHeight: .infinity)
            .background(Look.key, in: RoundedRectangle(cornerRadius: Look.keyCorner))
        }
        .buttonStyle(PressedKey())
        .accessibilityLabel("Mute")
        .accessibilityValue(model.muted ? "Muted" : "Sound on")
    }
}
