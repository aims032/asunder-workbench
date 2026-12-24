import XCTest
@testable import AsunderCore

/// The REC key: arming, passes, catching one, and ENTROPY (Recorder.swift).
final class RecorderTests: XCTestCase {
    private let clock = AsunderClock()
    private var first: ScheduledTransmission { transmissionSchedule[0] }
    private var onFirst: BandPosition { TuningIn.position(of: first) }
    /// Noon on day 50.
    private var now: Double { clock.startOfDay(50) + 43_200 }

    func testStartOfDayMatchesTheClock() {
        for day in [-1, 0, 50] {
            let start = Date(timeIntervalSince1970: clock.startOfDay(day))
            XCTAssertEqual(clock.dayIndex(at: start), day)
            XCTAssertEqual(clock.dayIndex(at: start.addingTimeInterval(-1)), day - 1)
        }
    }

    func testPassesComeRoundEvenlyAndAreTheSameForEveryone() {
        let pass = RecPasses.next(of: first, from: now, clock: clock)
        XCTAssertGreaterThanOrEqual(pass.startsAt, now)
        XCTAssertLessThan(pass.startsAt, now + RecTuning.secondsBetweenPasses)
        // Someone who armed a little earlier or later waits for the same one.
        XCTAssertEqual(RecPasses.next(of: first, from: pass.startsAt - 1, clock: clock), pass)
        let after = RecPasses.next(of: first, from: pass.startsAt + 1, clock: clock)
        XCTAssertEqual(after.startsAt - pass.startsAt, RecTuning.secondsBetweenPasses, accuracy: 1e-3)
    }

    func testAPassIsOverBeforeTheNextOneStarts() {
        for entry in transmissionSchedule {
            XCTAssertLessThan(entry.recording.durationSeconds, RecTuning.secondsBetweenPasses)
        }
    }

    func testAThinSignalIsOnlyCaughtWhenTheDialCouldLandOnIt() throws {
        let thin = try XCTUnwrap(transmissionSchedule.first { $0.width == .thin })
        let onIt = TuningIn.position(of: thin)
        // From the bench, right on top of it by luck: nothing comes.
        XCTAssertNil(Recorder().pressing(dial: onIt, now: now, outOfReach: [thin.id]).awaited(clock: clock))
        // From COMB, dead on.
        let fromComb = Recorder().pressing(dial: onIt, now: now)
        XCTAssertEqual(fromComb.awaited(clock: clock)?.transmissionId, thin.id)
        // From COMB, half a notch off: that would do for a wide one, but not for this.
        let near = Recorder().pressing(dial: onIt.moved(by: 0.5 * Tuning.detentSpacing), now: now)
        XCTAssertNil(near.awaited(clock: clock))
    }

    func testPressingArmsThenSwitchesOff() {
        let armed = Recorder().pressing(dial: onFirst, now: now)
        XCTAssertEqual(armed.armed?.position, onFirst.value)
        XCTAssertNil(armed.pressing(dial: onFirst, now: now + 1).armed)
    }

    func testItCatchesThePassOnceAndSwitchesOff() throws {
        let armed = Recorder().pressing(dial: onFirst, now: now)
        let pass = try XCTUnwrap(armed.awaited(clock: clock))
        XCTAssertFalse(armed.isRecording(now: pass.startsAt - 1, clock: clock))
        XCTAssertTrue(armed.isRecording(now: pass.startsAt + 1, clock: clock))
        XCTAssertNil(armed.caughtUp(now: pass.endsAt - 0.1, clock: clock).caught)

        let result = armed.caughtUp(now: pass.endsAt, clock: clock)
        XCTAssertEqual(result.caught, pass)
        XCTAssertNil(result.recorder.armed)
        XCTAssertEqual(result.recorder.recordings.map(\.transmissionId), [first.id])
        XCTAssertEqual(result.recorder.unplayedCount, 1)
        XCTAssertNil(result.recorder.caughtUp(now: pass.endsAt + 9_999, clock: clock).caught)
    }

    func testAPassMissedWhileClosedIsTheSameRecording() throws {
        let armed = Recorder().pressing(dial: onFirst, now: now)
        let pass = try XCTUnwrap(armed.awaited(clock: clock))
        // Saved, closed for two days, opened again.
        let later = Recorder.fromText(armed.toText()).caughtUp(now: now + 172_800, clock: clock)
        XCTAssertEqual(later.recorder, armed.caughtUp(now: pass.endsAt, clock: clock).recorder)
    }

    func testAnEmptyFrequencyNeverCatchesAnything() {
        let armed = Recorder().pressing(dial: onFirst.moved(by: 5 * Tuning.detentSpacing), now: now)
        XCTAssertNil(armed.awaited(clock: clock))
        let later = armed.caughtUp(now: now + 1e6, clock: clock)
        XCTAssertNil(later.caught)
        XCTAssertNotNil(later.recorder.armed)
    }

    func testPlayedAndFoundAreKept() throws {
        let armed = Recorder().pressing(dial: onFirst, now: now)
        let caught = armed.caughtUp(now: now + 1_000, clock: clock).recorder
        let id = try XCTUnwrap(caught.recordings.first?.id)
        let saved = Recorder.fromText(caught.markingPlayed(id).markingDetailFound(id).toText())
        XCTAssertEqual(saved.unplayedCount, 0)
        XCTAssertTrue(saved.recordings[0].detailFound)
        XCTAssertEqual(Recorder.fromText("nonsense"), Recorder())
    }

    // MARK: ENTROPY

    func testRecordingRaisesEntropyAndDisturbsTheOthers() {
        for nearest in [first.id, transmissionSchedule[1].id] {  // tuned to it, or somewhere else
            let after = BandEntropy(nearestId: nearest).disturbed(first.id, by: 0.1)
            XCTAssertEqual(after.entropy(of: first.id), 0.1, accuracy: 1e-9)
            // 003 is two story days away, 002 is years away.
            XCTAssertGreaterThan(after.entropy(of: "transmission-003"), 0.04)
            XCTAssertLessThan(after.entropy(of: "transmission-002"), 0.001)
        }
        XCTAssertEqual(BandEntropy(others: [first.id: 0.95]).disturbed(first.id, by: 0.1).entropy(of: first.id), 1)
    }

    func testEntropyFromARecordingEasesWithTimeAndClearsWithTheDay() {
        let pass = RecPass(transmissionId: first.id, startsAt: now - 16, endsAt: now)
        let full = RecTuning.entropyPerRecording
        XCTAssertEqual(Recorder.entropyRise(for: pass, now: now, clock: clock), full)
        let soon = Recorder.entropyRise(for: pass, now: now + 60, clock: clock)
        XCTAssertLessThan(soon, full)
        XCTAssertGreaterThan(soon, 0)
        XCTAssertEqual(Recorder.entropyRise(for: pass, now: now + 3_600, clock: clock), 0)
        let late = RecPass(transmissionId: first.id, startsAt: 0, endsAt: clock.startOfDay(51) - 1)
        XCTAssertEqual(Recorder.entropyRise(for: late, now: clock.startOfDay(51) + 1, clock: clock), 0)
    }
}
