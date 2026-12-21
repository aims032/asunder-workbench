import SwiftUI
import AsunderCore

/// THE ANALYZER AS A WHOLE INSTRUMENT: the screen, a row of keys under it, and
/// the big knob. The chassis, keys and knob are PLAIN PLACEHOLDERS (Confirmed
/// Nov 20: "screen real, chassis plain"); Evan's artwork for them comes in
/// Phase 4. Each key's look is in PanelKey, apart from what it does.
struct AnalyzerPanel: View {
    let model: AnalyzerModel
    let tuneIn: TuneInWatcher
    let haptics: Haptics

    private static let knobSize: CGFloat = 64

    @State private var panel = AnalyzerPanelState()

    var body: some View {
        VStack(spacing: 8) {
            AnalyzerScreen(model: model, panel: panel)
            HStack(spacing: 8) {
                keys
                Knob(size: Self.knobSize, haptics: haptics) { direction in
                    let next = panel.knobStep(direction)
                    if next.knobChanged(from: panel) { panel = next }
                }
            }
        }
        .padding(8)
        // Placeholder chassis: a plain dark-gray faceplate.
        .background(Color(hex: 0x1c1e20), in: RoundedRectangle(cornerRadius: 8))
        // Whenever the panel changes, hand the sweep its new settings.
        .onChange(of: panel, initial: true) { _, panel in
            model.settings = panel.sweepSettings
            model.input = panel.input
        }
    }

    private var keys: some View {
        // What each key shows under its name. The widths are read at the dial's
        // current spot, so they're only approximate as the dial moves (the screen's
        // own bottom line is the exact one).
        let here = model.readoutCenter
        let rbwValue = (panel.rbwIndex == nil ? "Auto " : "#")
            + AnalyzerLabels.hz(AnalyzerLabels.bandWidthHz(center: here, width: panel.rbw))
        return HStack(spacing: 4) {
            PanelKey(name: "SPAN", value: AnalyzerLabels.span(center: here, span: panel.span),
                     lit: panel.active == .span) { press(.span) }
            PanelKey(name: "RES BW", value: rbwValue, lit: panel.active == .rbw) { press(.rbw) }
            PanelKey(name: "REF", value: "\(Int(panel.referenceDb)) dBm", lit: panel.active == .reference) {
                press(.reference)
            }
            PanelKey(name: "TRACE", value: panel.traceMode.name, lit: false) {
                haptics.tick(strength: 0.4)
                panel = panel.nextTraceMode()
                model.clear()  // a new trace mode starts a fresh trace
            }
            PanelKey(name: "VIEW", value: panel.view.name, lit: false) {
                haptics.tick(strength: 0.4)
                panel = panel.nextView()
            }
            PanelKey(name: "INPUT", value: panel.input.name, lit: false) {
                haptics.tick(strength: 0.4)
                panel = panel.nextInput()
            }
            LockLamp(status: tuneIn.status)
        }
    }

    private func press(_ key: ActiveFunction) {
        haptics.tick(strength: 0.4)
        panel = panel.pressing(key)
    }
}

/// Placeholder key: a plain box with its name, and its setting under it. Lit when active.
struct PanelKey: View {
    let name: String
    let value: String
    let lit: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(name)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(Color(hex: 0xd9d9d9))
                Text(value)
                    .font(.system(size: 8, design: .monospaced))
                    .foregroundStyle(Color(hex: 0x8e8e93))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 2)
            .frame(maxWidth: .infinity)
            .background(Color(hex: 0x2e3134), in: RoundedRectangle(cornerRadius: 4))
            .overlay(
                // Amber edge: "this is what the knob changes".
                RoundedRectangle(cornerRadius: 4)
                    .stroke(lit ? Color(hex: 0xffb020) : Color(hex: 0x2e3134), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

/// Placeholder LOCK lamp: dark until the dial is locked on a transmission,
/// then it brightens over the hold (TuneInTuning.lockHoldSeconds) and stays
/// fully lit once Bess has printed it. It says nothing about how close you
/// are before that: finding it is your job, the analyzer's picture is the guide.
struct LockLamp: View {
    let status: TuneInWatcher.Status

    var body: some View {
        let glow = status.stage == .locked ? 0.35 + 0.65 * status.hold : 0
        VStack(spacing: 3) {
            Circle()
                .fill(Color(hex: 0xffb020))  // amber, like the lit keys
                .frame(width: 10, height: 10)
                .opacity(0.15 + 0.85 * glow)
            Text("LOCK")
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(Color(hex: 0xd9d9d9))
        }
        .frame(width: 34)
    }
}
