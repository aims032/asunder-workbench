import Foundation

/// THE BAND'S NUMBERS (Confirmed Dec 21): one VHF band, 30 to 300 MHz, evenly
/// spaced. In the story, Bess mixes her light with a laser so she comes out as
/// radio, and this is the stretch of radio she comes out in.
///
/// Evenly spaced means the same turn of the wheel is always the same number of
/// MHz, anywhere on the dial. So a pattern with equal steps on the band also
/// has equal steps in the numbers, and a listener can spot it on paper.
///
/// Position 0 reads 30. Going up, it climbs to just under 300, then loops back
/// to 30: the top and the bottom are the same spot.
public struct VHFBandDisplay: BandDisplay {
    /// The ends of the band, in Hz. Moving these changes where every
    /// transmission sits on the wheel, so every phone must have the same ones.
    public let bottomHz: Double = 30e6
    public let topHz: Double = 300e6

    public init() {}

    /// How many Hz one lap of the wheel covers (270 MHz).
    public var widthHz: Double { topHz - bottomHz }

    /// The frequency at a position, in Hz.
    public func frequency(at position: BandPosition) -> Double {
        bottomHz + position.value * widthHz
    }

    /// The other way round: where on the band a frequency (in Hz) sits.
    public func position(ofHz hz: Double) -> BandPosition {
        BandPosition((hz - bottomHz) / widthHz)
    }

    public func label(at position: BandPosition) -> String {
        Self.megahertz(frequency(at: position))
    }

    public func unit(at position: BandPosition) -> String { "MHz" }

    /// The whole band's printed scale: a tick every 10 MHz, numbered every 50.
    /// The very ends (30 and 300) are skipped: they're the same spot.
    public func scaleMarks() -> [ScaleMark] {
        stride(from: 40, to: 300, by: 10).map { mhz in
            ScaleMark(position: position(ofHz: Double(mhz) * 1e6),
                      label: mhz % 50 == 0 ? "\(mhz)" : nil)
        }
    }

    /// A frequency in Hz as the readout writes it: MHz with one decimal, "207.4".
    /// One notch is about 0.12 MHz, so neighboring notches always read differently.
    static func megahertz(_ hz: Double) -> String {
        TuningIn.fixed(hz / 1e6, decimals: 1)
    }
}
