import XCTest
@testable import AsunderCore

/// The Dec 20 wireframe's bench controls: the joystick, the CLARITY gauge,
/// the scope's tap keys and automatic mode, the SPAN tap and the MARK slip.
final class BenchControlsTests: XCTestCase {

    // MARK: The joystick

    func testTheMiddleAndTheDeadZoneAreNoPush() {
        XCTAssertEqual(Stick.push(0), 0)
        XCTAssertEqual(Stick.push(BenchTuning.stickDeadZone), 0)
        XCTAssertEqual(Stick.push(-BenchTuning.stickDeadZone * 0.5), 0)
        XCTAssertEqual(Stick.push(.nan), 0)  // a broken reading is no push
    }

    func testAllTheWayOverIsAFullPushAndPastTheEdgeCountsAsTheEdge() {
        XCTAssertEqual(Stick.push(1), 1, accuracy: 1e-10)
        XCTAssertEqual(Stick.push(-1), -1, accuracy: 1e-10)
        XCTAssertEqual(Stick.push(5), 1, accuracy: 1e-10)
        XCTAssertEqual(Stick.push(-0.6), -Stick.push(0.6), accuracy: 1e-10)
    }

    func testAHarderPushIsNeverWeaker() {
        var last = 0.0
        for k in 0...20 {
            let push = Stick.push(Double(k) / 20)
            XCTAssertGreaterThanOrEqual(push, last)
            last = push
        }
    }

    func testFullSidewaysPushTunesAtTheSetSpeed() {
        XCTAssertEqual(Stick.tuneSpeed(1), BenchTuning.stickNotchesPerSecond, accuracy: 1e-10)
        XCTAssertEqual(Stick.tuneSpeed(-1), -BenchTuning.stickNotchesPerSecond, accuracy: 1e-10)
        XCTAssertEqual(Stick.tuneSpeed(0), 0)
    }

    func testALightPushCreepsAndAFullPushTravels() {
        let mhzPerNotch = VHFBandDisplay().widthHz / 1e6 / Tuning.notchesPerLap
        XCTAssertLessThan(Stick.tuneSpeed(0.5) * mhzPerNotch, 0.5)
        // From where the dial opens (165 MHz) to 142.3 at full push: seconds, not minutes.
        XCTAssertLessThan((165 - 142.3) / (Stick.tuneSpeed(1) * mhzPerNotch), 10)
    }

    func testTheSwitchLetsOnlyOneJobThrough() {
        // On the analyzer: sideways tunes, and up/down is ignored however hard it's pushed.
        let tuning = StickTarget.analyzer.routed(across: 0.4, up: 0.9)
        XCTAssertEqual(tuning.across, 0.4)
        XCTAssertEqual(tuning.up, 0)
        // On the scope: up/down sets clarity, and a sideways push can't tune.
        let clearing = StickTarget.scope.routed(across: -0.9, up: 0.4)
        XCTAssertEqual(Stick.tuneSpeed(clearing.across), 0)
        XCTAssertEqual(clearing.up, 0.4)
    }

    func testTheSwitchFlipsBetweenTheTwo() {
        XCTAssertEqual(StickTarget.analyzer.other, .scope)
        XCTAssertEqual(StickTarget.scope.other, .analyzer)
    }

    /// The whole trip, the way a thumb would do it: travel, creep, let go.
    func testTheStickLandsDeadOnATransmission() {
        for entry in transmissionSchedule {
            let target = TuningIn.position(of: entry)
            for missBy in [-2.5, -1, 0.4, 2.5] {  // let go this many notches off
                var dial = DialPhysics(start: target.value + 100 * Tuning.detentSpacing)
                dial.snapPoints = [target]
                dial.grab()
                while TuningIn.detentsAway(entry, dial: dial.band) < missBy {
                    let left = missBy - TuningIn.detentsAway(entry, dial: dial.band)
                    let speed = Stick.tuneSpeed(left > 15 ? -1 : -0.5)
                    dial.drag(by: speed / 60 * Tuning.detentSpacing)
                    dial.step(1.0 / 60)
                }
                dial.stopAndSettle(snapNotches: BenchTuning.stickSnapNotches)
                for _ in 0..<120 { dial.step(1.0 / 60) }
                XCTAssertEqual(TuningIn.detentsAway(entry, dial: dial.needleBand), 0, accuracy: 0.01)
            }
        }
    }

