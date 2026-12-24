import XCTest
@testable import AsunderCore

/// The COMB page: fine tuning, the ruler, and thin signals.
final class CombTests: XCTestCase {
    let clock = AsunderClock()
    let thin = transmissionSchedule.first { $0.width == .thin }!
    let wide = transmissionSchedule.first { $0.width == .wide }!
    var spot: BandPosition { TuningIn.position(of: thin) }
    func share(_ mhz: Double) -> Double { mhz / 270 }

    /// A dial geared for COMB, `mhz` below the thin signal, which it can catch.
    func dial(_ comb: Comb, below mhz: Double) -> DialPhysics {
        var dial = DialPhysics(start: spot.value - share(mhz))
        dial.snapPoints = [spot]
        comb.gear(&dial)
        return dial
    }

    /// Drags a finger slowly across the glass by `mhz` of band, then lets it rest and lift.
    func slowDrag(_ dial: inout DialPhysics, mhz: Double) {
        dial.grab()
        for _ in 0..<120 {
            dial.drag(by: share(mhz) / 120)
            dial.step(1.0 / 60)
        }
        for _ in 0..<30 { dial.step(1.0 / 60) }
        dial.release()
        for _ in 0..<120 { dial.step(1.0 / 60) }
    }

    // MARK: SPAN and the ruler

    func testSpanStepsInThenRound() {
        var comb = Comb(spanMHz: CombTuning.spansMHz[0])
        for mhz in CombTuning.spansMHz.dropFirst() {
            comb = comb.tappingSpan()
            XCTAssertEqual(comb.spanMHz, mhz)
        }
        XCTAssertEqual(comb.tappingSpan(), Comb(spanMHz: CombTuning.spansMHz[0]))
        XCTAssertTrue(CombTuning.spansMHz.contains(CombTuning.startSpanMHz))
    }

    func testTheReadoutHasTwoDecimals() {
        XCTAssertEqual(Comb.label(at: spot), "211.46")
        XCTAssertEqual(Comb.label(at: BandPosition(0)), "30.00")
    }

    func testRulerTeethSitOnRoundFrequencies() {
        let teeth = Comb(spanMHz: 1).ruler(dial: spot)
        XCTAssertEqual(teeth.compactMap(\.label), ["211.0", "211.2", "211.4", "211.6", "211.8"])
        // 211.46 is itself a tooth, in the middle of the glass.
        XCTAssertTrue(teeth.contains { abs($0.across - 0.5) < 1e-6 })
        // 211.4 is six teeth to the left of it.
        XCTAssertEqual(teeth.first { $0.label == "211.4" }!.across, 0.44, accuracy: 1e-6)
        XCTAssertTrue(teeth.allSatisfy { $0.across > -1e-9 && $0.across < 1 + 1e-9 })
    }

    func testRulerCarriesOnAcrossTheSeam() {
        for mhz in CombTuning.spansMHz {
            let teeth = Comb(spanMHz: mhz).ruler(dial: BandPosition(0))
            XCTAssertEqual(teeth.count, 101, "\(mhz)")
            XCTAssertEqual(teeth.first { abs($0.across - 0.5) < 1e-6 }?.label, "30.0")
            XCTAssertFalse(teeth.contains { $0.label == "300.0" }, "the top is the same spot as the bottom")
        }
    }

    // MARK: Dragging the glass

    func testTheBandFollowsTheFinger() {
        let comb = Comb(spanMHz: 1)
        // Right across the glass is one span, and dragging right tunes down.
        XCTAssertEqual(comb.drag(across: 1), -comb.span, accuracy: 1e-12)
        XCTAssertEqual(comb.drag(across: -0.5) * 270, 0.5, accuracy: 1e-9)
    }

    func testOneTickPerTooth() {
        var dial = DialPhysics(start: share(100))
        Comb(spanMHz: 1).gear(&dial)
        let before = dial.detentIndex
        dial.grab()
        dial.drag(by: share(0.05))
        XCTAssertEqual(dial.detentIndex - before, 5)
    }

    func testAFlickComesToRestOnATooth() {
        let comb = Comb(spanMHz: 1)
        var dial = DialPhysics(start: share(100.003))
        comb.gear(&dial)
        dial.grab()
        for _ in 0..<6 {
            dial.drag(by: comb.span * 0.05)
            dial.step(1.0 / 60)
        }
        dial.release()
        XCTAssertNotEqual(dial.velocity, 0)
        for _ in 0..<1200 { dial.step(1.0 / 60) }
        XCTAssertTrue(dial.isAtRest)
        let teeth = dial.position / comb.tooth
        XCTAssertEqual(teeth, teeth.rounded(), accuracy: 0.01)
    }

    func testGoingBackToTheBenchPutsTheWheelBack() {
        var dial = DialPhysics(start: 0.4)
        Comb().gear(&dial)
        Comb.ungear(&dial)
        XCTAssertEqual(dial.unit, Tuning.detentSpacing)
        XCTAssertEqual(dial.notch, Tuning.detentSpacing)
        XCTAssertEqual(dial.snapReach, .infinity)
        XCTAssertTrue(dial.isAtRest)
    }

    // MARK: Thin signals

    func testOnlyCombCanCatchAThinSignal() {
        XCTAssertFalse(Comb.canCatch(.thin, comb: nil), "the bench")
        XCTAssertFalse(Comb.canCatch(.thin, comb: Comb(spanMHz: 20)), "too far out")
        XCTAssertTrue(Comb.canCatch(.thin, comb: Comb(spanMHz: 1)))
        XCTAssertTrue(Comb.canCatch(.wide, comb: nil))
        XCTAssertTrue(Comb.canCatch(.wide, comb: Comb(spanMHz: 20)))
    }

