import Foundation

// VOICEPRINTS: the shape a voice makes on the analyzer, worked out from a
// few numbers (a StandInVoice) until there are real recordings.
//
// Two screens draw it: the LINE input (LineInput.swift), and the BAND, where a
// transmission sharpens into its speaker's voiceprint as you tune in
// (TuningIn.swift). It lives in its own file so both can use it.

public enum Voiceprint {

    /// The frequency at a spot across the LINE screen: 0 = left edge, 1 = right edge.
    public static func lineHz(at fraction: Double) -> Double {
        let t = LineTuning.self
        return t.lowHz * pow(t.highHz / t.lowHz, min(1, max(0, fraction)))
    }

    /// How loud the stand-in voice is right now, 0 to 1. Speech comes in
    /// syllables, so the level rises and falls a few times a second instead of
    /// holding steady.
    public static func syllable(_ voice: StandInVoice, at atSeconds: Double) -> Double {
        let at = atSeconds * LineTuning.syllablesPerSecond
        let slot = at.rounded(.down)
        let within = at - slot
        // Each syllable has its own strength; the pitch number keeps two voices
        // from pulsing in step with each other.
        let strength = 0.45 + 0.55 * hashUnit(slot, roundHalfUp(voice.pitchHz))
        return strength * sin(Double.pi * within)
    }

    /// The stand-in voice's level at one frequency and moment, in dB.
    /// Harmonics (spikes at the pitch and its multiples) shaped by formants
    /// (broad bumps), plus breath noise in between.
    public static func standInDb(_ voice: StandInVoice, hz: Double, at atSeconds: Double) -> Double {
        let t = LineTuning.self
        let loudness = syllable(voice, at: atSeconds)
        guard loudness > 0.02 else { return -200 }  // between syllables: nothing

        // The pitch wanders a little from syllable to syllable, like speech does.
        let slot = (atSeconds * t.syllablesPerSecond).rounded(.down)
        let pitch = voice.pitchHz * (1 + (hashUnit(slot, 7) - 0.5) * t.pitchWander)

        // Formants: how much the mouth lets through at this frequency (0 to 1).
        let formant = formantShare(voice, hz: hz)
        // Higher frequencies are naturally weaker in a voice.
        let tilt = -t.tiltDbPerOctave * log2(max(hz, pitch) / pitch)

        // Harmonics: how close this frequency is to a multiple of the pitch.
        let nearest = max(1, roundHalfUp(hz / pitch)) * pitch
        let h = (hz - nearest) / t.harmonicWidthHz
        let harmonic = exp(-0.5 * h * h)

        let shape = harmonic * (1 - voice.breath) + voice.breath * 0.25
        let power = dbToPower(t.voicePeakDb + tilt) * loudness * loudness * (0.03 + 0.97 * formant) * shape
        return powerToDb(power)
    }

    /// How much the mouth lets through at this frequency, 0 to 1: the nearest
    /// formant's bell curve.
    static func formantShare(_ voice: StandInVoice, hz: Double) -> Double {
        var formant = 0.0
        for center in voice.formantsHz {
            let d = (hz - center) / (center * LineTuning.formantWidth)
            formant = max(formant, exp(-0.5 * d * d))
        }
        return formant
    }
}