    /// Even at full push there's time to see 142.3 and let go.
    func testTheStickSlowsDownCloseToASignal() {
        let target = TuningIn.position(of: transmissionSchedule[0])
        var dial = DialPhysics(start: target.value - 20 * Tuning.detentSpacing)
        dial.snapPoints = [target]
        dial.grab()
        var secondsInReach = 0.0
        for _ in 0..<600 {
            let speed = Stick.tuneSpeed(1, notchesToSignal: dial.notchesToSnapPoint)
            dial.drag(by: speed / 60 * Tuning.detentSpacing)
            dial.step(1.0 / 60)
            if dial.notchesToSnapPoint <= BenchTuning.stickSnapNotches { secondsInReach += 1.0 / 60 }
        }
        XCTAssertGreaterThan(secondsInReach, 0.8)
        XCTAssertLessThan(secondsInReach, 3, "but it doesn't get stuck there")
        XCTAssertEqual(Stick.tuneSpeed(1, notchesToSignal: 50), Stick.tuneSpeed(1))
    }

    /// Letting go mid-push must stop it there, not send it coasting like a flick.
    func testLettingGoOfTheStickDoesNotCoast() {
        var dial = DialPhysics(start: 0.5)
        dial.grab()
        for _ in 0..<60 {
            dial.drag(by: Stick.tuneSpeed(1) / 60 * Tuning.detentSpacing)
            dial.step(1.0 / 60)
        }
        let letGoAt = dial.position
        dial.stopAndSettle(snapNotches: BenchTuning.stickSnapNotches)
        for _ in 0..<120 { dial.step(1.0 / 60) }
        XCTAssertLessThanOrEqual(abs(dial.position - letGoAt), 0.51 * Tuning.detentSpacing)
    }

    /// The whole move: land with the stick, hold up, let go, press FOCUS.
    func testThereIsTimeToLetGoOfTheStickAndPressFocus() {
        let entry = transmissionSchedule[0]
        let target = TuningIn.position(of: entry)
        var dial = DialPhysics(start: target.value + 2 * Tuning.detentSpacing)
        dial.snapPoints = [target]
        dial.grab()
        dial.stopAndSettle(snapNotches: BenchTuning.stickSnapNotches)
        for _ in 0..<120 { dial.step(1.0 / 60) }
        let locked = TuningIn.stage(detentsAway: TuningIn.detentsAway(entry, dial: dial.needleBand)) == .locked
        XCTAssertTrue(locked)

        var gauge = ClarityState()
        var held = 0.0
        while !gauge.canFocus(locked: locked) && held < 30 {
            gauge = gauge.stepped(by: 0.05, rawUp: 0.8, locked: locked)
            held += 0.05
        }
        XCTAssertLessThan(held, 6, "a firm push gets there in a few seconds")

        for _ in 0..<30 { gauge = gauge.stepped(by: 0.05, rawUp: 0, locked: locked) }  // 1.5 s to reach the key
        XCTAssertTrue(gauge.canFocus(locked: locked))
        XCTAssertTrue(gauge.pressingFocus(locked: locked).held)

        for _ in 0..<40 { gauge = gauge.stepped(by: 0.05, rawUp: 0, locked: locked) }
        XCTAssertFalse(gauge.canFocus(locked: locked), "but it doesn't stay ready for good")
    }

    // MARK: The closer view (what MARK opens on the scope)

    private func dial(_ notches: Double, from entry: ScheduledTransmission) -> BandPosition {
        BandPosition(TuningIn.position(of: entry).value + notches * Tuning.detentSpacing)
    }

