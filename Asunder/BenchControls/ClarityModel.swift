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

    /// Whether the dial is locked on a transmission.
    var locked: Bool { tuneIn.status.stage == .locked }
    /// Whether pressing FOCUS now would catch the signal.
    var canFocus: Bool { state.canFocus(locked: locked) }

    /// The FOCUS key was pressed. Gives back true if it's holding afterwards.
    @discardableResult
    func pressFocus() -> Bool {
        state = state.pressingFocus(locked: locked)
        return state.held
    }

    private func check() {
        let now = Date()
        let dt = now.timeIntervalSince(last)
        last = now
        let before = state
        let after = before.stepped(by: dt, rawUp: stickUp, locked: locked)
        let moved = abs(after.clarity - before.clarity) > Self.smallestChange
            || abs(after.reserve - before.reserve) > Self.smallestChange
            || after.held != before.held
            || after.ready != before.ready
            // Always land exactly on the ends, so a bar never sticks a hair short.
            || (after.clarity != before.clarity && (after.clarity == 0 || after.clarity == 1))
            || (after.reserve != before.reserve && (after.reserve == 0 || after.reserve == 1))
        if moved { state = after }
    }
}

/// THE TRIG KEY (Evan's bench flow, Dec 21): plays the transmission FOCUS is
/// holding. What a press does is decided in AsunderCore/Trigger.swift.
///
/// There's no sound yet (nothing's recorded). Playing starts the tape: Bess
/// types the words out line by line (locking on only printed the frequency), and whatever is patched into a phone line
/// on the desk (scope, analyzer) shows the stand-in voices.
final class TriggerModel {
    private let tuneIn: TuneInWatcher
    private let clarity: ClarityModel
    private let player: TransmissionPlayer
    private let printer: PrinterModel
    /// Runs only while something plays.
    private var timer: Timer?

    init(tuneIn: TuneInWatcher, clarity: ClarityModel, player: TransmissionPlayer, printer: PrinterModel) {
        self.tuneIn = tuneIn
        self.clarity = clarity
        self.player = player
        self.printer = printer
    }

    deinit { timer?.invalidate() }

    /// What a press would do right now.
    var action: Trigger.Action {
        Trigger.action(held: clarity.state.held, found: tuneIn.status.nearestId, playing: player.slip?.id)
    }

    /// The key was pressed. Gives back what it did.
    @discardableResult
    func press() -> Trigger.Action {
        let action = self.action
        switch action {
        case .play:
            if let entry = transmissionSchedule.first(where: { $0.id == tuneIn.status.nearestId }) {
                keepWhatPrinted()  // of the one it's taking over from, if any
                let now = Date().timeIntervalSince1970
                player.play(entry.recording, slip: TuneInPrints.transmission(entry, now: now), now: now)
                startKeeping()
            }
        case .stop:
            keepWhatPrinted()
            player.stop()
            timer?.invalidate()
        case .nothing: break
        }
        return action
    }

    /// Put every line played so far on the roll, so it's still there after the
    /// tape stops or the app closes. Lines not reached yet are left off.
    private func keepWhatPrinted() {
        player.advance(now: Date().timeIntervalSince1970)
        guard let slip = player.slip, let tape = player.tape else { return }
        printer.grow(LivePrint.heard(slip, through: tape.printedThroughSeconds))
    }

    /// Do that several times a second while it plays (the desk may not be on screen).
    private func startKeeping() {
        timer?.invalidate()
        let timer = Timer(timeInterval: 1 / DeskTuning.printChecksPerSecond, repeats: true) { [weak self] _ in
            self?.keepWhatPrinted()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}

/// THE MARK KEY (wireframe, Dec 20): pins a transmission once you've found it.
///
/// Press MARK while the dial is locked on a transmission and four things
/// happen: the key's lamp lights, a thin line on the analyzer stays on that
/// spot even when you tune away, the scope opens a closer view of the signal
/// (AsunderCore/CloserView.swift), and Bess prints a short MARK slip.
/// Press it again, or anywhere else on the band, and the pin is taken off.
/// Pressing it while locked on a different transmission moves the pin there.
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

    /// Whether the dial is on something MARK could pin.
    var canPin: Bool { tuneIn.status.stage == .locked }

    /// The key was pressed. Gives back true if something is pinned afterwards.
    @discardableResult
    func press() -> Bool {
        let status = tuneIn.status
        guard status.stage == .locked,
              let entry = transmissionSchedule.first(where: { $0.id == status.nearestId }),
              entry.id != pin?.id else {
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
