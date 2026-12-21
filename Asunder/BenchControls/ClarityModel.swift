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
    private var locked: Bool { tuneIn.status.stage == .locked }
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
/// types the slip out line by line, and whatever is patched into a phone line
/// on the desk (scope, analyzer) shows the stand-in voices.
final class TriggerModel {
    private let tuneIn: TuneInWatcher
    private let clarity: ClarityModel
    private let player: TransmissionPlayer

    init(tuneIn: TuneInWatcher, clarity: ClarityModel, player: TransmissionPlayer) {
        self.tuneIn = tuneIn
        self.clarity = clarity
        self.player = player
    }

    /// What a press would do right now.
    var action: Trigger.Action {
        Trigger.action(held: clarity.state.held, found: tuneIn.status.nearestId, playing: player.playingId)
    }

    /// The key was pressed. Gives back what it did.
    @discardableResult
    func press() -> Trigger.Action {
        let action = self.action
        switch action {
        case .play:
            if let entry = transmissionSchedule.first(where: { $0.id == tuneIn.status.nearestId }) {
                player.play(entry.recording, slipId: entry.id, now: Date().timeIntervalSince1970)
            }
        case .stop: player.stop()
        case .nothing: break
        }
        return action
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
