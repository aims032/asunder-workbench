import Foundation
import Observation
import QuartzCore
import AsunderCore

/// The live dial: owns the physics and runs it every frame. Each frame it
///   - tells the radio where it's tuned,
///   - plays the lock pulse when the wheel arrives on the Carrier or a transmission,
///   - gives a soft swell when it goes by a thin signal it can't land on,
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
    /// Notices a thin signal going by, for the hint (AsunderCore/Comb.swift).
    @ObservationIgnored private var thinHint = ThinHint()

    /// `start` is where the dial sits when the app opens.
    /// Whether it should remember where you left it is OPEN (Instruments §9 #8);
    /// for now it always opens mid-band.
    init(start: Double = 0.5, haptics: Haptics = Haptics(), audio: ReceiverAudio) {
        // Built in a local first: an @Observable class can't read its own
        // properties until every one of them has a value.
        var startState = DialPhysics(start: start)
        startState.snapPoints = Self.snapPoints(landingOn: { Comb.canCatch($0.width, comb: nil) })
        physics = startState
        self.haptics = haptics
        self.audio = audio
        lastDetent = startState.detentIndex
        ticker.onFrame = { [weak self] dt in self?.frame(dt) }
        audio.tune(to: start)
    }

    // MARK: What it can land on

    /// The COMB page's settings while that page is showing, or nil on any other.
    /// Setting it gears the dial for the page (AsunderCore/Comb.swift).
    @ObservationIgnored var comb: Comb? {
        didSet {
            guard comb != oldValue else { return }
            if let comb { comb.gear(&physics) } else { Comb.ungear(&physics) }
            stickHolding = false
            lastDetent = physics.detentIndex  // the notches moved; that's not a tick
            refreshSnapPoints()
            ticker.start()  // so the needle finishes catching up
        }
    }
    /// The transmission the dial is locked on, if any (its schedule id).
    @ObservationIgnored private var caughtId: String?

    /// Whether the dial can land on this transmission right now. A thin one needs
    /// the COMB page, close in. Once you're on it, it stays yours on any page
    /// until you tune away.
    func canLandOn(_ entry: ScheduledTransmission) -> Bool {
        entry.id == caughtId || Comb.canCatch(entry.width, comb: comb)
    }

    /// How close the dial has to be to a marker to count as on it, in the wheel's notches.
    var markReach: Double { comb?.markReachNotches ?? BenchTuning.markReachNotches }

    private func refreshSnapPoints() {
        physics.snapPoints = Self.snapPoints(landingOn: canLandOn)
    }

    /// What the dial snaps onto: the Carrier, and every transmission that's on the
    /// band and that it can land on. Worked out when the app opens and whenever the
    /// page changes. (One that comes on in between still shows and locks.)
    private static func snapPoints(landingOn canLand: (ScheduledTransmission) -> Bool) -> [BandPosition] {
        let now = Date().timeIntervalSince1970
        return [Carrier.position] + transmissionSchedule
            .filter { TuningIn.isOnBand($0, now: now, clock: AsunderClock()) && canLand($0) }
            .map { TuningIn.position(of: $0) }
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

    /// The COMB page: a finger moved across the glass, by a share of its width.
    func drag(acrossGlass share: Double) {
        guard let comb else { return }
        // A tap on SPAN part-way through a drag lets go of the dial; take hold again.
        if !physics.isHeld { physics.grab() }
        physics.drag(by: comb.drag(across: share))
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
        // On the COMB page it's geared down to the glass (CombTuning.stickGlassPerSecond).
        let toSignal = physics.notchesToSnapPoint
        let stickSpeed = comb?.stickSpeed(stickAcross, unitsToSignal: toSignal)
            ?? Stick.tuneSpeed(stickAcross, notchesToSignal: toSignal) * Tuning.detentSpacing  // band per second
        if stickSpeed != 0 {
            if !stickHolding {
                stickHolding = true
                physics.grab()
                audio.turnOn()  // does nothing if it's already playing
            }
            physics.drag(by: stickSpeed * min(dt, Tuning.maxFrameStep))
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
        let nearest = TuningIn.nearest(dial: physics.band, now: now, clock: clock, counting: canLandOn)
            .map { transmissionSchedule[$0] }
        let signalAway = nearest.map { TuningIn.ownDetentsAway($0, dial: physics.band) } ?? 1e6
        let arrivedOnSignal = signalLock.update(detentsAway: signalAway)
        if arrivedOnSignal {
            haptics.lock()
        }

        // THE HINT: going by a thin signal the dial can't land on from here gives a
        // soft swell. "Something's here": COMB is where you find it.
        let thinWentBy = thinHint.update(notchesAway: ThinHint.notchesAway(dial: physics.band, now: now, clock: clock))
        let hinted = thinWentBy && !Comb.canCatch(.thin, comb: comb) && caughtId == nil
        if hinted {
            haptics.hint()
            audio.playHint()  // Evan's own sound, once there is one (Audio/HintSound.swift)
        }

        // Remember what it's locked on, so a thin one stays caught off the COMB page.
        let caught = nearest.flatMap { TuningIn.stage($0, dial: physics.band) == .locked ? $0.id : nil }
        if caught != caughtId {
            caughtId = caught
            refreshSnapPoints()
        }

        // A subtle tap for passing over one of your own markers: "there's
        // something here". Not when the fuller pulse above just played for the
        // same spot (a marker dropped on a transmission).
        // (Measured in this page's notches, so COMB feels markers set close together.)
        let markAway = marks.notchesToNearest(from: physics.band) * Tuning.detentSpacing / physics.unit
        if markCue.update(detentsAway: markAway) && !arrivedOnSignal {
            haptics.tick(strength: Float(BenchTuning.markCueStrength))
        }

        // A tick for every notch passed, except the Carrier's own notch, which
        // gets the lock pulse instead. (A notch "starts" half a detent before
        // its center, which is when its tick would play.)
        let detent = physics.detentIndex
        if detent != lastDetent {
            lastDetent = detent
            let halfNotch = physics.notch / 2
            let onCarrierNotch = carrierOnAir && abs(away) * Tuning.detentSpacing <= halfNotch
            let onSignalNotch = nearest.map {
                abs(physics.band.distance(to: TuningIn.position(of: $0))) <= halfNotch
            } ?? false
            if !onCarrierNotch && !onSignalNotch && !hinted { playTick() }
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
        let speed = abs(physics.velocity) / physics.notch   // notches per second
        let full = comb == nil ? 1 : CombTuning.tickStrength
        let strength = full / (1 + speed / Tuning.tickSoftenSpeed)
        haptics.tick(strength: Float(strength))
    }
}
