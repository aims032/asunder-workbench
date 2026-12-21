import SwiftUI
import AsunderCore

/// THE ANALYZER'S SCREEN: the digital half of the instrument.
///
/// Modeled on the Keysight N9032B's swept display (Confirmed Nov 20): a dark
/// screen, a 10 x 10 grid, a glowing trace, a diamond marker, and the settings
/// written around the edge in the same places the Keysight writes them
/// (reference level top left, marker top right, center/span/RBW/sweep along
/// the bottom). In Split view the spectrogram sits under the trace: each row is
/// one past sweep, newest at the top, brighter = stronger.
///
/// The screen counts as display, not artwork, so it's built properly now. The
/// colors below are placeholders that Evan can change in one place.
struct AnalyzerScreen: View {
    let model: AnalyzerModel
    let panel: AnalyzerPanelState
    /// Where the MARK key pinned a transmission, or nil if nothing is pinned.
    var pinned: BandPosition? = nil

    /// Screen colors. Amber trace, like the bench's VU lights.
    enum Colors {
        static let glass = Color(hex: 0x07090a)
        static let grid = Color(hex: 0x2c3236)
        static let trace = Color(hex: 0xffc23d)
        static let marker = Color.white
        static let text = Color(hex: 0xc9ced1)
        static let dimText = Color(hex: 0x7d858a)
    }

    /// The spectrogram picture, remade every few frames (see SpectrogramPicture).
    @State private var spectrogram = SpectrogramPicture()

    var body: some View {
        VStack(spacing: 4) {
            topRow
            GeometryReader { geo in
                glass(size: geo.size)
            }
            .clipped()
            bottomRows
        }
        .padding(6)
        .background(Colors.glass, in: RoundedRectangle(cornerRadius: 4))
    }

    // MARK: The words around the edge

    /// On LINE the screen runs across the voice range instead of the band, so
    /// the words around the edge say that instead.
    private var onLine: Bool { panel.input == .line }

    private var centerHz: Double {
        onLine ? Voiceprint.lineHz(at: 0.5) : currentBandDisplay.frequency(at: model.readoutCenter)
    }

    /// The marker rides on the dial, which is only the middle of the screen
    /// until the joystick slides the window away from it.
    private var markerHz: Double {
        onLine ? centerHz : currentBandDisplay.frequency(at: model.readoutDial)
    }