    func testTheCloserViewOpensOnThePinAndClosesWhenYouTuneAway() {
        let entry = transmissionSchedule[0]
        XCTAssertTrue(CloserView.isOpen(pinned: entry, dial: dial(0, from: entry), linePlaying: false))
        XCTAssertTrue(CloserView.isOpen(pinned: entry, dial: dial(1, from: entry), linePlaying: false))
        XCTAssertFalse(CloserView.isOpen(pinned: entry, dial: dial(20, from: entry), linePlaying: false))
        XCTAssertFalse(CloserView.isOpen(pinned: entry, dial: dial(0, from: entry), linePlaying: true),
                       "a patched line that's playing takes the screen")
    }

    func testClarityClearsTheCloserView() {
        let entry = transmissionSchedule[0]
        let on = dial(0, from: entry)
        XCTAssertEqual(CloserView.clarity(entry, dial: on, gauge: 0), ScopeTuning.closerViewStart, accuracy: 1e-6)
        XCTAssertEqual(CloserView.clarity(entry, dial: on, gauge: 1), 1, accuracy: 1e-6)
        XCTAssertLessThan(CloserView.clarity(entry, dial: dial(2, from: entry), gauge: 1), 0.7)
    }

    /// Each channel draws only its own voice. In the stand-in they take turns.
    func testEachChannelDrawsItsOwnVoice() {
        func loudest(channel: Int, from start: Double) -> Double {
            var samples = [Double](repeating: 0, count: 4000)
            CloserView.window(into: &samples, transmission: .standIn, channel: channel,
                              startSeconds: start, secondsPerSample: 0.0005, clarity: 1)
            return samples.map(abs).max()!
        }
        XCTAssertGreaterThan(loudest(channel: 1, from: 1), 0.1)
        XCTAssertEqual(loudest(channel: 2, from: 1), 0)
        XCTAssertEqual(loudest(channel: 1, from: 5), 0)
        XCTAssertGreaterThan(loudest(channel: 2, from: 5), 0.1)
    }

    // MARK: The CLARITY gauge

    /// Run the gauge for `seconds`, in small steps, with the stick and the lock held as given.
    private func run(_ state: ClarityState, _ seconds: Double, up: Double, locked: Bool) -> ClarityState {
        var next = state
        var t = 0.0
        while t < seconds - 1e-9 {
            next = next.stepped(by: 0.05, rawUp: up, locked: locked)
            t += 0.05
        }
        return next
    }

    func testOpensWithBothBarsEmpty() {
        XCTAssertEqual(ClarityState(), ClarityState(clarity: 0, entropy: 0))
    }

    func testHoldingUpWhileLockedFillsItInTheRiseTime() {
        let rise = BenchTuning.clarityRiseSeconds
        XCTAssertEqual(run(ClarityState(), rise / 2, up: 1, locked: true).clarity, 0.5, accuracy: 0.01)
        XCTAssertEqual(run(ClarityState(), rise, up: 1, locked: true).clarity, 1, accuracy: 0.01)
        XCTAssertEqual(run(ClarityState(), 3, up: 1, locked: false).clarity, 0)  // no lock, nothing
        XCTAssertEqual(run(ClarityState(), 3, up: 0, locked: true).clarity, 0)   // resting stick, nothing
    }

    func testLettingGoDrainsItAndPullingDownDrainsFaster() {
        let full = ClarityState(clarity: 1)
        XCTAssertEqual(run(full, BenchTuning.clarityFallSeconds / 2, up: 0, locked: true).clarity, 0.5, accuracy: 0.01)
        XCTAssertLessThan(run(full, 1, up: 1, locked: false).clarity, 1)  // losing the lock drains it
        XCTAssertLessThan(run(full, 0.5, up: -1, locked: true).clarity, run(full, 0.5, up: 0, locked: true).clarity)
        XCTAssertEqual(run(ClarityState(clarity: 0.2), 30, up: -1, locked: true).clarity, 0)
    }

