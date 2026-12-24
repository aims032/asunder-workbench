import SwiftUI
import AsunderCore

/// THE JOYSTICK (wireframe, Dec 20): one stick in place of the two round knobs.
/// The ANLZ / SCOPE switch below it (StickSwitch.swift) picks which instrument it works:
///   - ANLZ: left/right tunes the dial (the dial reads `stickAcross`; DialModel.swift).
///   - SCOPE: up/down builds CLARITY on the scope (ClarityModel.swift reads `stickUp`).
///
/// This view is only the stick itself: it follows the thumb and reports where
/// it is. It doesn't know what that's used for. The behavior (Joystick) and
/// the picture (StickFace) are separate, so Evan's art can replace StickFace
/// without touching the dragging.
struct Joystick: View {
    let size: CGFloat
    /// Called once each time the stick reaches a full push, so the bench can
    /// tap the phone: that's how you feel there's no further to go.
    var onEdge: () -> Void = {}
    /// Told where the stick is, each -1 to 1 (left to right, down to up).
    let onMove: (_ across: Double, _ up: Double) -> Void

    /// Where the stick is drawn (it springs back to the middle when let go).
    @State private var across: Double = 0
    @State private var up: Double = 0
    /// Whether the stick is at a full push right now (so the tap happens once, on arriving).
    @State private var atEdge = false

    var body: some View {
        // A thumb moved this far from where it came down is a full push.
        let fullPush = size * CGFloat(BenchTuning.stickFullPushShare)
        StickFace(across: across, up: up)
            .frame(width: size, height: size)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { touch in
                        across = Self.limit(touch.translation.width / fullPush)
                        up = Self.limit(-touch.translation.height / fullPush)  // up on screen is a smaller y
                        onMove(across, up)
                        let nowAtEdge = max(abs(across), abs(up)) >= 1
                        if nowAtEdge && !atEdge { onEdge() }
                        atEdge = nowAtEdge
                    }
                    .onEnded { _ in
                        // Let go: it springs back to the middle.
                        onMove(0, 0)
                        atEdge = false
                        withAnimation(.easeOut(duration: BenchTuning.stickReturnSeconds)) {
                            across = 0
                            up = 0
                        }
                    }
            )
            .accessibilityElement()
            .accessibilityLabel("Joystick. On analyzer, left and right tune the dial. On scope, up and down set the clarity.")
    }

    /// `x` kept between -1 and 1.
    private static func limit(_ x: Double) -> Double { max(-1, min(1, x)) }
}

extension Joystick {
    /// The bench's joystick, working whichever instrument the switch picks. It's
    /// the same stick on the BENCH and COMB pages.
    init(bench: Bench, size: CGFloat = CGFloat(BenchTuning.joystickSize)) {
        self.init(size: size,
                  onEdge: { bench.haptics.tick(strength: Float(BenchTuning.stickEdgeTapStrength)) }) { across, up in
            // One job at a time: the switch decides which (ANLZ tunes, SCOPE sets CLARITY).
            let push = bench.stickSwitch.target.routed(across: across, up: up)
            bench.dial.stickAcross = push.across
            bench.clarity.stickUp = push.up
        }
    }
}

/// Placeholder picture: a dark well with a lighter head that follows the thumb
/// exactly. The head's sizes are BenchTuning.stickHeadShare and stickHeadCenterShare.
struct StickFace: View {
    let across: Double
    let up: Double

    var body: some View {
        GeometryReader { geo in
            let size = geo.size.width
            // The head travels as far as the thumb does for a full push.
            let travel = size * CGFloat(BenchTuning.stickFullPushShare)
            let head = size * CGFloat(BenchTuning.stickHeadShare)
            let center = head * CGFloat(BenchTuning.stickHeadCenterShare)
            ZStack {
                Circle().fill(Look.recess)
                Circle().stroke(Look.edge, lineWidth: 1)
                Circle().fill(Look.edge)
                    .frame(width: head, height: head)
                    .overlay(Circle().fill(Look.metal).frame(width: center, height: center))
                    .offset(x: across * travel, y: -up * travel)
            }
        }
    }
}

/// Placeholder LOCK lamp, in the frequency window (Dial/ReadoutWindow.swift). Dark until the dial is locked on a
/// transmission, then it brightens over the hold (TuneInTuning.lockHoldSeconds)
/// and stays fully lit once Bess has printed it. It says nothing about how
/// close you are before that: finding it is your job, the analyzer's picture
/// is the guide.
struct LockLamp: View {
    let status: TuneInWatcher.Status

    var body: some View {
        let glow = status.stage == .locked ? 0.35 + 0.65 * status.hold : 0
        HStack(spacing: 5) {
            LampDot(brightness: glow)
            Text("LOCK")
                .font(Look.engraved)
                .foregroundStyle(Look.label)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Lock lamp")
        .accessibilityValue(status.stage == .locked ? "Locked" : "Not locked")
    }
}
