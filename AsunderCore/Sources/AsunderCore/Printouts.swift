import Foundation

// THE PRINTER'S LOG: every print-out that has arrived, and which ones the
// listener has looked at. Pure logic, no screen: the desk screen draws it,
// and the tests check it.
//
// Nothing here decides what a print-out looks like or what it says. Evan
// writes every word; until then a print-out carries placeholder lines like
// "[TRANSMISSION TEXT: Evan]". What's still Open (memory bay, Nov 20):
// screen only or a real printer someday, whether it prints only during
// transmissions, what happens after printing, and what tapping a line does.
//
// THE PAPER FADES (Evan, Nov 23). Every time the app is closed, every slip
// on the roll fades a little. After DeskTuning.fadeCloses closes (33) a slip
// has faded off the paper and is gone, unless Bess prints a fresh copy first
// (the listener finding that transmission on the band again), which starts
// it over at full ink.
//
// Every function here returns a NEW log and leaves the old one alone. That
// makes it easy to save, compare and test.

/// One line of a print-out.
public struct PrintoutLine: Codable, Equatable {
    /// The words. Evan's, or a marked placeholder.
    public var text: String
    /// When the line prints, in seconds from the start of the transmission's
    /// audio (Nov 15: the printer prints in sync with the audio). Leave it out
    /// (nil) for a line that prints straight away.
    public var atSeconds: Double?

    public init(text: String, atSeconds: Double? = nil) {
        self.text = text
        self.atSeconds = atSeconds
    }
}

/// One slip of thermal paper.
public struct Printout: Codable, Equatable, Identifiable {
    /// Unique and stable, so the same print-out never lands twice.
    public var id: String
    /// Which transmission it belongs to (1 = Transmission 001).
    public var transmission: Int
    /// When it arrived, in seconds since 1970.
    public var arrivedAtSeconds: Double
    public var lines: [PrintoutLine]

    public init(id: String, transmission: Int, arrivedAtSeconds: Double, lines: [PrintoutLine]) {
        self.id = id
        self.transmission = transmission
        self.arrivedAtSeconds = arrivedAtSeconds
        self.lines = lines
    }

    /// Should the "new print-out" cue play for this one? Only from the
    /// transmission set in DeskTuning.cueFromTransmission onward (Evan, Nov 23:
    /// the cue only matters once Asunder is introduced, about 30 transmissions in),
    /// and only if the cue is switched on at all.
    public var shouldCue: Bool {
        DeskTuning.cueEnabled && transmission >= DeskTuning.cueFromTransmission
    }
}

/// Everything the printer has printed, oldest first, and what's been read.
public struct PrinterLog: Codable, Equatable {
    public var printouts: [Printout] = []
    /// Ids of the print-outs the listener has opened.
    public var readIds: [String] = []
    /// How many times the app has been closed since each print-out was last
    /// printed: id -> count. A slip that isn't listed hasn't faded at all.
    public var closesById: [String: Int] = [:]

    /// A printer that hasn't printed anything yet.
    public init() {}

    public init(printouts: [Printout], readIds: [String], closesById: [String: Int]) {
        self.printouts = printouts
        self.readIds = readIds
        self.closesById = closesById
    }

    /// Is a print-out with this id already in the log?
    public func has(_ id: String) -> Bool {
        printouts.contains { $0.id == id }
    }

    /// Add a print-out that just arrived.
    ///
    /// If one with the same id is already on the roll, this is a REPRINT: the
    /// slip goes back to full ink (its fade count is cleared) and `isNew` is false,
    /// so a reprint doesn't play the cue again. It stays marked read if it was.
    ///
    /// The log stays in arrival order; if it grows past DeskTuning.printerKeeps,
    /// the oldest slips fall off the end of the roll.
    public func adding(_ printout: Printout) -> (log: PrinterLog, isNew: Bool) {
        if has(printout.id) {
            var closes = closesById
            closes[printout.id] = nil
            return (PrinterLog(printouts: printouts, readIds: readIds, closesById: closes), false)
        }
        // A "stable" sort: slips that arrived at the same moment keep their order.
        let all = (printouts + [printout]).enumerated()
            .sorted { ($0.element.arrivedAtSeconds, $0.offset) < ($1.element.arrivedAtSeconds, $1.offset) }
            .map(\.element)
        let kept = Array(all.suffix(DeskTuning.printerKeeps))
        let keptIds = Set(kept.map(\.id))
        return (PrinterLog(printouts: kept,
                           readIds: readIds.filter { keptIds.contains($0) },
                           closesById: closesById.filter { keptIds.contains($0.key) }),
                true)
    }

