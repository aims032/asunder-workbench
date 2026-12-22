import SwiftUI
import AsunderCore

/// Placeholder close-up scale: just the few MHz around the dial, sliding past
/// a needle that stays in the middle. The whole-band scale above it barely
/// moves on a slow turn; this one is where you see yourself moving.
/// Numbers go up to the right, like the whole-band scale and the analyzer, so
/// tuning up slides the strip to the left.
/// Which ticks to draw is worked out in AsunderCore/CloseScale.swift.
struct CloseScaleView: View {
    let needle: BandPosition
    /// The MARK key's saved markers (MarkModel.swift).
    var marks: [BandPosition] = []

    var body: some View {
        Canvas { context, size in
            let middle = Double(size.width) / 2, h = Double(size.height)
            let pointsPerMHz = Tuning.closeScalePointsPerMHz

            // Reach 1 MHz past each edge, so a number slides out of view
            // instead of blinking off when its tick leaves the strip.
            let marks = CloseScale.marks(around: needle, reachMHz: middle / pointsPerMHz + 1)
            for mark in marks {
                let x = middle + mark.offsetMHz * pointsPerMHz
                let tall = mark.label != nil
                var tick = Path()
                tick.move(to: CGPoint(x: x, y: h))
                tick.addLine(to: CGPoint(x: x, y: h - (tall ? 11 : 5)))
                context.stroke(tick, with: .color(.gray.opacity(tall ? 0.8 : 0.4)), lineWidth: 1)

                if let label = mark.label {
                    context.draw(Text(label).font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(Color.gray),
                                 at: CGPoint(x: x, y: h - 19))
                }
            }

            // The MARK key's markers that are close enough to be on the strip:
            // an amber tick hanging from the top, sliding with the scale.
            let mhzPerLap = VHFBandDisplay().widthHz / 1e6
            for mark in self.marks {
                let x = middle + needle.distance(to: mark) * mhzPerLap * pointsPerMHz
                guard x >= 0 && x <= Double(size.width) else { continue }
                var tick = Path()
                tick.move(to: CGPoint(x: x, y: 0))
                tick.addLine(to: CGPoint(x: x, y: 9))
                context.stroke(tick, with: .color(Color(hex: 0xffb020)), lineWidth: 2)
            }

            // The needle.
            var line = Path()
            line.move(to: CGPoint(x: middle, y: 0))
            line.addLine(to: CGPoint(x: middle, y: h))
            context.stroke(line, with: .color(.white), lineWidth: 1.5)
        }
        .clipped()
    }
}
