import SwiftUI
import AsunderCore

/// ONE PART OF THE BENCH, at the size the rack gives it. This is the only place
/// that says which instrument each RackPart is, so Evan's artwork and any new
/// part go in here.
///
/// Some controls move when their neighbor is put away or comes in its big size
/// (the scope's keys, the gauge, the joystick's switch). Which goes where is
/// decided in AsunderCore/Rack.swift.
struct RackPartView: View {
    let bench: Bench
    let gear: RackGear
    let height: CGFloat
    /// False while the COMB page has the scope and its keys.
    let drawsScope: Bool

    private let display = currentBandDisplay
    private var dial: DialModel { bench.dial }
    /// Where the MARK key's saved markers are, for the two scales to draw.
    private var markPositions: [BandPosition] { bench.mark.marks.marks.map(\.bandPosition) }

    var body: some View {
        part.frame(height: height)
    }

    @ViewBuilder private var part: some View {
        switch gear.part {
        case .analyzer:
            AnalyzerPanel(model: bench.analyzer, switchboard: bench.switchboard,
                          mark: bench.mark, haptics: bench.haptics)
        case .scope:
            scopePanel(.screen(gauge: bench.rack.rack.gaugeBesideScope, channels: gear.size == .big,
                               keysBelow: bench.rack.rack.keysUnderScope))
        case .stick:
            scopePanel(.stick(bench.rack.rack.stickPanel ?? .switchKeys))
        case .frequency:
            frequency
        case .scales:
            scales
        case .wheel:
            // To try another dial form, swap EdgeWheelForm() for it here.
            DialView(model: dial, form: EdgeWheelForm())
                .padding(.horizontal, 18)
        }
    }

    @ViewBuilder private func scopePanel(_ layout: ScopePanel.Layout) -> some View {
        if drawsScope {
            // The joystick keeps its size, unless the phone is too short for it.
            let stick = min(CGFloat(BenchTuning.joystickSize), height)
            ScopePanel(model: bench.scope, clarity: bench.clarity, trigger: bench.trigger,
                       recorder: bench.recorder, stickSwitch: bench.stickSwitch, haptics: bench.haptics,
                       joystick: Joystick(bench: bench, size: stick), settings: bench.scopeKeys,
                       layout: layout, onFlip: bench.stickSwitchFlipped)
        } else {
            Color.clear
        }
    }

    private var frequency: some View {
        HStack(spacing: 10) {
            // The readout follows the needle, so it lags the hand slightly too.
            ReadoutWindow(number: display.label(at: dial.needle),
                          unit: display.unit(at: dial.needle),
                          lock: bench.tuneIn.status)

            // Silences the radio; everything else carries on.
            MuteKey(model: bench.mute) { bench.haptics.tick() }

            // Which instrument the joystick works. Flipping it lets go of
            // whatever the stick was doing for the other one.
            if bench.rack.rack.switchBesideFrequency {
                StickSwitch(model: bench.stickSwitch) { bench.stickSwitchFlipped() }
            }
        }
    }

    private var scales: some View {
        VStack(spacing: 6) {
            BandScaleView(needle: dial.needle, display: display, marks: markPositions)
            // The few MHz around the dial, sliding past a fixed needle.
            CloseScaleView(needle: dial.needle, marks: markPositions)
                .frame(height: 30)
        }
        .padding(.horizontal, 10)
    }
}