    /// More of a slip that's already on the roll has printed: if `printout` has
    /// more lines than the slip with its id, the slip takes them. It never
    /// shrinks, and its place on the roll doesn't change.
    public func growing(_ printout: Printout) -> PrinterLog {
        guard let i = printouts.firstIndex(where: { $0.id == printout.id }),
              printout.lines.count > printouts[i].lines.count else { return self }
        var next = self
        next.printouts[i].lines = printout.lines
        return next
    }

    /// How many times the app has closed since this slip was last printed.
    public func closes(_ id: String) -> Int {
        closesById[id] ?? 0
    }

    /// The app was closed once: every slip fades one step, and any slip that has
    /// now seen DeskTuning.fadeCloses closes is gone from the roll.
    public func afterClose() -> PrinterLog {
        let kept = printouts.filter { closes($0.id) + 1 < DeskTuning.fadeCloses }
        let keptIds = Set(kept.map(\.id))
        var newCloses: [String: Int] = [:]
        for p in kept {
            newCloses[p.id] = closes(p.id) + 1
        }
        return PrinterLog(printouts: kept, readIds: readIds.filter { keptIds.contains($0) }, closesById: newCloses)
    }

    /// How dark a slip's ink is right now: 1 = freshly printed, sliding down
    /// evenly with each close toward DeskTuning.fadeFloor on its last close before
    /// it disappears. The floor is there so a faded slip can still be read.
    public func ink(_ id: String) -> Double {
        let lastStep = Double(max(1, DeskTuning.fadeCloses - 1))
        let faded = min(1, Double(closes(id)) / lastStep)
        return 1 - (1 - DeskTuning.fadeFloor) * faded
    }

    /// Mark one print-out as read.
    public func markingRead(_ id: String) -> PrinterLog {
        guard has(id), !readIds.contains(id) else { return self }
        return PrinterLog(printouts: printouts, readIds: readIds + [id], closesById: closesById)
    }

    /// Has the listener opened this one?
    public func isRead(_ id: String) -> Bool {
        readIds.contains(id)
    }

    /// How many print-outs haven't been opened yet.
    public var unreadCount: Int {
        printouts.filter { !readIds.contains($0.id) }.count
    }

    /// Newest first, the way a roll of paper reads from the top.
    public var newestFirst: [Printout] {
        printouts.reversed()
    }

    // MARK: Saving

    /// The version number written into saved logs, so old saves can be upgraded later.
    public static let saveVersion = 2

    /// What goes in the saved file: the log plus its version.
    private struct Saved: Codable {
        var version: Int
        var printouts: [Printout]
        var readIds: [String]
        var closesById: [String: Int]
    }

    /// The log as text (JSON), ready to save on the phone.
    public func toText() -> String {
        let saved = Saved(version: Self.saveVersion, printouts: printouts, readIds: readIds, closesById: closesById)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(saved) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    /// Read a saved log back. Anything broken or from an unknown version gives
    /// an empty log rather than crashing the app.
    public static func fromText(_ text: String?) -> PrinterLog {
        guard let text,
              let saved = try? JSONDecoder().decode(Saved.self, from: Data(text.utf8)),
              saved.version == saveVersion
        else { return PrinterLog() }
        return PrinterLog(printouts: saved.printouts, readIds: saved.readIds, closesById: saved.closesById)
    }
}