    func testEntropyClimbsWithClarityAndPeaks() {
        XCTAssertEqual(run(ClarityState(), 10, up: 0, locked: true).entropy, 0)  // nothing observed, nothing climbs
        let little = ClarityState(clarity: 0.25).stepped(by: 1, rawUp: 1, locked: true).entropy
        let lots = ClarityState(clarity: 0.9).stepped(by: 1, rawUp: 1, locked: true).entropy
        XCTAssertGreaterThan(little, 0)
        XCTAssertGreaterThan(lots, little)
        XCTAssertEqual(run(ClarityState(clarity: 1), BenchTuning.entropyRiseSeconds / 2, up: 1, locked: true).entropy,
                       0.5, accuracy: 0.1)
        // At the peak the signal slips out of focus: clarity can't be built and falls back.
        XCTAssertLessThan(run(ClarityState(clarity: 0.5, entropy: 1), 1, up: 1, locked: true).clarity, 0.5)
        let stuck = run(ClarityState(clarity: 0, entropy: 1), 5, up: 1, locked: true)
        XCTAssertEqual(stuck.clarity, 0)
        XCTAssertEqual(stuck.entropy, 1)  // and staying on the signal doesn't bring it down
    }

    // MARK: What brings ENTROPY back down

    private let far = BenchTuning.entropyAwayNotches + 1

    func testLookingElsewhereLowersItSlowlyAndLingeringNearbyDoesNot() {
        let high = ClarityState(clarity: 0, entropy: 0.8)
        let near = high.stepped(by: 10, rawUp: 0, locked: false, notchesFromSignal: BenchTuning.entropyAwayNotches - 1)
        XCTAssertEqual(near.entropy, 0.8)
        let away = high.stepped(by: 10, rawUp: 0, locked: false, notchesFromSignal: far)
        XCTAssertEqual(away.entropy, 0.8 - 10 / BenchTuning.entropyLookAwaySeconds, accuracy: 1e-9)
        // Left looking elsewhere for the whole time, it's gone.
        XCTAssertEqual(ClarityState(entropy: 1).stepped(by: BenchTuning.entropyLookAwaySeconds, rawUp: 0, locked: false,
                                                        notchesFromSignal: -far).entropy, 0, accuracy: 1e-9)
    }

    func testTimeAwayGivesReliefForHowLongNotForReopening() {
        let peak = ClarityState(entropy: 1)
        XCTAssertGreaterThan(peak.returned(after: 10).entropy, 0.99)                              // ten seconds: almost nothing
        XCTAssertEqual(peak.returned(after: BenchTuning.entropyClearSeconds / 2).entropy, 0.5, accuracy: 1e-9)
        XCTAssertEqual(peak.returned(after: BenchTuning.entropyClearSeconds).entropy, 0)          // an hour clears it
        XCTAssertEqual(peak.returned(after: -50).entropy, 1)                                      // a clock gone backwards: nothing
        XCTAssertEqual(peak.returned(after: .nan).entropy, 1)
    }

    func testComingBackStartsClarityAndFocusOver() {
        var holding = ClarityState(clarity: 0.9, entropy: 0.3, held: true)
        holding.ready = true
        let back = holding.returned(after: 1)
        XCTAssertEqual(back.clarity, 0)
        XCTAssertFalse(back.held)
        XCTAssertFalse(back.ready)
    }

    func testQuickReturnsPayHalfAsMuchEachTime() {
        let gone = BenchTuning.entropyQuickReturnSeconds / 2   // a quick return
        let full = gone / BenchTuning.entropyClearSeconds      // what that long away is worth, unpunished
        // Forgiveness is tiny over so short a time, so each relief is very nearly half the last.
        var state = ClarityState(entropy: 1)
        var reliefs: [Double] = []
        for _ in 0..<4 {
            let before = state.entropy
            state = state.returned(after: gone)
            reliefs.append(before - state.entropy)
        }
        XCTAssertEqual(reliefs[0], full, accuracy: 1e-9)
        for i in 1..<reliefs.count {
            XCTAssertLessThan(reliefs[i], reliefs[i - 1] * 0.6)
            XCTAssertGreaterThan(reliefs[i], reliefs[i - 1] * 0.45)
        }
    }

