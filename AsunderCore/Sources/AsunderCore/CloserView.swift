import Foundation

// THE CLOSER VIEW: what the scope shows once MARK has pinned a transmission
// (Evan's bench flow, Dec 21: "MARK pins the frequency and opens the closer
// view on the SCOPE").
//
// The scope looks straight at the signal on the pinned frequency, so no cord
// is needed. It draws two beams, one above the other:
//   CH 1   this reality
//   CH 2   Asunder's
// Holding the joystick up builds CLARITY (Clarity.swift), and that clears the
// fuzz off both beams.
//
// PLACEHOLDER: which voice goes on which channel (ScopeTuning.closerViewVoices).
// The stand-in voices don't belong to anyone yet; that's Evan's to say.
//
// This file is the rules only. The app draws it (Scope/ScopeBeams.swift).

public enum CloserView {

    /// Is it open? It needs a pin, and the dial has to be on it or close by.
    /// Tune away and the scope goes back to its phone line; come back and it
    /// opens again, because the pin is still there.
    /// While TRIG is playing and a line is patched into the scope, the line wins,
    /// so you can see what is playing on it.
    public static func isOpen(pinned entry: ScheduledTransmission, dial: BandPosition, linePlaying: Bool) -> Bool {
        let away = TuningIn.detentsAway(entry, dial: dial)
        return !linePlaying && TuningIn.stage(detentsAway: away) != .faint
    }

    /// How clear the beams are, 0 (all fuzz) to 1 (clean). It takes both: the
    /// dial on the signal, and CLARITY (`gauge`, 0 to 1) built up with the stick.
    public static func clarity(_ entry: ScheduledTransmission, dial: BandPosition, gauge: Double) -> Double {
        let tuned = TuningIn.clarity(detentsAway: TuningIn.detentsAway(entry, dial: dial))
        return tuned * mix(ScopeTuning.closerViewStart, 1, clamp01(gauge))
    }

    /// How far a channel's beam sits above the middle, in grid squares: channel 1
    /// in the middle of the top half, channel 2 in the middle of the bottom half.
    public static func position(channel: Int) -> Double {
        (channel == 1 ? 1 : -1) * ScopeTuning.gridUp / 4
    }

    /// Fills `out` with the sound on one channel (1 or 2). The rest is the same as
    /// ScopeSignal.window.
    public static func window(into out: inout [Double], transmission: Transmission, channel: Int,
                              startSeconds: Double, secondsPerSample: Double, clarity: Double) {
        let voice = ScopeTuning.closerViewVoices[channel == 1 ? 0 : 1]
        ScopeSignal.fill(&out, transmission: transmission, startSeconds: startSeconds,
                         secondsPerSample: secondsPerSample, clarity: clarity,
                         fuzzSeed: 11 + Double(channel)) { $0.voice == voice }
    }
}
