import SwiftUI
import AsunderCore

/// THE CORD BOARD you can touch: pull a plug up out of the shelf at the
/// bottom, carry it to a jack, let go and it drops in. Pull it out and let go
/// in open space and it goes back to the shelf.
///
/// Three parts, kept apart so Evan's artwork can replace the pictures without
/// touching the feel:
///   CordBoardView  the behavior: follows the finger, decides where a plug lands
///   BoardPicture   PLACEHOLDER picture of the jacks and the shelf
///   CordPicture    PLACEHOLDER picture of one cord and its plug
///
/// All the arithmetic (where jacks are, what's nearest) is in
/// AsunderCore/CordBoard.swift, and every feel number is in DeskTuning
/// (Tuning.swift) under "The cord board". The board itself is only ever
/// changed with the patch and unpatch messages.
struct CordBoardView: View {
    let model: SwitchboardModel
    let haptics: Haptics

    var body: some View {
        GeometryReader { geo in
            CordBoardSurface(model: model, haptics: haptics,
                             g: CordBoardGeometry(width: geo.size.width, height: geo.size.height,
                                                  lines: model.layout.outputs.count,
                                                  holesPerLine: DeskTuning.jacksPerLine,
                                                  cords: model.layout.inputs.count))
        }
    }
}

/// The board at a known size.
private struct CordBoardSurface: View {
    let model: SwitchboardModel
    let haptics: Haptics
    let g: CordBoardGeometry

    /// Which hole each cord is in (-1 = on the shelf). Worked out from the
    /// switchboard's cables, remembering last time so a cord doesn't hop to
    /// another hole on its line.
    @State private var seats: [Int] = []
    /// Where each plug is drawn right now.
    @State private var plugs: [CGPoint] = []
    /// The cord being carried, and the jack it would drop into.
    @State private var carrying: Int?
    @State private var hover: Int?
    /// How far the plug's middle was from the finger when it was picked up.
    @State private var grab = CGSize.zero
    /// Did the finger land on nothing? (Then the rest of that touch is ignored.)
    @State private var touchMissed = false

    private var spring: Animation {
        .interpolatingSpring(stiffness: DeskTuning.cordSpringStiffness, damping: DeskTuning.cordSpringDamping)
    }

    private var inputs: [String] { model.layout.inputs }
    private var outputs: [String] { model.layout.outputs }

    var body: some View {
        ZStack(alignment: .topLeading) {
            BoardPicture(g: g, hover: hover)
            if plugs.count == inputs.count {
                ForEach(inputs.indices, id: \.self) { cord in
                    CordPicture(g: g, cord: cord, plug: plugs[cord])
                }
            }
            labels
        }
        .frame(width: g.width, height: g.height)
        .contentShape(Rectangle())
        .gesture(drag)
        // Whenever the cables or the size change, send every plug nobody is
        // holding to where it belongs. The first time, plugs just appear in place.
        .onAppear { reseat(animated: false) }
        .onChange(of: model.board) { reseat(animated: true) }
        .onChange(of: g) { reseat(animated: false) }
    }

