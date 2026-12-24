import SwiftUI

/// THE FREQUENCY WINDOW (Evan, Dec 23): the dial's number in a dark, sunken
/// window with glowing digits, like an old alarm clock's. The unit and the LOCK
/// lamp sit beside the digits, where a clock has its AM/PM and alarm lamps.
/// PLACEHOLDER case: a plain dark plate. The digits are drawn by the app and
/// stay when Evan's artwork replaces the case.
struct ReadoutWindow: View {
    /// The number as text, like "142.3".
    let number: String
    let unit: String
    let lock: TuneInWatcher.Status

    var body: some View {
        HStack(spacing: 12) {
            SegmentDigits(text: number, height: Look.digitHeight)
            VStack(alignment: .leading, spacing: 8) {
                Text(unit)
                    .font(Look.engraved)
                    .foregroundStyle(Look.quietLabel)
                LockLamp(status: lock)
            }
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Look.glass, in: RoundedRectangle(cornerRadius: Look.keyCorner))
        .overlay(RoundedRectangle(cornerRadius: Look.keyCorner).stroke(Look.edge, lineWidth: 1))
    }
}

/// A number drawn the way a digital clock does it: each digit is seven bars,
/// some lit. The unlit ones still show faintly, like the real thing.
/// It always leaves room for "000.0" (or as many digits as `digits` says), so
/// they don't shift as you tune.
struct SegmentDigits: View {
    let text: String
    let height: CGFloat
    /// How many digits there's room for, not counting the point.
    var digits = 4

    /// Which bars each digit lights. The bars are lettered the usual way:
    ///      a
    ///    f   b
    ///      g
    ///    e   c
    ///      d
    private static let bars: [Character: String] = [
        "0": "abcdef", "1": "bc", "2": "abdeg", "3": "abcdg", "4": "bcfg",
        "5": "acdfg", "6": "acdefg", "7": "abc", "8": "abcdefg", "9": "abcdfg",
    ]

    // The digits' proportions, as shares of their height.
    private var digitWidth: CGFloat { height * 0.54 }
    private var gap: CGFloat { height * 0.18 }
    private var thickness: CGFloat { height * 0.12 }
    private var pointWidth: CGFloat { height * 0.14 }
    /// How far the top of a digit leans to the right of its foot.
    private var lean: CGFloat { height * 0.08 }

    /// Room around the digits for the glow to spread into.
    private var margin: CGFloat { height * 0.2 }

    private var width: CGFloat { CGFloat(digits) * (digitWidth + gap) + pointWidth + lean }

    var body: some View {
        Canvas { context, _ in
            var lit = Path()
            var unlit = Path()
            var x: CGFloat = 0
            // Short numbers are pushed to the right: " 33.1".
            let padded = String(repeating: " ", count: max(0, digits + 1 - text.count)) + text
            for character in padded {
                if character == "." {
                    lit.addEllipse(in: CGRect(x: x, y: height - pointWidth, width: pointWidth, height: pointWidth))
                    x += pointWidth + gap
                } else {
                    let on = Self.bars[character] ?? ""
                    for bar in "abcdefg" {
                        if on.contains(bar) {
                            lit.addPath(self.bar(bar, at: x))
                        } else {
                            unlit.addPath(self.bar(bar, at: x))
                        }
                    }
                    x += digitWidth + gap
                }
            }
            // Lean everything to the right, more toward the top.
            let slant = lean / height
            context.concatenate(CGAffineTransform(a: 1, b: 0, c: -slant, d: 1, tx: lean + margin, ty: margin))

            context.fill(unlit, with: .color(Look.readoutGlow.opacity(Look.digitUnlit)))
            // The glow: the same bars, blurred, underneath.
            context.drawLayer { glow in
                glow.addFilter(.blur(radius: height * 0.1))
                glow.fill(lit, with: .color(Look.readoutGlow.opacity(Look.digitGlow)))
            }
            context.fill(lit, with: .color(Look.readoutGlow))
        }
        .frame(width: width + 2 * margin, height: height + 2 * margin)
        .padding(-margin)  // the glow's room doesn't push anything else away
        .accessibilityElement()
        .accessibilityLabel(text)
    }

    /// One bar of a digit whose left edge is at `x`.
    private func bar(_ name: Character, at x: CGFloat) -> Path {
        let t = thickness
        let left = x + t / 2, right = x + digitWidth - t / 2
        let top = t / 2, middle = height / 2, bottom = height - t / 2
        switch name {
        case "a": return stroke(from: CGPoint(x: left, y: top), to: CGPoint(x: right, y: top))
        case "b": return stroke(from: CGPoint(x: right, y: top), to: CGPoint(x: right, y: middle))
        case "c": return stroke(from: CGPoint(x: right, y: middle), to: CGPoint(x: right, y: bottom))
        case "d": return stroke(from: CGPoint(x: left, y: bottom), to: CGPoint(x: right, y: bottom))
        case "e": return stroke(from: CGPoint(x: left, y: middle), to: CGPoint(x: left, y: bottom))
        case "f": return stroke(from: CGPoint(x: left, y: top), to: CGPoint(x: left, y: middle))
        default: return stroke(from: CGPoint(x: left, y: middle), to: CGPoint(x: right, y: middle))
        }
    }

    /// A bar between two corners of the digit, with pointed ends and a hair's
    /// gap at each corner so neighboring bars don't touch.
    private func stroke(from start: CGPoint, to end: CGPoint) -> Path {
        let half = thickness / 2
        let space = height * 0.015
        var path = Path()
        if start.y == end.y {  // lying down
            let a = start.x + space, b = end.x - space, y = start.y
            path.addLines([CGPoint(x: a, y: y), CGPoint(x: a + half, y: y - half), CGPoint(x: b - half, y: y - half),
                           CGPoint(x: b, y: y), CGPoint(x: b - half, y: y + half), CGPoint(x: a + half, y: y + half)])
        } else {  // standing up
            let a = start.y + space, b = end.y - space, x = start.x
            path.addLines([CGPoint(x: x, y: a), CGPoint(x: x + half, y: a + half), CGPoint(x: x + half, y: b - half),
                           CGPoint(x: x, y: b), CGPoint(x: x - half, y: b - half), CGPoint(x: x - half, y: a + half)])
        }
        path.closeSubpath()
        return path
    }
}
