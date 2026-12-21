import SwiftUI
import AsunderCore

/// The bench, placeholder layout: the clock up top, the spectrum analyzer
/// (Confirmed Nov 20: analyzer on top, dial at the bottom), the scope under
/// it, then the readout, scale and wheel under the thumb. Plain drawings
/// only: the real look is Evan's artwork in Phase 4. Where the scope really
/// goes is still open (Instruments §0).
struct ContentView: View {
    let bench: Bench
    @Environment(\.scenePhase) private var scenePhase
    private let clock = AsunderClock()
    private let display = currentBandDisplay

    private var dial: DialModel { bench.dial }

    var body: some View {
        VStack(spacing: 0) {
            clockLine
                .padding(.top, 12)

            // The analyzer and the scope share the space above the dial evenly.
            AnalyzerPanel(model: bench.analyzer, tuneIn: bench.tuneIn, haptics: bench.haptics)
                .padding(.horizontal, 10)
                .padding(.top, 10)
                .padding(.bottom, 12)
                .frame(maxHeight: .infinity)

            ScopePanel(model: bench.scope, haptics: bench.haptics)
                .padding(.horizontal, 10)
                .padding(.bottom, 12)
                .frame(maxHeight: .infinity)

            // The readout follows the needle, so it lags the hand slightly too.
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(display.label(at: dial.needle))
                    .font(.system(size: 40, weight: .light, design: .monospaced))  // was 64 before the analyzer joined the bench
                    .monospacedDigit()
                Text(display.unit(at: dial.needle))
                    .font(.system(size: 20, weight: .light, design: .monospaced))
            }
            .foregroundStyle(Color(white: 0.85))

            BandScaleView(needle: dial.needle, display: display)
                .frame(height: 44)
                .padding(.horizontal, 20)
                .padding(.top, 8)

            // To try another dial form, swap EdgeWheelForm() for it here.
            DialView(model: dial, form: EdgeWheelForm())
                .frame(height: 72)
                .padding(.horizontal, 28)
                .padding(.top, 8)
                .padding(.bottom, 16)
        }
        .background(Color.black)
        // The radio turns on when the app opens, and comes back on if something
        // (a call, another app's audio) stopped it while the app was away.
        // If it was turned off on purpose, it stays off until the dial is touched.
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { bench.audio.resumeIfOn() }
        }
    }

    /// "DAY 17 · WED · S · STILL", refreshed once a second.
    private var clockLine: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date
            let rule = clock.rule(at: now)
            let weekday = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"][clock.dayOfWeek(at: now)]
            Text("DAY \(clock.dayIndex(at: now)) · \(weekday) · \(rule.rawValue) · \(rule.isStill ? "STILL" : "MOVING")")
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(.gray)
        }
    }
}
