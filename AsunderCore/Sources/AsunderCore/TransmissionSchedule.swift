import Foundation

// WHERE AND WHEN EVERY TRANSMISSION IS ON THE BAND. This is the one file to
// edit to add a transmission, move one to another frequency, or change when
// it appears. No other code needs to change.
//
// Decided (Evan, Nov 25): finding a transmission is a skill. Each one lives
// at ONE fixed frequency, the same for every listener, among the hundreds of
// frequencies on the band. The clues that lead you there are the Physicist's
// field log (a frequency and time written at the top of an entry) and Bess's
// bare "SIGNAL" slip when a new one comes on the band.
//
// EVERY VALUE BELOW IS A PLACEHOLDER. The frequencies, days and times are
// Evan's to pick; the words are in the recordings, which are stand-ins.
//
// HOW AN ENTRY IS WRITTEN
//   id            A short, stable name. Bess's print-out uses it, so once a
//                 transmission has shipped, don't rename it.
//   number        1 = Transmission 001.
//   frequencyHz   Where it lives, in Hz: 142_300_000 is 142.3 MHz. (The
//                 underscores are just for reading; the computer ignores them.)
//                 It has to be from 30 up to 300 MHz, and the dial shows
//                 one decimal: "142.3".
//                 Keep it away from the Carrier (about 119.6 MHz) and from
//                 the other transmissions: at least 5 notches apart, so two
//                 bumps don't blur into one (one notch is about 0.12 MHz).
//   onBandFromDay Which day of the shared clock it appears on (day 0 = the
//                 clock's start, World.epoch). From then on it stays on the
//                 band for good (Confirmed, Evan, Nov 25). While building,
//                 every one is on the band anyway: see
//                 TuneInTuning.everythingOnTheBand.
//   storyDay      When this moment happens IN THE STORY, in days counted from
//                 any fixed point (here, the first transmission is day 0).
//                 It has nothing to do with the dial or with when it comes
//                 on the band. Observing a transmission raises the ENTROPY
//                 of the ones near it in the story (BandEntropy.swift).
//   logTime       The time the Physicist writes next to the frequency in the
//                 field log, like "02:10".
//   recording     The transmission itself: its voices and timed script
//                 (Transmission.swift). All of them use the stand-in for now.
//   noticeRange   Optional. What Bess's bare slip says for the range, if you
//                 want to write it yourself instead of it being worked out
//                 (TuneInTuning.noticeWidthMHz), e.g. "140–150".
//   width         Optional. .thin hides it: only the COMB page can land on it,
//                 and its frequency reads with two decimals, "211.46"
//                 (211_460_000). Leave it out for an ordinary, wide one.
//   hidden        Optional. A tiny detail that is only on RECORDINGS of it, for
//                 the listener to dig out (HiddenDetail.swift). atSeconds is
//                 where it sits, groups is the pattern of pips, slipText is
//                 what Bess prints when it's found.

/// How much of the band a transmission takes up.
public enum SignalWidth: Equatable {
    /// About 0.35 MHz. The bench's wheel can land on it.
    case wide
    /// About 0.03 MHz (TuneInTuning.thinSignalMHz). The bench's wheel rolls right
    /// over it; only the COMB page can land on it.
    case thin
}

public struct ScheduledTransmission: Equatable {
    public var id: String
    public var number: Int
    public var frequencyHz: Double
    public var onBandFromDay: Int
    public var storyDay: Double
    public var logTime: String
    public var recording: Transmission
    public var noticeRange: String?
    public var width: SignalWidth
    public var hidden: HiddenDetail?

    public init(id: String, number: Int, frequencyHz: Double, onBandFromDay: Int, storyDay: Double,
                logTime: String, recording: Transmission, noticeRange: String? = nil,
                width: SignalWidth = .wide, hidden: HiddenDetail? = nil) {
        self.id = id
        self.number = number
        self.frequencyHz = frequencyHz
        self.onBandFromDay = onBandFromDay
        self.storyDay = storyDay
        self.logTime = logTime
        self.recording = recording
        self.noticeRange = noticeRange
        self.width = width
        self.hidden = hidden
    }
}

public let transmissionSchedule: [ScheduledTransmission] = [
    ScheduledTransmission(
        id: "transmission-001",
        number: 1,
        frequencyHz: 142_300_000,  // PLACEHOLDER frequency: Evan
        onBandFromDay: 0,  // PLACEHOLDER day: Evan (the first one is May 25, 2097 in the story)
        storyDay: 0,  // PLACEHOLDER story time: Evan
        logTime: "02:10",  // PLACEHOLDER time: Evan
        recording: .standIn,
        // STAND-IN detail: two pips, four, one. It means nothing. The place,
        // the pattern and the words are Evan's to pick.
        hidden: HiddenDetail(atSeconds: 9.87, groups: [2, 4, 1], slipText: "[HIDDEN DETAIL: Evan]")),
    ScheduledTransmission(
        id: "transmission-002",
        number: 2,
        frequencyHz: 71_400_000,  // PLACEHOLDER frequency: Evan
        onBandFromDay: 1,  // PLACEHOLDER day: Evan
        storyDay: 1500,  // PLACEHOLDER story time: Evan (about four years from the other two, to test "far")
        logTime: "[TIME: Evan]",
        recording: .standIn),
    ScheduledTransmission(
        id: "transmission-003",
        number: 3,
        frequencyHz: 33_100_000,  // PLACEHOLDER frequency: Evan
        onBandFromDay: 2,  // PLACEHOLDER day: Evan
        storyDay: 2,  // PLACEHOLDER story time: Evan (two days after 001, to test "close")
        logTime: "[TIME: Evan]",
        recording: .standIn),
    ScheduledTransmission(  // A test signal, so there's something thin to hunt for.
        id: "transmission-004",
        number: 4,
        frequencyHz: 211_460_000,  // PLACEHOLDER frequency: Evan
        onBandFromDay: 3,  // PLACEHOLDER day: Evan
        storyDay: 200,  // PLACEHOLDER story time: Evan
        logTime: "[TIME: Evan]",
        recording: .standIn,
        width: .thin),
]
