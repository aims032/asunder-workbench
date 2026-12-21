import Foundation

// VECTOR ART: reads an SVG file (the vector format Pixelmator Pro and most
// drawing apps export) into plain line drawings the scope's XY mode can trace.
//
// WHAT IT READS
//
// An SVG file is text. Inside it, each shape is a tag like
// <path d="M 10 10 L 90 90"/> or <circle cx="50" cy="50" r="40"/>. The "d"
// of a path is a little drawing language (M = move, L = line, C = curve...).
// This file finds every shape and turns each one into a path "d" string.
// VectorPath.swift then turns a "d" string into strokes the screen can draw.
//
// Shapes it understands: path, line, polyline, polygon, rect, circle, ellipse.
// Fills, colors and line widths are ignored: an XY scope only has one beam,
// so everything becomes a glowing outline.
//
// KNOWN LIMIT: `transform="..."` on shapes or groups is ignored, so a shape
// that was moved or rotated with a transform will sit in the wrong place.
// If that happens, export the SVG with transforms "flattened" or "baked in"
// (most apps have this option), or ask Claude and it can be added.

/// The drawing area the art was made in: x, y, width and height.
public struct VectorBox: Equatable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

/// A piece of vector art, ready for the scope: its drawing area (nil if the
/// file doesn't say) and its shapes, one path "d" string per shape.
public struct VectorArt: Equatable {
    public var box: VectorBox?
    public var shapes: [String]

    /// Read an SVG file's text into vector art.
    public init(svg: String) {
        box = VectorArt.box(svg)
        shapes = VectorArt.shapes(svg)
    }

