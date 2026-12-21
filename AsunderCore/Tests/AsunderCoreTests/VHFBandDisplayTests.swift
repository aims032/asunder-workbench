import XCTest
@testable import AsunderCore

final class VHFBandDisplayTests: XCTestCase {
    let band = VHFBandDisplay()

    // MARK: The ends, and the loop

    func testBottomAndTop() {
        XCTAssertEqual(band.label(at: BandPosition(0)), "30.0")
        XCTAssertEqual(band.label(at: BandPosition(0.5)), "165.0")
        XCTAssertEqual(band.frequency(at: BandPosition(0.999_999)), 300e6, accuracy: 1e3)
        XCTAssertEqual(band.label(at: BandPosition(1)), "30.0", "the top loops to the bottom")
    }

    /// Even spacing: the same turn is the same number of MHz everywhere.
    func testEveryNotchIsTheSameNumberOfMHz() {
        let step = Tuning.detentSpacing
        for start in [0.0, 0.1, 0.8] {
            let hz = band.frequency(at: BandPosition(start + step)) - band.frequency(at: BandPosition(start))
            XCTAssertEqual(hz, 270e6 / Tuning.notchesPerLap, accuracy: 1e-3)
        }
    }

    func testPositionAndFrequencyAreInverses() {
        for hz in [30e6, 71.4e6, 207.4e6, 299.9e6] {
            XCTAssertEqual(band.frequency(at: band.position(ofHz: hz)), hz, accuracy: 1e-3)
        }
    }

    /// One decimal must be enough for neighboring notches to read differently,
    /// or the readout would look stuck while the wheel turns.
    func testNeighboringNotchesReadDifferently() {
        for i in 0..<Int(Tuning.notchesPerLap) {
            let a = BandPosition(Double(i) * Tuning.detentSpacing)
            let b = BandPosition(Double(i + 1) * Tuning.detentSpacing)
            XCTAssertNotEqual(band.label(at: a), band.label(at: b), "notch \(i)")
        }
    }

    // MARK: The printed scale

    func testScaleIsNumberedEveryFifty() {
        let marks = band.scaleMarks()
        XCTAssertEqual(marks.count, 26)  // 40, 50 ... 290
        XCTAssertEqual(marks.compactMap(\.label), ["50", "100", "150", "200", "250"])
        let positions = marks.map(\.position.value)
        XCTAssertEqual(positions, positions.sorted())
    }

    // MARK: What's on the band

    func testEveryTransmissionIsInsideTheBandAndClearOfTheOthers() {
        // A frequency outside 30 to 300 would silently wrap to somewhere else.
        for entry in transmissionSchedule {
            XCTAssertTrue(entry.frequencyHz >= band.bottomHz && entry.frequencyHz < band.topHz, entry.id)
        }
        let spots = transmissionSchedule.map { TuningIn.position(of: $0) } + [World.carrierPosition]
        for i in spots.indices {
            for j in spots.indices where j > i {
                XCTAssertGreaterThan(abs(spots[i].distance(to: spots[j])) / Tuning.detentSpacing, 5)
            }
        }
    }

    func testNearestFindsEachTransmissionFromEitherSide() {
        for (i, entry) in transmissionSchedule.enumerated() {
            for offset in [-10.0, 0, 10] {
                let dial = TuningIn.position(of: entry).moved(by: offset * Tuning.detentSpacing)
                XCTAssertEqual(TuningIn.nearest(dial: dial, now: 0, clock: AsunderClock()), i)
            }
        }
    }

    func testTheCluesReadInMHz() {
        var entry = transmissionSchedule[0]
        entry.frequencyHz = 207_400_000
        XCTAssertEqual(TuningIn.dialLabel(entry), "207.4 MHz")
        XCTAssertEqual(TuningIn.noticeRange(entry), "207–208 MHz")
        entry.noticeRange = "200–210"
        XCTAssertEqual(TuningIn.noticeRange(entry), "200–210 MHz")
    }

    // MARK: The close-up scale

    func testCloseScaleIsCenteredOnTheNeedle() {
        let marks = CloseScale.marks(around: band.position(ofHz: 207.4e6), reachMHz: 1.5)
        XCTAssertEqual(marks.compactMap(\.label), ["206", "207", "208"])
        let at207 = marks.first { $0.label == "207" }
        XCTAssertEqual(at207?.offsetMHz ?? 9, -0.4, accuracy: 1e-6)
    }

    func testCloseScaleRunsAcrossTheSeam() {
        let below = CloseScale.marks(around: band.position(ofHz: 299.5e6), reachMHz: 2)
        XCTAssertEqual(below.compactMap(\.label), ["298", "299", "30", "31"])
        let above = CloseScale.marks(around: band.position(ofHz: 30.5e6), reachMHz: 2)
        XCTAssertEqual(above.compactMap(\.label), ["299", "30", "31", "32"])
    }
}
