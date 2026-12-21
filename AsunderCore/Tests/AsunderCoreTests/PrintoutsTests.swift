import XCTest
@testable import AsunderCore

// The printer's log (Printouts.swift).

final class PrintoutsTests: XCTestCase {

    /// A print-out with placeholder words, for testing.
    func slip(_ id: String, _ transmission: Int, _ arrivedAt: Double) -> Printout {
        Printout(id: id, transmission: transmission, arrivedAtSeconds: arrivedAt,
                 lines: [PrintoutLine(text: "[TRANSMISSION TEXT: Evan]")])
    }

    func testANewPrintoutIsAddedAndCountsAsUnread() {
        let (log, isNew) = PrinterLog().adding(slip("a", 1, 100))
        XCTAssertTrue(isNew)
        XCTAssertEqual(log.printouts.count, 1)
        XCTAssertEqual(log.unreadCount, 1)
    }

    func testTheSamePrintoutTwiceIsOnlyKeptOnce() {
        let first = PrinterLog().adding(slip("a", 1, 100)).log
        let second = first.adding(slip("a", 1, 100))
        XCTAssertFalse(second.isNew)
        XCTAssertEqual(second.log.printouts.count, 1)
    }

    func testTheLogStaysInArrivalOrderEvenIfSlipsComeInLate() {
        var log = PrinterLog().adding(slip("late", 2, 200)).log
        log = log.adding(slip("early", 1, 100)).log
        XCTAssertEqual(log.printouts.map(\.id), ["early", "late"])
        XCTAssertEqual(log.newestFirst.map(\.id), ["late", "early"])
    }

    func testMarkingReadLowersTheUnreadCountAndOnlyOnce() {
        var log = PrinterLog().adding(slip("a", 1, 100)).log
        log = log.adding(slip("b", 2, 200)).log
        log = log.markingRead("a").markingRead("a")
        XCTAssertTrue(log.isRead("a"))
        XCTAssertEqual(log.readIds, ["a"])
        XCTAssertEqual(log.unreadCount, 1)
    }

    func testMarkingAPrintoutThatIsNotThereChangesNothing() {
        XCTAssertEqual(PrinterLog().markingRead("nope"), PrinterLog())
    }

    func testTheOldestSlipsFallOffPastPrinterKeeps() {
        var log = PrinterLog()
        for i in 0..<(DeskTuning.printerKeeps + 3) {
            log = log.adding(slip("p\(i)", 1, Double(i))).log
        }
        XCTAssertEqual(log.printouts.count, DeskTuning.printerKeeps)
        XCTAssertEqual(log.printouts[0].id, "p3")
    }

    func testTheCueOnlyPlaysFromCueFromTransmissionOn() {
        let from = DeskTuning.cueFromTransmission
        XCTAssertFalse(slip("a", from - 1, 0).shouldCue)
        XCTAssertEqual(slip("b", from, 0).shouldCue, DeskTuning.cueEnabled)
    }

    func testASavedLogReadsBackTheSame() {
        let log = PrinterLog().adding(slip("a", 1, 100)).log.markingRead("a")
        XCTAssertEqual(PrinterLog.fromText(log.toText()), log)
    }

    func testAMissingOrBrokenSaveGivesAnEmptyLog() {
        XCTAssertEqual(PrinterLog.fromText(nil), PrinterLog())
        XCTAssertEqual(PrinterLog.fromText("not json"), PrinterLog())
        XCTAssertEqual(PrinterLog.fromText(#"{"version":999,"printouts":[],"readIds":[],"closesById":{}}"#), PrinterLog())
    }

    // MARK: The fading paper

    /// Close the app this many times.
    func closeTimes(_ log: PrinterLog, _ times: Int) -> PrinterLog {
        var log = log
        for _ in 0..<times { log = log.afterClose() }
        return log
    }

    func testAFreshSlipHasFullInkAndNoCloses() {
        let log = PrinterLog().adding(slip("a", 1, 100)).log
        XCTAssertEqual(log.closes("a"), 0)
        XCTAssertEqual(log.ink("a"), 1)
    }

    func testEachCloseFadesEverySlipALittleNeverBelowTheFloor() {
        var log = PrinterLog().adding(slip("a", 1, 100)).log
        var before = log.ink("a")
        for close in 1..<DeskTuning.fadeCloses {
            log = log.afterClose()
            let ink = log.ink("a")
            XCTAssertEqual(log.closes("a"), close)
            XCTAssertLessThan(ink, before)
            XCTAssertGreaterThanOrEqual(ink, DeskTuning.fadeFloor - 1e-12)
            before = ink
        }
    }

    func testASlipIsStillThereOneCloseBeforeFadeClosesAndGoneAtIt() {
        let fresh = PrinterLog().adding(slip("a", 1, 100)).log.markingRead("a")
        let almost = closeTimes(fresh, DeskTuning.fadeCloses - 1)
        XCTAssertEqual(almost.printouts.count, 1)
        XCTAssertEqual(almost.afterClose(), PrinterLog())
    }

    func testAReprintGoesBackToFullInkStaysReadAndIsNotNew() {
        var log = PrinterLog().adding(slip("a", 1, 100)).log
        log = closeTimes(log.markingRead("a"), 20)
        let reprint = log.adding(slip("a", 1, 100))
        XCTAssertFalse(reprint.isNew)
        XCTAssertEqual(reprint.log.printouts.count, 1)
        XCTAssertEqual(reprint.log.closes("a"), 0)
        XCTAssertEqual(reprint.log.ink("a"), 1)
        XCTAssertTrue(reprint.log.isRead("a"))
        // And it lasts a full 33 closes again from here.
        XCTAssertEqual(closeTimes(reprint.log, DeskTuning.fadeCloses - 1).printouts.count, 1)
    }

    func testSlipsFadeOnTheirOwnCounts() {
        var log = closeTimes(PrinterLog().adding(slip("old", 1, 100)).log, 5)
        log = log.adding(slip("new", 2, 200)).log.afterClose()
        XCTAssertEqual(log.closes("old"), 6)
        XCTAssertEqual(log.closes("new"), 1)
    }

    func testTheFadeCountsAreSavedToo() {
        let log = closeTimes(PrinterLog().adding(slip("a", 1, 100)).log, 3)
        XCTAssertEqual(PrinterLog.fromText(log.toText()).closes("a"), 3)
    }
}
