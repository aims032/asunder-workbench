import XCTest
@testable import AsunderCore

// The cord board's arithmetic (CordBoard.swift).

final class CordBoardTests: XCTestCase {
    let inputs = ["analyzer", "scope", "ear"]
    let outputs = ["line-1", "line-2", "line-3", "line-4", "line-5", "line-6"]
    // A board 240 wide: six lines, so jacks are 40 apart. Two holes per line.
    let g = CordBoardGeometry(width: 240, height: 400, lines: 6, holesPerLine: 2, cords: 3)
    let nobody = [-1, -1, -1]

    func seats(_ cables: [String: String], _ previous: [Int] = []) -> [Int] {
        CordBoard.seats(cables: cables, inputs: inputs, outputs: outputs, previous: previous, holesPerLine: 2)
    }

    func testJacksAreLaidOutOneColumnPerLineEvenlySpaced() {
        XCTAssertEqual(g.jackCount, 12)
        XCTAssertEqual(g.pitch, 40)
        XCTAssertEqual(g.jackX(0), 20)
        XCTAssertEqual(g.jackX(2), 60)  // line 2, first hole
        XCTAssertEqual(g.jackY(3) - g.jackY(2), 40)  // second hole is one step down
        XCTAssertEqual(g.line(ofJack: 11), 5)
    }

    func testEverythingFitsInsideTheBoard() {
        for jack in 0..<g.jackCount {
            XCTAssertGreaterThan(g.jackX(jack), 0)
            XCTAssertLessThan(g.jackX(jack), g.width)
            XCTAssertGreaterThan(g.jackY(jack), 0)
            XCTAssertLessThan(g.jackY(jack), g.homeY)
        }
        XCTAssertLessThan(g.homeY, g.height)
        XCTAssertEqual(g.homeX(cord: 0), 40)
        XCTAssertEqual(g.homeX(cord: 2), 200)
    }

    func testAnUnpluggedCordRestsInTheShelfAPluggedOneInItsJack() {
        XCTAssertEqual(g.restX(seats: nobody, cord: 1), g.homeX(cord: 1))
        XCTAssertEqual(g.restY(seats: nobody, cord: 1), g.homeY)
        XCTAssertEqual(g.restX(seats: [-1, 4, -1], cord: 1), g.jackX(4))
        XCTAssertEqual(g.restY(seats: [-1, 4, -1], cord: 1), g.jackY(4))
    }

    func testSeatsAPatchedCordTakesTheFirstHoleOnItsLine() {
        XCTAssertEqual(seats([:]), [-1, -1, -1])
        XCTAssertEqual(seats(["analyzer": "line-2"]), [2, -1, -1])
    }

    func testSeatsTwoCordsOnOneLineGetAHoleEach() {
        XCTAssertEqual(seats(["analyzer": "line-2", "ear": "line-2"]), [2, -1, 3])
    }

    func testSeatsACordKeepsTheHoleItWasInWhileItStaysOnThatLine() {
        // The ear was in the second hole of line 2; the analyzer joins it.
        XCTAssertEqual(seats(["analyzer": "line-2", "ear": "line-2"], [-1, -1, 3]), [2, -1, 3])
        // The analyzer moves to line 5; the ear doesn't shuffle up.
        XCTAssertEqual(seats(["analyzer": "line-5", "ear": "line-2"], [2, -1, 3]), [8, -1, 3])
    }

    func testSeatsMoreCordsThanHolesShareTheLastHoleInsteadOfVanishing() {
        XCTAssertEqual(seats(["analyzer": "line-1", "scope": "line-1", "ear": "line-1"]), [0, 1, 1])
    }

    func testAPlugNearAnEmptyJackSnapsToItAndFarFromAnyItDoesNot() {
        XCTAssertEqual(g.nearestFreeJack(x: g.jackX(5) + 6, y: g.jackY(5) - 6, seats: nobody, cord: 0), 5)
        XCTAssertNil(g.nearestFreeJack(x: 120, y: g.homeY, seats: nobody, cord: 0))
    }

    func testAPlugWontGoIntoAJackAnotherCordIsInButCanGoBackIntoItsOwn() {
        let taken = [5, -1, -1]
        XCTAssertNotEqual(g.nearestFreeJack(x: g.jackX(5), y: g.jackY(5), seats: taken, cord: 1), 5)
        XCTAssertEqual(g.nearestFreeJack(x: g.jackX(5), y: g.jackY(5), seats: taken, cord: 0), 5)
    }

    func testATouchPicksUpTheNearestPlugWhereverThatPlugIs() {
        XCTAssertEqual(g.nearestPlug(x: g.homeX(cord: 2) + 5, y: g.homeY - 5, seats: nobody), 2)
        XCTAssertEqual(g.nearestPlug(x: g.jackX(7), y: g.jackY(7), seats: [-1, 7, -1]), 1)
        XCTAssertNil(g.nearestPlug(x: g.jackX(7), y: g.jackY(7), seats: nobody))
    }

    func testACordHangsLowerWhenItsEndsAreCloseThanWhenItIsPulledFar() {
        let near = g.sag(ax: 40, ay: 360, bx: 60, by: 300)
        let far = g.sag(ax: 40, ay: 360, bx: 220, by: 50)
        XCTAssertGreaterThan(near, far)
        XCTAssertGreaterThanOrEqual(far, 0)
    }

    func testABoardWithNoRoomYetGivesZerosNotErrors() {
        let empty = CordBoardGeometry(width: 0, height: 0, lines: 6, holesPerLine: 2, cords: 3)
        XCTAssertEqual(empty.sag(ax: 0, ay: 0, bx: 0, by: 0), 0)
        XCTAssertNil(empty.nearestPlug(x: 0, y: 0, seats: nobody))  // nothing to grab yet
    }

    // MARK: Where the jacks sit

    func testOnATallBoardTheJacksSitAFixedReachAboveTheShelf() {
        let tall = CordBoardGeometry(width: 240, height: 800, lines: 6, holesPerLine: 2, cords: 3)
        XCTAssertEqual(tall.homeY - tall.jackY(1), DeskTuning.shelfGap * tall.pitch, accuracy: 0.01)
    }

    func testOnAShortBoardTheJacksStopAtTheTopInsteadOfGoingOffIt() {
        let short = CordBoardGeometry(width: 240, height: 200, lines: 6, holesPerLine: 2, cords: 3)
        XCTAssertGreaterThan(short.jackY(0), 0)
    }
}
