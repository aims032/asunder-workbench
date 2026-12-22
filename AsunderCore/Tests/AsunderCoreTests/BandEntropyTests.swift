import XCTest
@testable import AsunderCore

/// ENTROPY with more than one transmission on the band (BandEntropy.swift).
final class BandEntropyTests: XCTestCase {
    /// Three made-up transmissions: "near" is two story days from "here",
    /// "far" is about four years away. Their places on the dial don't matter.
    private let schedule = [
        entry("here", storyDay: 0),
        entry("far", storyDay: 1500),
        entry("near", storyDay: 2),
    ]

    private static func entry(_ id: String, storyDay: Double) -> ScheduledTransmission {
        ScheduledTransmission(id: id, number: 1, frequencyHz: 100_000_000, onBandFromDay: 0,
                              storyDay: storyDay, logTime: "", recording: .standIn)
    }

    /// Run for `seconds` in small steps, tuned nearest to `id`.
    private func run(_ start: BandEntropy = BandEntropy(), _ seconds: Double, at id: String?,
                     up: Double = 0, locked: Bool = false, notchesAway: Double = 0,
                     day: Int? = nil) -> BandEntropy {
        var next = start
        var t = 0.0
        while t < seconds - 1e-9 {
            next = next.stepped(by: 0.05, rawUp: up, locked: locked, notchesFromSignal: notchesAway,
                                day: day, nearestId: id, schedule: schedule)
            t += 0.05
        }
        return next
    }

    /// Observing "here" for a while: stick held up, locked on.
    private func observedHere(_ seconds: Double = 30) -> BandEntropy {
        run(BandEntropy(), seconds, at: "here", up: 1, locked: true)
    }

    func testEachTransmissionHasItsOwnEntropyAndTheGaugeShowsTheNearest() {
        let state = BandEntropy(gauge: ClarityState(entropy: 0.6), nearestId: "here", others: ["far": 0.2])
        XCTAssertEqual(state.entropy(of: "here"), 0.6)
        XCTAssertEqual(state.entropy(of: "far"), 0.2)
        XCTAssertEqual(state.entropy(of: "near"), 0)
        // Tune over to another: the gauge now shows that one, and nothing is lost.
        let moved = run(state, 0.05, at: "far")
        XCTAssertEqual(moved.gauge.entropy, 0.2, accuracy: 0.01)
        XCTAssertEqual(moved.entropy(of: "here"), 0.6, accuracy: 0.01)
    }

    func testClarityDoesNotCarryOverToAnotherTransmission() {
        let state = BandEntropy(gauge: ClarityState(clarity: 0.9, held: true), nearestId: "here")
        let moved = state.stepped(by: 0.05, rawUp: 0, locked: false, notchesFromSignal: 0,
                                  day: nil, nearestId: "far", schedule: schedule)
        XCTAssertEqual(moved.gauge.clarity, 0)
        XCTAssertFalse(moved.gauge.held)
    }

    func testObservingOneDisturbsTheOthersMoreTheCloserTheyAreInTheStory() {
        let after = observedHere()
        let here = after.entropy(of: "here")
        XCTAssertGreaterThan(here, 0.1)
        // Two story days away: close to the full share of what "here" climbed.
        XCTAssertEqual(after.entropy(of: "near"), here * BandEntropy.spillShare(storyDaysApart: 2), accuracy: 1e-6)
        XCTAssertGreaterThan(after.entropy(of: "near"), here * 0.4)
        // Years away: barely touched.
        XCTAssertLessThan(after.entropy(of: "far"), 0.001)
    }

    func testTheShareHalvesWithStoryDistanceEitherWay() {
        let t = BenchTuning.self
        XCTAssertEqual(BandEntropy.spillShare(storyDaysApart: 0), t.entropySpillMost)
        XCTAssertEqual(BandEntropy.spillShare(storyDaysApart: t.entropySpillHalfStoryDays), t.entropySpillMost / 2, accuracy: 1e-9)
        XCTAssertEqual(BandEntropy.spillShare(storyDaysApart: -t.entropySpillHalfStoryDays), t.entropySpillMost / 2, accuracy: 1e-9)
    }

    func testSpillingOverCanNeverPeakAnother() {
        // "near" starts just under the ceiling; "here" is observed all the way to its peak.
        let ceiling = BenchTuning.entropySpillCeiling
        let start = BandEntropy(nearestId: "here", others: ["near": ceiling - 0.05])
        var state = start
        for _ in 0..<10 {  // keep pushing well past what it takes
            state = run(state, BenchTuning.entropyRiseSeconds, at: "here", up: 1, locked: true)
            state.gauge.entropy = 0  // observe it all over again
        }
        XCTAssertEqual(state.entropy(of: "near"), ceiling, accuracy: 1e-9)
        // One that's already above the ceiling (from being observed itself) isn't pulled down to it.
        let high = BandEntropy(nearestId: "here", others: ["near": 0.95])
        XCTAssertEqual(run(high, 10, at: "here", up: 1, locked: true).entropy(of: "near"), 0.95, accuracy: 1e-9)
    }

