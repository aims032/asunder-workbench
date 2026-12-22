import XCTest
@testable import AsunderCore

final class DialPhysicsTests: XCTestCase {
    let frame = 1.0 / 60.0
    let detent = Tuning.detentSpacing

    /// Run time forward until the wheel comes to rest (or 30 s pass).
    func runToRest(_ dial: inout DialPhysics, frame: Double = 1.0 / 60.0) {
        var t = 0.0
        while !dial.isAtRest && t < 30 {
            dial.step(frame)
            t += frame
        }
    }

    /// Grab, swipe `perFrame` each frame for `frames` frames, then let go.
    func flick(_ dial: inout DialPhysics, perFrame: Double, frames: Int, frame: Double = 1.0 / 60.0) {
        dial.grab()
        for _ in 0..<frames {
            dial.drag(by: perFrame)
            dial.step(frame)
        }
        dial.release()
    }

    func isOnANotch(_ position: Double) -> Bool {
        let inDetents = position / detent
        return abs(inDetents - inDetents.rounded()) < 0.01
    }

    // MARK: A slow drag tracks the finger exactly

    func testDragMovesTheWheelExactly() {
        var dial = DialPhysics(start: 0.2)
        dial.grab()
        dial.drag(by: 0.01)
        XCTAssertEqual(dial.position, 0.21, accuracy: 1e-12)
        dial.step(frame)
        XCTAssertEqual(dial.position, 0.21, accuracy: 1e-12, "held: no coasting")
    }

    func testNeedleLagsThenCatchesUp() {
        var dial = DialPhysics(start: 0.2)
        dial.grab()
        dial.drag(by: 0.01)
        dial.step(frame)
        XCTAssertGreaterThan(dial.needle, 0.2)
        XCTAssertLessThan(dial.needle, 0.21, "needle is behind the hand")
        for _ in 0..<120 { dial.step(frame) }
        XCTAssertEqual(dial.needle, 0.21, accuracy: 1e-6)
    }

    // MARK: A flick coasts, slows, and clicks into a notch

    func testFlickCoastsThenStopsOnANotch() {
        var dial = DialPhysics(start: 0.3)
        flick(&dial, perFrame: 2 * detent, frames: 10)   // ~120 detents/s
        let released = dial.position
        XCTAssertGreaterThan(dial.velocity, 0)

        dial.step(frame)
        XCTAssertGreaterThan(dial.position, released, "keeps going after release")

        runToRest(&dial)
        XCTAssertTrue(dial.isAtRest)
        XCTAssertGreaterThan(dial.position - released, 20 * detent, "coasted a real distance")
        XCTAssertTrue(isOnANotch(dial.position))
        XCTAssertEqual(dial.needle, dial.position)
    }

    func testFlickBackwardsCoastsBackwards() {
        var dial = DialPhysics(start: 0.5)
        flick(&dial, perFrame: -2 * detent, frames: 10)
        let released = dial.position
        runToRest(&dial)
        XCTAssertLessThan(dial.position, released)
        XCTAssertTrue(isOnANotch(dial.position))
    }

    func testGrabbingStopsACoastDead() {
        var dial = DialPhysics(start: 0.3)
        flick(&dial, perFrame: 2 * detent, frames: 10)
        for _ in 0..<10 { dial.step(frame) }
        dial.grab()
        let held = dial.position
        XCTAssertEqual(dial.velocity, 0)
        for _ in 0..<30 { dial.step(frame) }
        XCTAssertEqual(dial.position, held, accuracy: 1e-12)
    }

    func testStoppingBeforeLiftingDoesNotFlick() {
        var dial = DialPhysics(start: 0.3)
        dial.grab()
        for _ in 0..<10 { dial.drag(by: 2 * detent); dial.step(frame) }
        for _ in 0..<30 { dial.step(frame) }     // finger holds still for half a second
        let lifted = dial.position
        dial.release()
        XCTAssertEqual(dial.velocity, 0)
        runToRest(&dial)
        XCTAssertLessThan(abs(dial.position - lifted), detent, "just seats into the nearest notch")
    }

    // MARK: Lifting the finger doesn't move the tuning

    func testLiftingAStillFingerLeavesTheTuningExactlyThere() {
        var dial = DialPhysics(start: 0)
        dial.grab()
        dial.drag(by: 0.4 * detent)              // between two notches
        for _ in 0..<60 { dial.step(frame) }
        dial.release()
        runToRest(&dial)
        XCTAssertEqual(dial.position, 0.4 * detent, accuracy: 1e-12)
    }

