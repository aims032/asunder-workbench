import Foundation

// THE SCOPE'S SIGNAL: the sound the oscilloscope draws.
//
// Evan, Nov 25: the scope is a real analog oscilloscope driven by SOUND. It
// shows the wave of the music or voice going to and from the Asunder. This
// file is the "signal in" half: it answers "what is the sound on the scope's
// input right now?" as a short run of numbers (samples). Drawing them is the
// screen's job, and this file knows nothing about drawing.
//
// A SAMPLE is how far the sound pushes the beam at one instant: 0 is the
// middle of the screen (silence), +1 and -1 are the loudest it gets. A WINDOW
// is a row of samples, one after another in time: the slice of sound that
// fits across the screen.
//
// Where the sound comes from: the phone line patched into the switchboard's
// SCOPE jack, at the tape's current moment (the same "now" the printer and
// the analyzer's LINE input use).
//
// FOR NOW THE VOICES ARE STAND-INS. Nothing has been recorded, so
// `standInSample` below works a voice-like wave out from a few numbers
// (Transmission.swift, StandInVoice), the same numbers the analyzer's LINE
// input draws its spectrum from. Every phone works out the same wave. When
// there are real recordings, only `lineSample` and the loop in `window`
// have to change.

/// The shape of a stand-in voice's wave during one syllable: its pitch, and
/// how tall each harmonic is. It stays the same for the whole syllable, so
/// it's worked out once per syllable and reused for every sample in it.
public struct StandInShape: Equatable {
    /// The pitch for this syllable, in Hz.
    public var pitchHz: Double
    /// How tall each harmonic is: heights[0] is the pitch itself, [1] is twice the pitch, and so on.
    public var heights: [Double]
    /// All the heights added up (used to keep the wave between -1 and 1).
    public var total: Double
}

/// What an idle scope draws.
public enum ScopeIdleShape: String {
    case flatLine, dot
}

public enum ScopeSignal {

    /// A stand-in voice's shape for one syllable. `slot` is which syllable,
    /// counting from the start of the transmission.
    ///
    /// A voice is a buzz from the throat (the pitch and its multiples, called
    /// harmonics) shaped by the mouth (formants: which harmonics come through loud).
    public static func shape(_ voice: StandInVoice, slot: Double) -> StandInShape {
        let line = LineTuning.self
        // The pitch wanders a little from syllable to syllable (the same wander
        // the analyzer uses, so the two instruments agree).
        let wander = hashUnit(slot, 7) - 0.5
        let pitchHz = voice.pitchHz * (1 + wander * line.pitchWander)
        var heights: [Double] = []
        var total = 0.0
        for k in stride(from: 1, through: ScopeTuning.signalHarmonics, by: 1) {
            let hz = Double(k) * pitchHz
            if hz > line.highHz { break }
            // How much the mouth lets through at this harmonic (0 to 1).
            let formant = Voiceprint.formantShare(voice, hz: hz)
            // Higher harmonics are naturally weaker. (dB to height: 20 dB = 10 times.)
            let tiltDb = -line.tiltDbPerOctave * log2(Double(k))
            let height = pow(10, tiltDb / 20) * (0.03 + 0.97 * formant).squareRoot()
            heights.append(height)
            total += height
        }
        return StandInShape(pitchHz: pitchHz, heights: heights, total: total)
    }

    /// Which syllable a moment falls in, counting from the start of the transmission.
    public static func slot(at atSeconds: Double) -> Double {
        (atSeconds * LineTuning.syllablesPerSecond).rounded(.down)
    }

    /// One sample of a stand-in voice, given the shape of the syllable it's in.
    /// Adding the harmonics up as sine waves gives the spiky, repeating wave a
    /// real voice makes on a scope. It rises and falls in syllables, in step with
    /// what the analyzer's LINE input shows.
    public static func shapedSample(_ voice: StandInVoice, shape: StandInShape, at atSeconds: Double) -> Double {
        let loudness = Voiceprint.syllable(voice, at: atSeconds)
        guard loudness > 0.02 else { return 0 }  // between syllables: silence
        // Time since this syllable began, so each syllable's wave starts clean.
        let within = atSeconds - slot(at: atSeconds) / LineTuning.syllablesPerSecond
        let turn = 2 * Double.pi * shape.pitchHz * within
        var sum = 0.0
        for (k, height) in shape.heights.enumerated() {
            sum += height * sin(Double(k + 1) * turn)
        }
        let buzz = shape.total > 0 ? sum / shape.total : 0
        // Breath: a fine hiss, new every signalGrainHz-th of a second.
        let grain = (atSeconds * ScopeTuning.signalGrainHz).rounded(.down)
        let breath = hashSigned(grain, roundHalfUp(voice.pitchHz))
        return loudness * (buzz * (1 - voice.breath) + breath * voice.breath * 0.5)
    }

    /// One sample of a stand-in voice at this moment (seconds from the start of
    /// the transmission), between -1 and 1.
    public static func standInSample(_ voice: StandInVoice, at atSeconds: Double) -> Double {
        shapedSample(voice, shape: shape(voice, slot: slot(at: atSeconds)), at: atSeconds)
    }

