import XCTest
@testable import AsunderCore

// The transmission file format (Transmission.swift).

final class TransmissionTests: XCTestCase {
    let lines = SwitchboardLayout.standard.outputs

    /// A small, valid transmission to break in different ways.
    func sample() -> Transmission {
        Transmission(id: "t", number: 1, durationSeconds: 10, voices: [
            TransmissionVoice(id: "voice-1", audioFile: nil, standIn: StandInVoice(pitchHz: 110, formantsHz: [600], breath: 0.2)),
            TransmissionVoice(id: "voice-2", audioFile: nil, standIn: StandInVoice(pitchHz: 200, formantsHz: [800], breath: 0.2)),
        ], script: [
            ScriptLine(atSeconds: 1, endSeconds: 4, line: "line-1", voice: "voice-1", text: "[TRANSMISSION TEXT: Evan]", note: "click"),
            ScriptLine(atSeconds: 3, endSeconds: 6, line: "line-1", voice: "voice-2", text: "[TRANSMISSION TEXT: Evan]"),
            ScriptLine(atSeconds: 7, endSeconds: 9, line: "line-2", voice: "voice-1", text: "[TRANSMISSION TEXT: Evan]"),
        ])
    }

    func testTheStandInAndTheSampleHaveNoProblems() {
        XCTAssertEqual(Transmission.standIn.problems(lines: lines), [])
        XCTAssertEqual(sample().problems(lines: lines), [])
    }

    func testTheStandInHoldsNoWordsOfItsOwn() {
        for entry in Transmission.standIn.script {
            XCTAssertEqual(entry.text, "[TRANSMISSION TEXT: Evan]")
        }
    }

    func testProblemsAreNamedInPlainWords() {
        var t = sample()
        t.script[0].voice = "nobody"
        t.script[1].line = "line-99"
        t.script[2].endSeconds = 99
        let problems = t.problems(lines: lines)
        XCTAssertTrue(problems.contains("script line 1: there is no voice called nobody"))
        XCTAssertTrue(problems.contains("script line 2: there is no phone line called line-99"))
        XCTAssertTrue(problems.contains("script line 3: it runs outside the transmission"))
    }

    func testOutOfOrderLinesBackwardsLinesAndTwinVoicesAreCaught() {
        var t = sample()
        t.script[2].atSeconds = 0.5
        t.script[0].endSeconds = 0
        t.voices[1].id = "voice-1"
        let problems = t.problems(lines: lines)
        XCTAssertTrue(problems.contains("script line 3: it starts before the line above it"))
        XCTAssertTrue(problems.contains("script line 1: it must end after it starts"))
        XCTAssertTrue(problems.contains("two voices are both called voice-1"))
    }

    func testWhoIsOnALineAtAMoment() {
        let t = sample()
        XCTAssertEqual(t.voicesOn(line: "line-1", at: 0), [])
        XCTAssertEqual(t.voicesOn(line: "line-1", at: 2), ["voice-1"])
        XCTAssertEqual(t.voicesOn(line: "line-1", at: 3.5), ["voice-1", "voice-2"])  // talking over each other
        XCTAssertEqual(t.voicesOn(line: "line-1", at: 5), ["voice-2"])
        XCTAssertEqual(t.voicesOn(line: "line-2", at: 5), [])
        XCTAssertEqual(t.voicesOn(line: "line-2", at: 8), ["voice-1"])
        XCTAssertEqual(t.voicesOn(line: "line-1", at: 4), ["voice-2"])  // a line ends just before its end time
    }

    func testThePrintoutHasOneTimedLinePerScriptLineWithSoundNotes() {
        let printout = sample().printout(arrivedAt: 1234)
        XCTAssertEqual(printout.id, "t")
        XCTAssertEqual(printout.transmission, 1)
        XCTAssertEqual(printout.arrivedAtSeconds, 1234)
        XCTAssertEqual(printout.lines.map(\.atSeconds), [1, 3, 7])
        XCTAssertEqual(printout.lines[0].text, "line-1 · voice-1 · [TRANSMISSION TEXT: Evan] [click]")
        XCTAssertEqual(printout.lines[2].text, "line-2 · voice-1 · [TRANSMISSION TEXT: Evan]")
    }
}
