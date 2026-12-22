import Foundation
import Observation
import AsunderCore

/// THE MARK KEY (wireframe, Dec 20; markers on the band, Evan, Dec 21): puts a
/// marker down on the band where the dial is, and keeps it.
///
/// Press MARK anywhere and a marker goes down at that frequency: a small amber
/// tick on both scales under the readout, and a thin line on the analyzer.
/// Markers are saved, so they're still there the next time the app opens.
/// Press MARK again while the dial is on a marker and it's taken off.
///
/// Dropped while the dial is locked on a transmission, a marker does two more
/// things: Bess prints a short MARK slip, and the scope opens a closer view of
/// that signal whenever the dial is on it (AsunderCore/CloserView.swift).
///
/// The rules (what a press does, how many are kept) are in
/// AsunderCore/BandMarks.swift. PLACEHOLDERS, Evan's to decide: how many
/// markers you can keep (BenchTuning.markLimit) and what the slip says.
@Observable
final class MarkModel {
    /// Every marker on the band, oldest first. Saved after every press.
    private(set) var marks: BandMarks

    @ObservationIgnored private let tuneIn: TuneInWatcher
    @ObservationIgnored private let printer: PrinterModel
    @ObservationIgnored private let needle: () -> BandPosition
    @ObservationIgnored private let storage: MarkStorage

    /// `needle` tells the key where the dial points.
    init(tuneIn: TuneInWatcher, printer: PrinterModel, needle: @escaping () -> BandPosition,
         storage: MarkStorage = MarkStorage()) {
        self.tuneIn = tuneIn
        self.printer = printer
        self.needle = needle
        self.storage = storage
        marks = BandMarks.fromText(storage.load())
    }

    /// The marker the dial is sitting on right now, or nil.
    var here: BandMark? { marks.mark(under: needle()) }

    /// The marked transmission the scope should look closer at: the one whose
    /// marker is nearest the dial. (The scope itself decides whether the dial
    /// is close enough for the view to open.)
    var markedTransmissionId: String? {
        let dial = needle()
        return marks.marks
            .filter { $0.transmissionId != nil }
            .min { abs(dial.distance(to: $0.bandPosition)) < abs(dial.distance(to: $1.bandPosition)) }?
            .transmissionId
    }

    /// The key was pressed. Gives back true if a marker went down, false if
    /// one was taken off.
    @discardableResult
    func press() -> Bool {
        let dial = needle()
        // Locked on a transmission? Then the marker goes exactly on it, and
        // remembers which one it is.
        let status = tuneIn.status
        let entry = status.stage == .locked
            ? transmissionSchedule.first(where: { $0.id == status.nearestId }) : nil
        let position = entry.map { TuningIn.position(of: $0) } ?? dial

        let result = marks.pressing(dial: dial, position: position, transmissionId: entry?.id)
        marks = result.marks
        storage.save(marks.toText())
        if result.added, let entry {
            let now = Date()
            printer.receive(TuneInPrints.mark(entry, now: now.timeIntervalSince1970,
                                              timeText: TuneInWatcher.clockText(now)))
        }
        return result.added
    }
}

/// Where the markers are kept between sessions: one small file in the app's
/// own documents folder (the same way the printer keeps its roll).
struct MarkStorage {
    var file: URL = URL.documentsDirectory.appending(path: "band-marks.json")

    func load() -> String? {
        try? String(contentsOf: file, encoding: .utf8)
    }

    func save(_ text: String) {
        // Nothing to do if it fails: the markers just aren't saved this time.
        try? text.write(to: file, atomically: true, encoding: .utf8)
    }
}
