import Foundation

// THE CORD BOARD: where the jacks and cords sit on the desk, and what a
// finger dragging a plug is closest to. Pure arithmetic, no screen: the desk
// screen draws it and follows the finger.
//
// The look is the 1940s operator's board (Evan, Nov 23, final): cords come up
// out of the desk shelf at the bottom, and you pull a plug up and push it
// into a jack above.
//
// How it maps onto the switchboard (Switchboard.swift):
//   each CORD is one of the board's INPUTS (an instrument: analyzer, scope, ear)
//   each column of JACKS is one of the board's OUTPUTS (a phone line)
// So plugging the analyzer's cord into line 2 is the change
//   .patch(from: "line-2", to: "analyzer")
// and pulling it out and letting go is .unpatch(to: "analyzer").
//
// A line has DeskTuning.jacksPerLine holes, so more than one instrument can
// listen to the same line. Which HOLE a cord is in is only a picture detail
// (the "seat"); the switchboard itself only knows which line.
//
// Jacks are numbered in one run: jack = line * holesPerLine + hole.
// A seat of -1 means the cord is resting in the shelf, not plugged in.

/// The measurements of one board, worked out from the space it has.
public struct CordBoardGeometry: Equatable {
    public var width: Double
    public var height: Double
    /// How many phone lines (columns of jacks).
    public var lines: Int
    /// How many holes each line has.
    public var holesPerLine: Int
    /// How many cords.
    public var cords: Int
    /// The distance from one jack to the next, across and down.
    public var pitch: Double
    /// How big a jack hole is drawn.
    public var jackRadius: Double
    /// The y of the first row of jacks.
    public var jackTop: Double
    /// The y of the shelf the cords rest in.
    public var homeY: Double

    /// Lay a board out in a space `width` by `height` points.
    public init(width: Double, height: Double, lines: Int, holesPerLine: Int, cords: Int) {
        let pitch = lines > 0 ? width / Double(lines) : 0
        // The shelf sits at the bottom, in reach of a thumb. The jacks sit
        // DeskTuning.shelfGap spacings above it, or at the top of the space if the
        // board is too short for that.
        let homeY = height - DeskTuning.boardLabelSpace - pitch * 0.5
        let highest = DeskTuning.boardLabelSpace + pitch * 0.5
        let wanted = homeY - (DeskTuning.shelfGap + Double(holesPerLine) - 1) * pitch
        self.width = width
        self.height = height
        self.lines = lines
        self.holesPerLine = holesPerLine
        self.cords = cords
        self.pitch = pitch
        self.jackRadius = pitch * DeskTuning.jackSize * 0.5
        self.jackTop = max(highest, wanted)
        self.homeY = homeY
    }

    /// How many jacks the board has in all.
    public var jackCount: Int { lines * holesPerLine }

    /// Which line (column) a jack belongs to.
    public func line(ofJack jack: Int) -> Int { jack / holesPerLine }

    /// The middle of a jack, across.
    public func jackX(_ jack: Int) -> Double { (Double(line(ofJack: jack)) + 0.5) * pitch }

    /// The middle of a jack, down.
    public func jackY(_ jack: Int) -> Double { jackTop + Double(jack % holesPerLine) * pitch }

    /// Where a cord comes out of the shelf, across. (Down is `homeY`.)
    public func homeX(cord: Int) -> Double {
        cords > 0 ? ((Double(cord) + 0.5) * width) / Double(cords) : 0
    }

    /// Where a cord's plug sits when nobody is holding it, across.
    public func restX(seats: [Int], cord: Int) -> Double {
        let seat = seats[cord]
        return seat >= 0 ? jackX(seat) : homeX(cord: cord)
    }

    /// Where a cord's plug sits when nobody is holding it, down.
    public func restY(seats: [Int], cord: Int) -> Double {
        let seat = seats[cord]
        return seat >= 0 ? jackY(seat) : homeY
    }

    /// The empty jack closest to a point, or nil if none is within
    /// DeskTuning.cordSnapReach. The hole `cord` itself is sitting in counts as
    /// empty (you can put a plug back where it came from).
    public func nearestFreeJack(x: Double, y: Double, seats: [Int], cord: Int) -> Int? {
        var best: Int?
        var bestDistance = pitch * DeskTuning.cordSnapReach
        for jack in 0..<jackCount {
            if let holder = seats.firstIndex(of: jack), holder != cord { continue }
            let distance = hypot(x - jackX(jack), y - jackY(jack))
            if distance <= bestDistance {
                best = jack
                bestDistance = distance
            }
        }
        return best
    }

    /// The cord whose plug is closest to a touch, or nil if the touch isn't within
    /// DeskTuning.cordGrabReach of any plug.
    public func nearestPlug(x: Double, y: Double, seats: [Int]) -> Int? {
        var best: Int?
        var bestDistance = pitch * DeskTuning.cordGrabReach
        for cord in 0..<cords {
            let distance = hypot(x - restX(seats: seats, cord: cord), y - restY(seats: seats, cord: cord))
            if distance <= bestDistance {
                best = cord
                bestDistance = distance
            }
        }
        return best
    }

    /// How far a cord droops below the straight line between its two ends, in
    /// points. A cord has a fixed amount of slack, so it hangs lowest when the
    /// ends are close together and pulls nearly straight when they are far apart.
    public func sag(ax: Double, ay: Double, bx: Double, by: Double) -> Double {
        let far = hypot(width, height)
        guard far > 0 else { return 0 }
        let stretched = min(1, hypot(bx - ax, by - ay) / far)
        return pitch * DeskTuning.cordSlack * (1 - stretched)
    }
}

public enum CordBoard {

    /// Which hole each cord sits in, worked out from the switchboard's cables.
    ///
    /// `cables` is the switchboard's own record (input -> output). `inputs` are
    /// the cords in order and `outputs` the lines in order. A cord that is still
    /// on the line it was on last time keeps its hole (`previous`), so nothing
    /// jumps about; otherwise it takes the first empty hole on its line. If a line
    /// somehow has more cords than holes (only a loaded board could do that), the
    /// extras share the last hole rather than being lost.
    public static func seats(cables: [String: String], inputs: [String], outputs: [String],
                             previous: [Int], holesPerLine: Int) -> [Int] {
        // Which line each cord is plugged into (-1 = none).
        func lineOf(_ cord: Int) -> Int {
            guard let output = cables[inputs[cord]] else { return -1 }
            return outputs.firstIndex(of: output) ?? -1
        }
        var seats: [Int] = []
        // First pass: cords that can stay exactly where they were.
        for cord in inputs.indices {
            let line = lineOf(cord)
            let was = cord < previous.count ? previous[cord] : -1
            let stays = line >= 0 && was >= 0 && was / holesPerLine == line && !seats.contains(was)
            seats.append(stays ? was : -1)
        }
        // Second pass: everyone else takes the first empty hole on their line.
        for cord in inputs.indices {
            let line = lineOf(cord)
            if line < 0 || seats[cord] >= 0 { continue }
            var seat = line * holesPerLine + holesPerLine - 1
            for hole in 0..<holesPerLine where !seats.contains(line * holesPerLine + hole) {
                seat = line * holesPerLine + hole
                break
            }
            seats[cord] = seat
        }
        return seats
    }
}
