import SwiftUI
import AsunderCore

/// THE COMB PAGE'S GLASS. Top to bottom:
///   - the frequency in large digits, and the LOCK plate;
///   - the trace, with a needle fixed in the middle: where you're tuned;
///   - the ruler: a comb of 100 teeth that slides along with the band;
///   - the spectrogram: past sweeps, newest at the top.
///
/// Drag anywhere on it to tune. The band sticks to your finger, so drag a
/// signal to the needle.
struct CombGlass: View {
    let comb: Comb
    let model: AnalyzerModel
    let dial: DialModel
    let lock: TuneInWatcher.Status
    let marks: [BandPosition]

    private typealias Colors = AnalyzerScreen.Colors
    @State private var spectrogram = SpectrogramPicture()
    /// Where the finger was last. nil when nothing is touching.
    @State private var lastX: CGFloat?

    /// How tall the ruler is, in points, and how long its three sizes of tooth are.
    private static let rulerHeight: CGFloat = 32
    private static let toothLengths: [CGFloat] = [5, 9, 14]

    private var isLocked: Bool { lock.stage == .locked }

    var body: some View {
        VStack(spacing: 6) {
            topRow
            GeometryReader { geo in
                Canvas { context, size in draw(in: context, size: size) }
                    .contentShape(Rectangle())
                    .gesture(tuning(width: geo.size.width))
            }
            .accessibilityElement()
            .accessibilityLabel("Analyzer. Drag left or right to tune.")
            bottomRow
        }
        .padding(8)
        .background(Look.glass, in: RoundedRectangle(cornerRadius: Look.keyCorner))
        // The whole glass gets an amber edge when you're locked on.
        .overlay(RoundedRectangle(cornerRadius: Look.keyCorner)
            .stroke(isLocked ? Look.lamp : Look.edge, lineWidth: isLocked ? 2 : 1))
    }

    // MARK: Dragging

    private func tuning(width: CGFloat) -> some Gesture {
        // minimumDistance 0: it stops the instant you touch it, like the wheel.
        DragGesture(minimumDistance: 0)
            .onChanged { touch in
                if lastX == nil {
                    dial.grab()
                    lastX = touch.startLocation.x
                }
                dial.drag(acrossGlass: Double((touch.location.x - lastX!) / max(width, 1)))
                lastX = touch.location.x
            }
            .onEnded { _ in
                lastX = nil
                dial.release()
            }
    }

    // MARK: The words