    /// A fingertip rolls a few points as it leaves the glass.
    func testTheRollOfALiftingFingerIsUndone() {
        for fps in [60.0, 120.0] {
            for points in [-8.0, -3.0, 3.0, 8.0] {
                var dial = DialPhysics(start: 0.3)
                dial.grab()
                for _ in 0..<10 { dial.drag(by: 2 * detent); dial.step(1 / fps) }
                for _ in 0..<Int(fps / 2) { dial.step(1 / fps) }   // rests for half a second
                let rested = dial.position
                let frames = Int(fps * 0.05)                       // the roll takes 0.05 s
                for _ in 0..<frames {
                    dial.drag(by: points / Tuning.pointsPerDetent / Double(frames) * detent)
                    dial.step(1 / fps)
                }
                dial.release()
                runToRest(&dial, frame: 1 / fps)
                XCTAssertEqual(dial.position, rested, accuracy: 0.11 * detent, "\(points) points at \(fps) fps")
            }
        }
    }

    func testASlowDragStopsWhereItWasLetGo() {
        var dial = DialPhysics(start: 0.3)
        flick(&dial, perFrame: 0.2 * detent, frames: 60)   // 12 notches a second: placing, not flicking
        let lifted = dial.position
        runToRest(&dial)
        XCTAssertEqual(dial.position, lifted, accuracy: 1e-12)
    }

    // MARK: Small swipes don't leap over things

    /// How far the wheel carries on after a swipe at this speed (detents per second).
    private func coast(after speed: Double) -> Double {
        var dial = DialPhysics(start: 0.3)
        flick(&dial, perFrame: speed / 60 * detent, frames: 20)
        let lifted = dial.position
        runToRest(&dial)
        return (dial.position - lifted) / detent
    }

    func testASwipeJustFastEnoughToSpinOnlySpinsALittle() {
        XCTAssertLessThan(coast(after: 23), 3)
        XCTAssertLessThan(coast(after: 30), 8)
        XCTAssertGreaterThan(coast(after: 600), 200, "a hard flick still travels")
    }

    /// Evan, Dec 21: small swipes skipped from 141.7 to 143.4, over 142.3.
    func testASlowingWheelIsCaughtByASignalItRollsOver() {
        let signal = TuningIn.position(of: transmissionSchedule[0])
        for (start, way) in [(141.7, 1.0), (143.4, -1.0)] {
            for speed in [30.0, 35, 40] {
                var dial = DialPhysics(start: VHFBandDisplay().position(ofHz: start * 1e6).value)
                dial.snapPoints = [signal]
                flick(&dial, perFrame: way * speed / 60 * detent, frames: 6)
                runToRest(&dial)
                let mhz = VHFBandDisplay().frequency(at: dial.band) / 1e6
                XCTAssertLessThan(way * (mhz - 142.3), 0.001, "never past it: \(speed) from \(start)")
                // The gentlest swipe from 143.4 stops short of it; the rest get there.
                if speed > 30 || start < 142.3 {
                    XCTAssertEqual(mhz, 142.3, accuracy: 0.001, "\(speed) from \(start)")
                }
            }
        }
    }

    func testAFastSpinIsNotCaught() {
        var dial = DialPhysics(start: 0.3)
        dial.snapPoints = [BandPosition(0.3 + 40 * detent)]
        flick(&dial, perFrame: 5 * detent, frames: 10)
        runToRest(&dial)
        XCTAssertGreaterThan(dial.position, 0.3 + 60 * detent)
    }

    // MARK: A signal holds the wheel while the finger is still on it

    /// Evan, Dec 21: "I can't get it to hover over 142.3." A finger slides over
    /// the signal and wavers there, in whole screen points, like a real one.
    func testAWaveringFingerHoversOnTheSignal() {
        let signal = TuningIn.position(of: transmissionSchedule[0])
        for (start, way) in [(141.7, 1.0), (143.4, -1.0)] {
            var dial = DialPhysics(start: VHFBandDisplay().position(ofHz: start * 1e6).value)
            dial.snapPoints = [signal]
            dial.grab()
            let point = detent / Tuning.pointsPerDetent
            while abs(dial.band.distance(to: signal)) > 1e-9 {   // slide up to it, 2 points a frame
                dial.drag(by: way * 2 * point)
                dial.step(frame)
                if way * dial.band.distance(to: signal) < -detent { return XCTFail("slid straight past") }
            }
            for i in 0..<240 {                                   // waver 15 points either way
                dial.drag(by: 15 * point * (sin(Double(i + 1) / 10) - sin(Double(i) / 10)))
                dial.step(frame)
            }
            XCTAssertEqual(VHFBandDisplay().label(at: dial.needleBand), "142.3")
            XCTAssertEqual(TuningIn.stage(detentsAway: dial.needleBand.distance(to: signal) / detent), .locked)
            dial.release()
            runToRest(&dial)
            XCTAssertEqual(dial.band.value, signal.value, accuracy: 1e-9)
        }
    }