    /// The art's drawing area: its viewBox if it has one, else its width and
    /// height, else nil (the scope then fits the shapes themselves).
    public static func box(_ svg: String) -> VectorBox? {
        guard let open = firstMatch(#"<svg\b[^>]*>"#, in: svg, caseInsensitive: true) else { return nil }
        if let viewBox = attribute(open, "viewBox") {
            let n = numberList(viewBox)
            if n.count == 4 && n[2] > 0 && n[3] > 0 {
                return VectorBox(x: n[0], y: n[1], width: n[2], height: n[3])
            }
        }
        let width = number(open, "width")
        let height = number(open, "height")
        return width > 0 && height > 0 ? VectorBox(x: 0, y: 0, width: width, height: height) : nil
    }

    /// Every shape in an SVG file, in the order they're drawn, as path "d" strings.
    public static func shapes(_ svg: String) -> [String] {
        // Comments and <defs> (things defined for later use, not drawn) are skipped.
        var text = replacing(#"<!--[\s\S]*?-->"#, in: svg, with: "", caseInsensitive: false)
        text = replacing(#"<defs\b[\s\S]*?</defs>"#, in: text, with: "", caseInsensitive: true)
        var shapes: [String] = []
        let tags = try! NSRegularExpression(pattern: #"<(path|line|polyline|polygon|rect|circle|ellipse)\b([^>]*)>"#,
                                            options: [.caseInsensitive])
        let ns = text as NSString
        for match in tags.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let name = ns.substring(with: match.range(at: 1)).lowercased()
            let tag = " " + ns.substring(with: match.range(at: 2))
            if let d = shapeToPath(name, tag) {
                shapes.append(d)
            }
        }
        return shapes
    }

    // MARK: Reading tags

    /// The value of attribute `name` inside one tag's text, or nil.
    static func attribute(_ tag: String, _ name: String) -> String? {
        // (^|\s) makes sure "x" doesn't match the end of "cx" or "rx".
        let pattern = #"(?:^|\s)"# + name + #"\s*=\s*("([^"]*)"|'([^']*)')"#
        let regex = try! NSRegularExpression(pattern: pattern)
        let ns = tag as NSString
        guard let match = regex.firstMatch(in: tag, range: NSRange(location: 0, length: ns.length)) else { return nil }
        for group in [2, 3] where match.range(at: group).location != NSNotFound {
            return ns.substring(with: match.range(at: group))
        }
        return nil
    }

    /// An attribute as a number (0 if missing or not a number; "12px" reads as 12).
    static func number(_ tag: String, _ name: String) -> Double {
        guard let text = attribute(tag, name), let value = leadingNumber(text), value.isFinite else { return 0 }
        return value
    }

    /// The number at the start of some text, ignoring anything after it
    /// ("12px" -> 12, " -3.5e2abc" -> -350), or nil if it doesn't start with one.
    static func leadingNumber(_ text: String) -> Double? {
        guard let found = firstMatch(#"^\s*[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?"#, in: text, caseInsensitive: false)
        else { return nil }
        return Double(found.trimmingCharacters(in: .whitespaces))
    }

    /// A list of numbers written with spaces and/or commas, like "10,20 30 40".
    static func numberList(_ text: String) -> [Double] {
        text.split(whereSeparator: { $0 == "," || $0.isWhitespace })
            .compactMap { leadingNumber(String($0)) }
            .filter(\.isFinite)
    }

    // MARK: Shapes as paths

    /// polyline/polygon "points" as a path. `closed` joins the end back to the start.
    static func pointsToPath(_ points: String, closed: Bool) -> String? {
        let n = numberList(points).map(shortNumber)
        guard n.count >= 4 else { return nil }
        var d = "M\(n[0]) \(n[1])"
        var i = 2
        while i + 1 < n.count {
            d += " L\(n[i]) \(n[i + 1])"
            i += 2
        }
        return closed ? "\(d) Z" : d
    }

    /// An ellipse (or a circle, when rx = ry) as a path: two half-arcs.
    static func ellipseToPath(cx: Double, cy: Double, rx: Double, ry: Double) -> String? {
        guard rx > 0, ry > 0 else { return nil }
        let s = shortNumber
        return "M\(s(cx - rx)) \(s(cy)) A\(s(rx)) \(s(ry)) 0 1 0 \(s(cx + rx)) \(s(cy))"
            + " A\(s(rx)) \(s(ry)) 0 1 0 \(s(cx - rx)) \(s(cy)) Z"
    }

    /// One shape tag (its name and its text) as a path, or nil if it isn't a shape.
    static func shapeToPath(_ name: String, _ tag: String) -> String? {
        let s = shortNumber
        switch name {
        case "path":
            let d = attribute(tag, "d")?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return d.isEmpty ? nil : d
        case "line":
            return "M\(s(number(tag, "x1"))) \(s(number(tag, "y1"))) L\(s(number(tag, "x2"))) \(s(number(tag, "y2")))"
        case "polyline":
            return pointsToPath(attribute(tag, "points") ?? "", closed: false)
        case "polygon":
            return pointsToPath(attribute(tag, "points") ?? "", closed: true)
        case "rect":
            let x = number(tag, "x"), y = number(tag, "y")
            let w = number(tag, "width"), h = number(tag, "height")
            return w > 0 && h > 0 ? "M\(s(x)) \(s(y)) H\(s(x + w)) V\(s(y + h)) H\(s(x)) Z" : nil
        case "circle":
            let r = number(tag, "r")
            return ellipseToPath(cx: number(tag, "cx"), cy: number(tag, "cy"), rx: r, ry: r)
        case "ellipse":
            return ellipseToPath(cx: number(tag, "cx"), cy: number(tag, "cy"),
                                 rx: number(tag, "rx"), ry: number(tag, "ry"))
        default:
            return nil
        }
    }

    // MARK: Small regex helpers

    private static func firstMatch(_ pattern: String, in text: String, caseInsensitive: Bool) -> String? {
        let regex = try! NSRegularExpression(pattern: pattern, options: caseInsensitive ? [.caseInsensitive] : [])
        let ns = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else { return nil }
        return ns.substring(with: match.range)
    }

    private static func replacing(_ pattern: String, in text: String, with replacement: String,
                                  caseInsensitive: Bool) -> String {
        let regex = try! NSRegularExpression(pattern: pattern, options: caseInsensitive ? [.caseInsensitive] : [])
        let ns = text as NSString
        return regex.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: ns.length),
                                              withTemplate: replacement)
    }
}
