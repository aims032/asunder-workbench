import SwiftUI
import AsunderCore

/// THE TAPE DECK'S FRONT: a small wave screen, a bar showing the whole tape,
/// and five keys.
///   ◀ ▶     the recording before or after this one
///   PLAY    start and stop
///   SPEED   full, half, a quarter, an eighth. Slower is also lower, and the
///           screen zooms in to match.
///   FLAG    "there's something here"
/// Drag the wave to move the tape by hand, or touch the bar to jump.
///
/// PLACEHOLDER LOOK and place. The real deck is Evan's artwork.
struct TapeDeckPanel: View {
    let model: TapeDeckModel
    let haptics: Haptics

    /// Where the tape was when a drag on the wave began.
    @State private var dragFrom: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                Spacer()
                Text(status)
            }
            .font(Look.engraved)
            .foregroundStyle(Look.quietLabel)
            .lineLimit(1)

            wave
            wholeTape
            keys
        }
        .padding(12)
    }

    /// "TAPE 2/3 · 142.3 MHz · 22 Dec, 18:05"
    private var title: String {
        guard let picked = model.picked, let index = model.index else { return "NO RECORDINGS" }
        let place = currentBandDisplay.label(at: BandPosition(picked.position))
        let when = Date(timeIntervalSince1970: picked.startedAtSeconds)
            .formatted(.dateTime.day().month(.abbreviated).hour().minute())
        return "TAPE \(index + 1)/\(model.recordings.count) · \(place) MHz · \(when)"
    }

    /// PLACEHOLDER words.
    private var status: String {
        switch model.flagAnswer {
        case .nothingHere: return "NOTHING HERE"
        case .tooFast: return "TOO FAST"
        case nil: break
        }
        guard let picked = model.picked else { return "" }
        if !model.isReady { return "REWINDING" }
        return picked.detailFound ? "● FOUND" : LivePrint.stamp(model.seconds)
    }

    /// The sound either side of the tape head (the line down the middle).
    private var wave: some View {
        GeometryReader { geo in
            Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Look.glass))
                let half = model.screenSeconds / 2
                let columns = max(1, Int(size.width))
                let slices = TapeSound.wave(model.samples, rate: RecTuning.tapeRate,
                                            from: model.seconds - half, to: model.seconds + half,
                                            columns: columns)
                // A stroke in each column from the lowest to the highest the sound gets.
                func y(_ sample: Float) -> Double {
                    let up = max(-1, min(1, Double(sample) * RecTuning.screenGain))
                    return size.height / 2 * (1 - up)
                }
                var path = Path()
                for (i, slice) in slices.enumerated() {
                    let x = (Double(i) + 0.5) / Double(columns) * size.width
                    path.move(to: CGPoint(x: x, y: y(slice.high)))
                    path.addLine(to: CGPoint(x: x, y: y(slice.low) + 1))  // +1 so silence still draws
                }
                context.stroke(path, with: .color(Look.scopeGlow), lineWidth: 1)

                var head = Path()
                head.move(to: CGPoint(x: size.width / 2, y: 0))
                head.addLine(to: CGPoint(x: size.width / 2, y: size.height))
                context.stroke(head, with: .color(Look.needle), lineWidth: 1)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 2)
                .onChanged { touch in
                    if dragFrom == nil {
                        model.pause()
                        dragFrom = model.seconds
                    }
                    // The wave follows the finger: dragging left moves the tape on.
                    let moved = -touch.translation.width / max(1, geo.size.width) * model.screenSeconds
                    model.move(to: (dragFrom ?? 0) + moved)
                }
                .onEnded { _ in dragFrom = nil })
        }
        .clipShape(RoundedRectangle(cornerRadius: Look.faceplateCorner))
        .frame(height: 84)
        .accessibilityHidden(true)
    }

    /// Where the head is on the whole tape.
    private var wholeTape: some View {
        GeometryReader { geo in
            let share = model.length > 0 ? model.seconds / model.length : 0
            ZStack(alignment: .leading) {
                Capsule().fill(Look.recess).frame(height: 4)
                Capsule().fill(Look.needle).frame(width: 3, height: 14)
                    .offset(x: share * (geo.size.width - 3))
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { touch in
                model.move(to: touch.location.x / max(1, geo.size.width) * model.length)
            })
        }
        .frame(height: 24)
        .accessibilityHidden(true)
    }

    private var keys: some View {
        HStack(spacing: 6) {
            BenchKey(name: "◀", value: "OLDER") { tap { model.step(-1) } }
                .accessibilityLabel("Older recording")
            BenchKey(name: "PLAY", value: model.playing ? "STOP" : "START", lamp: model.playing ? .on : .off) {
                tap { model.pressPlay() }
            }
            BenchKey(name: "SPEED", value: Self.speedText(model.speed)) { tap { model.pressSpeed() } }
            BenchKey(name: "FLAG", value: model.picked?.detailFound == true ? "FOUND" : "HERE?",
                     lamp: model.picked?.detailFound == true ? .on : .off) {
                // The lock pulse when it's right, a soft tick when it isn't.
                if model.pressFlag() { haptics.lock() } else { haptics.tick(strength: 0.2) }
            }
            BenchKey(name: "▶", value: "NEWER") { tap { model.step(1) } }
                .accessibilityLabel("Newer recording")
        }
        .fixedSize(horizontal: false, vertical: true)
        .disabled(model.picked == nil)
        .opacity(model.picked == nil ? 0.4 : 1)
    }

    private func tap(_ action: () -> Void) {
        haptics.tick(strength: 0.4)
        action()
    }

    /// 0.125 → "1/8".
    private static func speedText(_ speed: Double) -> String {
        speed == 1 ? "FULL" : "1/\(Int((1 / speed).rounded()))"
    }
}
