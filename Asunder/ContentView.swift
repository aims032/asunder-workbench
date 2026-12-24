import SwiftUI
import AsunderCore

/// The bench. It started from Evan's wireframe of Dec 20 (the Figma file
/// "Asunder — Workbench Wireframes", frame "iPhone BENCH") and was rearranged on
/// Dec 23 to give the two screens more room. Top to bottom: the clock line, the
/// analyzer with its two keys, the scope with its four keys, the CLARITY gauge
/// and the joystick, then the frequency window with the MUTE key and the
/// joystick's ANLZ / SCOPE switch, the whole-band scale, the close-up scale and
/// the wheel under the thumb.
/// Plain drawings only: the real look is Evan's artwork in Phase 4.
struct ContentView: View {
    let bench: Bench
    @Environment(\.scenePhase) private var scenePhase
    private let clock = AsunderClock()
    private let display = currentBandDisplay

    private var dial: DialModel { bench.dial }
    /// Where the MARK key's saved markers are, for the two scales to draw.
    private var markPositions: [BandPosition] { bench.mark.marks.marks.map(\.bandPosition) }

    var body: some View {
        VStack(spacing: 0) {
            clockLine
                .padding(.top, 4)

            // The analyzer and scope share the room above the frequency window (BenchTuning.analyzerShare).
            GeometryReader { geo in
                let gaps: CGFloat = 10 + 12 + 8
                let room = max(0, geo.size.height - gaps)
                VStack(spacing: 0) {
                    AnalyzerPanel(model: bench.analyzer, switchboard: bench.switchboard,
                                  mark: bench.mark, haptics: bench.haptics)
                        .frame(height: room * CGFloat(BenchTuning.analyzerShare))
                        .padding(.top, 10)
                        .padding(.bottom, 12)
                    ScopePanel(model: bench.scope, clarity: bench.clarity, trigger: bench.trigger,
                               stickSwitch: bench.stickSwitch,
                               haptics: bench.haptics, joystick: joystick)
                        .frame(height: room * CGFloat(1 - BenchTuning.analyzerShare))
                        .padding(.bottom, 8)
                }
                .padding(.horizontal, 10)
            }

            HStack(spacing: 10) {
                // The readout follows the needle, so it lags the hand slightly too.
                ReadoutWindow(number: display.label(at: dial.needle),
                              unit: display.unit(at: dial.needle),
                              lock: bench.tuneIn.status)

                // Silences the radio; everything else carries on.
                MuteKey(model: bench.mute) { bench.haptics.tick() }

                // Which instrument the joystick works. Flipping it lets go of
                // whatever the stick was doing for the other one.
                StickSwitch(model: bench.stickSwitch) {
                    dial.stickAcross = 0
                    bench.clarity.stickUp = 0
                    bench.haptics.tick()
                }
            }
            .padding(.horizontal, 10)

            BandScaleView(needle: dial.needle, display: display, marks: markPositions)
                .frame(height: 44)
                .padding(.horizontal, 20)
                .padding(.top, 8)

            // The few MHz around the dial, sliding past a fixed needle.
            CloseScaleView(needle: dial.needle, marks: markPositions)
                .frame(height: 30)
                .padding(.horizontal, 20)
                .padding(.top, 6)

            // To try another dial form, swap EdgeWheelForm() for it here.
            DialView(model: dial, form: EdgeWheelForm())
                .frame(height: CGFloat(BenchTuning.wheelHeight))
                .padding(.horizontal, 28)
                .padding(.top, 8)
                .padding(.bottom, 8)
        }
        .background(Look.room)
        // The radio turns on when the app opens, and comes back on if something
        // (a call, another app's audio) stopped it while the app was away.
        // If it was turned off on purpose, it stays off until the dial is touched.
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { bench.audio.resumeIfOn() }
            // Leaving the screen: note ENTROPY and the time, so time away can count.
            if phase != .active { bench.clarity.save() }
        }
    }

    /// The joystick. It sits beside the scope's keys (ScopePanel), but it works
    /// whichever instrument the switch picks.
    private var joystick: Joystick {
        Joystick(size: CGFloat(BenchTuning.joystickSize),
                 onEdge: { bench.haptics.tick(strength: Float(BenchTuning.stickEdgeTapStrength)) }) { across, up in
            // One job at a time: the switch decides which (ANLZ tunes, SCOPE sets CLARITY).
            let push = bench.stickSwitch.target.routed(across: across, up: up)
            dial.stickAcross = push.across
            bench.clarity.stickUp = push.up
        }
    }

    /// "DAY 17 · WED · S · STILL", refreshed once a second.
    private var clockLine: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date
            let rule = clock.rule(at: now)
            let weekday = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"][clock.dayOfWeek(at: now)]
            Text("DAY \(clock.dayIndex(at: now)) · \(weekday) · \(rule.rawValue) · \(rule.isStill ? "STILL" : "MOVING")")
                .font(Look.engraved)
                .foregroundStyle(Look.quietLabel)
        }
    }
}
