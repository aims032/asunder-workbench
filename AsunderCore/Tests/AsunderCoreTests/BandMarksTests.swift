import XCTest
@testable import AsunderCore

/// The MARK key's saved markers (BandMarks.swift).
final class BandMarksTests: XCTestCase {
    let notch = Tuning.detentSpacing

    /// Press MARK with the dial at `at`, on a bare frequency.
    private func press(_ marks: BandMarks, at: Double) -> (marks: BandMarks, added: Bool) {
        marks.pressing(dial: BandPosition(at), position: BandPosition(at), transmissionId: nil)
    }

    func testPressingPutsAMarkerDownWhereTheDialIs() {
        let result = press(BandMarks(), at: 0.3)
        XCTAssertTrue(result.added)
        XCTAssertEqual(result.marks.marks, [BandMark(position: 0.3)])
    }

    func testPressingOnAMarkerTakesItOff() {
        let one = press(BandMarks(), at: 0.3).marks
        // A hair off it still counts as on it.
        let result = press(one, at: 0.3 + notch * BenchTuning.markReachNotches * 0.5)
        XCTAssertFalse(result.added)
        XCTAssertEqual(result.marks.marks, [])
    }

    func testMarkersFurtherApartThanTheReachAreKeptSeparately() {
        var marks = press(BandMarks(), at: 0.3).marks
        marks = press(marks, at: 0.3 + notch * (BenchTuning.markReachNotches + 1)).marks
        XCTAssertEqual(marks.marks.count, 2)
    }

    func testTheNearestMarkerIsTheOneYouAreOn() {
        var marks = press(BandMarks(), at: 0.3).marks
        marks = press(marks, at: 0.3 + notch * 3).marks
        XCTAssertEqual(marks.mark(under: BandPosition(0.3 + notch * 2.6))?.position, 0.3 + notch * 3)
        XCTAssertNil(marks.mark(under: BandPosition(0.6)))
    }

    func testAMarkerNearTheTopIsFoundFromTheBottom() {
        // The band is a loop: 0.9999 and 0.0001 are neighbors.
        let marks = press(BandMarks(), at: 1 - notch * 0.5).marks
        XCTAssertNotNil(marks.mark(under: BandPosition(notch * 0.5)))
    }

    func testAMarkerOnATransmissionRemembersWhichOne() {
        let result = BandMarks().pressing(dial: BandPosition(0.4001), position: BandPosition(0.4),
                                          transmissionId: "t1")
        // It lands on the transmission's own frequency, not where the dial happened to be.
        XCTAssertEqual(result.marks.marks, [BandMark(position: 0.4, transmissionId: "t1")])
    }

    func testOneMoreThanTheLimitDropsTheOldest() {
        var marks = BandMarks()
        for i in 0...BenchTuning.markLimit {
            marks = press(marks, at: 0.1 + Double(i) * notch * 10).marks
        }
        XCTAssertEqual(marks.marks.count, BenchTuning.markLimit)
        XCTAssertNil(marks.mark(under: BandPosition(0.1)))               // the first one is gone
        XCTAssertNotNil(marks.mark(under: BandPosition(0.1 + notch * 10)))
    }

    func testMarkersSurviveBeingSavedAndLoaded() {
        var marks = press(BandMarks(), at: 0.25).marks
        marks = marks.pressing(dial: BandPosition(0.7), position: BandPosition(0.7), transmissionId: "t2").marks
        XCTAssertEqual(BandMarks.fromText(marks.toText()), marks)
    }

    func testMissingOrDamagedSavedTextGivesNoMarkers() {
        XCTAssertEqual(BandMarks.fromText(nil), BandMarks())
        XCTAssertEqual(BandMarks.fromText("not json"), BandMarks())
    }
}
