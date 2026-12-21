import XCTest
@testable import AsunderCore

// Reading SVG files for the scope's XY mode (VectorArt.swift, VectorPath.swift).

final class VectorArtTests: XCTestCase {

    func testReadsTheDrawingAreaFromViewBoxOrElseWidthAndHeight() {
        XCTAssertEqual(VectorArt.box(#"<svg viewBox="0 0 200 100"></svg>"#), VectorBox(x: 0, y: 0, width: 200, height: 100))
        XCTAssertEqual(VectorArt.box(#"<svg width="64px" height="48px"></svg>"#), VectorBox(x: 0, y: 0, width: 64, height: 48))
        XCTAssertNil(VectorArt.box("<svg></svg>"))
    }

    func testTurnsEveryKindOfShapeIntoAPathInOrder() {
        let svg = """
            <svg viewBox="0 0 100 100">
              <!-- <circle cx="1" cy="1" r="1"/> a comment, not drawn -->
              <defs><rect x="0" y="0" width="5" height="5"/></defs>
              <path d="M 10 10 L 90 90" fill="none"/>
              <line x1="0" y1="0" x2="10" y2="20"/>
              <polyline points="0,0 10,0 10,10"/>
              <polygon points="0 0 10 0 10 10"/>
              <rect x="5" y="6" width="10" height="20"/>
              <circle cx="50" cy="50" r="10"/>
              <ellipse cx="50" cy="50" rx="20" ry="10"/>
            </svg>
            """
        XCTAssertEqual(VectorArt.shapes(svg), [
            "M 10 10 L 90 90",
            "M0 0 L10 20",
            "M0 0 L10 0 L10 10",
            "M0 0 L10 0 L10 10 Z",
            "M5 6 H15 V26 H5 Z",
            "M40 50 A10 10 0 1 0 60 50 A10 10 0 1 0 40 50 Z",
            "M30 50 A20 10 0 1 0 70 50 A20 10 0 1 0 30 50 Z",
        ])
    }

    func testDoesntMixUpXWithCxOrRWithRx() {
        XCTAssertEqual(VectorArt.shapes(#"<ellipse cx="5" cy="5" rx="2" ry="1" r="9" x="99"/>"#),
                       ["M3 5 A2 1 0 1 0 7 5 A2 1 0 1 0 3 5 Z"])
    }

    func testSkipsShapesWithNothingToDraw() {
        XCTAssertEqual(VectorArt.shapes(#"<rect width="0" height="5"/><circle r="0"/><path d=""/>"#), [])
    }

    func testReadsAWholeFile() {
        let art = VectorArt(svg: "<svg width='10' height='10'><line x1='0' y1='0' x2='10' y2='10'/></svg>")
        XCTAssertEqual(art.box, VectorBox(x: 0, y: 0, width: 10, height: 10))
        XCTAssertEqual(art.shapes.count, 1)
    }

    // MARK: XY look

    func testNothingPatchedInNoDrawingAllGrass() {
        XCTAssertEqual(Scope.xyLook(clarity: 1, patched: false),
                       ScopeXYLook(brightness: 0, wobble: ScopeTuning.xyWobbleLost, grass: 1))
    }

    func testTunedInBrightSteadyLittleGrass() {
        let look = Scope.xyLook(clarity: 1, patched: true)
        XCTAssertEqual(look.brightness, 1)
        XCTAssertEqual(look.wobble, ScopeTuning.xyWobbleClear, accuracy: 1e-10)
        XCTAssertEqual(look.grass, ScopeTuning.xyGrassClear, accuracy: 1e-10)
    }

    // MARK: Path strokes (new in Swift: SwiftUI can't read "d" strings itself)

    /// Where the pen ends up after a list of strokes.
    func end(_ segments: [VectorSegment]) -> (Double, Double)? {
        switch segments.last {
        case let .move(x, y), let .line(x, y): return (x, y)
        case let .cubic(_, _, _, _, x, y): return (x, y)
        default: return nil
        }
    }

    func testLinesAndRelativeMoves() {
        XCTAssertEqual(VectorPath.segments("M 10 10 L 90 90"), [.move(x: 10, y: 10), .line(x: 90, y: 90)])
        XCTAssertEqual(VectorPath.segments("m10,10 l5-5 h3 v-2 z"),
                       [.move(x: 10, y: 10), .line(x: 15, y: 5), .line(x: 18, y: 5), .line(x: 18, y: 3), .close])
        // Numbers after M with no letter are lines.
        XCTAssertEqual(VectorPath.segments("M0 0 10 0 10 10"), [.move(x: 0, y: 0), .line(x: 10, y: 0), .line(x: 10, y: 10)])
        // Numbers packed tight: "-" and a second "." start new numbers.
        XCTAssertEqual(VectorPath.segments("M.5.5L1e1-2"), [.move(x: 0.5, y: 0.5), .line(x: 10, y: -2)])
    }

    func testCurvesEndWhereTheySay() {
        let c = VectorPath.segments("M0 0 C 10 0 20 10 20 20 S 30 40 40 40 Q 50 40 50 50 T 60 60")
        XCTAssertEqual(c.count, 5)
        XCTAssertEqual(end(c)?.0 ?? 0, 60, accuracy: 1e-9)
        XCTAssertEqual(end(c)?.1 ?? 0, 60, accuracy: 1e-9)
    }

    func testACircleFromTwoArcsComesBackToWhereItStarted() {
        let d = VectorArt.shapes(#"<circle cx="50" cy="50" r="10"/>"#)[0]
        let segments = VectorPath.segments(d)
        XCTAssertEqual(segments.first, .move(x: 40, y: 50))
        XCTAssertEqual(segments.last, .close)
        // Every curve point sits on the circle (within a hair: curves only approximate arcs).
        for segment in segments {
            if case let .cubic(_, _, _, _, x, y) = segment {
                XCTAssertEqual(hypot(x - 50, y - 50), 10, accuracy: 1e-6)
            }
        }
        let curves = segments.filter { if case .cubic = $0 { return true } else { return false } }
        XCTAssertEqual(curves.count, 4)  // two half-circles, each cut into two quarter turns
    }

    func testABrokenPathKeepsWhatItCouldRead() {
        XCTAssertEqual(VectorPath.segments("M 1 2 L 3 ? L 5 6"), [.move(x: 1, y: 2)])
        XCTAssertEqual(VectorPath.segments(""), [])
    }
}
