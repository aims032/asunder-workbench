import Foundation

// PLAYING A RECORDING BACK: making its sound, and running the tape at
// different speeds.
//
// The sound is made once, when a recording is picked: a long row of samples,
// RecTuning.tapeRate of them a second. Playing it is reading along that row.
// Reading slowly makes everything slower AND lower, like a tape machine turned
// down, or a sampler playing a note a few octaves under where it was recorded.

public enum TapeSound {

    /// The whole recording as samples from -1 to 1, start to end. All its
    /// voices, a little static, and its hidden detail if it has one.
    /// It takes a moment, so the app does it off the main thread.
    /// (Voices are the stand-ins until there are real audio files.)
    public static func samples(of entry: ScheduledTransmission) -> [Float] {
        let rate = RecTuning.tapeRate
        let count = Int(entry.recording.durationSeconds * rate)
        var samples = [Double](repeating: 0, count: count)
        ScopeSignal.fill(&samples, transmission: entry.recording, startSeconds: 0,
                         secondsPerSample: 1 / rate, clarity: RecTuning.tapeClarity,
                         fuzzSeed: 17) { _ in true }
        entry.hidden?.add(to: &samples, rate: rate)
        return samples.map { Float($0) }
    }

    /// The highest and lowest the sound reaches in each of `columns` equal
    /// slices of the stretch from `from` to `to` (seconds). That's what a wave
    /// display draws, so a pip too thin for one column still shows.
    /// Slices off either end of the tape are flat.
    public static func wave(_ samples: [Float], rate: Double, from: Double, to: Double,
                            columns: Int) -> [(low: Float, high: Float)] {
        let perColumn = (to - from) * rate / Double(max(1, columns))
        return (0..<columns).map { column in
            let start = from * rate + Double(column) * perColumn
            let first = max(0, Int(start.rounded(.down)))
            // At least two samples, so neighbouring columns join up into a line.
            let last = min(samples.count - 1, max(Int(start.rounded(.down)) + 1, Int((start + perColumn).rounded(.down))))
            guard first <= last else { return (0, 0) }
            var low = samples[first], high = samples[first]
            for i in first...last {
                low = min(low, samples[i])
                high = max(high, samples[i])
            }
            return (low, high)
        }
    }
}

/// Reads along a tape at any speed. The audio thread runs `render`, so it
/// never waits and never makes anything new.
public struct TapeReader {
    /// Where it is, in samples from the start. Not whole: at slow speeds it
    /// moves only a fraction of a sample at a time.
    public var place: Double = 0
    /// 1 = as recorded, 0.5 = half speed.
    public var speed: Double = 1

    public init() {}

    /// Fill `out` with `count` samples for a speaker running at `outputRate`,
    /// from a tape of `length` samples recorded at `tapeRate`. Past the end it's silence.
    public mutating func render(into out: UnsafeMutablePointer<Float>, count: Int, outputRate: Double,
                                tape: UnsafePointer<Float>, length: Int, tapeRate: Double, level: Float) {
        let step = speed * tapeRate / outputRate
        for i in 0..<count {
            let whole = Int(place)
            guard whole + 1 < length else {
                out[i] = 0
                place = Double(length)  // rest exactly at the end
                continue
            }
            // Between two samples, take a blend of both.
            let between = Float(place - Double(whole))
            out[i] = (tape[whole] * (1 - between) + tape[whole + 1] * between) * level
            place += step
        }
    }
}