    func testAFirmDragPullsOffTheSignalWithoutAJump() {
        let signal = BandPosition(0.4)
        var dial = DialPhysics(start: 0.4)
        dial.snapPoints = [signal]
        dial.grab()
        dial.drag(by: (Tuning.holdNotches - 0.5) * detent)
        XCTAssertEqual(dial.position, 0.4, accuracy: 1e-12, "still held")
        dial.drag(by: 0.7 * detent)
        XCTAssertEqual(dial.position, 0.4 + 0.2 * detent, accuracy: 1e-9, "eases off from the signal")
        dial.drag(by: 5 * detent)
        XCTAssertEqual(dial.position, 0.4 + 5.2 * detent, accuracy: 1e-9, "and tracks the finger again")
    }

    /// A slow drag must not count as a flick because the phone dropped frames.
    func testDroppedFramesDoNotTurnASlowDragIntoAFlick() {
        var dial = DialPhysics(start: 0.3)
        flick(&dial, perFrame: 12 * 0.15 * detent, frames: 10, frame: 0.15)   // 12 detents a second
        let lifted = dial.position
        runToRest(&dial)
        XCTAssertEqual(dial.position, lifted, accuracy: 1e-12)
    }

    func testFlickSpeedIsCapped() {
        var dial = DialPhysics(start: 0)
        flick(&dial, perFrame: 50 * detent, frames: 10)  // absurdly fast swipe
        XCTAssertLessThanOrEqual(dial.velocity, Tuning.maxFlickSpeed * detent + 1e-12)
    }

    // MARK: No end stop

    func testTheWheelSpinsPastTheSeam() {
        var dial = DialPhysics(start: 0.99)
        dial.grab()
        dial.drag(by: 0.05)
        XCTAssertEqual(dial.position, 1.04, accuracy: 1e-12, "position keeps counting")
        XCTAssertEqual(dial.band.value, 0.04, accuracy: 1e-12, "the band wraps")
    }

    // MARK: Same feel at any frame rate

    func testCoastDistanceIsTheSameAt60And120FPS() {
        func coast(fps: Double) -> Double {
            var dial = DialPhysics(start: 0)
            let frame = 1 / fps
            // The same finger speed: 120 detents/s for 1/6 s.
            flick(&dial, perFrame: 120 * detent * frame, frames: Int(fps / 6), frame: frame)
            let released = dial.position
            runToRest(&dial, frame: frame)
            return dial.position - released
        }
        let at60 = coast(fps: 60), at120 = coast(fps: 120)
        XCTAssertEqual(at60, at120, accuracy: max(at60, at120) * 0.1 + 2 * detent)
    }

    // MARK: Lock-on snap

    func testRestingNearASnapPointSettlesOnIt() {
        let point = BandPosition(0.4 + 0.37 * detent)        // between two notches
        var dial = DialPhysics(start: 0.4 + 0.1 * detent)    // near the notch at 0.4
        dial.snapPoints = [point]
        dial.grab(); dial.release()
        runToRest(&dial)
        XCTAssertEqual(dial.band.value, point.value, accuracy: 1e-9)
    }

    func testFarFromASnapPointItSettlesOnANotch() {
        var dial = DialPhysics(start: 0.4)
        dial.snapPoints = [BandPosition(0.4 + 5 * detent)]
        dial.grab(); dial.release()
        runToRest(&dial)
        XCTAssertTrue(isOnANotch(dial.position))
    }

    func testSnapWorksAcrossTheSeam() {
        // A snap point just past the top of the band, approached from three laps up.
        let point = BandPosition(0.2 * detent)
        var dial = DialPhysics(start: 3 - 0.2 * detent)
        dial.snapPoints = [point]
        dial.grab(); dial.release()
        runToRest(&dial)
        XCTAssertEqual(dial.band.value, point.value, accuracy: 1e-9)
        XCTAssertEqual(dial.position, 3 + 0.2 * detent, accuracy: 1e-9, "same lap, no spin round")
    }

    // MARK: Detents

    func testDetentIndexChangesHalfwayBetweenNotches() {
        XCTAssertEqual(DialPhysics.detentIndex(of: 0.49 * detent), 0)
        XCTAssertEqual(DialPhysics.detentIndex(of: 0.51 * detent), 1)
        XCTAssertEqual(DialPhysics.detentIndex(of: -0.51 * detent), -1)
    }
}
