import Foundation

// VECTOR PATH: turns an SVG path "d" string (see VectorArt.swift) into plain
// strokes: move, line, curve, close. SwiftUI can't read "d" strings itself,
// so the scope's XY screen draws these instead.
//
// The "d" language in one breath: a letter, then numbers. M moves the pen,
// L draws a line, H and V draw flat and upright lines, C and S draw curves
// with two handles, Q and T curves with one handle, A an arc of an ellipse,
// Z closes the shape. A capital letter means "to this point on the page", a
// small letter means "this far from where the pen is". Every curve and arc
// comes out here as a curve with two handles (a "cubic"), the one kind of
// curve SwiftUI's Path draws directly.

/// One stroke of the pen.
public enum VectorSegment: Equatable {
    case move(x: Double, y: Double)
    case line(x: Double, y: Double)
    /// A curve to (x, y), pulled toward two handles.
    case cubic(c1x: Double, c1y: Double, c2x: Double, c2y: Double, x: Double, y: Double)
    case close
}

public enum VectorPath {

    /// The strokes in a path "d" string. Anything it can't read ends the path
    /// there (what was read so far is kept), so a slightly broken file still draws.
    public static func segments(_ d: String) -> [VectorSegment] {
        var reader = Reader(text: Array(d.utf8))
        var out: [VectorSegment] = []
        var x = 0.0, y = 0.0              // where the pen is
        var startX = 0.0, startY = 0.0    // where this shape began (for Z)
        var lastHandleX = 0.0, lastHandleY = 0.0  // the previous curve's second handle (for S and T)
        var lastCommand: UInt8 = 0
        var command: UInt8 = 0

        while true {
            if let letter = reader.letter() {
                command = letter
            } else if command == 0 || reader.atEnd {
                break
            }
            // After M, more numbers without a letter mean L (after m, l).
            let relative = command >= 97  // small letters are relative
            let base = relative ? (x: x, y: y) : (x: 0.0, y: 0.0)
            switch command | 0x20 {  // | 0x20 turns any letter small
            case UInt8(ascii: "m"):
                guard let p = reader.pair() else { return out }
                x = base.x + p.0; y = base.y + p.1
                startX = x; startY = y
                out.append(.move(x: x, y: y))
                command = relative ? UInt8(ascii: "l") : UInt8(ascii: "L")
            case UInt8(ascii: "l"):
                guard let p = reader.pair() else { return out }
                x = base.x + p.0; y = base.y + p.1
                out.append(.line(x: x, y: y))
            case UInt8(ascii: "h"):
                guard let v = reader.number() else { return out }
                x = (relative ? x : 0) + v
                out.append(.line(x: x, y: y))
            case UInt8(ascii: "v"):
                guard let v = reader.number() else { return out }
                y = (relative ? y : 0) + v
                out.append(.line(x: x, y: y))
            case UInt8(ascii: "c"):
                guard let a = reader.pair(), let b = reader.pair(), let e = reader.pair() else { return out }
                let c1 = (base.x + a.0, base.y + a.1), c2 = (base.x + b.0, base.y + b.1)
                x = base.x + e.0; y = base.y + e.1
                out.append(.cubic(c1x: c1.0, c1y: c1.1, c2x: c2.0, c2y: c2.1, x: x, y: y))
                lastHandleX = c2.0; lastHandleY = c2.1
            case UInt8(ascii: "s"):
                guard let b = reader.pair(), let e = reader.pair() else { return out }
                // The first handle mirrors the last curve's second handle.
                let smooth = [UInt8(ascii: "c"), UInt8(ascii: "s")].contains(lastCommand | 0x20)
                let c1 = smooth ? (2 * x - lastHandleX, 2 * y - lastHandleY) : (x, y)
                let c2 = (base.x + b.0, base.y + b.1)
                x = base.x + e.0; y = base.y + e.1
                out.append(.cubic(c1x: c1.0, c1y: c1.1, c2x: c2.0, c2y: c2.1, x: x, y: y))
                lastHandleX = c2.0; lastHandleY = c2.1
            case UInt8(ascii: "q"), UInt8(ascii: "t"):
                let isT = command | 0x20 == UInt8(ascii: "t")
                let q: (Double, Double)
                if isT {
                    let smooth = [UInt8(ascii: "q"), UInt8(ascii: "t")].contains(lastCommand | 0x20)
                    q = smooth ? (2 * x - lastHandleX, 2 * y - lastHandleY) : (x, y)
                } else {
                    guard let a = reader.pair() else { return out }
                    q = (base.x + a.0, base.y + a.1)
                }
                guard let e = reader.pair() else { return out }
                let endX = base.x + e.0, endY = base.y + e.1
                // A one-handle curve is a two-handle curve with handles 2/3 of the way to it.
                out.append(.cubic(c1x: x + 2 / 3 * (q.0 - x), c1y: y + 2 / 3 * (q.1 - y),
                                  c2x: endX + 2 / 3 * (q.0 - endX), c2y: endY + 2 / 3 * (q.1 - endY),
                                  x: endX, y: endY))
                x = endX; y = endY
                lastHandleX = q.0; lastHandleY = q.1
            case UInt8(ascii: "a"):
                guard let r = reader.pair(), let turn = reader.number(),
                      let large = reader.flag(), let sweep = reader.flag(), let e = reader.pair() else { return out }
                let endX = base.x + e.0, endY = base.y + e.1
                out += arc(fromX: x, fromY: y, rx: r.0, ry: r.1, degrees: turn,
                           large: large, sweep: sweep, toX: endX, toY: endY)
                x = endX; y = endY
            case UInt8(ascii: "z"):
                out.append(.close)
                x = startX; y = startY
                lastCommand = command
                command = 0  // Z takes no numbers
                continue
            default:
                return out
            }
            lastCommand = command
        }
        return out
    }

