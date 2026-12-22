import Foundation
import Observation
import AsunderCore

/// THE LIVE PRINTER: the log, saved as it changes, plus the cue hook.
///
/// Print-outs come in through `receive`. Where they come FROM is not decided
/// yet (with a transmission, unlocked by date, sent by a server later), so
/// anything can call it: for now the tune-in watcher and the desk's test buttons.
@Observable
final class PrinterModel {
    /// Every slip on the roll. Saved to the phone every time it changes.
    private(set) var log: PrinterLog {
        didSet { storage.save(log.toText()) }
    }

    @ObservationIgnored private let storage: PrinterStorage
    @ObservationIgnored private var cueListeners: [(Printout) -> Void] = []

    init(storage: PrinterStorage = PrinterStorage()) {
        self.storage = storage
        // An app can't reliably notice the moment it is closed, so the close is
        // counted on the way back in: if there's a saved roll, the app was closed
        // once since it was saved, and every slip fades one step (or is gone).
        let saved = storage.load()
        let starting = saved == nil ? PrinterLog.fromText(nil) : PrinterLog.fromText(saved).afterClose()
        log = starting
        storage.save(starting.toText())
    }

    /// A print-out arrived. Adds it, saves, and fires the cue if it's due one.
    /// Sending one that's already on the roll is a reprint: it goes back to full ink.
    func receive(_ printout: Printout) {
        let result = log.adding(printout)
        log = result.log
        if result.isNew && printout.shouldCue {
            cueListeners.forEach { $0(printout) }
        }
    }

    /// More of a slip has printed (the TRIG key is playing it). Saves only if
    /// there's something new.
    func grow(_ printout: Printout) {
        let next = log.growing(printout)
        if next != log { log = next }
    }

    func markRead(_ id: String) {
        log = log.markingRead(id)
    }

    /// The hook for the "new print-out" cue. The page switch listens here to
    /// glow; a sound can listen here too once Evan picks one.
    func onCue(_ listener: @escaping (Printout) -> Void) {
        cueListeners.append(listener)
    }
}

/// The roll is one small text file in the app's own documents folder.
/// If the file can't be read or written, the printer carries on without
/// saving rather than crashing the app.
struct PrinterStorage {
    var file: URL = URL.documentsDirectory.appending(path: "printer-roll.json")

    func load() -> String? {
        try? String(contentsOf: file, encoding: .utf8)
    }

    func save(_ text: String) {
        // Nothing to do if it fails: the roll just isn't saved this time.
        try? text.write(to: file, atomically: true, encoding: .utf8)
    }
}
