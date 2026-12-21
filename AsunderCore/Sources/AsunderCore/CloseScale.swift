import Foundation

// THE CLOSE-UP SCALE: the strip that slides past a fixed needle and shows just
// the few MHz around the dial. The whole-band scale shows where you are; this
// one shows you moving. (Drawn by CloseScaleView in the app.)

/// One tick on the close-up scale.
public struct CloseMark: Equatable {
    /// How far the tick is from the needle, in MHz. Negative = to the left.
    public let offsetMHz: Double
    /// The number under a whole-MHz tick, or nil for the small ticks between.
    public let label: String?
}

public enum CloseScale {
    /// Every tick within `reachMHz` either side of `position`, left to right.
    /// The band is a loop, so near the top the ticks run 298, 299, 30, 31.
    public static func marks(around position: BandPosition, reachMHz: Double) -> [CloseMark] {
        let band = VHFBandDisplay()
        let perMHz = Tuning.closeScaleTicksPerMHz
        let ticksPerLap = Int(band.widthHz / 1e6) * perMHz
        let bottomMHz = Int(band.bottomHz / 1e6)

        // Where the needle is, counted in ticks up from the bottom of the band.
        let here = position.value * Double(ticksPerLap)
        let reach = reachMHz * Double(perMHz)
        let first = Int((here - reach).rounded(.up))
        let last = Int((here + reach).rounded(.down))
        guard first <= last else { return [] }

        return (first...last).map { tick in
            // Fold ticks that run off either end back onto the loop.
            let onBand = ((tick % ticksPerLap) + ticksPerLap) % ticksPerLap
            return CloseMark(offsetMHz: (Double(tick) - here) / Double(perMHz),
                             label: onBand % perMHz == 0 ? "\(bottomMHz + onBand / perMHz)" : nil)
        }
    }
}
