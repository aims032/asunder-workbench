import Foundation

// WHAT BESS PRINTS WHEN YOU'RE TUNING IN: two kinds of slip.
//
//   - The NOTICE: when a new transmission comes onto the band, a bare slip
//     with the word SIGNAL (TuneInTuning.noticeWord), a rough range like
//     "207–208 MHz" and the time. No words from the transmission. It's a
//     clue: something's out there, roughly here.
//   - The TRANSMISSION's own slip. Locking on prints only its frequency. The
//     words wait for the TRIG key (Evan, Dec 21): each line joins the slip as
//     it's played. Finding it again later brings a faded slip back to full ink.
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

    /// What prints when you lock on: where it was found, and no words. It has
    /// the same id as the whole slip below, so the words join it later, and
    /// locking on again never takes away words that were already played.
    public static func found(_ entry: ScheduledTransmission, now: Double) -> Printout {
        Printout(id: entry.id, transmission: entry.number, arrivedAtSeconds: now,
                 lines: [PrintoutLine(text: TuningIn.dialLabel(entry))])
    }

    /// The transmission's whole slip: where it was found, then its script
    /// (Evan's words, placeholders for now). Each line carries its time, so it
    /// types itself out in step while the TRIG key plays the transmission.
    public static func transmission(_ entry: ScheduledTransmission, now: Double) -> Printout {
        var lines = [PrintoutLine(text: TuningIn.dialLabel(entry))]
        for line in entry.recording.script {
            lines.append(PrintoutLine(text: line.printedText, atSeconds: line.atSeconds))
        }
        return Printout(id: entry.id, transmission: entry.number, arrivedAtSeconds: now, lines: lines)
    }

    /// The slip for a hidden detail dug out of a recording (HiddenDetail.swift):
    /// where it was, and Evan's words for it. nil if it has no detail.
    public static func detail(_ entry: ScheduledTransmission, now: Double) -> Printout? {
        entry.hidden.map { hidden in
            Printout(id: "\(entry.id)-detail", transmission: entry.number, arrivedAtSeconds: now, lines: [
                PrintoutLine(text: TuningIn.dialLabel(entry)),
                PrintoutLine(text: hidden.slipText),
            ])
        }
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
