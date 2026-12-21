import SwiftUI
import AsunderCore

/// THE SCOPE'S VECTOR PICTURE: vector art drawn the way an old lab
/// oscilloscope draws, with one glowing green beam. Used in PICTURE mode when
/// the patched line carries vector art (an SVG file).
///
/// What you see, back to front:
///   - the grass: the fuzzy line an empty scope shows across its middle,
///   - the glow: a blurred, wider copy of the drawing,
///   - the drawing itself, thin and bright,
///   - the bright spot: the beam itself, racing round the drawing.
/// Off the signal, the line wobbles and dims and the grass takes over.
/// All the numbers are the xy... entries in ScopeTuning.
struct XYTrace: View {
    let model: ScopeModel
    let art: VectorArt?

    var body: some View {
        Canvas { context, size in
            let T = ScopeTuning.self
            let time = model.time
            let look = model.xyLook
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(ScopeBeams.glass))

            // The wobble changes pattern a few dozen times a second, so the line shimmers.
            let seed = Int((time * T.snowRate).rounded(.down))

            var grass = Path()
            grass.move(to: CGPoint(x: 0, y: size.height / 2))
            grass.addLine(to: CGPoint(x: size.width, y: size.height / 2))
            let grassHeight = size.height * 0.04 * (0.3 + look.grass)
            context.opacity = 0.6 * look.grass
            context.stroke(Wobble.apply(to: [Wobble.points(grass)], length: 3, deviation: grassHeight, seed: seed),
                           with: .color(ScopeBeams.beam), lineWidth: 1.2)
            context.opacity = 1

            guard let art else { return }
            let lines = Wobble.fit(art, in: size)
            let wobbly = Wobble.apply(to: lines, length: 8, deviation: look.wobble * size.width, seed: seed)

            context.drawLayer { glow in
                glow.addFilter(.blur(radius: T.xyGlow))
                glow.opacity = 0.45 * look.brightness
                glow.stroke(wobbly, with: .color(ScopeBeams.beam), lineWidth: T.xyGlow)
            }
            context.opacity = 0.9 * look.brightness
            context.stroke(wobbly, with: .color(ScopeBeams.beam), lineWidth: T.xyLineWidth)

            // The bright spot's place along the drawing, 0 (start) to 1 (end).
            let spotStart = (time / T.xyTraceSeconds).truncatingRemainder(dividingBy: 1)
            let spotEnd = min(1, spotStart + T.xyTraceLength)
            let spot = Wobble.path(lines).trimmedPath(from: spotStart, to: spotEnd)
            context.drawLayer { bright in
                bright.addFilter(.blur(radius: 1))
                bright.stroke(spot, with: .color(Color(hex: 0xeafff2)),
                              style: StrokeStyle(lineWidth: T.xyLineWidth * 2, lineCap: .round))
            }
            context.stroke(spot, with: .color(Color(hex: 0xeafff2)),
                           style: StrokeStyle(lineWidth: T.xyLineWidth * 2, lineCap: .round))
        }
    }
}

/// The shimmer of an unsteady beam: lines chopped into short pieces, each
/// corner nudged sideways by a repeatable "random" amount. (The same idea as
/// a jagged-line effect in a drawing program.)
enum Wobble {
    /// A path's corners as lists of points, one list per stroke. Curves are
    /// cut into short straight pieces first.
    static func points(_ path: Path) -> [CGPoint] {
        var out: [CGPoint] = []
        path.forEach { element in
            switch element {
            case .move(let p), .line(let p): out.append(p)
            default: break
            }
        }
        return out
    }

    /// The art's strokes as lists of points, scaled and centered to fit `size`.
    static func fit(_ art: VectorArt, in size: CGSize) -> [[CGPoint]] {
        var strokes: [[CGPoint]] = []
        for d in art.shapes {
            var current: [CGPoint] = []
            var start = CGPoint.zero
            var pen = CGPoint.zero
            for segment in VectorPath.segments(d) {
                switch segment {
                case let .move(x, y):
                    if current.count > 1 { strokes.append(current) }
                    pen = CGPoint(x: x, y: y)
                    start = pen
                    current = [pen]
                case let .line(x, y):
                    pen = CGPoint(x: x, y: y)
                    current.append(pen)
                case let .cubic(c1x, c1y, c2x, c2y, x, y):
                    // A curve, as 16 short straight pieces.
                    let p0 = pen
                    for k in 1...16 {
                        let t = Double(k) / 16
                        let u = 1 - t
                        current.append(CGPoint(
                            x: u * u * u * p0.x + 3 * u * u * t * c1x + 3 * u * t * t * c2x + t * t * t * x,
                            y: u * u * u * p0.y + 3 * u * u * t * c1y + 3 * u * t * t * c2y + t * t * t * y))
                    }
                    pen = CGPoint(x: x, y: y)
                case .close:
                    current.append(start)
                    pen = start
                }
            }
            if current.count > 1 { strokes.append(current) }
        }

        // Fit the art's own drawing area if the file gave one, else the shapes.
        let all = strokes.flatMap { $0 }
        guard let first = all.first else { return [] }
        var bounds = CGRect(origin: first, size: .zero)
        for p in all { bounds = bounds.union(CGRect(origin: p, size: .zero)) }
        let box = art.box.map { CGRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height) } ?? bounds
        guard box.width > 0 && box.height > 0 else { return strokes }
        let margin = ScopeTuning.xyMargin
        let scale = min(size.width * (1 - 2 * margin) / box.width, size.height * (1 - 2 * margin) / box.height)
        return strokes.map { stroke in
            stroke.map { p in
                CGPoint(x: size.width / 2 + (p.x - box.midX) * scale,
                        y: size.height / 2 + (p.y - box.midY) * scale)
            }
        }
    }

    /// Plain strokes as one path.
    static func path(_ strokes: [[CGPoint]]) -> Path {
        var path = Path()
        for stroke in strokes { path.addLines(stroke) }
        return path
    }

    /// Chop every stroke into pieces about `length` long and push each corner
    /// sideways by up to `deviation`. The same `seed` always gives the same shape.
    static func apply(to strokes: [[CGPoint]], length: Double, deviation: Double, seed: Int) -> Path {
        guard deviation > 0.01 else { return path(strokes) }
        var out = Path()
        var counter = 0
        for stroke in strokes {
            var points: [CGPoint] = []
            for (a, b) in zip(stroke, stroke.dropFirst()) {
                let dx = b.x - a.x, dy = b.y - a.y
                let distance = (dx * dx + dy * dy).squareRoot()
                let pieces = max(1, Int(distance / length))
                // Sideways, for this piece of the line.
                let nx = distance > 0 ? -dy / distance : 0
                let ny = distance > 0 ? dx / distance : 0
                for k in 0..<pieces {
                    let t = Double(k) / Double(pieces)
                    counter += 1
                    let push = (unit(counter, seed) * 2 - 1) * deviation
                    points.append(CGPoint(x: a.x + dx * t + nx * push, y: a.y + dy * t + ny * push))
                }
            }
            if let last = stroke.last { points.append(last) }
            out.addLines(points)
        }
        return out
    }

    /// A repeatable "random" number from 0 to 1 for a spot and a seed.
    private static func unit(_ i: Int, _ seed: Int) -> Double {
        var h = UInt64(bitPattern: Int64(i &* 374_761_393 &+ seed &* 668_265_263))
        h = (h ^ (h >> 13)) &* 1_274_126_177
        h ^= h >> 16
        return Double(h & 0xffff) / 65535
    }
}
