import Foundation

// A HIDDEN DETAIL: something tiny on a recording for the listener to dig out
// (Evan, Dec 21: "having to find tiny details like a detective").
//
// The kind built here is a BURST: a run of very short, very high pips, over in
// about a quarter of a second. At full speed it goes by as a flick of noise
// inside the voice. Slow the recording down and two things happen at once, as
// on a real tape machine: the voice drops to a slow, low rattle, and the burst
// comes down into easy hearing and spreads out until you can count it.
//
// It is only on recordings. The live instruments don't show it.
//
// To hide something in a transmission, give its entry in
// TransmissionSchedule.swift a `hidden:`. What the pattern means, and the words
// Bess prints when it's found, are Evan's.

public struct HiddenDetail: Equatable {
    /// When the burst starts, in seconds from the start of the transmission.
    public var atSeconds: Double
    /// The pattern: how many pips in each group. [2, 4, 1] is two pips, a gap,
    /// four pips, a gap, one pip.
    public var groups: [Int]
    /// The words on the slip Bess prints when it's found. Evan's, or a marked placeholder.
    public var slipText: String

    public init(atSeconds: Double, groups: [Int], slipText: String) {
        self.atSeconds = atSeconds
        self.groups = groups
        self.slipText = slipText
    }

    /// When each pip starts, in seconds from the start of the transmission.
    public var pipStarts: [Double] {
        var starts: [Double] = []
        var at = atSeconds
        for group in groups {
            for _ in 0..<max(0, group) {
                starts.append(at)
                at += RecTuning.pipSeconds + RecTuning.pipGapSeconds
            }
            at += RecTuning.pipGroupGapSeconds
        }
        return starts
    }

    /// When the last pip ends.
    public var endSeconds: Double {
        (pipStarts.last ?? atSeconds) + RecTuning.pipSeconds
    }

    /// Has the listener found it? The tape has to be on it (or within
    /// RecTuning.flagSlackSeconds), and slowed down far enough to have
    /// actually made it out.
    public func isFound(at tapeSeconds: Double, speed: Double) -> Bool {
        let slack = RecTuning.flagSlackSeconds
        return speed <= RecTuning.flagFromSpeed
            && tapeSeconds >= atSeconds - slack && tapeSeconds <= endSeconds + slack
    }

    /// Adds the burst to a tape's samples (`rate` samples a second, starting at
    /// the beginning of the transmission).
    func add(to samples: inout [Double], rate: Double) {
        for start in pipStarts {
            let first = Int((start * rate).rounded(.up))
            let last = Int(((start + RecTuning.pipSeconds) * rate).rounded(.down))
            guard first <= last else { continue }
            for i in max(0, first)...max(0, last) where i < samples.count {
                let into = Double(i) / rate - start
                // Each pip swells and fades, so it has no click at its edges.
                let swell = sin(Double.pi * into / RecTuning.pipSeconds)
                samples[i] += RecTuning.pipLevel * swell * sin(2 * Double.pi * RecTuning.pipHz * into)
            }
        }
    }
}
