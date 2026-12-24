import AVFoundation
import AsunderCore

/// THE HINT'S SOUND: the slot for Evan's own cue, played with the soft buzz when
/// the bench's dial goes by a thin signal (AsunderCore/Comb.swift, ThinHint).
///
/// To add it: drop a file called ThinHint.wav into the Asunder/Audio folder.
/// That's all. With no file there, only the buzz plays.
///   - WAV, 48 kHz, 24-bit, mono (the radio is mono).
///   - Short: it plays once each time the dial goes by. Under half a second is a
///     good start.
///   - No silence at the front, or it lags the hand.
/// How loud it sits against the static is CombTuning.hintVolume.
enum HintSound {
    private static let file = "ThinHint"

    /// Evan's sound, read in whole so it can start the instant it's needed, or
    /// nil if there isn't one yet.
    static func load() -> AVAudioPCMBuffer? {
        guard let url = Bundle.main.url(forResource: file, withExtension: "wav"),
              let audio = try? AVAudioFile(forReading: url),
              let buffer = AVAudioPCMBuffer(pcmFormat: audio.processingFormat,
                                            frameCapacity: AVAudioFrameCount(audio.length)),
              (try? audio.read(into: buffer)) != nil
        else { return nil }
        return buffer
    }
}
