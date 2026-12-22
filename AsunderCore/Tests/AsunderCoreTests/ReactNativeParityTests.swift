import Foundation
import XCTest
@testable import AsunderCore

// The analyzer, tune-in, LINE input and scope were first built in the React
// Native version of the app (Nov 20 to Dec 21), then ported back to Swift.
// Fixtures/rn-golden.json holds numbers the React Native code worked out
// for a spread of inputs, saved on Dec 21 just before it was removed. These
// tests check the Swift port gives the same numbers, so nothing about how the
// instruments behave changed in the move.
//
// If you change a feel number in Tuning.swift on purpose, these tests will
// (rightly) fail for the parts it touches. That's expected: the golden file
// is a snapshot of how things were, not a rule. Delete the affected check, or
// the whole file once you trust the Swift version.
//
// Dec 21: the band became 30 to 300 MHz and the transmissions moved. Checks that
// depend on where a transmission sits now either shift the saved positions along
// with it, or only look at the parts of the band with no transmission nearby.

final class ReactNativeParityTests: XCTestCase {

    /// The saved numbers, read once.
    static let golden: [String: Any] = {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures/rn-golden.json")
        let data = try! Data(contentsOf: url)
        return try! JSONSerialization.jsonObject(with: data) as! [String: Any]
    }()

    let clock = AsunderClock()
    let standIn = Transmission.standIn

    // MARK: Helpers

    func rows(_ key: String) -> [[Any]] {
        Self.golden[key] as! [[Any]]
    }

    func num(_ x: Any) -> Double { (x as! NSNumber).doubleValue }
    func optNum(_ x: Any) -> Double? { x is NSNull ? nil : num(x) }
    func optStr(_ x: Any) -> String? { x is NSNull ? nil : (x as! String) }
    func nums(_ x: Any) -> [Double] { (x as! [Any]).map { $0 is NSNull ? .nan : num($0) } }

    /// Close enough: equal to about 9 significant digits. (Math functions on
    /// different platforms can differ in their very last digit.)
    func same(_ a: Double, _ b: Double, _ what: @autoclosure () -> String = "",
              file: StaticString = #filePath, line: UInt = #line) {
        if a.isNaN && b.isNaN { return }
        let tolerance = max(1e-12, 1e-9 * max(abs(a), abs(b)))
        XCTAssertEqual(a, b, accuracy: tolerance, what(), file: file, line: line)
    }

    func same(_ a: [Double], _ b: [Double], _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(a.count, b.count, "\(what): length", file: file, line: line)
        for i in 0..<min(a.count, b.count) {
            same(a[i], b[i], "\(what) [\(i)]", file: file, line: line)
        }
    }

    /// Where each transmission sat on the wheel when the golden file was made.
    static let oldSpots = [14.23e6, 7.135e6, 3.31e6].map {
        BandPosition(log10($0 / 3e3) / log10(1e15 / 3e3))
    }

    /// How far transmission `i` has moved round the wheel since then.
    func moved(_ i: Int) -> Double {
        Self.oldSpots[i].distance(to: TuningIn.position(of: transmissionSchedule[i]))
    }

    /// True if no transmission is near `position`, now or in the golden file,
    /// so the saved number for it still holds.
    func clearOfTransmissions(_ position: Double) -> Bool {
        let spots = Self.oldSpots + transmissionSchedule.map { TuningIn.position(of: $0) }
        return spots.allSatisfy { abs($0.distance(to: BandPosition(position))) > 20 * Tuning.detentSpacing }
    }

    // MARK: The analyzer

    func testHash() {
        for r in rows("hash") {
            XCTAssertEqual(Double(analyzerHash(num(r[0]), num(r[1]))), num(r[2]), "hash(\(r[0]), \(r[1]))")
        }
    }

    func testNoiseFactor() {
        for r in rows("noiseFactor") {
            same(Analyzer.noiseFactor(position: BandPosition(num(r[0])), now: num(r[1])), num(r[2]))
        }
    }

    func testMeasure() {
        for r in rows("measure") {
            let dial = optNum(r[5]).map(BandPosition.init)
            guard dial == nil || clearOfTransmissions(num(r[0])) else { continue }
            let db = Analyzer.measure(position: BandPosition(num(r[0])), bucket: num(r[1]), rbw: num(r[2]),
                                      now: num(r[3]), clock: clock, withNoise: r[4] as! Bool, dial: dial)
            same(db, num(r[6]), "measure \(r)")
        }
    }