    private var topRow: some View {
        let markerDb = model.readoutMarkerDb
        let markerText = markerDb > -199 ? "\(TuningIn.fixed(markerDb, decimals: 1)) dBm" : "---"
        return HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Ref \(TuningIn.fixed(panel.referenceDb, decimals: 1)) dBm").screenText()
                Text("\(Int(AnalyzerTuning.dbPerDivision)) dB/div · \(panel.traceMode.name)").screenText(dim: true)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 0) {
                Text("Mkr1 \(AnalyzerLabels.hz(markerHz))").screenText()
                Text(markerText).screenText()
            }
        }
    }

    private var bottomRows: some View {
        let center = model.readoutCenter
        let sweep = onLine ? LineTuning.sweepSeconds : panel.sweepSeconds
        return VStack(spacing: 0) {
            HStack {
                Text(onLine ? "Start \(AnalyzerLabels.hz(LineTuning.lowHz))" : "Center \(AnalyzerLabels.hz(centerHz))")
                    .screenText()
                Spacer()
                Text(onLine ? "Stop \(AnalyzerLabels.hz(LineTuning.highHz))"
                            : "Span \(AnalyzerLabels.span(center: center, span: panel.span))")
                    .screenText()
            }
            HStack {
                // A "#" means set by hand, not Auto: the Keysight's own convention.
                Text(onLine
                     ? "Input LINE · \(model.patchedLine ?? "nothing patched")"
                     : "\(panel.rbwIndex != nil ? "#" : "")Res BW \(AnalyzerLabels.hz(AnalyzerLabels.bandWidthHz(center: center, width: panel.rbw)))")
                    .screenText(dim: true)
                Spacer()
                Text("Sweep \(AnalyzerLabels.seconds(sweep))").screenText(dim: true)
            }
        }
    }

    // MARK: The glass

    private func glass(size: CGSize) -> some View {
        // Where the trace and the spectrogram go, depending on the view.
        let traceHeight: CGFloat = switch panel.view {
        case .trace: size.height
        case .split: size.height / 2
        case .spectrogram: 0
        }
        let spectroTop = panel.view == .split ? traceHeight : 0
        let spectroHeight = size.height - traceHeight
        let zoomBox = Self.zoomBox(size: size, traceHeight: traceHeight)

        return ZStack(alignment: .topLeading) {
            Canvas { context, _ in
                // Reading frameCount here is what makes this redraw every frame.
                _ = model.frameCount
                let trace = model.traces.trace
                let reference = panel.referenceDb

                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Colors.glass))

                if spectroHeight > 0,
                   let image = spectrogram.image(for: trace, referenceDb: reference, frame: model.frameCount) {
                    let x = -model.nudge * size.width / Double(trace.points - 1)
                    // Drawn without smoothing, so each past sweep stays a crisp row.
                    context.draw(Image(decorative: image, scale: 1).interpolation(.none),
                                in: CGRect(x: x, y: spectroTop, width: size.width, height: spectroHeight))
                }

                context.stroke(Self.grid(width: size.width, traceHeight: traceHeight),
                               with: .color(Colors.grid), lineWidth: 1)

                let tracePath = Self.tracePath(trace, nudge: model.nudge, box: CGRect(x: 0, y: 0, width: size.width, height: traceHeight)) {
                    Self.depth(db: $0, referenceDb: reference)
                }
                // The glow: the same trace, wider and blurred, underneath.
                context.drawLayer { glow in
                    glow.addFilter(.blur(radius: AnalyzerTuning.traceGlow))
                    glow.opacity = AnalyzerTuning.traceGlowOpacity
                    glow.stroke(tracePath, with: .color(Colors.trace), lineWidth: 3)
                }
                context.stroke(tracePath, with: .color(Colors.trace), lineWidth: 1.2)

                // The marker: a diamond on the trace where the dial is. That's the
                // middle, unless the joystick has slid the window to one side; slid
                // far enough, the dial is off the screen and there's no diamond.
                if let point = model.markerPoint(in: trace), trace.counts[point] > 0 && traceHeight > 0 {
                    let x = size.width * Double(point) / Double(trace.points - 1)
                    let y = Self.depth(db: trace.values[point], referenceDb: reference) * traceHeight
                    let r = 5.0
                    var diamond = Path()
                    diamond.move(to: CGPoint(x: x, y: y - r))
                    diamond.addLine(to: CGPoint(x: x + r, y: y))
                    diamond.addLine(to: CGPoint(x: x, y: y + r))
                    diamond.addLine(to: CGPoint(x: x - r, y: y))
                    diamond.closeSubpath()
                    context.fill(diamond, with: .color(Colors.marker))
                }

                // THE PIN: the MARK key's thin upright line. It stays on the
                // transmission it was dropped on while the trace slides under the
                // dial. Off the edge of the screen it isn't drawn.
                if !onLine, let pinned {
                    let across = 0.5 + model.windowCenter.distance(to: pinned) / panel.span
                    if across >= 0 && across <= 1 {
                        context.fill(Path(CGRect(x: across * size.width, y: 0, width: 1.5, height: size.height)),
                                     with: .color(Colors.marker.opacity(0.7)))
                    }
                }

                // THE ZOOM WINDOW (always on, BAND only): a box in the top right corner
                // with its own trace of just the few notches around the dial. It has its
                // own, magnified level scale. See TuneInTuning.zoomNotches.
                if !onLine && size.width > 0 {
                    context.fill(Path(zoomBox), with: .color(Colors.glass))
                    var inside = context
                    inside.clip(to: Path(zoomBox))
                    let zoomPath = Self.tracePath(model.traces.zoom, nudge: model.zoomNudge, box: zoomBox) { db in
                        // The window's own level scale (TuneInTuning.zoomTopDropDb, zoomRangeDb).
                        let down = (reference - TuneInTuning.zoomTopDropDb - db) / TuneInTuning.zoomRangeDb
                        return max(0, min(1, down))
                    }
                    inside.stroke(zoomPath, with: .color(Colors.trace), lineWidth: 1.2)

                    // The box's edge, and a tick top and bottom at its middle: where the dial is.
                    var frame = Path(zoomBox)
                    frame.move(to: CGPoint(x: zoomBox.midX, y: zoomBox.minY))
                    frame.addLine(to: CGPoint(x: zoomBox.midX, y: zoomBox.minY + 5))
                    frame.move(to: CGPoint(x: zoomBox.midX, y: zoomBox.maxY - 5))
                    frame.addLine(to: CGPoint(x: zoomBox.midX, y: zoomBox.maxY))
                    context.stroke(frame, with: .color(Colors.dimText), lineWidth: 1)
                }
            }

            if !onLine && size.width > 0 {
                Text("ZOOM \(AnalyzerLabels.span(center: model.readoutCenter, span: AnalyzerModel.zoomSpan))")
                    .font(.system(size: 8, design: .monospaced))
                    .foregroundStyle(Colors.dimText)
                    .offset(x: zoomBox.minX + 4, y: zoomBox.minY + 3)
            }
        }
    }

    // MARK: Drawing helpers

    /// How far down a level sits, 0 (top) to 1 (bottom), clamped.
    static func depth(db: Double, referenceDb: Double) -> Double {
        let range = AnalyzerTuning.dbPerDivision * Double(AnalyzerTuning.divisions)
        return max(0, min(1, (referenceDb - db) / range))
    }

    /// The 10 x 10 grid over the trace's part of the screen.
    static func grid(width: CGFloat, traceHeight: CGFloat) -> Path {
        var path = Path()
        guard traceHeight > 0 else { return path }
        for i in 0...10 {
            let x = CGFloat(i) / 10 * width
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: traceHeight))
        }
        for i in 0...AnalyzerTuning.divisions {
            let y = CGFloat(i) / CGFloat(AnalyzerTuning.divisions) * traceHeight
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: width, y: y))
        }
        return path
    }

    /// A trace as a line across `box`. Points the sweep hasn't reached yet
    /// (since a new span or a clear) are left out, so you can watch it draw.
    /// `depth` turns a level into 0 (top of the box) ... 1 (bottom).
    static func tracePath(_ trace: AnalyzerTrace, nudge: Double, box: CGRect,
                          depth: (Double) -> Double) -> Path {
        var path = Path()
        guard box.height > 0 else { return path }
        let dx = box.width / Double(trace.points - 1)
        var drawing = false
        for i in 0..<trace.points {
            guard trace.counts[i] > 0 else {
                drawing = false
                continue
            }
            let point = CGPoint(x: box.minX + (Double(i) - nudge) * dx,
                                y: box.minY + depth(trace.values[i]) * box.height)
            if drawing {
                path.addLine(to: point)
            } else {
                path.move(to: point)
                drawing = true
            }
        }
        return path
    }

    /// Where the zoom window sits: top right, its size a share of the trace's part.
    static func zoomBox(size: CGSize, traceHeight: CGFloat) -> CGRect {
        let base = traceHeight > 0 ? traceHeight : size.height / 2
        let width = size.width * TuneInTuning.zoomWidthShare
        return CGRect(x: size.width - width - 4, y: 4, width: width, height: base * TuneInTuning.zoomHeightShare)
    }
}