    func testStoppingCloseLandsExactlyOnIt() {
        for mhz in CombTuning.spansMHz where mhz <= CombTuning.thinCatchSpanMHz {
            var dial = dial(Comb(spanMHz: mhz), below: 0.5)
            slowDrag(&dial, mhz: 0.48)
            XCTAssertEqual(TuningIn.stage(thin, dial: dial.needleBand), .locked, "\(mhz) MHz span")
        }
    }

    func testStoppingWellShortDoesNot() {
        var dial = dial(Comb(spanMHz: 1), below: 0.5)
        slowDrag(&dial, mhz: 0.44)  // 0.06 MHz short
        XCTAssertNotEqual(TuningIn.stage(thin, dial: dial.needleBand), .locked)
        XCTAssertEqual(Comb.label(at: dial.needleBand), "211.40")
    }

    func testTheJoystickCreepsOntoIt() {
        let comb = Comb(spanMHz: 1)
        var dial = dial(comb, below: 0.2)
        dial.grab()
        var frames = 0
        while spot.distance(to: dial.band) < -share(0.02) && frames < 3600 {
            dial.drag(by: comb.stickSpeed(0.7, unitsToSignal: dial.notchesToSnapPoint) / 60)
            dial.step(1.0 / 60)
            frames += 1
        }
        dial.stopAndSettle(snapNotches: BenchTuning.stickSnapNotches)
        for _ in 0..<120 { dial.step(1.0 / 60) }
        XCTAssertEqual(TuningIn.stage(thin, dial: dial.needleBand), .locked)
        XCTAssertLessThan(frames, 1200, "within 20 seconds")
    }

    func testAThinSignalIsMuchNarrowerThanAWideOne() {
        let off = share(0.05)  // well inside a wide signal, well outside a thin one
        XCTAssertGreaterThan(TuningIn.clarity(wide, dial: TuningIn.position(of: wide).moved(by: off)), 0.9)
        XCTAssertLessThan(TuningIn.clarity(thin, dial: spot.moved(by: off)), 0.1)
        XCTAssertEqual(TuningIn.clarity(thin, dial: spot), 1)
        // A wide one's distances are untouched.
        XCTAssertEqual(TuningIn.sizeShare(wide), 1)
    }

    func testClosingInMakesItStandOut() {
        // How far the faint line stands above the average floor, dial well off it, on a hot day.
        func height(_ mhz: Double) -> Double {
            let settings = Comb(spanMHz: mhz).sweepSettings
            let bucket = settings.span / Double(AnalyzerTuning.points - 1)
            let power = TuningIn.power(of: thin, at: spot, bucket: bucket, dial: spot.moved(by: share(0.3)), now: 0)
            return powerToDb(power) - Analyzer.floorDb(rbw: settings.rbw, temperature: 1)
        }
        XCTAssertGreaterThan(height(1), 10, "plain to see close in")
        XCTAssertLessThan(height(20), 3, "lost in the static far out")
    }

    func testSweepsStayQuick() {
        for mhz in CombTuning.spansMHz {
            let settings = Comb(spanMHz: mhz).sweepSettings
            XCTAssertLessThan(Analyzer.sweepSeconds(span: settings.span, rbw: settings.rbw), 0.5, "\(mhz)")
        }
    }

    func testNearestCanLeaveOutWhatYouCannotCatch() {
        let all = TuningIn.nearest(dial: spot, now: 0, clock: clock)!
        XCTAssertEqual(transmissionSchedule[all].id, thin.id)
        let onTheBench = TuningIn.nearest(dial: spot, now: 0, clock: clock) { Comb.canCatch($0.width, comb: nil) }!
        XCTAssertNotEqual(transmissionSchedule[onTheBench].id, thin.id)
    }

    func testItsLabelHasTheSecondDecimal() {
        XCTAssertEqual(TuningIn.dialLabel(thin), "211.46 MHz")
        XCTAssertEqual(TuningIn.dialLabel(wide), "142.3 MHz")
    }

    // MARK: The hint on the bench

    func testTheWheelFeelsAThinSignalGoByOnce() {
        var hint = ThinHint()
        // Rolling a notch at a time, from either side, never landing dead on it.
        for direction in [1.0, -1.0] {
            var swells = 0
            for step in stride(from: -10.4, through: 10.6, by: 1) {
                let dial = spot.moved(by: direction * step * Tuning.detentSpacing)
                if hint.update(notchesAway: ThinHint.notchesAway(dial: dial, now: 0, clock: clock)) { swells += 1 }
            }
            XCTAssertEqual(swells, 1)
        }
    }

    func testAFastSpinStillFeelsIt() {
        var hint = ThinHint()
        XCTAssertFalse(hint.update(notchesAway: -20))
        XCTAssertTrue(hint.update(notchesAway: 15))
        XCTAssertFalse(hint.update(notchesAway: 50))
    }

    func testNoHintFromTheFarSideOfTheLoop() {
        var hint = ThinHint()
        XCTAssertFalse(hint.update(notchesAway: 1149))
        XCTAssertFalse(hint.update(notchesAway: -1149))
        XCTAssertFalse(hint.update(notchesAway: nil))
    }

    // MARK: Markers

    func testMarkersCanSitCloserTogetherThanOnTheBench() {
        let comb = Comb(spanMHz: 1)
        let first = BandMarks().pressing(dial: spot, position: spot, transmissionId: nil, now: 0).marks
        let beside = spot.moved(by: share(0.05))
        XCTAssertTrue(first.pressing(dial: beside, position: beside, transmissionId: nil, now: 0,
                                     reach: comb.markReachNotches).added)
        XCTAssertFalse(first.pressing(dial: beside, position: beside, transmissionId: nil, now: 0).added,
                       "on the bench that's the same marker")
    }
}
