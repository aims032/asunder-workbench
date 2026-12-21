import XCTest
@testable import AsunderCore

final class AnalyzerControlsTests: XCTestCase {
    func testOpensOnTheStartSpanWithAutoRbw() {
        let panel = AnalyzerPanelState()
        XCTAssertEqual(panel.span, AnalyzerTuning.startSpan)
        XCTAssertNil(panel.rbwIndex)
        XCTAssertEqual(panel.rbw, Analyzer.autoRbw(span: panel.span))
    }

    func testClockwiseWidensTheSpanAndStopsAtTheEnd() {
        var panel = AnalyzerPanelState()
        for _ in 0..<20 { panel = panel.knobStep(1) }
        XCTAssertEqual(panel.span, AnalyzerTuning.spanSteps[0])
        XCTAssertFalse(panel.knobStep(1).knobChanged(from: panel))
    }

    func testTurningRbwTakesItOffAutoFromWhereAutoWas() {
        let panel = AnalyzerPanelState().pressing(.rbw)
        let auto = panel.rbw
        let stepped = panel.knobStep(1)
        XCTAssertNotNil(stepped.rbwIndex)
        XCTAssertGreaterThan(stepped.rbw, auto)
        // Pressing RBW again while active goes back to Auto.
        XCTAssertNil(stepped.pressing(.rbw).rbwIndex)
    }

    func testReferenceLevelIsClamped() {
        var panel = AnalyzerPanelState().pressing(.reference)
        for _ in 0..<100 { panel = panel.knobStep(1) }
        XCTAssertEqual(panel.referenceDb, AnalyzerTuning.highestReferenceDb)
    }

    func testKeysCycle() {
        let panel = AnalyzerPanelState()
        XCTAssertEqual(panel.nextTraceMode().traceMode, .average)
        XCTAssertEqual(panel.nextTraceMode().nextTraceMode().nextTraceMode().traceMode, .clearWrite)
        XCTAssertEqual(panel.nextView().view, .trace)
        XCTAssertEqual(panel.nextInput().input, .line)
        XCTAssertEqual(panel.nextInput().nextInput().input, .band)
    }

    func testLabels() {
        XCTAssertEqual(AnalyzerLabels.hz(730), "730 Hz")
        XCTAssertEqual(AnalyzerLabels.hz(1_250_000), "1.25 MHz")
        XCTAssertEqual(AnalyzerLabels.hz(0), "0 Hz")
        XCTAssertEqual(AnalyzerLabels.span(1), "Full")
        XCTAssertEqual(AnalyzerLabels.span(0.1), "27.0 MHz")
        XCTAssertEqual(AnalyzerLabels.seconds(0.061), "61 ms")
        XCTAssertEqual(AnalyzerLabels.seconds(2), "2.0 s")
    }
}