    /// One sample of the sound on a phone line at this moment (seconds from the
    /// start of the transmission): every voice speaking on that line, added up.
    /// Silence (0) when nobody is speaking on it, or when no line is given.
    ///
    /// When real recordings exist, this and the loop inside `window` (which does
    /// the same sum, faster) read the voices' audio files instead.
    public static func lineSample(_ transmission: Transmission, line: String?, at atSeconds: Double) -> Double {
        guard let line else { return 0 }
        var sample = 0.0
        for id in transmission.voicesOn(line: line, at: atSeconds) {
            if let voice = transmission.voice(id) {
                sample += standInSample(voice.standIn, at: atSeconds)
            }
        }
        return sample
    }

    // THE IDLE RULE (Evan, Nov 25): with nothing on its input, the scope shows
    // one flat horizontal line across the middle.
    //
    // "Nothing on its input" means either no line is patched into the SCOPE
    // jack, or the tape isn't running (nothing is playing on the lines at all).
    // A patched line with the tape running is NOT idle, even in a pause between
    // voices: then the scope shows whatever the dial is letting through.

    /// Is the scope's input idle? `line` is the patched line (nil = none), `playing` is whether the tape is running.
    public static func inputIsIdle(line: String?, playing: Bool) -> Bool {
        line == nil || !playing
    }

    /// What the idle scope draws in each mode. A real scope with no input shows a
    /// flat line in Waveform mode and a single dot in XY mode. Evan asked for the
    /// flat line in both; ScopeTuning.idleFlatLineInXY = false tries the dot.
    public static func idleShape(xyMode: Bool) -> ScopeIdleShape {
        xyMode && !ScopeTuning.idleFlatLineInXY ? .dot : .flatLine
    }

    /// How much of the real signal gets through at this clarity (0 to 1). Uses
    /// the same threshold as the TV picture (ScopeTuning.pictureFrom), so the
    /// wave and the picture come in together as you tune.
    public static func amount(clarity: Double) -> Double {
        let from = ScopeTuning.pictureFrom
        return clamp01((clarity - from) / (1 - from))
    }

    /// Fills `out` with the window of samples the scope should draw, and gives
    /// back true if the input is idle (so the screen can draw the idle shape).
    ///
    ///  - `line`: the phone line patched into the SCOPE jack, or nil.
    ///  - `playing`: whether the tape is running.
    ///  - `startSeconds`: the tape's moment at the window's first sample.
    ///  - `secondsPerSample`: the time between one sample and the next. (The
    ///    Time/div knob sets this: more time per sample = more wave squeezed
    ///    onto the screen.)
    ///  - `clarity`: how well the dial is tuned, 0 to 1 (Scope.clarity).
    ///
    /// Idle: every sample is 0, a flat line.
    /// Off the signal: fuzz, a jumping noisy trace.
    /// Tuning in: the fuzz dies away and the voice's wave comes through.
    @discardableResult
    public static func window(into out: inout [Double], transmission: Transmission, line: String?,
                              playing: Bool, startSeconds: Double, secondsPerSample: Double,
                              clarity: Double) -> Bool {
        let n = out.count
        guard let line, playing else {
            for i in 0..<n { out[i] = 0 }
            return true
        }
        fill(&out, transmission: transmission, startSeconds: startSeconds,
             secondsPerSample: secondsPerSample, clarity: clarity, fuzzSeed: 11) { $0.line == line }
        return false
    }

    /// The work inside `window`: adds up every script line that `hears` says yes
    /// to, plus the fuzz. (The closer view uses it too, picking by voice instead
    /// of by phone line.) `fuzzSeed` gives each beam its own fuzz.
    static func fill(_ out: inout [Double], transmission: Transmission, startSeconds: Double,
                     secondsPerSample: Double, clarity: Double, fuzzSeed: Double,
                     hears: (ScriptLine) -> Bool) {
        let n = out.count
        let amount = amount(clarity: clarity)
        let fuzz = (1 - amount) * ScopeTuning.signalFuzz
        let duration = transmission.durationSeconds
        // The last syllable shape worked out, and which script line and syllable it was for.
        var shape: StandInShape?
        var shapeEntry = -1
        var shapeSlot = -1.0
        for i in 0..<n {
            // The stand-in loops, so a window that runs off the end carries on from the start.
            var at = startSeconds + Double(i) * secondsPerSample
            at -= (at / duration).rounded(.down) * duration
            // The same sum as lineSample, but each syllable's shape is worked
            // out once and reused, so a whole window is cheap enough for every frame.
            var signal = 0.0
            if amount > 0 {
                for (e, entry) in transmission.script.enumerated() {
                    guard hears(entry), at >= entry.atSeconds, at < entry.endSeconds,
                          let voice = transmission.voice(entry.voice) else { continue }
                    let s = slot(at: at)
                    if shape == nil || shapeEntry != e || shapeSlot != s {
                        shape = self.shape(voice.standIn, slot: s)
                        shapeEntry = e
                        shapeSlot = s
                    }
                    signal += shapedSample(voice.standIn, shape: shape!, at: at)
                }
            }
            let grain = (at * ScopeTuning.signalGrainHz).rounded(.down)
            out[i] = signal * amount + (fuzz > 0 ? hashSigned(grain, fuzzSeed) * fuzz : 0)
        }
    }
}