/// The spectrogram as a picture: one pixel per point across, one row per past
/// sweep down, newest at the top. Remade every third frame: often enough to
/// look live, rarely enough to stay cheap.
final class SpectrogramPicture {
    private var cached: CGImage?
    private var madeAtFrame = -100

    /// How the spectrogram colors a level, from the floor (dark) to strong (near white).
    /// 256 steps of r, g, b, one after another.
    private static let colors: [UInt8] = {
        var lut: [UInt8] = []
        for i in 0..<256 {
            let v = Double(i) / 255
            lut.append(UInt8((255 * min(1, v * 1.6)).rounded()))
            lut.append(UInt8((200 * pow(v, 1.4) + 55 * pow(v, 4)).rounded()))
            lut.append(UInt8((40 * pow(v, 3) + 160 * pow(v, 8)).rounded()))
        }
        return lut
    }()

    func image(for trace: AnalyzerTrace, referenceDb: Double, frame: Int) -> CGImage? {
        if cached == nil || frame - madeAtFrame >= 3 || frame < madeAtFrame {
            cached = Self.make(trace, referenceDb: referenceDb)
            madeAtFrame = frame
        }
        return cached
    }

    private static func make(_ trace: AnalyzerTrace, referenceDb: Double) -> CGImage? {
        let n = trace.points
        let rows = trace.rows
        var bytes = [UInt8](repeating: 255, count: n * rows * 4)
        let lut = colors
        for r in 0..<rows {
            let ringRow = (trace.newestRow - r + rows) % rows
            for i in 0..<n {
                let db = trace.history[ringRow * n + i]
                let at = (r * n + i) * 4
                if db.isNaN {
                    // Nothing measured there yet: plain glass, #07090a.
                    bytes[at] = 7; bytes[at + 1] = 9; bytes[at + 2] = 10
                } else {
                    // Brightness: 1 at the reference level, 0 at spectrogramRangeDb below it.
                    let level = max(0, min(1, 1 - (referenceDb - db) / AnalyzerTuning.spectrogramRangeDb))
                    let k = Int((level * 255).rounded()) * 3
                    bytes[at] = lut[k]; bytes[at + 1] = lut[k + 1]; bytes[at + 2] = lut[k + 2]
                }
            }
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: n, height: rows, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: n * 4,
                       space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

extension Text {
    /// The analyzer screen's lettering: small monospaced, bright or dim.
    func screenText(dim: Bool = false) -> some View {
        self.font(.system(size: 10, design: .monospaced))
            .foregroundStyle(dim ? AnalyzerScreen.Colors.dimText : AnalyzerScreen.Colors.text)
            .lineLimit(1)
    }
}

extension Color {
    /// A color from a web-style hex number: Color(hex: 0xffc23d).
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xff) / 255,
                  green: Double((hex >> 8) & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255,
                  opacity: opacity)
    }
}
