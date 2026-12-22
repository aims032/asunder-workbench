import XCTest
@testable import AsunderCore

/// Playing a recording back, and the detail hidden on it (TapeSound.swift, HiddenDetail.swift).
final class TapeTests: XCTestCase {
    private let detail = HiddenDetail(atSeconds: 1, groups: [2, 4, 1], slipText: "")

    func testTheBurstHasTheRightPipsAndIsTooQuickToCountLive() {
        XCTAssertEqual(detail.pipStarts.count, 7)
        XCTAssertEqual(detail.pipStarts[0], 1)
        // The gap between groups is longer than the gap inside one.
        let gaps = zip(detail.pipStarts.dropFirst(), detail.pipStarts).map { $0 - $1 }
        XCTAssertGreaterThan(gaps[1], gaps[0] * 1.5)
        XCTAssertGreaterThan(gaps[5], gaps[0] * 1.5)
        XCTAssertLessThan(detail.endSeconds - detail.atSeconds, 0.3)
    }

    func testFlagOnlyCountsOnTheDetailAndSlowedDown() {
        XCTAssertTrue(detail.isFound(at: 1.1, speed: 0.125))
        XCTAssertTrue(detail.isFound(at: 1.1, speed: 0.25))
        XCTAssertFalse(detail.isFound(at: 1.1, speed: 1))
        XCTAssertFalse(detail.isFound(at: 2, speed: 0.125))
        XCTAssertFalse(detail.isFound(at: 0.5, speed: 0.125))
    }

    func testEveryHiddenDetailFitsOnItsRecording() {
        XCTAssertTrue(transmissionSchedule.contains { $0.hidden != nil })
        for entry in transmissionSchedule {
            guard let hidden = entry.hidden else { continue }
            XCTAssertGreaterThanOrEqual(hidden.atSeconds, 0)
            XCTAssertLessThan(hidden.endSeconds, entry.recording.durationSeconds)
        }
    }

    func testTheRecordingHasTheVoicesAndTheDetail() throws {
        var entry = transmissionSchedule[0]
        let hidden = try XCTUnwrap(entry.hidden)
        let with = TapeSound.samples(of: entry)
        entry.hidden = nil
        let without = TapeSound.samples(of: entry)
        XCTAssertEqual(with.count, Int(entry.recording.durationSeconds * RecTuning.tapeRate))
        XCTAssertGreaterThan(with.map(abs).max()!, 0.1)
        XCTAssertLessThan(Double(with.map(abs).max()!) * RecTuning.playbackLevel, 1)  // never clips

        // The two differ only inside the burst.
        let rate = RecTuning.tapeRate
        let changed = with.indices.filter { with[$0] != without[$0] }
        XCTAssertGreaterThanOrEqual(Double(changed.first!) / rate, hidden.atSeconds)
        XCTAssertLessThanOrEqual(Double(changed.last!) / rate, hidden.endSeconds)
    }

    func testWaveKeepsThinPeaksAndIsFlatOffTheEnds() {
        var tape = [Float](repeating: 0, count: 1_000)
        tape[555] = 0.7
        let wave = TapeSound.wave(tape, rate: 1_000, from: 0, to: 1, columns: 10)
        XCTAssertEqual(wave[5].high, 0.7)
        XCTAssertEqual(wave[7].high, 0)
        let off = TapeSound.wave(tape, rate: 1_000, from: -1, to: 2, columns: 30)
        XCTAssertEqual(off.count, 30)
        XCTAssertEqual(off[0].high, 0)
        XCTAssertEqual(off[29].high, 0)
        XCTAssertEqual(TapeSound.wave([], rate: 1_000, from: 0, to: 1, columns: 4).count, 4)
    }

    func testReaderSlowsDownAndStopsAtTheEnd() {
        let tape: [Float] = [0, 1, 2, 3, 4]
        var reader = TapeReader()
        reader.speed = 0.5
        var out = [Float](repeating: -1, count: 12)
        tape.withUnsafeBufferPointer { t in
            out.withUnsafeMutableBufferPointer { o in
                reader.render(into: o.baseAddress!, count: 12, outputRate: 1_000,
                              tape: t.baseAddress!, length: 5, tapeRate: 1_000, level: 1)
            }
        }
        XCTAssertEqual(Array(out.prefix(8)), [0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5])
        XCTAssertEqual(Array(out.suffix(4)), [0, 0, 0, 0])
        XCTAssertEqual(reader.place, 5)
    }
}