    func testNotObservingLowersTheOnesYouAreNotBeside() {
        let start = BandEntropy(gauge: ClarityState(entropy: 0.5), nearestId: "here", others: ["near": 0.5, "far": 0.5])
        let fall = 10 / BenchTuning.entropyLookAwaySeconds
        // Lingering beside "here" with no clarity: it stays up, the others ease.
        let beside = run(start, 10, at: "here", notchesAway: 0)
        XCTAssertEqual(beside.entropy(of: "here"), 0.5, accuracy: 1e-6)
        XCTAssertEqual(beside.entropy(of: "near"), 0.5 - fall, accuracy: 1e-6)
        XCTAssertEqual(beside.entropy(of: "far"), 0.5 - fall, accuracy: 1e-6)
        // Well away from all of them (or on the DESK page): they all ease.
        let away = run(start, 10, at: "here", notchesAway: .infinity)
        XCTAssertEqual(away.entropy(of: "here"), 0.5 - fall, accuracy: 1e-6)
        XCTAssertEqual(away.entropy(of: "near"), 0.5 - fall, accuracy: 1e-6)
        // While you are observing one, the others don't fall: they climb.
        XCTAssertGreaterThan(run(start, 10, at: "here", up: 1, locked: true).entropy(of: "near"), 0.5)
    }

    func testTimeAwayRelievesEveryTransmissionTheSame() {
        var start = BandEntropy(gauge: ClarityState(entropy: 0.9), nearestId: "here", others: ["near": 0.6])
        start.gauge.day = 4
        let back = start.returned(after: BenchTuning.entropyClearSeconds / 2, day: 4)
        XCTAssertEqual(back.entropy(of: "here"), 0.4, accuracy: 1e-9)
        XCTAssertEqual(back.entropy(of: "near"), 0.1, accuracy: 1e-9)
    }

    func testAQuickReturnCountsIfAnyTransmissionHadSomethingToShed() {
        let onlyAnother = BandEntropy(nearestId: "here", others: ["near": 0.6])
        XCTAssertEqual(onlyAnother.returned(after: 10).gauge.quickReturns, 1)
        XCTAssertEqual(BandEntropy(nearestId: "here").returned(after: 10).gauge.quickReturns, 0)
    }

    func testANewDayClearsEveryTransmission() {
        var start = BandEntropy(gauge: ClarityState(entropy: 0.9), nearestId: "here", others: ["near": 0.6])
        start.gauge.day = 4
        let open = run(start, 0.05, at: "here", day: 5)
        XCTAssertEqual(open.entropy(of: "here"), 0)
        XCTAssertEqual(open.entropy(of: "near"), 0)
        let closed = start.returned(after: 1, day: 5)
        XCTAssertEqual(closed.entropy(of: "here"), 0)
        XCTAssertEqual(closed.entropy(of: "near"), 0)
        // Same day: nothing is cleared.
        XCTAssertEqual(run(start, 0.05, at: "here", day: 4).entropy(of: "near"), 0.6, accuracy: 0.01)
    }

    func testEverythingIsRememberedAcrossAClose() {
        var state = BandEntropy(gauge: ClarityState(clarity: 0.7, entropy: 0.6), nearestId: "here", others: ["near": 0.3])
        state.gauge.day = 4
        state.gauge.quickReturns = 1
        let text = state.toText(now: 1_000)
        // Reopened a little later, same day.
        let back = BandEntropy.fromText(text, now: 1_000 + 360, day: 4)
        let expected = state.returned(after: 360, day: 4)
        XCTAssertEqual(back.entropy(of: "here"), expected.entropy(of: "here"), accuracy: 1e-9)
        XCTAssertEqual(back.entropy(of: "near"), expected.entropy(of: "near"), accuracy: 1e-9)
        XCTAssertEqual(back.gauge.quickReturns, expected.gauge.quickReturns, accuracy: 1e-9)
        XCTAssertLessThan(back.entropy(of: "here"), 0.6)
        XCTAssertEqual(back.gauge.clarity, 0)
        // Nothing saved, or damaged: a fresh start.
        XCTAssertEqual(BandEntropy.fromText(nil, now: 5, day: 4), BandEntropy.fromText("not json", now: 5, day: 4))
        XCTAssertEqual(BandEntropy.fromText(nil, now: 5, day: 4).entropy(of: "here"), 0)
    }

    func testTimeThatMakesNoSenseChangesNothing() {
        let state = BandEntropy(gauge: ClarityState(clarity: 0.4, entropy: 0.4), nearestId: "here", others: ["near": 0.3])
        for dt in [0, -1, Double.nan] {
            XCTAssertEqual(state.stepped(by: dt, rawUp: 1, locked: true, notchesFromSignal: 0,
                                         day: nil, nearestId: "far", schedule: schedule), state)
        }
    }

    func testTheRealScheduleHasAStoryDayForEveryTransmission() {
        for entry in transmissionSchedule {
            XCTAssertTrue(entry.storyDay.isFinite, entry.id)
        }
    }
}
