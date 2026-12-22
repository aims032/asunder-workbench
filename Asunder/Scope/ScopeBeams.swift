import SwiftUI
import AsunderCore

// THE SCOPE'S TWO BEAM MODES, drawn inside ScopeScreen. Both use the knobs
// (ScopePanelState) and redraw every frame (they read ScopeModel.time).
//
// WAVEFORM: the sound on the patched phone line, drawn the way a lab
// oscilloscope draws it. The beam sweeps left to right over time and the
// sound moves it up and down. Every frame it
//   1. asks the core for the latest slice of sound (ScopeSignal.swift),
//   2. finds where the sweep should start so a steady wave holds still
//      (the trigger, ScopeTrace.swift),
//   3. draws one screen's worth from there as a glowing green line.
// With nothing on the input the slice is all zeros, so the line is flat.
//
// XY: a picture drawn by a stereo sound. The LEFT channel moves the beam
// sideways and the RIGHT channel moves it up and down (ScopeXY.swift). There
// is no time axis, so the TIME knob does nothing here. The points are joined
// up, each little stroke sorted by how fast the beam was moving: slow strokes
// are drawn bright and fast ones dim, the way a real tube glows where the
// beam lingers. With nothing on the input the beam rests: a flat line
// (Evan's rule), or a dot if ScopeTuning.idleFlatLineInXY is false.
//
// What you see, back to front: the grid, the beam's glow, the beam.
// The numbers are in ScopeTuning (Waveform mode, XY mode and The signal).

enum ScopeBeams {
    static let glass = Color(hex: 0x020604)
    static let beam = Color(hexString: ScopeTuning.xyColor)