    func testSweepTimeAndAutoRbw() {
        for r in rows("sweepSeconds") {
            same(Analyzer.sweepSeconds(span: num(r[0]), rbw: num(r[1])), num(r[2]))
        }
        for r in rows("autoRbw") {
            same(Analyzer.autoRbw(span: num(r[0])), num(r[1]))
        }
    }

    func testAWholeTraceFollowingTheDial() {
        let runs = Self.golden["trace"] as! [String: [String: Any]]
        let schedulePosition = Self.oldSpots[0].value
        for mode in TraceMode.allCases {
            let expected = runs[mode.rawValue]!
            let span = 0.01
            let settings = AnalyzerSettings(span: span, rbw: Analyzer.autoRbw(span: span), traceMode: mode)
            var trace = AnalyzerTrace(points: 101, rows: 3, center: schedulePosition - 0.002, span: span)
            var t = Self.goldenTimes[4]
            var fracs: [Double] = []
            var finished: [Double] = []
            for f in 0..<90 {
                t += 1.0 / 60
                let dial = BandPosition(schedulePosition - 0.002 + Double(f) * 0.00005)
                fracs.append(trace.follow(dial: dial, rbw: settings.rbw, now: t, clock: clock))
                finished.append(Double(trace.advance(by: 1.0 / 60, settings: settings, now: t, clock: clock)))
            }
            let name = mode.rawValue
            same(fracs, nums(expected["fracs"]!), "\(name) follow")
            same(finished, nums(expected["finished"]!), "\(name) finished")
            same(trace.counts.map(Double.init), nums(expected["counts"]!), "\(name) counts")
            same(trace.sweepAt, num(expected["sweepAt"]!), "\(name) sweepAt")
            XCTAssertEqual(Double(trace.sweeps), num(expected["sweeps"]!))
            XCTAssertEqual(Double(trace.newestRow), num(expected["newestRow"]!))
            same(trace.center, num(expected["center"]!), "\(name) center")
        }
    }

    /// The moments the golden file was made at (the same list as the generator's).
    static let goldenTimes: [Double] = {
        let e = World.epoch.timeIntervalSince1970
        let day = 86_400.0
        return [e + 0.5 * day, e + 2.5 * day, e + 3 * day + 0.7, e + 3 * day + 12.3, e + 10 * day + 3333.25,
                1_800_000_123.456]
    }()

    // MARK: Tuning in

    func testSignalPower() {
        for r in rows("signal") {
            let i = Int(num(r[0]))
            let power = TuningIn.power(of: transmissionSchedule[i], at: BandPosition(num(r[2]) + moved(i)),
                                       bucket: num(r[3]), dial: BandPosition(num(r[1]) + moved(i)), now: num(r[4]))
            same(power, num(r[5]), "signal \(r)")
        }
    }

    func testClarityAndStages() {
        for r in rows("stage") {
            same(TuningIn.clarity(detentsAway: num(r[0])), num(r[1]))
            XCTAssertEqual(TuningIn.stage(detentsAway: num(r[0])).rawValue, r[2] as! String)
        }
    }

    func testWhatYouHearNearATransmission() {
        for r in rows("reception") {
            let dial = num(r[0]), now = num(r[1])
            guard clearOfTransmissions(dial) else { continue }
            var targets = Reception.targets(dial: dial, at: Date(timeIntervalSince1970: now), clock: clock)
            TuningIn.adjust(&targets, dial: dial, now: now, clock: clock)
            let got = [targets.white, targets.pink, targets.brown, targets.carrierLevel, targets.carrierPitch,
                       targets.highpassHz, targets.lowpassHz]
            same(got, Array(nums(r).dropFirst(2)), "reception \(dial) \(now)")
        }
    }

    // MARK: Voices and the LINE input

    func testVoices() {
        let voices = standIn.voices.map(\.standIn)
        for r in rows("voice") {
            let voice = voices[Int(num(r[0]))]
            let hz = num(r[1]), at = num(r[2])
            same(Voiceprint.syllable(voice, at: at), num(r[3]))
            same(Voiceprint.standInDb(voice, hz: hz, at: at), num(r[4]), "voice dB \(r)")
            same(TuningIn.voicePrint(voice, hz: hz, at: at), num(r[5]), "voice print \(r)")
        }
    }