    func testLeavingItAloneForgivesTheQuickReturns() {
        var state = ClarityState(entropy: 1)
        for _ in 0..<5 { state = state.returned(after: 30) }
        XCTAssertEqual(state.quickReturns, 5, accuracy: 0.1)
        // Gone long enough: all forgotten, and the time away pays in full (it clears).
        let rested = state.returned(after: BenchTuning.entropyForgiveSeconds)
        XCTAssertEqual(rested.quickReturns, 0)
        XCTAssertEqual(rested.entropy, 0)
    }

    func testOrdinaryAppSwitchingWithNothingToShedIsNotPunished() {
        var calm = ClarityState()
        for _ in 0..<10 { calm = calm.returned(after: 20) }
        XCTAssertEqual(calm.quickReturns, 0)
    }

    func testANewDayOnTheBandClearsIt() {
        var high = ClarityState(entropy: 0.9)
        high.day = 12
        XCTAssertEqual(high.stepped(by: 0.05, rawUp: 0, locked: false, day: 12).entropy, 0.9)  // same day: no change
        XCTAssertEqual(high.stepped(by: 0.05, rawUp: 0, locked: false, day: 13).entropy, 0)    // the day turned
        XCTAssertEqual(high.returned(after: 1, day: 13).entropy, 0)                            // or turned while away
        // The first time a day is seen, there's nothing to compare it with.
        XCTAssertEqual(ClarityState(entropy: 0.9).stepped(by: 0.05, rawUp: 0, locked: false, day: 13).entropy, 0.9)
    }

    func testTheGaugeIsRememberedAcrossAClose() {
        var state = ClarityState(clarity: 0.7, entropy: 0.6)
        state.day = 4
        state.quickReturns = 1
        let text = state.toText(now: 1_000)
        // Reopened half the clearing time later, same day: one old strike, partly forgiven.
        let away = BenchTuning.entropyClearSeconds / 2
        let back = ClarityState.fromText(text, now: 1_000 + away, day: 4)
        XCTAssertEqual(back, state.returned(after: away, day: 4))
        XCTAssertLessThan(back.entropy, 0.6)
        XCTAssertEqual(back.clarity, 0)
        // Nothing saved, or damaged: a fresh gauge.
        XCTAssertEqual(ClarityState.fromText(nil, now: 5, day: 4).entropy, 0)
        XCTAssertEqual(ClarityState.fromText("not json", now: 5, day: 4).entropy, 0)
    }

    func testTimeThatMakesNoSenseChangesNothing() {
        let state = ClarityState(clarity: 0.4, entropy: 0.4)
        XCTAssertEqual(state.stepped(by: 0, rawUp: 1, locked: true), state)
        XCTAssertEqual(state.stepped(by: -1, rawUp: 1, locked: true), state)
        XCTAssertEqual(state.stepped(by: .nan, rawUp: 1, locked: true), state)
    }

    func testClarityBringsTheFocusTheRestOfTheWay() {
        XCTAssertEqual(ClarityState.focus(key: 0.8, clarity: 0), 0.8 * BenchTuning.focusWithoutClarity, accuracy: 1e-10)
        XCTAssertEqual(ClarityState.focus(key: 0.8, clarity: 1), 0.8, accuracy: 1e-10)
        XCTAssertGreaterThan(ClarityState.focus(key: 0.8, clarity: 0.6), ClarityState.focus(key: 0.8, clarity: 0.3))
    }

    // MARK: The FOCUS key

    private let clear = ClarityState(clarity: 0.8)

