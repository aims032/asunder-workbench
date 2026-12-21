import XCTest
@testable import AsunderCore

// The switchboard (Switchboard.swift).

final class SwitchboardTests: XCTestCase {
    let layout = SwitchboardLayout.standard

    /// The board after a change, failing the test if the change was refused.
    func apply(_ change: SwitchboardChange, to board: SwitchboardState,
               file: StaticString = #filePath, line: UInt = #line) -> SwitchboardState {
        switch board.applying(change, layout: layout) {
        case .success(let next): return next
        case .failure(let refusal):
            XCTFail("refused: \(refusal.reason)", file: file, line: line)
            return board
        }
    }

    func refused(_ change: SwitchboardChange, _ board: SwitchboardState) -> Bool {
        if case .failure = board.applying(change, layout: layout) { return true }
        return false
    }

    func testAnEmptyBoardHasNoCablesAndEveryKnobInTheMiddle() {
        let board = SwitchboardState.empty(layout)
        XCTAssertEqual(board.cableCount, 0)
        for name in layout.controls {
            XCTAssertEqual(board.controls[name], 0.5)
        }
    }

    func testPatchPlugsAnOutputIntoAnInput() {
        let board = apply(.patch(from: "line-1", to: "scope"), to: .empty(layout))
        XCTAssertEqual(board.cables["scope"], "line-1")
    }

    func testOneOutputCanFeedManyInputs() {
        var board = apply(.patch(from: "line-1", to: "analyzer"), to: .empty(layout))
        board = apply(.patch(from: "line-1", to: "scope"), to: board)
        XCTAssertEqual(board.cableCount, 2)
    }

    func testANewCableIntoABusyInputReplacesTheOldOne() {
        var board = apply(.patch(from: "line-1", to: "analyzer"), to: .empty(layout))
        board = apply(.patch(from: "line-3", to: "analyzer"), to: board)
        XCTAssertEqual(board.cables["analyzer"], "line-3")
        XCTAssertEqual(board.cableCount, 1)
    }

    func testUnpatchPullsTheCableOut() {
        var board = apply(.patch(from: "line-1", to: "analyzer"), to: .empty(layout))
        board = apply(.unpatch(to: "analyzer"), to: board)
        XCTAssertEqual(board.cableCount, 0)
    }

    func testWrongWayOrUnknownJacksAreRefused() {
        let board = SwitchboardState.empty(layout)
        XCTAssertTrue(refused(.patch(from: "analyzer", to: "scope"), board))
        XCTAssertTrue(refused(.patch(from: "line-1", to: "line-2"), board))
        XCTAssertTrue(refused(.unpatch(to: "nowhere"), board))
        XCTAssertTrue(refused(.set(control: "nope", value: 1), board))
    }

    func testSetTurnsAKnobAndKeepsItBetweenZeroAndOne() {
        var board = apply(.set(control: "knob-1", value: 0.8), to: .empty(layout))
        XCTAssertEqual(board.controls["knob-1"], 0.8)
        board = apply(.set(control: "knob-1", value: 7), to: board)
        XCTAssertEqual(board.controls["knob-1"], 1)
        board = apply(.set(control: "knob-1", value: .nan), to: board)
        XCTAssertEqual(board.controls["knob-1"], 0)
    }

    func testLoadReplacesTheWholeBoardAndRefusesOneThatDoesNotFit() {
        let saved = SwitchboardState(cables: ["ear": "line-2"], controls: ["knob-2": 0.1])
        let board = apply(.load(saved), to: .empty(layout))
        XCTAssertEqual(board.cables, ["ear": "line-2"])
        XCTAssertEqual(board.controls["knob-2"], 0.1)
        XCTAssertEqual(board.controls["knob-1"], 0.5)
        let bad = SwitchboardState(cables: ["nowhere": "line-1"], controls: [:])
        XCTAssertTrue(refused(.load(bad), board))
    }

    func testAChangeNeverEditsTheOldBoard() {
        let before = SwitchboardState.empty(layout)
        _ = before.applying(.patch(from: "line-1", to: "analyzer"), layout: layout)
        XCTAssertEqual(before.cableCount, 0)
    }
}
