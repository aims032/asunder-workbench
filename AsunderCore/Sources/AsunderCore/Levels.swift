import Foundation

// LEVELS: small tools the analyzer, the voiceprints and the scope all use.
// They live in their own file so those can share them.

/// A whole number made from two whole numbers, well mixed: change either input
/// by 1 and the output changes completely. It's a "hash", not a random number
/// generator: the same two inputs always give the same output, which is what
/// keeps the analyzer's grass identical on every phone.
///
/// The inputs are whole numbers stored as Doubles (a cell of the band, a tick
/// of the clock). Very big ones wrap around, which is fine: they only need to
/// be different, not exact. The result is 0 up to 2^32 - 1.
public func analyzerHash(_ a: Double, _ b: Double) -> UInt32 {
    // &* is multiplication that wraps around instead of overflowing.
    var h = (wrapToUInt32(a) &* 0x9e37_79b1) ^ (wrapToUInt32(b) &* 0x85eb_ca77)
    h ^= h >> 16
    h = h &* 0x7feb_352d
    h ^= h >> 15
    h = h &* 0x846c_a68b
    h ^= h >> 16
    return h
}

/// A whole number squeezed into 32 bits: the fraction is dropped and anything
/// too big wraps around. (This is exactly what the React Native app's `x | 0`
/// did, so both apps hash the same numbers to the same results.)
func wrapToUInt32(_ x: Double) -> UInt32 {
    guard x.isFinite else { return 0 }
    // Drop the fraction, then keep only the lowest 32 bits.
    let whole = x.rounded(.towardZero)
    let wrapped = whole - (whole / 4_294_967_296).rounded(.down) * 4_294_967_296
    return UInt32(wrapped)
}

/// A number from 0 up to (not including) 1, fixed for a given pair of whole numbers.
public func hashUnit(_ a: Double, _ b: Double) -> Double {
    Double(analyzerHash(a, b)) / 4_294_967_296
}

/// A number from -1 up to (not including) 1, fixed for a given pair of whole numbers.
public func hashSigned(_ a: Double, _ b: Double) -> Double {
    Double(analyzerHash(a, b)) / 2_147_483_648 - 1
}

/// dB to plain power. +10 dB is ten times the power.
public func dbToPower(_ db: Double) -> Double {
    pow(10, db / 10)
}

/// Plain power to dB. A floor keeps silence a very low number rather than minus infinity.
public func powerToDb(_ power: Double) -> Double {
    10 * log10(max(power, 1e-30))
}

/// Rounds to the nearest whole number, with halves going UP (2.5 -> 3, -2.5 -> -2).
/// Swift's own `.rounded()` sends -2.5 to -3; this one matches the React
/// Native app, so every phone rounds the same way.
func roundHalfUp(_ x: Double) -> Double {
    (x + 0.5).rounded(.down)
}

/// A number written the short way, the way a person would: 2, 0.5, 1.25
/// (never "2.0"). Used for labels and for SVG path text.
func shortNumber(_ x: Double) -> String {
    if x == x.rounded(), abs(x) < 1e15 {
        return String(Int64(x))
    }
    return String(x)
}