    func testFocusOnlyCatchesAClearSignalYouAreLockedOn() {
        XCTAssertTrue(clear.pressingFocus(locked: true).held)
        XCTAssertFalse(clear.pressingFocus(locked: false).held)
        let hazy = ClarityState(clarity: BenchTuning.focusFromClarity - 0.01)
        XCTAssertEqual(hazy.pressingFocus(locked: true), hazy)
        XCTAssertFalse(ClarityState(clarity: 0.8, entropy: 1).pressingFocus(locked: true).held)
    }

    func testFocusKeepsTheClarityWithoutTheStickWhileEntropyClimbs() {
        let after = run(clear.pressingFocus(locked: true), 5, up: 0, locked: true)
        XCTAssertTrue(after.held)
        XCTAssertEqual(after.clarity, 0.8, accuracy: 1e-9)
        XCTAssertGreaterThan(after.entropy, 0)
        // The stick can still bring it up the rest of the way.
        XCTAssertGreaterThan(run(clear.pressingFocus(locked: true), 1, up: 1, locked: true).clarity, 0.8)
    }

    func testWhatMakesFocusLetGo() {
        let held = clear.pressingFocus(locked: true)
        XCTAssertFalse(held.pressingFocus(locked: true).held)               // pressed again
        XCTAssertFalse(run(held, 0.1, up: 0, locked: false).held)           // tuned away
        XCTAssertFalse(run(held, 0.1, up: -1, locked: true).held)           // stick pulled down
        let spent = run(held, BenchTuning.entropyRiseSeconds * 2, up: 0, locked: true)
        XCTAssertFalse(spent.held)                                          // ENTROPY peaked
        XCTAssertEqual(spent.clarity, 0)
    }

    // MARK: The TRIG key

    func testTrigPlaysOnlyWhatFocusIsHolding() {
        XCTAssertEqual(Trigger.action(held: false, found: "a", playing: nil), .nothing)
        XCTAssertEqual(Trigger.action(held: true, found: nil, playing: nil), .nothing)
        XCTAssertEqual(Trigger.action(held: true, found: "a", playing: nil), .play)
    }

    func testTrigAgainStopsItAndANewFindTakesOver() {
        XCTAssertEqual(Trigger.action(held: true, found: "a", playing: "a"), .stop)
        XCTAssertEqual(Trigger.action(held: false, found: "a", playing: "a"), .stop)
        XCTAssertEqual(Trigger.action(held: true, found: "b", playing: "a"), .play)
    }

    func testTheWholeSlipTypesAlongWithTheTape() {
        let entry = transmissionSchedule[0]
        let slip = TuneInPrints.transmission(entry, now: 100)
        XCTAssertEqual(slip.lines.dropFirst().map(\.atSeconds), entry.recording.script.map(\.atSeconds))
        // At the very start only the frequency is on the paper; at the end, everything.
        let start = LivePrint.shown(slip, through: 0, charsPerSecond: 20)
        XCTAssertEqual(start.filter { !$0.isEmpty }, [TuningIn.dialLabel(entry)])
        let end = LivePrint.shown(slip, through: 1_000, charsPerSecond: 20)
        XCTAssertEqual(end, slip.lines.map(\.text))
    }

    func testTheWordsWaitForTrig() {
        let entry = transmissionSchedule[0]
        let whole = TuneInPrints.transmission(entry, now: 100)
        let script = entry.recording.script
        // Locking on: just the frequency.
        var log = PrinterLog().adding(TuneInPrints.found(entry, now: 100)).log
        XCTAssertEqual(log.printouts[0].lines.map(\.text), [TuningIn.dialLabel(entry)])
        // Played as far as the second line, then stopped: the frequency and two lines.
        log = log.growing(LivePrint.heard(whole, through: script[1].atSeconds))
        XCTAssertEqual(log.printouts[0].lines.count, 3)
        // Played again but stopped sooner, or locked on again: nothing is lost.
        log = log.growing(LivePrint.heard(whole, through: 0))
        log = log.adding(TuneInPrints.found(entry, now: 200)).log
        XCTAssertEqual(log.printouts.count, 1)
        XCTAssertEqual(log.printouts[0].lines.count, 3)
        // Played to the end: all of it.
        log = log.growing(LivePrint.heard(whole, through: entry.recording.durationSeconds))
        XCTAssertEqual(log.printouts[0].lines, whole.lines)
    }

