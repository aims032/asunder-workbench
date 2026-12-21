import Foundation

// THE ANALYZER'S LINE INPUT: what the analyzer shows when it's switched from
// BAND (the whole radio band) to LINE (the sound on whichever phone line is
// patched into it on the switchboard).
//
// On LINE the screen runs from LineTuning.lowHz to LineTuning.highHz, the
// range a voice lives in, left to right, low to high. A voice shows up as a
// comb of evenly spaced spikes (its harmonics: the pitch and its multiples)
// under a few broad bumps (its formants: the resonances of the mouth and
// throat). Pitch and formants differ from person to person, which is why
// two voices look different here.
//
// FOR NOW THE VOICES ARE STAND-INS. Nothing has been recorded, so
// Voiceprint.standInDb works a voice-like spectrum out from a few numbers
// (Transmission.swift, StandInVoice). When there are real recordings, the
// level at each frequency comes from the actual audio instead, and only
// `measure` has to change.

public enum LineInput {

    /// The quiet hiss of an empty line at this frequency and moment, in dB.
    /// It flickers a little, like the grass on the band.
    public static func floorDb(hz: Double, at atSeconds: Double) -> Double {
        let t = LineTuning.self
        let cell = (hz / 4).rounded(.down)
        let tick = (atSeconds * t.grassRate).rounded(.down)
        return t.floorDb + (hashUnit(cell, tick) - 0.5) * t.grassDb
    }

    /// What the analyzer reads at one frequency on a phone line: the line's hiss,
    /// plus every voice speaking on that line at that moment. With no line
    /// patched in (`line` is nil) it's only the analyzer's own faint hiss.
    /// `atSeconds` is seconds from the start of the transmission.
    public static func measure(_ transmission: Transmission, line: String?, hz: Double, at atSeconds: Double) -> Double {
        var power = dbToPower(floorDb(hz: hz, at: atSeconds) - (line == nil ? LineTuning.unpatchedDropDb : 0))
        if let line {
            for id in transmission.voicesOn(line: line, at: atSeconds) {
                if let voice = transmission.voice(id) {
                    power += dbToPower(Voiceprint.standInDb(voice.standIn, hz: hz, at: atSeconds))
                }
            }
        }
        return powerToDb(power)
    }
}

extension AnalyzerTrace {

    /// Moves the LINE sweep on by `dt` seconds, the same way `advance` moves
    /// the BAND sweep: measures each point it passes and stores it, and starts a
    /// new spectrogram row at the right edge. Gives back how many sweeps finished.
    @discardableResult
    public mutating func advanceLine(by dt: Double, traceMode: TraceMode, now: Double,
                                     transmission: Transmission, line: String?) -> Int {
        let n = Double(points)
        let sweepSeconds = LineTuning.sweepSeconds
        let pointsToGo = min((max(dt, 0) / sweepSeconds) * n, n * Double(LineTuning.maxSweepsPerFrame))
        guard pointsToGo > 0 else { return 0 }
        var finished = 0
        let end = sweepAt + pointsToGo
        var next = sweepAt.rounded(.up)
        while next < end {
            let i = Int(next.truncatingRemainder(dividingBy: n))
            let when = now - ((end - next) / n) * sweepSeconds
            let hz = Voiceprint.lineHz(at: Double(i) / (n - 1))
            let db = LineInput.measure(transmission, line: line, hz: hz, at: transmission.loopSeconds(at: when))
            store(db, at: i, mode: traceMode)
            if recordInHistory(db, at: i) { finished += 1 }
            next += 1
        }
        sweepAt = end - (end / n).rounded(.down) * n
        return finished
    }
}