    private func reseat(animated: Bool) {
        seats = CordBoard.seats(cables: model.board.cables, inputs: inputs, outputs: outputs,
                                previous: seats, holesPerLine: DeskTuning.jacksPerLine)
        var next = plugs.count == inputs.count ? plugs : Array(repeating: .zero, count: inputs.count)
        for cord in inputs.indices where cord != carrying {
            next[cord] = CGPoint(x: g.restX(seats: seats, cord: cord), y: g.restY(seats: seats, cord: cord))
        }
        if animated {
            withAnimation(spring) { plugs = next }
        } else {
            plugs = next
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { touch in
                if carrying == nil && !touchMissed {
                    pickUp(at: touch.startLocation)
                }
                guard let cord = carrying else { return }
                // The plug follows the finger exactly, riding a little above it, and
                // can't leave the board.
                let x = max(0, min(g.width, touch.location.x + grab.width))
                let y = max(0, min(g.height, touch.location.y + grab.height - DeskTuning.cordLift))
                plugs[cord] = CGPoint(x: x, y: y)
                let jack = g.nearestFreeJack(x: x, y: y, seats: seats, cord: cord)
                if jack != hover {
                    hover = jack
                    if jack != nil { haptics.tick(strength: Float(DeskTuning.cordHoverHaptic)) }
                }
            }
            .onEnded { _ in
                touchMissed = false
                guard let cord = carrying else { return }
                let jack = hover
                // Spring the last little way: into the jack, or back to the shelf.
                withAnimation(spring) {
                    plugs[cord] = jack.map { CGPoint(x: g.jackX($0), y: g.jackY($0)) }
                        ?? CGPoint(x: g.homeX(cord: cord), y: g.homeY)
                }
                carrying = nil
                hover = nil
                drop(cord: cord, jack: jack)
            }
    }

    private func pickUp(at point: CGPoint) {
        guard let cord = g.nearestPlug(x: point.x, y: point.y, seats: seats), cord < plugs.count else {
            touchMissed = true
            return
        }
        carrying = cord
        grab = CGSize(width: plugs[cord].x - point.x, height: plugs[cord].y - point.y)
        // Until it moves, it would drop straight back where it is.
        hover = seats[cord] >= 0 ? seats[cord] : nil
        haptics.tick(strength: Float(DeskTuning.cordGrabHaptic))
    }

    /// A plug was let go: tell the switchboard. `jack` nil means "in open space".
    private func drop(cord: Int, jack: Int?) {
        let input = inputs[cord]
        let now = model.board.cables[input]
        guard let jack else {
            if now != nil { model.apply(.unpatch(to: input)) }
            return
        }
        haptics.tick(strength: Float(DeskTuning.cordPlugHaptic))
        // Note the exact hole first, so the seat arithmetic keeps the plug in
        // the hole it was dropped into rather than the first empty one.
        seats[cord] = jack
        let line = outputs[g.line(ofJack: jack)]
        if now != line {
            model.apply(.patch(from: line, to: input))
        } else {
            // Same line, other hole: the switchboard has nothing to change, so
            // just work the seats out again.
            reseat(animated: true)
        }
    }

    /// Placeholder names. What the lines and instruments are really called is Evan's.
    private var labels: some View {
        ZStack(alignment: .topLeading) {
            ForEach(outputs.indices, id: \.self) { line in
                label(outputs[line].replacingOccurrences(of: "line-", with: "L"))
                    .frame(width: g.pitch)
                    .position(x: (Double(line) + 0.5) * g.pitch, y: g.jackTop - g.pitch * 0.5 - 10)
            }
            ForEach(inputs.indices, id: \.self) { cord in
                let name = inputs[cord]
                label("\(name)\n\(model.board.cables[name] ?? "unplugged")")
                    .frame(width: g.width / Double(inputs.count))
                    .position(x: g.homeX(cord: cord), y: g.height - 14)
            }
        }
        .allowsHitTesting(false)
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 9, design: .monospaced))
            .foregroundStyle(Color(hex: 0x8e8e93))
            .multilineTextAlignment(.center)
    }
}

/// Placeholder picture: a ring per jack, a small socket per cord in the shelf,
/// and a brighter ring on the jack the carried plug would drop into.
private struct BoardPicture: View {
    let g: CordBoardGeometry
    let hover: Int?

    var body: some View {
        Canvas { context, _ in
            for jack in 0..<g.jackCount {
                let ring = Self.circle(g.jackX(jack), g.jackY(jack), g.jackRadius)
                context.fill(ring, with: .color(Color(hex: 0x161616)))
                context.stroke(ring, with: .color(Color(hex: 0x5c5c5c)), lineWidth: 1.5)
            }
            for cord in 0..<g.cords {
                context.fill(Self.circle(g.homeX(cord: cord), g.homeY, g.jackRadius * 0.7),
                             with: .color(Color(hex: 0x2a2a2a)))
            }
            if let hover {
                context.stroke(Self.circle(g.jackX(hover), g.jackY(hover), g.jackRadius + 3),
                               with: .color(Color(hex: 0xd6d6d6)), lineWidth: 2)
            }
        }
        .allowsHitTesting(false)
    }

    static func circle(_ x: Double, _ y: Double, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
    }
}

/// Placeholder picture: a drooping line from the shelf to a round plug.
private struct CordPicture: View {
    let g: CordBoardGeometry
    let cord: Int
    let plug: CGPoint

    var body: some View {
        ZStack(alignment: .topLeading) {
            CordShape(g: g, homeX: g.homeX(cord: cord), plug: plug)
                .stroke(Color(hex: 0x8e8e93), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            Circle().fill(Color(hex: 0xd6d6d6))
                .frame(width: g.jackRadius * 1.6, height: g.jackRadius * 1.6)
                .overlay(Circle().fill(Color(hex: 0x3a3a3a)).frame(width: g.jackRadius * 0.6))
                .position(plug)
        }
        .allowsHitTesting(false)
    }
}

/// The cable itself: a curve from the shelf to the plug, pulled down in the
/// middle by the sag. A Shape so it can follow the plug through a spring.
private struct CordShape: Shape {
    let g: CordBoardGeometry
    let homeX: Double
    var plug: CGPoint

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(plug.x, plug.y) }
        set { plug = CGPoint(x: newValue.first, y: newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        let lowest = min(g.height, (g.homeY + plug.y) / 2 + g.sag(ax: homeX, ay: g.homeY, bx: plug.x, by: plug.y))
        var path = Path()
        path.move(to: CGPoint(x: homeX, y: g.homeY))
        path.addQuadCurve(to: plug, control: CGPoint(x: (homeX + plug.x) / 2, y: lowest))
        return path
    }
}
