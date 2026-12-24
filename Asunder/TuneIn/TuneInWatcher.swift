import Foundation
import Observation
import AsunderCore

/// THE TUNE-IN WATCHER: keeps an eye on the dial and tells Bess when to print.
///
/// A few times a second (TuneInTuning.checksPerSecond) it looks at where the
/// dial is and does two jobs:
///
///   1. NOTICES. Any transmission that's on the band but that Bess has never
///      printed anything for gets a bare notice slip: SIGNAL, a rough range,
///      the time. (If both slips fade away unfound, the notice comes back.)
///   2. LOCKING ON. If the dial sits locked on a transmission for
///      TuneInTuning.lockHoldSeconds, Bess prints its frequency (the words
///      wait for the TRIG key). Already on the roll? Then
///      it's a reprint and the slip goes back to full ink. It prints once per
///      visit: tune away and come back to print it again.
///
/// It also keeps `status`, which the analyzer's LOCK lamp reads. The dial's own
/// lock pulse is separate (DialModel.swift) so it lands on the exact frame.
@Observable
final class TuneInWatcher {
    struct Status: Equatable {
        /// The nearest transmission on the band (its schedule id), or nil if none is on.
        var nearestId: String?
        /// How far off it is (in notches; smaller steps for a thin one), and which
        /// step of tuning in that is.
        var detentsAway: Double = .infinity
        var stage: SignalStage = .faint
        /// How far through the hold before it prints, 0 to 1 (1 = printed this visit).
        var hold: Double = 0
    }

    private(set) var status = Status()

    @ObservationIgnored private let dial: DialModel
    @ObservationIgnored private let printer: PrinterModel
    @ObservationIgnored private let clock = AsunderClock()
    @ObservationIgnored private var lockedSince: Double?
    @ObservationIgnored private var lockedOn: String?
    @ObservationIgnored private var printedThisVisit = false
    @ObservationIgnored private var timer: Timer?

    init(dial: DialModel, printer: PrinterModel) {
        self.dial = dial
        self.printer = printer
        check()
        let timer = Timer(timeInterval: 1 / TuneInTuning.checksPerSecond, repeats: true) { [weak self] _ in
            self?.check()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    deinit { timer?.invalidate() }

    /// The time printed on a notice slip, on the listener's own clock: "02:10".
    static func clockText(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        let two = { (n: Int) in n < 10 ? "0\(n)" : "\(n)" }
        return "\(two(parts.hour ?? 0)):\(two(parts.minute ?? 0))"
    }

    private func check() {
        let date = Date()
        let now = date.timeIntervalSince1970

        // 1. Notices for anything new on the band.
        for entry in transmissionSchedule where TuningIn.isOnBand(entry, now: now, clock: clock) {
            let log = printer.log
            if !log.has(entry.id) && !log.has(TuneInPrints.noticeId(entry)) {
                printer.receive(TuneInPrints.notice(entry, now: now, timeText: Self.clockText(date)))
            }
        }

        // 2. Locking on.
        let dialAt = dial.needle
        // Only the ones the dial can land on: thin ones need the COMB page.
        guard let i = TuningIn.nearest(dial: dialAt, now: now, clock: clock, counting: dial.canLandOn) else {
            lockedSince = nil
            printedThisVisit = false
            if status != Status() { status = Status() }
            return
        }
        let entry = transmissionSchedule[i]
        let away = TuningIn.ownDetentsAway(entry, dial: dialAt)
        let stage = TuningIn.stage(detentsAway: away)

        if stage != .locked || lockedOn != entry.id {
            // Off it (or onto a different one): the hold starts over.
            lockedSince = stage == .locked ? now : nil
            lockedOn = stage == .locked ? entry.id : nil
            printedThisVisit = false
        }
        var hold = 0.0
        if let lockedSince {
            hold = printedThisVisit ? 1 : min(1, (now - lockedSince) / TuneInTuning.lockHoldSeconds)
            if hold >= 1 && !printedThisVisit {
                printedThisVisit = true
                printer.receive(TuneInPrints.found(entry, now: now))
            }
        }

        let before = status
        if before.nearestId != entry.id || before.stage != stage || before.hold != hold
            || abs(before.detentsAway - away) > 0.05 {
            status = Status(nearestId: entry.id, detentsAway: away, stage: stage, hold: hold)
        }
    }
}
