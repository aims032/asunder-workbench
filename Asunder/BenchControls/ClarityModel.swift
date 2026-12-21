import Foundation
import Observation
import AsunderCore

/// THE LIVE CLARITY GAUGE: works the two bars out a few times a second
/// (BenchTuning.clarityChecksPerSecond).
///
/// Each time, it reads how far up the joystick is held and whether the dial is
/// locked on a transmission, and moves the bars on (the rules are in
/// AsunderCore/Clarity.swift). The gauge on the scope and the scope's own
/// sharpness both watch `state`.
@Observable
final class ClarityModel {
    private(set) var state = ClarityState()
    /// Where the joystick is, down to up: -1 to 1. The joystick writes it.
    @ObservationIgnored var stickUp: Double = 0

    @ObservationIgnored private let tuneIn: TuneInWatcher
    @ObservationIgnored private var last = Date()
    @ObservationIgnored private var timer: Timer?

    /// Two bar readings this close together count as the same (no need to redraw).
    private static let smallestChange = 0.002

    init(tuneIn: TuneInWatcher) {
        self.tuneIn = tuneIn
        let timer = Timer(timeInterval: 1 / BenchTuning.clarityChecksPerSecond, repeats: true) { [weak self] _ in
            self?.check()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    deinit { timer?.invalidate() }

    private func check() {
        let now = Date()
        let dt = now.timeIntervalSince(last)
        last = now
        let before = state
        let after = before.stepped(by: dt, rawUp: stickUp, locked: tuneIn.status.stage == .locked)
        let moved = abs(after.clarity - before.clarity) > Self.smallestChange
            || abs(after.reserve - before.reserve) > Self.smallestChange
            // Always land exactly on the ends, so a bar never sticks a hair short.
            || (after.clarity != before.clarity && (after.clarity == 0 || after.clarity == 1))
            || (after.reserve != before.reserve && (after.reserve == 0 || after.reserve == 1))
        if moved { state = after }
    }
}

/// THE MARK KEY (wireframe, Dec 20): pins a transmission once you've found it.
///
/// Press MARK while the dial is locked on a transmission and three things
/// happen: the key's lamp lights, a thin line on the analyzer stays on that
/// spot even when you tune away, and Bess prints a short MARK slip.
/// Press it anywhere else and the pin (if there is one) is taken off.
///
/// PLACEHOLDERS, Evan's to decide: what the slip says, whether you can hold
/// more than one pin, and whether a pin is remembered between sessions (for
/// now: one pin, forgotten when the app closes).
@Observable
final class MarkModel {
    struct Pin: Equatable {
        /// The schedule id of the pinned transmission.
        var id: String
        /// Where on the band it sits.
        var position: BandPosition
    }

    /// What is pinned right now, or nil.
    private(set) var pin: Pin?

    @ObservationIgnored private let tuneIn: TuneInWatcher
    @ObservationIgnored private let printer: PrinterModel

    init(tuneIn: TuneInWatcher, printer: PrinterModel) {
        self.tuneIn = tuneIn
        self.printer = printer
    }

    /// The key was pressed. Gives back true if something is pinned afterwards.
    @discardableResult
    func press() -> Bool {
        let status = tuneIn.status
        guard status.stage == .locked,
              let entry = transmissionSchedule.first(where: { $0.id == status.nearestId }) else {
            pin = nil
            return false
        }
        let now = Date()
        pin = Pin(id: entry.id, position: TuningIn.position(of: entry))
        printer.receive(TuneInPrints.mark(entry, now: now.timeIntervalSince1970,
                                          timeText: TuneInWatcher.clockText(now)))
        return true
    }
}