    private var topRow: some View {
        let level = model.readoutMarkerDb
        return HStack(alignment: .bottom, spacing: 8) {
            SegmentDigits(text: Comb.label(at: dial.needle), height: Look.combDigitHeight, digits: 5)
            Text(currentBandDisplay.unit(at: dial.needle)).screenText(dim: true)
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 6) {
                lockPlate
                Text(level > -199 ? "\(TuningIn.fixed(level, decimals: 1)) dBm" : "---").screenText()
            }
        }
    }

    /// Dark until you're locked on, then it lights and brightens over the hold,
    /// like the bench's LOCK lamp.
    private var lockPlate: some View {
        let glow = isLocked ? 0.35 + 0.65 * lock.hold : 0
        return Text("LOCK")
            .font(Look.engraved)
            .foregroundStyle(isLocked ? Look.glass : Look.quietLabel)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(Look.lamp.opacity(glow), in: RoundedRectangle(cornerRadius: Look.keyCorner))
            .overlay(RoundedRectangle(cornerRadius: Look.keyCorner)
                .stroke(isLocked ? Look.lamp : Look.edge, lineWidth: 1))
            .accessibilityLabel("Lock lamp")
            .accessibilityValue(isLocked ? "Locked" : "Not locked")
    }

    private var bottomRow: some View {
        HStack {
            Text("Span \(Int(comb.spanMHz)) MHz").screenText()
            Spacer()
            Text("Ref \(Int(CombTuning.referenceDb)) dBm · \(Int(AnalyzerTuning.dbPerDivision)) dB/div")
                .screenText(dim: true)
        }
    }

    // MARK: The drawing

    private func draw(in context: GraphicsContext, size: CGSize) {
        _ = model.frameCount  // reading this is what redraws it every frame
        let trace = model.traces.trace
        let needle = model.readoutNeedle
        let reference = CombTuning.referenceDb
        let middle = size.width / 2
        let traceHeight = (size.height - Self.rulerHeight) * CGFloat(CombTuning.traceShare)
        let historyTop = traceHeight + Self.rulerHeight

        // The spectrogram, slid by the same nudge as the trace so they line up.
        if let image = spectrogram.image(for: trace, referenceDb: reference, frame: model.frameCount) {
            var below = context
            below.clip(to: Path(CGRect(x: 0, y: historyTop, width: size.width, height: size.height - historyTop)))
            let x = -model.nudge * size.width / Double(trace.points - 1)
            below.draw(Image(decorative: image, scale: 1).interpolation(.none),
                       in: CGRect(x: x, y: historyTop, width: size.width, height: size.height - historyTop))
        }

        context.stroke(AnalyzerScreen.grid(width: size.width, traceHeight: traceHeight),
                       with: .color(Colors.grid), lineWidth: 1)

        // Your saved markers, faint and behind the trace.
        for mark in marks {
            let across = 0.5 + needle.distance(to: mark) / comb.span
            guard across >= 0 && across <= 1 else { continue }
            context.fill(Path(CGRect(x: across * size.width, y: 0, width: AnalyzerTuning.markWidth, height: size.height)),
                         with: .color(Look.lamp.opacity(AnalyzerTuning.markOpacity)))
        }

        // The needle: a faint line from top to bottom that never moves.
        context.fill(Path(CGRect(x: middle - 0.5, y: 0, width: 1, height: size.height)),
                     with: .color(Look.needle.opacity(0.35)))

        drawRuler(in: context, size: size, top: traceHeight, needle: needle)

        // The trace, clipped to its own part of the glass, with its glow underneath.
        var above = context
        above.clip(to: Path(CGRect(x: 0, y: 0, width: size.width, height: traceHeight)))
        let path = AnalyzerScreen.tracePath(trace, nudge: model.nudge,
                                            box: CGRect(x: 0, y: 0, width: size.width, height: traceHeight)) {
            AnalyzerScreen.depth(db: $0, referenceDb: reference)
        }
        above.drawLayer { glow in
            glow.addFilter(.blur(radius: AnalyzerTuning.traceGlow))
            glow.opacity = AnalyzerTuning.traceGlowOpacity
            glow.stroke(path, with: .color(Colors.trace), lineWidth: 3)
        }
        above.stroke(path, with: .color(Colors.trace), lineWidth: 1.2)

        // The diamond, standing on the trace where you're tuned.
        let center = (trace.points - 1) / 2
        if trace.counts[center] > 0 {
            let level = AnalyzerScreen.depth(db: trace.values[center], referenceDb: reference) * traceHeight
            above.fill(AnalyzerScreen.diamond(x: middle, standingOn: level), with: .color(Colors.marker))
        }
    }

    /// The comb: every tooth is a round frequency, so the teeth slide with the band.
    private func drawRuler(in context: GraphicsContext, size: CGSize, top: CGFloat, needle: BandPosition) {
        var teeth = Path()
        for tooth in comb.ruler(dial: needle) {
            let x = tooth.across * size.width
            teeth.move(to: CGPoint(x: x, y: top))
            teeth.addLine(to: CGPoint(x: x, y: top + Self.toothLengths[tooth.size]))
            // A number too near the edge to fit whole is left off.
            if let label = tooth.label, abs(tooth.across - 0.5) < 0.45 {
                context.draw(Text(label).font(Look.screen).foregroundStyle(Look.label),
                             at: CGPoint(x: x, y: top + 23))
            }
        }
        context.stroke(teeth, with: .color(Look.quietLabel), lineWidth: 1)
    }
}
