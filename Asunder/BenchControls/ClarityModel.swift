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
///
/// Every transmission has its own ENTROPY (AsunderCore/BandEntropy.swift).
/// `state` is the gauge for the one the dial is nearest; the rest are kept
/// in `exact` and brought out when you tune to them.
///
/// ENTROPY is remembered while the app is closed (ClarityStorage, below),
/// because time away is one of the things that brings it back down. The app
/// can't see itself being closed, so it saves every few seconds and works
/// the time away out on the way back in.
@Observable
final class ClarityModel {
    /// What the gauge shows. The screen watches this, so it's only changed
    /// when a bar has moved enough to see (see `check`).
    private(set) var state: ClarityState
    /// The exact numbers for every transmission, moved on at every check. Kept apart from `state`
    /// because a slow bar moves less per check than the eye can see: if those
    /// tiny steps were thrown away instead of added up here, a slow bar would
    /// never move at all. (That was a bug: ENTROPY couldn't fall.)
    @ObservationIgnored private var exact: BandEntropy
    /// Where the joystick is, down to up: -1 to 1. The joystick writes it.
    @ObservationIgnored var stickUp: Double = 0
    /// Whether the page on screen has the scope on it (BENCH and COMB do).
    /// Bench.swift writes it. On the DESK page you aren't looking at the scope, so that
    /// counts as looking elsewhere and ENTROPY can fall.
    @ObservationIgnored var scopeOnScreen = true
    /// Whether you're at the bench with the scope put away in the drawer. There's
    /// nothing to see her on then, so FOCUS lets go and CLARITY can't be built.
    /// (On the DESK page FOCUS keeps hold, so a transmission can play on and print.)
    /// Bench.swift writes it.
    var scopeInDrawer = false

    @ObservationIgnored private let tuneIn: TuneInWatcher
    @ObservationIgnored private var last = Date()
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private let storage: ClarityStorage
    @ObservationIgnored private let clock = AsunderClock()
    @ObservationIgnored private var lastSave = Date()

    /// How often the gauge is saved while the app is open, in seconds.
    private static let saveEvery = 3.0

    /// Two bar readings this close together count as the same (no need to redraw).
    private static let smallestChange = 0.002

    init(tuneIn: TuneInWatcher, storage: ClarityStorage = ClarityStorage()) {
        self.tuneIn = tuneIn
        self.storage = storage
        // Pick up where it was left, less the relief for the time the app was closed.
        let now = Date()
        let opening = BandEntropy.fromText(storage.load(), now: now.timeIntervalSince1970,
                                           day: AsunderClock().dayIndex(at: now))
        state = opening.gauge
        exact = opening
        let timer = Timer(timeInterval: 1 / BenchTuning.clarityChecksPerSecond, repeats: true) { [weak self] _ in
            self?.check()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    deinit { timer?.invalidate() }

    /// Whether there's a signal to observe: the dial is locked on a transmission,
    /// and there's a scope to see it on.
    var locked: Bool { tuneIn.status.stage == .locked && !scopeInDrawer }
    /// Whether pressing FOCUS now would catch the signal.
    var canFocus: Bool { state.canFocus(locked: locked) }

    /// The FOCUS key was pressed. Gives back true if it's holding afterwards.
    @discardableResult
    func pressFocus() -> Bool {
        exact.gauge = exact.gauge.pressingFocus(locked: locked)
        state = exact.gauge
        return state.held
    }

    /// Something other than the gauge observed a transmission: the recorder
    /// caught it (Recorder/RecorderModel.swift). Raises its ENTROPY by `rise`,
    /// and disturbs the others.
    func disturb(_ transmissionId: String, by rise: Double) {
        check()  // first bring everything up to now, so time away is taken off before this goes on
        exact = exact.disturbed(transmissionId, by: rise)
        state = exact.gauge
        save()
    }

    private func check() {
        let now = Date()
        let dt = now.timeIntervalSince(last)
        last = now
        let day = clock.dayIndex(at: now)
        // A long gap since the last check means the app was in the background:
        // that's time away, not time on the bench.
        exact = dt > BenchTuning.entropyGapSeconds
            ? exact.returned(after: dt, day: day)
            : exact.stepped(by: dt, rawUp: stickUp, locked: locked,
                            notchesFromSignal: scopeOnScreen ? tuneIn.status.detentsAway : .infinity,
                            day: day, nearestId: tuneIn.status.nearestId)
        // The gauge on screen is the one for the transmission the dial is nearest.
        let after = exact.gauge

        // Show it only if it's moved enough to see since what's on screen now.
        let before = state
        let moved = abs(after.clarity - before.clarity) > Self.smallestChange
            || abs(after.entropy - before.entropy) > Self.smallestChange
            || after.quickReturns != before.quickReturns
            || after.day != before.day
            || after.held != before.held
            || after.ready != before.ready
            // Always land exactly on the ends, so a bar never sticks a hair short.
            || (after.clarity != before.clarity && (after.clarity == 0 || after.clarity == 1))
            || (after.entropy != before.entropy && (after.entropy == 0 || after.entropy == 1))
        if moved { state = after }

        if now.timeIntervalSince(lastSave) >= Self.saveEvery { save() }
    }

    /// Write the gauge down with the time, so the next opening knows how long
    /// the app was away. (Also called when the app leaves the screen.)
    func save() {
        lastSave = Date()
        storage.save(exact.toText(now: lastSave.timeIntervalSince1970))
    }
}

/// Where the gauge is kept between sessions: one small file in the app's own
/// documents folder (the same way the printer keeps its roll).
struct ClarityStorage {
    var file: URL = URL.documentsDirectory.appending(path: "entropy.json")

    func load() -> String? {
        try? String(contentsOf: file, encoding: .utf8)
    }

    func save(_ text: String) {
        // Nothing to do if it fails: the gauge just isn't saved this time.
        try? text.write(to: file, atomically: true, encoding: .utf8)
    }
}

/// THE TRIG/REC KEY. TRIG (Evan's bench flow, Dec 21): plays the transmission
/// FOCUS is holding. REC (Evan, Dec 22): the rest of the time, it arms the
/// recorder on the dial's frequency. What a press does is decided in AsunderCore/Trigger.swift.
///
/// There's no sound yet (nothing's recorded). Playing starts the tape: Bess
/// types the words out line by line (locking on only printed the frequency), and whatever is patched into a phone line
/// on the desk (scope, analyzer) shows the stand-in voices.
final class TriggerModel {
    private let tuneIn: TuneInWatcher
    private let clarity: ClarityModel
    private let player: TransmissionPlayer
    private let printer: PrinterModel
    private let recorder: RecorderModel
    /// Runs only while something plays.
    private var timer: Timer?

    init(tuneIn: TuneInWatcher, clarity: ClarityModel, player: TransmissionPlayer, printer: PrinterModel,
         recorder: RecorderModel) {
        self.tuneIn = tuneIn
        self.clarity = clarity
        self.player = player
        self.printer = printer
        self.recorder = recorder
    }

    deinit { timer?.invalidate() }

    /// What a press would do right now.
    var action: Trigger.Action {
        Trigger.action(held: clarity.state.held, found: tuneIn.status.nearestId, playing: player.slip?.id,
                       armed: recorder.isArmed)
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
        case .arm, .disarm:
            recorder.press()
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
