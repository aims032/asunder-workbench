import Foundation
import Observation
import QuartzCore
import AsunderCore

/// The live dial: owns the physics and runs it every frame. Each frame it
///   - tells the radio where it's tuned,
///   - plays the lock pulse when the wheel arrives on the Carrier or a transmission,
///   - plays a haptic tick when the wheel passes any other notch.
/// Touching it also turns the radio on, if it was off.
/// Views read `needle` and `wheelDetents` from here and redraw automatically
/// when they change (that's what @Observable does).
@Observable
final class DialModel {
    /// The physics state. Read-only to views; changed through the methods below.
    private(set) var physics: DialPhysics

    private let ticker = FrameTicker()
    private let haptics: Haptics
    private let audio: ReceiverAudio
    private let clock = AsunderClock()
    @ObservationIgnored private var lastDetent: Int
    @ObservationIgnored private var lastTickTime: CFTimeInterval = 0
    @ObservationIgnored private var lock = LockDetector()
    /// The same lock pulse, for arriving on a transmission (TuningIn.swift).
    @ObservationIgnored private var signalLock = LockDetector()
    /// The MARK key's saved markers (the bench keeps this up to date), and the
    /// detector for the subtle tap when the dial passes over one.
    @ObservationIgnored var marks = BandMarks()
    @ObservationIgnored private var markCue = LockDetector()

    /// `start` is where the dial sits when the app opens.
    /// Whether it should remember where you left it is OPEN (Instruments §9 #8);
    /// for now it always opens mid-band.
    init(start: Double = 0.5, haptics: Haptics = Haptics(), audio: ReceiverAudio) {
        // Built in a local first: an @Observable class can't read its own
        // properties until every one of them has a value.
        var startState = DialPhysics(start: start)
        // The wheel snaps onto features: the Carrier, and every transmission that's
        // on the band when the app opens. (One that comes on while the app is open
        // gets its snap the next time the app opens; it still shows and locks.)
        startState.snapPoints = [Carrier.position]
        let now = Date().timeIntervalSince1970
        for entry in transmissionSchedule where TuningIn.isOnBand(entry, now: now, clock: AsunderClock()) {
            startState.snapPoints.append(TuningIn.position(of: entry))
        }
        physics = startState
        self.haptics = haptics
        self.audio = audio
        lastDetent = startState.detentIndex
        ticker.onFrame = { [weak self] dt in self?.frame(dt) }
        audio.tune(to: start)
    }

    // MARK: What the views read

    /// Where the needle and readout point (lags the wheel slightly).
    var needle: BandPosition { physics.needleBand }
    /// How far the wheel itself has turned, in detents, unwrapped. Drives the drawing.
    var wheelDetents: Double { physics.position / Tuning.detentSpacing }

    /// Where the joystick is, left to right: -1 (hard left) to 1 (hard right),
    /// 0 in the middle. The joystick writes it; the dial reads it every frame
    /// and tunes by it (AsunderCore/Joystick.swift).
    @ObservationIgnored var stickAcross: Double = 0 {
        didSet {
            // The moment the stick is pushed past its dead zone, start stepping,
            // exactly as a finger landing on the wheel does.
            if Stick.tuneSpeed(stickAcross) != 0 { ticker.start() }
        }
    }
    /// True while the joystick is the thing holding the wheel (see frame).
    @ObservationIgnored private var stickHolding = false

    // MARK: What the touch handling calls

    func grab() {
        physics.grab()
        ticker.start()
        audio.turnOn()  // does nothing if it's already playing
    }

    func drag(detents: Double) {
        physics.drag(by: detents * Tuning.detentSpacing)
        ticker.start()
    }

    func release() {
        physics.release()
        ticker.start()
    }

    // MARK: Every frame

    private func frame(_ dt: Double) {
        // THE JOYSTICK: a sideways push is treated as a steady finger on the wheel,
        // so the ticks and the sound work the same as turning it by hand. How
        // fast is BenchTuning.stickNotchesPerSecond.
        // It slows down close to a signal (BenchTuning.stickSpeedNearSignal).
        let stickSpeed = Stick.tuneSpeed(stickAcross, notchesToSignal: physics.notchesToSnapPoint)  // notches per second
        if stickSpeed != 0 {
            if !stickHolding {
                stickHolding = true
                physics.grab()
                audio.turnOn()  // does nothing if it's already playing
            }
            physics.drag(by: stickSpeed * min(dt, Tuning.maxFrameStep) * Tuning.detentSpacing)
        } else if stickHolding {
            // No coasting: it stops where you let go, and drops onto a signal
            // if one is close (BenchTuning.stickSnapNotches).
            stickHolding = false
            physics.stopAndSettle(snapNotches: BenchTuning.stickSnapNotches)
        }

        physics.step(dt)

        // The sound follows the wheel itself, not the lagging needle: the
        // hand, the ticks and the sound all agree on where you are.
        audio.tune(to: physics.position)

        // The Carrier: during its day-turn dropout there's nothing there to
        // lock on to, so its notch behaves like any other.
        let away = Carrier.detentsAway(from: physics.band)
        let carrierOnAir = Carrier.isOnAir(at: Date(), clock: clock)

        // The distinct pulse for arriving on the Carrier (or spinning across it).
        if lock.update(detentsAway: away) && carrierOnAir {
            haptics.lock()
        }

        // The same pulse for arriving on a transmission. (Far from all of them,
        // or none on the band, it's fed a distance far bigger than any lock.)
        let now = Date().timeIntervalSince1970
        let signalAway = TuningIn.nearest(dial: physics.band, now: now, clock: clock)
            .map { TuningIn.detentsAway(transmissionSchedule[$0], dial: physics.band) } ?? 1e6
        let arrivedOnSignal = signalLock.update(detentsAway: signalAway)
        if arrivedOnSignal {
            haptics.lock()
        }

        // A subtle tap for passing over one of your own markers: "there's
        // something here". Not when the fuller pulse above just played for the
        // same spot (a marker dropped on a transmission).
        if markCue.update(detentsAway: marks.notchesToNearest(from: physics.band)) && !arrivedOnSignal {
            haptics.tick(strength: Float(BenchTuning.markCueStrength))
        }

        // A tick for every notch passed, except the Carrier's own notch, which
        // gets the lock pulse instead. (A notch "starts" half a detent before
        // its center, which is when its tick would play.)
        let detent = physics.detentIndex
        if detent != lastDetent {
            lastDetent = detent
            let onCarrierNotch = carrierOnAir && abs(away) <= 0.5
            let onSignalNotch = abs(signalAway) <= 0.5
            if !onCarrierNotch && !onSignalNotch { playTick() }
        }

        if physics.isAtRest && !stickHolding { ticker.stop() }
    }

    private func playTick() {
        // On a fast spin, cap the tick rate so it reads as a buzz, not mush.
        let now = CACurrentMediaTime()
        guard now - lastTickTime >= 1 / Tuning.maxTicksPerSecond else { return }
        lastTickTime = now

        // And soften each tick the faster it spins (Tuning.tickSoftenSpeed):
        // full strength when turned slowly, half at that speed, fainter beyond.
        let speed = abs(physics.velocity) / Tuning.detentSpacing   // detents per second
        let strength = 1 / (1 + speed / Tuning.tickSoftenSpeed)
        haptics.tick(strength: Float(strength))
    }
}
