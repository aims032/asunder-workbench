import Foundation

// WHAT BESS PRINTS WHEN YOU'RE TUNING IN: two kinds of slip.
//
//   - The NOTICE: when a new transmission comes onto the band, a bare slip
//     with the word SIGNAL (TuneInTuning.noticeWord), a rough range like
//     "207–208 MHz" and the time. No words from the transmission. It's a
//     clue: something's out there, roughly here.
//   - The TRANSMISSION itself: once you've locked on to it. Printing it again
//     (finding it again later) brings a faded slip back to full ink.
//
// Pure logic: the app's watcher decides when, this only says what.

public enum TuneInPrints {

    /// The id of a transmission's notice slip (its print-out uses the plain id).
    public static func noticeId(_ entry: ScheduledTransmission) -> String {
        "\(entry.id)-notice"
    }

    /// The bare notice slip. `timeText` is the time to print on it, already
    /// written out (the caller knows the listener's clock).
    public static func notice(_ entry: ScheduledTransmission, now: Double, timeText: String) -> Printout {
        Printout(id: noticeId(entry), transmission: entry.number, arrivedAtSeconds: now, lines: [
            PrintoutLine(text: "\(TuneInTuning.noticeWord) \(TuningIn.noticeRange(entry))"),
            PrintoutLine(text: timeText),
        ])
    }

    /// The transmission's own slip, printed when you lock on: where it was found,
    /// then its script (Evan's words, placeholders for now), all at once.
    /// Each line carries its time, so when the TRIG key plays the transmission
    /// the same slip types itself out again in step with it.
    public static func transmission(_ entry: ScheduledTransmission, now: Double) -> Printout {
        var lines = [PrintoutLine(text: TuningIn.dialLabel(entry))]
        for line in entry.recording.script {
            lines.append(PrintoutLine(text: line.printedText, atSeconds: line.atSeconds))
        }
        return Printout(id: entry.id, transmission: entry.number, arrivedAtSeconds: now, lines: lines)
    }

    /// The id of a transmission's MARK slip.
    public static func markId(_ entry: ScheduledTransmission) -> String {
        "\(entry.id)-mark"
    }

    /// The slip the analyzer's MARK key prints (Dec 20): the word MARK, where it
    /// was pinned, and the time (already written out, as on a notice). Pressing
    /// MARK on the same transmission again is a reprint: back to full ink.
    /// PLACEHOLDER wording.
    public static func mark(_ entry: ScheduledTransmission, now: Double, timeText: String) -> Printout {
        Printout(id: markId(entry), transmission: entry.number, arrivedAtSeconds: now, lines: [
            PrintoutLine(text: "\(BenchTuning.markWord) \(TuningIn.dialLabel(entry))"),
            PrintoutLine(text: timeText),
        ])
    }
}