    func testATapeThatLoopedWhileNobodyLookedIsAllPrinted() {
        let tape = Tape.start(now: 100)
        XCTAssertEqual(tape.advanced(duration: 16, now: 105).printedThroughSeconds, 5)
        XCTAssertEqual(tape.advanced(duration: 16, now: 121).printedThroughSeconds, 16)
    }

    // MARK: The scope's keys and mode

    func testTheKeysThatStepThroughSettings() {
        XCTAssertEqual(ScopePanelState.keys, [.volts1, .volts2])
    }

    func testEveryTapChangesTheControlEvenAtTheEnd() {
        for knob in ScopeKnob.allCases {
            var panel = ScopePanelState.initial()
            for _ in 0..<60 {
                let next = panel.tapping(knob)
                XCTAssertNotEqual(next.value(of: knob), panel.value(of: knob), "\(knob)")
                panel = next
            }
        }
    }

    func testTappingCh1GoesRoundEveryStepAndBack() {
        let start = ScopePanelState.initial()
        var seen = Set<Double>()
        var panel = start
        for _ in ScopeTuning.voltsSteps {
            seen.insert(panel.volts(channel: 1))
            panel = panel.tapping(.volts1)
        }
        XCTAssertEqual(seen.count, ScopeTuning.voltsSteps.count)
        XCTAssertEqual(panel.volts(channel: 1), start.volts(channel: 1))
    }

    func testFocusGoesFromSharpRoundToSoft() {
        var sharp = ScopePanelState.initial()
        sharp.focus = 1
        XCTAssertEqual(sharp.tapping(.focus).focus, 0)
    }

    func testATapOnlyTouchesItsOwnControl() {
        let panel = ScopePanelState.initial()
        var after = panel.tapping(.trigger)
        after.triggerSquares = panel.triggerSquares
        XCTAssertEqual(after, panel)
    }

    func testTheScopePicksItsModeFromTheLine() {
        XCTAssertEqual(ScopePanelState.autoMode(line: nil), .waveform)
        XCTAssertEqual(ScopePanelState.autoMode(line: "no-such-line"), .waveform)
        for (line, mode) in ScopeTuning.lineModes {
            XCTAssertEqual(ScopePanelState.autoMode(line: line), mode)
        }
        let reachable = Set(ScopeTuning.lineModes.keys.map { ScopePanelState.autoMode(line: $0) })
        for mode in ScopePanelState.modes {
            XCTAssertTrue(reachable.contains(mode), "\(mode)")
        }
    }

    // MARK: The analyzer's SPAN and MARK

    func testSpanTapStepsCloserThenRoundToTheWholeBand() {
        var panel = AnalyzerPanelState()
        panel.spanIndex = 0
        XCTAssertEqual(panel.tappingSpan().spanIndex, 1)
        panel.spanIndex = AnalyzerTuning.spanSteps.count - 1
        XCTAssertEqual(panel.tappingSpan().spanIndex, 0)
    }

    func testTheMarkSlipSaysWhereAndWhenWithItsOwnId() {
        let first = transmissionSchedule[0]
        let slip = TuneInPrints.mark(first, now: 100, timeText: "02:10")
        XCTAssertEqual(slip.id, TuneInPrints.markId(first))
        XCTAssertNotEqual(slip.id, first.id)
        XCTAssertNotEqual(slip.id, TuneInPrints.noticeId(first))
        XCTAssertEqual(slip.transmission, first.number)
        XCTAssertEqual(slip.lines.map(\.text), ["\(BenchTuning.markWord) \(TuningIn.dialLabel(first))", "02:10"])
    }
}
