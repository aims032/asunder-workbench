import XCTest
@testable import AsunderCore

// The live print-out and its tape (LivePrint.swift).

final class LivePrintTests: XCTestCase {

    let slip = Printout(id: "test", transmission: 0, arrivedAtSeconds: 0, lines: [
        PrintoutLine(text: "HEADER"),
        PrintoutLine(text: "abcdefghij", atSeconds: 2),
        PrintoutLine(text: "klmnop", atSeconds: 5),
    ])

    // MARK: The tape

    func testAFreshTapeIsAtZeroAndMovesWithTheClock() {
        let tape = Tape.start(now: 1000)
        XCTAssertEqual(tape.seconds(duration: 16, now: 1000), 0)
        XCTAssertEqual(tape.seconds(duration: 16, now: 1003.5), 3.5)
    }

    func testItLoopsAtTheEnd() {
        XCTAssertEqual(Tape.start(now: 1000).seconds(duration: 16, now: 1018), 2)
    }

    func testThePaperOnlyEverGetsFurther() {
        var tape = Tape.start(now: 1000).advanced(duration: 16, now: 1006)
        XCTAssertEqual(tape.printedThroughSeconds, 6)
        tape = tape.jumped(now: 1006, to: 2)  // back to 2 s
        XCTAssertEqual(tape.seconds(duration: 16, now: 1006), 2)
        tape = tape.advanced(duration: 16, now: 1007)
        XCTAssertEqual(tape.lastSeconds, 3)
        XCTAssertEqual(tape.printedThroughSeconds, 6)
    }

    func testAJumpCantGoPastWhatsPrinted() {
        let tape = Tape.start(now: 1000).advanced(duration: 16, now: 1004).jumped(now: 1004, to: 12)
        XCTAssertEqual(tape.seconds(duration: 16, now: 1004), 4)
    }

    func testOnceTheTapeLoopsByItselfEverythingIsPrinted() {
        let tape = Tape.start(now: 1000).advanced(duration: 16, now: 1015).advanced(duration: 16, now: 1017)
        XCTAssertEqual(tape.printedThroughSeconds, 16)
        XCTAssertEqual(tape.lastSeconds, 1)
    }

    // MARK: The paper

    func testALineWithNoTimeIsThereFromTheStartTheRestWaitTheirTurn() {
        XCTAssertEqual(LivePrint.shown(slip, through: 0, charsPerSecond: 4), ["HEADER", "", ""])
    }

    func testALineTypesOutAtTheSetSpeedFromTheMomentItStarts() {
        XCTAssertEqual(LivePrint.shown(slip, through: 3, charsPerSecond: 4), ["HEADER", "abcd", ""])
        XCTAssertEqual(LivePrint.shown(slip, through: 5.5, charsPerSecond: 4), ["HEADER", "abcdefghij", "kl"])
        XCTAssertEqual(LivePrint.shown(slip, through: 100, charsPerSecond: 4), ["HEADER", "abcdefghij", "klmnop"])
    }

    func testTheNowMarkSitsOnTheLastLineThatHasStarted() {
        XCTAssertNil(LivePrint.nowLine(slip, at: 1))
        XCTAssertEqual(LivePrint.nowLine(slip, at: 2), 1)
        XCTAssertEqual(LivePrint.nowLine(slip, at: 4.9), 1)
        XCTAssertEqual(LivePrint.nowLine(slip, at: 9), 2)
    }

    func testTimeStampsReadAsMinutesAndSeconds() {
        XCTAssertEqual(LivePrint.stamp(0.5), "00:00")
        XCTAssertEqual(LivePrint.stamp(67.9), "01:07")
        XCTAssertEqual(LivePrint.stamp(600), "10:00")
    }

    func testTheStandInTransmissionPrintsOneLinePerScriptLineInOrder() {
        let made = Transmission.standIn.printout(arrivedAt: 0)
        let end = Transmission.standIn.durationSeconds
        XCTAssertTrue(LivePrint.shown(made, through: end, charsPerSecond: 1000).allSatisfy { !$0.isEmpty })
        XCTAssertEqual(LivePrint.nowLine(made, at: end), made.lines.count - 1)
    }
}
