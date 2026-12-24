import SwiftUI
import AsunderCore

/// THE COMB PAGE (Evan, Dec 24): for hunting signals more precisely than the
/// bench can. Only three things are on it: a tall analyzer you drag to tune, the
/// scope, and the joystick. There's no dial, so the analyzer shows the frequency
/// (with a second decimal) and LOCK, large.
///
/// It's the same radio, scope and joystick as the bench's. COMB is a working
/// name. PLACEHOLDER cases and keys: the look is Evan's artwork.
struct CombScreen: View {
    let bench: Bench

    private static let gap: CGFloat = 10

    var body: some View {
        GeometryReader { geo in
            // The joystick keeps its size; the two screens share what's left.
            let stick = CGFloat(BenchTuning.joystickSize)
            let room = max(0, geo.size.height - Self.gap * 3 - stick)
            VStack(spacing: Self.gap) {
                analyzer
                    .frame(height: room * CGFloat(CombTuning.analyzerShare))
                ScopePanel(model: bench.scope, clarity: bench.clarity, trigger: bench.trigger,
                           recorder: bench.recorder, stickSwitch: bench.stickSwitch, haptics: bench.haptics,
                           joystick: Joystick(bench: bench), settings: bench.scopeKeys,
                           layout: .comb, onFlip: bench.stickSwitchFlipped)
                    .frame(height: room * CGFloat(1 - CombTuning.analyzerShare) + stick)
            }
            .padding(Self.gap)
        }
        .background(Look.room)
    }

    /// The glass, and its three keys.
    private var analyzer: some View {
        VStack(spacing: 8) {
            CombGlass(comb: bench.comb.comb, model: bench.comb.analyzer, dial: bench.dial,
                      lock: bench.tuneIn.status, marks: bench.mark.marks.marks.map(\.bandPosition))
            HStack(spacing: 6) {
                BenchKey(name: "SPAN", value: "\(Int(bench.comb.comb.spanMHz)) MHz") {
                    bench.haptics.tick(strength: 0.4)
                    bench.comb.tapSpan()
                }
                BenchKey(name: "MARK/LOCK", value: markValue, lamp: bench.mark.here != nil ? .on : .off) {
                    // A firm tick when a marker goes down, a soft one when one comes off.
                    bench.haptics.tick(strength: bench.mark.press() ? 0.8 : 0.2)
                }
                MuteKey(model: bench.mute) { bench.haptics.tick() }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(8)
        .background(Look.faceplate, in: RoundedRectangle(cornerRadius: Look.faceplateCorner))
    }

    /// What the MARK key says under its name: the marker you're on, or how many
    /// are down. PLACEHOLDER words.
    private var markValue: String {
        if let here = bench.mark.here { return Comb.label(at: here.bandPosition) }
        let count = bench.mark.marks.marks.count
        return count == 0 ? "NONE" : "\(count) SAVED"
    }
}