    /// An SVG arc as curves (the standard recipe from the SVG spec, appendix B.2.4).
    static func arc(fromX x1: Double, fromY y1: Double, rx rxIn: Double, ry ryIn: Double, degrees: Double,
                    large: Bool, sweep: Bool, toX x2: Double, toY y2: Double) -> [VectorSegment] {
        var rx = abs(rxIn), ry = abs(ryIn)
        if (x1 == x2 && y1 == y2) { return [] }
        if rx == 0 || ry == 0 { return [.line(x: x2, y: y2)] }
        let phi = degrees * .pi / 180
        let cosPhi = cos(phi), sinPhi = sin(phi)
        // Step 1: the midpoint, turned so the ellipse lines up with the axes.
        let dx = (x1 - x2) / 2, dy = (y1 - y2) / 2
        let x1p = cosPhi * dx + sinPhi * dy
        let y1p = -sinPhi * dx + cosPhi * dy
        // Radii too small to reach: grow them just enough.
        let lambda = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
        if lambda > 1 {
            rx *= lambda.squareRoot()
            ry *= lambda.squareRoot()
        }
        // Step 2: the center, in the turned frame.
        let num = rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p
        let den = rx * rx * y1p * y1p + ry * ry * x1p * x1p
        var factor = den == 0 ? 0 : (max(0, num / den)).squareRoot()
        if large == sweep { factor = -factor }
        let cxp = factor * rx * y1p / ry
        let cyp = -factor * ry * x1p / rx
        // Step 3: the center on the page.
        let cx = cosPhi * cxp - sinPhi * cyp + (x1 + x2) / 2
        let cy = sinPhi * cxp + cosPhi * cyp + (y1 + y2) / 2
        // Step 4: where the arc starts and how far round it goes.
        func angle(_ ux: Double, _ uy: Double, _ vx: Double, _ vy: Double) -> Double {
            atan2(ux * vy - uy * vx, ux * vx + uy * vy)
        }
        let theta1 = angle(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry)
        var delta = angle((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry)
        if !sweep && delta > 0 { delta -= 2 * .pi }
        if sweep && delta < 0 { delta += 2 * .pi }

        // Cut it into pieces of at most a quarter turn; each piece is one curve.
        let pieces = max(1, Int((abs(delta) / (.pi / 2)).rounded(.up)))
        let step = delta / Double(pieces)
        let handle = 4.0 / 3.0 * tan(step / 4)
        var out: [VectorSegment] = []
        var t = theta1
        func point(_ a: Double) -> (Double, Double) {
            let ex = rx * cos(a), ey = ry * sin(a)
            return (cx + cosPhi * ex - sinPhi * ey, cy + sinPhi * ex + cosPhi * ey)
        }
        func slope(_ a: Double) -> (Double, Double) {
            let ex = -rx * sin(a), ey = ry * cos(a)
            return (cosPhi * ex - sinPhi * ey, sinPhi * ex + cosPhi * ey)
        }
        for _ in 0..<pieces {
            let p0 = point(t), d0 = slope(t)
            let p1 = point(t + step), d1 = slope(t + step)
            out.append(.cubic(c1x: p0.0 + handle * d0.0, c1y: p0.1 + handle * d0.1,
                              c2x: p1.0 - handle * d1.0, c2y: p1.1 - handle * d1.1,
                              x: p1.0, y: p1.1))
            t += step
        }
        return out
    }

    /// Reads numbers and letters out of a "d" string, one at a time.
    struct Reader {
        let text: [UInt8]
        var at = 0

        var atEnd: Bool {
            mutating get { skipSpace(); return at >= text.count }
        }

        mutating func skipSpace() {
            while at < text.count, text[at] == 32 || text[at] == 44 || (9...13).contains(text[at]) { at += 1 }
        }

        /// A command letter, if the next thing is one.
        mutating func letter() -> UInt8? {
            skipSpace()
            guard at < text.count else { return nil }
            let c = text[at]
            let isLetter = (65...90).contains(c) || (97...122).contains(c)
            // "e" is part of a number like 1e3, never a command.
            guard isLetter, c != UInt8(ascii: "e"), c != UInt8(ascii: "E") else { return nil }
            at += 1
            return c
        }

        /// A number like 10, -3.5, .5 or 1e-3.
        mutating func number() -> Double? {
            skipSpace()
            let start = at
            if at < text.count, text[at] == 43 || text[at] == 45 { at += 1 }  // + or -
            var digits = 0
            var sawPoint = false
            while at < text.count {
                let c = text[at]
                if (48...57).contains(c) { digits += 1; at += 1 }
                else if c == 46, !sawPoint { sawPoint = true; at += 1 }  // "." (a second one starts a new number)
                else { break }
            }
            guard digits > 0 else { at = start; return nil }
            if at < text.count, text[at] == 101 || text[at] == 69 {  // e or E
                let mark = at
                at += 1
                if at < text.count, text[at] == 43 || text[at] == 45 { at += 1 }
                var expDigits = 0
                while at < text.count, (48...57).contains(text[at]) { at += 1; expDigits += 1 }
                if expDigits == 0 { at = mark }
            }
            return Double(String(decoding: text[start..<at], as: UTF8.self))
        }

        mutating func pair() -> (Double, Double)? {
            guard let a = number(), let b = number() else { return nil }
            return (a, b)
        }

        /// An arc's yes/no flag: a single 0 or 1 (it can be written with no space after it).
        mutating func flag() -> Bool? {
            skipSpace()
            guard at < text.count, text[at] == 48 || text[at] == 49 else { return nil }
            at += 1
            return text[at - 1] == 49
        }
    }
}
