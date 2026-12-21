import SwiftUI
import AsunderCore

/// NOT ON THE BENCH RIGHT NOW (Dec 20 wireframe: one joystick replaced the
/// two round knobs; see BenchControls/Joystick.swift). Kept, like the hidden
/// knobs in the wireframe, so it can come back.
///
/// THE BIG KNOB (the Keysight's front-panel "RPG" knob): turn it and it steps
/// whatever key is active, one step per `degreesPerStep`
/// (AnalyzerTuning.knobDegreesPerStep unless told otherwise).
///
/// The behavior (Knob) and the picture (KnobFace) are separate, so Evan's art
/// can replace KnobFace without touching the turning.
struct Knob: View {
    let size: CGFloat
    var degreesPerStep: Double = AnalyzerTuning.knobDegreesPerStep
    let haptics: Haptics
    /// Called once per step, with +1 (clockwise) or -1.
    let onStep: (Int) -> Void

    /// How far the knob has turned in all, in degrees (drives the picture).
    @State private var turned: Double = 0
    /// The finger's angle last time (nil when nothing is touching).
    @State private var lastAngle: Double?
    /// How far it has turned since the last step.
    @State private var sinceStep: Double = 0

    var body: some View {
        KnobFace(turned: turned)
            .frame(width: size, height: size)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { touch in
                        let angle = angleOf(touch.location)
                        guard let last = lastAngle else {
                            lastAngle = angle
                            sinceStep = 0
                            return
                        }
                        // The change since last time, taken the short way round (so crossing
                        // from +180 to -180 counts as a small turn, not a full one).
                        var change = angle - last
                        change -= 360 * (change / 360).rounded()
                        lastAngle = angle
                        turned += change
                        sinceStep += change
                        while abs(sinceStep) >= degreesPerStep {
                            let direction = sinceStep > 0 ? 1 : -1
                            sinceStep -= Double(direction) * degreesPerStep
                            haptics.tick(strength: 0.6)
                            onStep(direction)
                        }
                    }
                    .onEnded { _ in lastAngle = nil }
            )
    }

    /// The angle from the knob's middle to a touch, in degrees.
    private func angleOf(_ point: CGPoint) -> Double {
        atan2(point.y - size / 2, point.x - size / 2) * 180 / .pi
    }
}

/// Placeholder picture: a plain disc with a line showing which way it points.
struct KnobFace: View {
    let turned: Double

    var body: some View {
        Canvas { context, size in
            let r = size.width / 2
            let disc = Path(ellipseIn: CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1))
            context.fill(disc, with: .color(Color(hex: 0x3a3d40)))
            context.stroke(disc, with: .color(Color(hex: 0x5a5e62)), lineWidth: 1)
            let a = (turned - 90) * .pi / 180
            var pointer = Path()
            pointer.move(to: CGPoint(x: r + cos(a) * r * 0.3, y: r + sin(a) * r * 0.3))
            pointer.addLine(to: CGPoint(x: r + cos(a) * r * 0.75, y: r + sin(a) * r * 0.75))
            context.stroke(pointer, with: .color(Color(hex: 0xd9d9d9)), lineWidth: 2)
        }
    }
}