    func testLineInput() {
        for r in rows("lineMeasure") {
            same(LineInput.measure(standIn, line: optStr(r[0]), hz: num(r[1]), at: num(r[2])), num(r[3]), "line \(r)")
        }
        let expected = Self.golden["lineTrace"] as! [String: Any]
        var trace = AnalyzerTrace(points: 81, rows: 2, center: 0, span: 1)
        var t = Self.goldenTimes[5]
        var finished: [Double] = []
        for _ in 0..<20 {
            t += 1.0 / 60
            finished.append(Double(trace.advanceLine(by: 1.0 / 60, traceMode: .average, now: t,
                                                     transmission: standIn, line: "line-1")))
        }
        same(trace.values, nums(expected["values"]!), "line trace")
        same(trace.sweepAt, num(expected["sweepAt"]!))
        same(finished, nums(expected["finished"]!), "line finished")
    }

    // MARK: The scope

    func testScopeWindows() {
        for r in rows("scopeWindow") {
            var buffer = [Double](repeating: 0, count: 120)
            let idle = ScopeSignal.window(into: &buffer, transmission: standIn, line: optStr(r[0]), playing: true,
                                          startSeconds: num(r[2]), secondsPerSample: 0.0004, clarity: num(r[1]))
            XCTAssertEqual(idle, r[3] as! Bool)
            same(buffer, nums(r[4]), "scope window \(r[0]) \(r[1]) \(r[2])")
        }
        for r in rows("lineSample") {
            same(ScopeSignal.lineSample(standIn, line: "line-1", at: num(r[0])), num(r[1]))
            same(ScopeSignal.lineSample(standIn, line: "line-2", at: num(r[0])), num(r[2]))
        }
        for r in rows("stereo") {
            var left = [Double](repeating: 0, count: 64), right = left
            let idle = ScopeXY.window(left: &left, right: &right, line: "line-1", playing: true,
                                      startSeconds: 3.21, secondsPerSample: 0.0003, clarity: num(r[0]))
            XCTAssertEqual(idle, r[1] as! Bool)
            same(left, nums(r[2]), "left")
            same(right, nums(r[3]), "right")
        }
    }

    func testScopeLooksAndRoll() {
        for r in rows("looks") {
            let c = num(r[0])
            let look = Scope.look(clarity: c, patched: true)
            let expected = r[1] as! [String: Any]
            same([look.picture, look.snow, look.smear, look.jitter, look.rollSpeed, look.color, look.hold],
                 ["picture", "snow", "smear", "jitter", "rollSpeed", "color", "hold"].map { num(expected[$0]!) },
                 "look \(c)")
            let xy = Scope.xyLook(clarity: c, patched: true)
            let expectedXY = r[2] as! [String: Any]
            same([xy.brightness, xy.wobble, xy.grass],
                 ["brightness", "wobble", "grass"].map { num(expectedXY[$0]!) }, "xy look \(c)")
        }
        var roll = 0.3
        var rolls: [Double] = []
        for c in [0, 0.4, 0.9] {
            let look = Scope.look(clarity: c, patched: true)
            for _ in 0..<30 {
                roll = Scope.roll(roll, look: look, dt: 1.0 / 60)
                rolls.append(roll)
            }
        }
        same(rolls, nums(Self.golden["rolls"]!), "rolls")
        for r in rows("beam") {
            same(ScopeXY.beamBrightness(squares: num(r[0])), num(r[1]))
            XCTAssertEqual(Double(ScopeXY.beamLevel(squares: num(r[0]), levels: 4)), num(r[2]))
        }
        for r in rows("across") {
            same(ScopeXY.across(num(r[0]), perDivision: num(r[1]), position: num(r[2])), num(r[3]))
            same(ScopeTrace.depth(num(r[0]), perDivision: num(r[1]), position: num(r[2])), num(r[4]))
        }
    }

    func testScopePanel() {
        var panel = ScopePanelState.initial()
        let knobs = ScopeKnob.allCases
        for (i, r) in rows("panel").enumerated() {
            let knob = knobs[i % knobs.count]
            XCTAssertEqual(knob.rawValue, r[0] as! String)
            panel = panel.turning(knob, by: Int(num(r[1])))
            if i % 7 == 0 { panel = panel.nextMode() }
            XCTAssertEqual(panel.mode.rawValue, r[2] as! String, "step \(i)")
            XCTAssertEqual(knobs.map { panel.label(of: $0) }, r[3] as! [String], "step \(i)")
            same(knobs.map { panel.value(of: $0) }, nums(r[4]), "step \(i)")
            same(panel.triggerLevel, num(r[5]))
        }
        for r in rows("timeLabels") {
            XCTAssertEqual(ScopePanelState.timeLabel(num(r[0])), r[1] as! String)
        }
    }
}