    /// The grid. The middle lines are drawn twice so they show a little
    /// brighter, like the center lines on a real scope.
    static func grid(_ size: CGSize) -> Path {
        var path = Path()
        let across = Int(ScopeTuning.gridAcross)
        let up = Int(ScopeTuning.gridUp)
        for i in 0...across {
            let x = CGFloat(i) / CGFloat(across) * size.width
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: size.height))
        }
        for i in 0...up {
            let y = CGFloat(i) / CGFloat(up) * size.height
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: size.width, y: y))
        }
        path.move(to: CGPoint(x: size.width / 2, y: 0))
        path.addLine(to: CGPoint(x: size.width / 2, y: size.height))
        path.move(to: CGPoint(x: 0, y: size.height / 2))
        path.addLine(to: CGPoint(x: size.width, y: size.height / 2))
        return path
    }

    /// The glass and the grid, the same in both modes.
    static func drawBackground(_ context: inout GraphicsContext, size: CGSize) {
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(glass))
        context.stroke(grid(size), with: .color(beam.opacity(ScopeTuning.gridOpacity)), lineWidth: 1)
    }

    /// Out of focus, the beam gets thicker and blurrier.
    static func softness(focus: Double) -> Double { (1 - focus) * ScopeTuning.focusBlur }
    static func coreWidth(focus: Double) -> Double {
        ScopeTuning.xyLineWidth * (1 + (1 - focus) * (ScopeTuning.focusSpread - 1))
    }

    /// Draw one channel's sound as a wave across the screen. `samples` holds two
    /// screens' worth, and `position` is how far up the beam sits, in grid squares.
    static func drawWave(_ context: inout GraphicsContext, size: CGSize, samples: [Double],
                         panel: ScopePanelState, channel: Int, position: Double) {
        let T = ScopeTuning.self
        let visible = T.tracePoints
        let volts = panel.volts(channel: channel)
        // Start where the wave climbs through the trigger level, so it holds still.
        let start = ScopeTrace.sweepStart(samples, level: panel.triggerSquares * volts, visible: visible)

        var trace = Path()
        let dx = size.width / Double(visible - 1)
        // The horizontal position slides the whole trace sideways.
        let shift = panel.positionAcross / T.gridAcross * size.width
        for i in 0..<visible {
            let y = ScopeTrace.depth(samples[start + i], perDivision: volts, position: position) * size.height
            let point = CGPoint(x: shift + Double(i) * dx, y: y)
            if i == 0 { trace.move(to: point) } else { trace.addLine(to: point) }
        }

        stroke(&context, trace, width: T.xyGlow, opacity: 0.5 * panel.intensity, blur: T.xyGlow)
        stroke(&context, trace, width: coreWidth(focus: panel.focus),
               opacity: panel.intensity, blur: softness(focus: panel.focus))
    }

    /// Stroke `path` in the beam's color, blurred by `blur` (none if tiny).
    static func stroke(_ context: inout GraphicsContext, _ path: Path, width: Double,
                       opacity: Double, blur: Double) {
        context.drawLayer { layer in
            if blur > 0.2 { layer.addFilter(.blur(radius: blur)) }
            layer.opacity = opacity
            layer.stroke(path, with: .color(beam),
                         style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
    }
}

/// WAVEFORM mode.
struct WaveTrace: View {
    let model: ScopeModel
    let panel: ScopePanelState

    var body: some View {
        Canvas { context, size in
            _ = model.time  // redraw on every frame
            let T = ScopeTuning.self
            ScopeBeams.drawBackground(&context, size: size)

            // The slice of sound: two screens' worth, so the trigger has a whole
            // screen to search and still leaves a whole screen to draw.
            let visible = T.tracePoints
            var samples = [Double](repeating: 0, count: visible * 2)
            let step = ScopeTrace.secondsPerSample(timePerDivision: panel.time, pointsAcross: visible)
            // The slice ends at "now" on the tape.
            let tapeNow = Date().timeIntervalSince1970 - model.tapeStartedAt
            ScopeSignal.window(into: &samples, transmission: model.player.transmission, line: model.line,
                               playing: model.playing, startSeconds: tapeNow - Double(samples.count - 1) * step,
                               secondsPerSample: step, clarity: model.clarity)
            ScopeBeams.drawWave(&context, size: size, samples: samples, panel: panel,
                                channel: 1, position: panel.positionUp)
        }
    }
}

/// THE CLOSER VIEW: the signal on the pinned frequency, channel 1 in the top
/// half and channel 2 in the bottom half (AsunderCore/CloserView.swift).
struct CloserViewTrace: View {
    let model: ScopeModel
    let panel: ScopePanelState
    /// The pinned transmission.
    let entry: ScheduledTransmission

    var body: some View {
        Canvas { context, size in
            _ = model.time  // redraw on every frame
            ScopeBeams.drawBackground(&context, size: size)

            // Two screens' worth of sound, ending now (see WaveTrace).
            var samples = [Double](repeating: 0, count: ScopeTuning.tracePoints * 2)
            let step = ScopeTrace.secondsPerSample(timePerDivision: panel.time,
                                                   pointsAcross: ScopeTuning.tracePoints)
            let start = model.closerViewSeconds(entry) - Double(samples.count - 1) * step
            let clarity = model.closerViewClarity(entry)
            for channel in [1, 2] {
                CloserView.window(into: &samples, transmission: entry.recording, channel: channel,
                                  startSeconds: start, secondsPerSample: step, clarity: clarity)
                ScopeBeams.drawWave(&context, size: size, samples: samples, panel: panel, channel: channel,
                                    position: panel.positionUp + CloserView.position(channel: channel))
            }
        }
        .overlay(alignment: .leading) {
            // Which beam is which, each in the middle of its own half.
            VStack(spacing: 0) {
                channelName("CH 1")
                channelName("CH 2")
            }
            .padding(.leading, 4)
        }
    }

    private func channelName(_ name: String) -> some View {
        Text(name)
            .font(.system(size: 8, design: .monospaced))
            .foregroundStyle(Color(hex: 0x7d858a))
            .frame(maxHeight: .infinity)
    }
}

/// XY mode.
struct XYBeam: View {
    let model: ScopeModel
    let panel: ScopePanelState

    var body: some View {
        Canvas { context, size in
            _ = model.time  // redraw on every frame
            let T = ScopeTuning.self
            let levels = T.xyBrightnessLevels
            ScopeBeams.drawBackground(&context, size: size)

            // The two channels' samples: the last few hundredths of a second,
            // ending at "now" on the tape.
            let n = T.xyPoints
            var left = [Double](repeating: 0, count: n)
            var right = [Double](repeating: 0, count: n)
            let step = T.xyWindowSeconds / Double(n - 1)
            let tapeNow = Date().timeIntervalSince1970 - model.tapeStartedAt
            let idle = ScopeXY.window(left: &left, right: &right, line: model.line, playing: model.playing,
                                      startSeconds: tapeNow - T.xyWindowSeconds, secondsPerSample: step,
                                      clarity: model.clarity)

            // One path per brightness level (dimmest first), and the whole figure for the glow.
            var layers = [Path](repeating: Path(), count: levels)
            var whole = Path()

            if idle {
                // The resting beam, where the position knobs have put it.
                let cx = ScopeXY.across(0, perDivision: 1, position: panel.positionAcross) * size.width
                let cy = ScopeTrace.depth(0, perDivision: 1, position: panel.positionUp) * size.height
                var rest = Path()
                if ScopeSignal.idleShape(xyMode: true) == .flatLine {
                    rest.move(to: CGPoint(x: 0, y: cy))
                    rest.addLine(to: CGPoint(x: size.width, y: cy))
                } else {
                    // A dot: a stroke too short to see as a line (the round end makes it a dot).
                    rest.move(to: CGPoint(x: cx, y: cy))
                    rest.addLine(to: CGPoint(x: cx + 0.01, y: cy))
                }
                layers[levels - 1] = rest
                whole = rest
            } else {
                var last = CGPoint.zero
                var lastLevel = -1
                for i in 0..<n {
                    let x = ScopeXY.across(left[i], perDivision: panel.volts(channel: 1),
                                           position: panel.positionAcross) * size.width
                    let y = ScopeTrace.depth(right[i], perDivision: panel.volts(channel: 2),
                                             position: panel.positionUp) * size.height
                    let point = CGPoint(x: x, y: y)
                    if i == 0 {
                        whole.move(to: point)
                    } else {
                        whole.addLine(to: point)
                        // How far the beam went since the last sample, in grid squares.
                        let dxSquares = (x - last.x) / size.width * T.gridAcross
                        let dySquares = (y - last.y) / size.height * T.gridUp
                        let squares = (dxSquares * dxSquares + dySquares * dySquares).squareRoot()
                        let level = ScopeXY.beamLevel(squares: squares, levels: levels)
                        // Carry on the same stroke while the brightness level stays the same.
                        if level != lastLevel { layers[level].move(to: last) }
                        layers[level].addLine(to: point)
                        lastLevel = level
                    }
                    last = point
                }
            }

            ScopeBeams.stroke(&context, whole, width: T.xyGlow, opacity: 0.3 * panel.intensity, blur: T.xyGlow)
            // One layer per brightness level, from xyDimmest up to full.
            for k in 0..<levels {
                let brightness = T.xyDimmest + Double(k + 1) / Double(levels) * (1 - T.xyDimmest)
                ScopeBeams.stroke(&context, layers[k], width: ScopeBeams.coreWidth(focus: panel.focus),
                                  opacity: brightness * panel.intensity,
                                  blur: ScopeBeams.softness(focus: panel.focus))
            }
        }
    }
}

extension Color {
    /// A color from a "#7dffb0" string (how ScopeTuning writes its colors).
    init(hexString: String) {
        let digits = hexString.hasPrefix("#") ? String(hexString.dropFirst()) : hexString
        self.init(hex: UInt32(digits, radix: 16) ?? 0xffffff)
    }
}
