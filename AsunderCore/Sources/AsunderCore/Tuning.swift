// TUNING: every feel number in one place.
//
// These change how the receiver feels in your hand. They don't change the
// shared world (that's World.swift), so tweak them freely, rebuild, and feel
// the difference. Each one says what turning it up or down does.
//
// Units: most dial numbers are in DETENTS (one notch of the wheel; on the wide
// band each notch is about 1.2% higher in frequency than the last).
// "Detents per second" is how fast the wheel turns.

public enum Tuning {

    // MARK: Band

    /// How many notches in one lap of the whole band. The band is
    /// 270 MHz wide (30 to 300), so with 2,300 each notch is about 0.12 MHz.
    /// Bigger = finer tuning, but a longer trip round the band.
    /// Smaller = coarser, quicker to cross. Past 2,700, neighboring notches start to
    /// show the same number, because the readout has one decimal.
    /// Features don't need to sit on a notch: the wheel snaps onto them (snapToFeature).
    public static let notchesPerLap: Double = 2_300

    /// How far apart the notches are, as a fraction of the whole band.
    /// Worked out from notchesPerLap; change that one instead.
    public static let detentSpacing: Double = 1.0 / notchesPerLap

    // MARK: Dial: the hand

    /// How far your finger slides (in screen points) to turn one detent.
    /// Smaller = a "fast" dial, a short swipe covers lots of band.
    /// Bigger = a slow, precise dial. 14 is about a fingertip's width per 0.3.
    public static let pointsPerDetent: Double = 14

    /// How quickly the flick speed is read from your finger, in seconds.
    /// Smaller = the coast follows the last instant of the swipe (twitchy).
    /// Bigger = it averages more of the swipe (smoother, a bit less direct).
    public static let flickSmoothing: Double = 0.035

    /// The fastest a flick can spin the wheel, in detents per second.
    /// 700 with coastFriction 1.6 carries a hard flick ~440 notches, about
    /// 50 MHz; five or six hard flicks go all the way round the band.
    /// (Nov 19: up from 300, when a lap grew to 2,300 notches.)
    public static let maxFlickSpeed: Double = 700

    /// How fast your finger must be moving as it lifts, in detents per second, to
    /// count as a flick. Slower than this and the wheel stays where you left it.
    /// Faster, and it spins with whatever speed is left over above this.
    /// Bigger = only real swipes spin it. Smaller = gentle pushes coast too, but
    /// below about 14 the roll of a lifting fingertip starts to count as a flick.
    public static let flickSpeed: Double = 20

    // Lifting your finger. A fingertip rolls as it leaves the glass, which would
    // turn the wheel. If the finger was resting just before, that roll is undone.

    /// How long your finger must hold still to count as resting, in seconds.
    /// Smaller = a brief pause is enough. Bigger = only a deliberate stop counts.
    public static let restTime: Double = 0.12

    /// How much a resting finger may tremble, in detents, and still be resting.
    public static let restWobble: Double = 0.1

    /// How long before the lift the roll can start, in seconds. Bigger = forgives a
    /// lazier lift, but a quick last nudge just before letting go gets undone too.
    /// 0 = nearly none of it is undone.
    public static let liftTime: Double = 0.1

    // MARK: Dial: the coast

    /// How fast a spinning wheel slows down. This is the "weight" of the wheel.
    /// Smaller = a heavy flywheel that coasts a long way.
    /// Bigger = a light wheel in thick grease that stops soon after you let go.
    /// (Speed falls by about 1 - e^-friction every second: 1.6 loses ~80%/s.)
    public static let coastFriction: Double = 1.6

    /// Below this speed (detents per second) a coasting wheel stops spinning
    /// and drops into the next notch.
    /// Bigger = it gives up sooner and clicks in; smaller = it creeps longer.
    public static let settleSpeed: Double = 4

    /// How quickly the wheel seats into a notch once it's slow, per second.
    /// Bigger = a snappy click-in. Smaller = a soft, lazy settle.
    /// Set to 0 for no notches at all: the wheel just stops wherever it is.
    public static let settleRate: Double = 14

    /// Lock-on snap, like the automatic frequency control on an old tuner:
    /// when the wheel comes to rest within this many detents of a feature's
    /// center, it settles exactly onto the feature instead of the nearest notch.
    /// Features can sit anywhere on the band, so without this you could land
    /// near one but never dead on. 0 = no snap. Bigger = a stronger, wider pull.
    /// (Dec 21: up from 0.75. 1.5 is about 0.18 MHz, so stopping on 142.2 or 142.4
    /// lands you on 142.3.)
    public static let snapToFeature: Double = 1.5

    /// While your finger is still on the wheel, a feature holds it: you have to
    /// drag this many more detents before it lets go. That's what lets you hover on
    /// a signal. 3 is about 42 screen points. Bigger = stickier. 0 = no hold, the
    /// wheel follows your finger exactly everywhere. The joystick feels it too.
    public static let holdNotches: Double = 3

    /// How close a drag has to come before the feature takes hold, in detents.
    /// (Dragging across it always counts.) Bigger = it reaches out further.
    public static let holdReach: Double = 0.75

    /// A coasting wheel that rolls over a feature slower than this (detents per
    /// second) is caught by it. Bigger = signals grab faster spins too.
    /// 0 = it only lands on one if it happens to stop there.
    public static let catchSpeed: Double = 25

    // MARK: Dial: the needle and readout

    /// How far the needle and readout lag behind the wheel, in seconds.
    /// 0 = locked to the wheel (feels digital). 0.07 = a slight, physical lag.
    /// 0.2+ = a lazy, heavy needle that swings in after you.
    public static let needleLag: Double = 0.07

    // MARK: Dial: the close-up scale

    /// How far apart whole MHz are on the close-up scale, in screen points.
    /// Bigger = more magnified, so the strip races and the band feels bigger.
    /// Smaller = calmer, with more of the band in view. 40 shows about 9 MHz.
    /// (At about 120 the strip moves exactly as fast as your thumb.)
    public static let closeScalePointsPerMHz: Double = 40

    /// How many ticks each MHz is cut into on the close-up scale. 5 = one
    /// every 0.2 MHz. More = finer and busier.
    public static let closeScaleTicksPerMHz: Int = 5

    // MARK: Dial: safety

    /// Safety cap on one physics step, in seconds. If the phone stalls,
    /// the wheel won't leap across the band when it catches up. Rarely touched.
    public static let maxFrameStep: Double = 1.0 / 20.0

    // MARK: Haptics

    /// Most detent ticks the phone will play per second during a fast spin.
    /// Real detents blur into a buzz when spun fast; this keeps it a texture.
    /// Bigger = busier buzz on flicks. Smaller = sparser, more "sampled" ticks.
    public static let maxTicksPerSecond: Double = 45

    /// Detent tick strength, 0...1. Bigger = a harder knock.
    /// (Nov 19: down from 0.55, which Evan found jarring on the phone.)
    public static let tickIntensity: Float = 0.35

    /// Detent tick sharpness, 0...1. Bigger = a crisp click; smaller = a dull thud.
    /// (Nov 19: down from 0.85 for the same reason.)
    public static let tickSharpness: Float = 0.6

    /// Ticks get softer the faster the wheel spins, the way real detents blur
    /// into a buzz. This is the spin speed (detents per second) at which a tick
    /// plays at half strength. Smaller = ticks fade sooner on a flick.
    /// Bigger = every tick stays firm even at full spin.
    public static let tickSoftenSpeed: Double = 60

    /// The tick strengths the phone has ready, as shares of tickIntensity,
    /// firmest first. Each tick plays whichever is closest to what the spin speed
    /// asks for. The last one is the softest a fast spin can get, however low
    /// tickSoftenSpeed is set. Add a smaller entry (e.g. 0.15) to let flicks fade further.
    public static let tickStrengthSteps: [Float] = [1.0, 0.75, 0.5, 0.3]

    /// The "centered on a feature" pulse. Strength 0...1, sharpness 0...1, and
    /// length in seconds. It should feel clearly different from a tick:
    /// rounder and longer. (Nov 19: strength down from 1.0 to match the softer ticks.)
    public static let lockIntensity: Float = 0.75
    public static let lockSharpness: Float = 0.3
    public static let lockDuration: Double = 0.09

    /// How close to a feature's center (in detents) counts as "centered" and
    /// plays the lock pulse. 0.25 = only when the wheel sits on the feature's notch.
    /// Spinning straight past the center also counts, so a flick still bumps.
    public static let lockDistance: Double = 0.25

    /// How far (in detents) you have to move off a feature before coming back
    /// plays the lock pulse again. 0.75 = one notch away and back re-arms it.
    /// Bigger = rocking around the center doesn't keep re-pulsing.
    public static let lockRelease: Double = 0.75

    // MARK: Sound: the static

    /// Overall loudness of the static, 0...1 (before the phone's volume).
    /// This is the whole radio's master level; the Carrier sits on top of it.
    public static let staticVolume: Double = 0.5

    /// The static on a moving day: HOT. More energy, so brighter: hiss leads.
    /// (Physics reading, Confirmed Nov 19: hotter noise has more highs.)
    /// The three weights set the color (only their ratio matters);
    /// `level` sets how loud. Both presets are relative to staticVolume.
    public static let hotStatic = NoiseColor(white: 0.55, pink: 0.40, brown: 0.15, level: 1.0)

    /// The static on a Still day: COLD. The hiss drains out and leaves a low,
    /// quiet rumble. Lower `level` = a quieter Still day.
    public static let coldStatic = NoiseColor(white: 0.06, pink: 0.30, brown: 0.70, level: 0.55)

    // (How long the static takes to glide from hot to cold at a day turn is in
    // World.swift, because every phone should shift at the same moment.)

    // MARK: Sound: the receiver's EQ path
    //
    // Everything you hear goes through one filter path: the static, the Carrier,
    // and later the transmissions. Off any feature the path is CLOSED (thin, like
    // a radio between stations). Dead on a feature it OPENS (full and wide).

    /// Lowest frequency let through when closed / open, in Hz.
    /// Bigger closed value = thinner static off-station. Heads up: this only
    /// changes things below about 200 Hz, which headphones play and the
    /// iPhone's speaker mostly doesn't. On the speaker, "closed" is heard as
    /// duller (the low-pass below), not thinner. To hear thin on the speaker,
    /// the closed value would need to be 300-500 Hz, which also thins out the
    /// Still-day rumble.
    public static let closedHighpassHz: Double = 140
    public static let openHighpassHz: Double = 45

    /// Highest frequency let through when closed / open, in Hz.
    /// Smaller closed value = duller static between stations.
    public static let closedLowpassHz: Double = 4_500
    public static let openLowpassHz: Double = 12_000

    /// How peaky the two filters are. 0.707 = smooth, no peak. Around 1.2 adds
    /// a slight nasal "radio speaker" honk at the edges of the band.
    public static let receiverResonance: Double = 0.8

    // MARK: Sound: the Carrier

    /// How loud the Carrier is dead on, 0...1. It's meant to be faint.
    public static let carrierVolume: Double = 0.14

    /// How wide the Carrier is heard, in detents (its bandwidth). Its loudness
    /// is a bell curve: full at center, ~60% at this many detents off, nearly
    /// gone at three times this. Bigger = easier to find; smaller = a needle in a haystack.
    public static let carrierWidth: Double = 4

    /// How close you have to be (in detents) before the EQ path opens and the
    /// hiss quiets. Narrower than carrierWidth, so only the center notch sounds
    /// truly clean. Bigger = the "arrival" starts further out.
    public static let clearWidth: Double = 0.6

    /// How much the hiss drops when you're dead on, 0...1. 0.6 = down to 40%.
    /// (Real FM does this: a carrier "quiets" the noise.) 0 = no quieting.
    public static let carrierQuieting: Double = 0.6

    /// The zero-beat whistle (Confirmed Nov 19). Its pitch is the distance to
    /// the center: this many Hz per detent off, on top of the hum. As you tune
    /// in, the whistle slides down. Bigger = steeper slide, each notch a bigger jump.
    public static let whistleHzPerDetent: Double = 350

    /// The pitch the whistle settles to dead on center: the low hum, in Hz.
    /// iPhone speakers barely play below ~200 Hz, so on the speaker you mostly
    /// hear the hum through its overtones; on headphones, the note itself too.
    /// (Nov 19: up from 110, which all but vanished on the speaker.)
    public static let humHz: Double = 165

    /// Overtones on the Carrier's tone, 0...1 each: 2nd and 3rd harmonic.
    /// 0 and 0 = a pure sine. More = buzzier, more like mains hum, and easier
    /// to hear on a phone speaker. These carry the hum on the speaker.
    public static let carrierSecondHarmonic: Double = 0.8
    public static let carrierThirdHarmonic: Double = 0.5

    /// Extra loudness for the hum dead on center, on top of the bell curve.
    /// 0.6 = 60% louder. Without it, a phone speaker makes the center sound
    /// quieter than one notch off (low notes don't come through), so the
    /// "arrival" would feel like a dip. 0 = follow the bell curve exactly.
    public static let humBoost: Double = 0.6

    // MARK: Sound: response

    /// How quickly the sound follows the wheel, in seconds. Every level, pitch
    /// and filter glides this fast toward where it should be.
    /// Smaller = snappier but can click; bigger = smoother, slightly behind the hand.
    public static let soundFollowTime: Double = 0.015

    /// The radio fades in over about this many seconds when it turns on.
    public static let powerOnFade: Double = 0.4

    /// How much audio the phone works on at once, in seconds. Smaller = the
    /// sound reacts to the dial sooner but costs more battery. iOS treats this
    /// as a request and may pick something else (especially with the screen off).
    public static let audioBufferSeconds: Double = 0.01
}

// MARK: - The instruments
//
// Each instrument on the bench has its own set of feel numbers below, in its
// own enum, so the dial's numbers above stay easy to find. Same rule: every
// one says what turning it up or down does.

// ANALYZER TUNING: the spectrum analyzer (Instruments decisions 22-25).
public enum AnalyzerTuning {
    // MARK: The picture

    /// How many points across the screen. More = finer detail, more work per
    /// frame. (The Keysight's default is 1,001; a phone screen is narrower.)
    public static let points: Int = 401

    /// How many past sweeps the spectrogram keeps (its height, in rows).
    /// More = a longer history on screen.
    public static let spectrogramRows: Int = 120

    /// The level at the top of the screen when the app opens, in dB.
    public static let startReferenceDb: Double = -40

    /// How far one notch of the knob moves the reference level, in dB.
    public static let referenceStepDb: Double = 5

    /// The lowest and highest the reference level goes, in dB.
    public static let lowestReferenceDb: Double = -100
    public static let highestReferenceDb: Double = 0

    /// dB per grid square, top to bottom. 10 is the classic analyzer setting.
    /// Smaller = zoomed in on level: small swells look big, but the floor and
    /// the line may not both fit.
    public static let dbPerDivision: Double = 10

    /// How many grid squares tall the screen is. (The Keysight's is 10.)
    public static let divisions: Int = 10

    /// The spectrogram's color range, in dB down from the reference level:
    /// the reference level is brightest, this far below it is black.
    /// Smaller = more contrast, so the floor goes dark and lines pop out;
    /// bigger = the floor's texture shows.
    public static let spectrogramRangeDb: Double = 50

    /// The upright line each saved marker leaves on the screen: how wide, in
    /// points, and how visible, 0 to 1. It was 1.5 and 0.7, which hid a signal
    /// behind its own marker (Evan, Dec 23). 0 opacity = no line.
    public static let markWidth: Double = 1
    public static let markOpacity: Double = 0.3

    // MARK: Span and RBW

    /// The spans the knob steps through, widest first. 1 = the whole band.
    public static let spanSteps: [Double] = [1, 0.3, 0.1, 0.03, 0.01, 0.003]

    /// The span when the app opens (one of spanSteps).
    public static let startSpan: Double = 0.1

    /// The RBWs the knob steps through, narrowest first (a 1-3-10 series, like the real thing).
    public static let rbwSteps: [Double] = [1e-5, 3e-5, 1e-4, 3e-4, 1e-3, 3e-3, 1e-2]

    /// On Auto, RBW is about span / this. Bigger = sharper lines and a lower
    /// floor at every span, but slower sweeps.
    public static let spanPerRbw: Double = 100

    // MARK: The sweep

    /// The "k" in sweep time = k x span / RBW^2 (the real rule). Bigger = every
    /// sweep slower. At the default span and Auto RBW, 6e-7 gives about 0.06 s.
    public static let sweepFactor: Double = 6e-7

    /// The quickest a sweep is allowed to be, in seconds. Below about 0.05 the trace just flickers.
    public static let fastestSweep: Double = 0.05

    /// The slowest a sweep is allowed to be, in seconds. A real analyzer would
    /// happily take minutes at a very narrow RBW; this keeps it playable.
    public static let slowestSweep: Double = 12

    /// The most sweeps measured in one frame, so a long pause never makes one frame slow.
    public static let maxSweepsPerFrame: Int = 2

    /// In Average mode, how many sweeps the trace averages over. More = a
    /// smoother, calmer floor that's slower to react to change.
    public static let averageCount: Int = 16

    // MARK: What it sees

    /// The noise floor's height on Still days and on moving days, in dB, at
    /// referenceRbw. The gap between them is how big the step is at the day turn.
    public static let coldFloorDb: Double = -102
    public static let hotFloorDb: Double = -94

    /// The RBW the two floor numbers above are measured at.
    public static let referenceRbw: Double = 1e-3

    /// How strong the Carrier's line is, in dB. Higher = it stands taller above
    /// the floor. (Not the same as how loud it sounds: that's Tuning.carrierVolume.)
    public static let carrierDb: Double = -62

    /// How many times a second the floor's grass changes. Higher = busier,
    /// fizzier grass; lower = it shimmers slowly.
    public static let grassRate: Double = 30

    // MARK: Drawing and controls

    /// How soft the glow around the trace is, in points. 0 = no glow, a bare line.
    public static let traceGlow: Double = 4

    /// How bright the glow is, 0...1.
    public static let traceGlowOpacity: Double = 0.55

    /// How many times a second the marker's number updates.
    public static let markerReadoutRate: Double = 8

    /// How far the knob turns for one step of whatever it's set to, in degrees.
    /// Smaller = a twitchier knob.
    public static let knobDegreesPerStep: Double = 24
}

// DESK TUNING: the second screen (the switchboard and the printer).
//
// Change these freely.
public enum DeskTuning {
    // MARK: The screen

    /// How much of the desk's WIDTH the cord board gets, from 0 to 1. The
    /// printer sits beside it and gets the rest (Evan, Nov 23: the cord-board
    /// look, printer off to one side). Bigger = bigger jacks, a narrower strip
    /// of paper.
    public static let switchboardShare: Double = 0.62

    /// Which side the printer sits on. true = right, false = left.
    public static let printerOnRight: Bool = true

    // MARK: The cord board

    /// How many holes each phone line has on the board. 2 means two instruments
    /// can listen to the same line at once. More = a taller field of jacks.
    public static let jacksPerLine: Int = 2

    /// How big a jack hole is drawn, as a share of the space between jacks
    /// (0 to 1). Bigger = fatter holes, closer together.
    public static let jackSize: Double = 0.55

    /// Room kept for the small name labels above the jacks and under the
    /// cords, in points.
    public static let boardLabelSpace: Double = 30

    /// How far the jacks sit above the shelf the cords rest in, in jack
    /// spacings. Smaller = a shorter reach from cord to jack and more room
    /// left above the board; bigger = longer cords.
    public static let shelfGap: Double = 4

    /// How close a plug has to be to an empty jack before it will drop in,
    /// measured in jack spacings. Bigger = more forgiving, "magnetic"; smaller
    /// = you have to aim.
    public static let cordSnapReach: Double = 0.75

    /// How close a touch has to be to a plug to pick it up, in jack spacings.
    /// Bigger = easier to grab, but neighbouring plugs get harder to tell apart.
    public static let cordGrabReach: Double = 0.9

    /// How far above your fingertip the plug rides while you carry it, in
    /// points, so your finger doesn't hide the jack you're aiming at.
    /// 0 = right under the finger.
    public static let cordLift: Double = 22

    /// How much slack a cord has, in jack spacings. Bigger = cords hang in deep
    /// loops; 0 = every cord is a straight line.
    public static let cordSlack: Double = 1.6

    /// The spring that carries a plug the last little way into a jack, or back
    /// to the shelf when you let go. Stiffer = snappier. More damping = less
    /// bounce (around 12 it wobbles once; 30 and up it just slides home).
    public static let cordSpringStiffness: Double = 260
    public static let cordSpringDamping: Double = 20

    /// How strong the three buzzes are, from 0 to 1 (0 = none): picking a plug
    /// up, passing over a jack it could drop into, and the plug going home.
    public static let cordGrabHaptic: Double = 0.4
    public static let cordHoverHaptic: Double = 0.3
    public static let cordPlugHaptic: Double = 1

    // MARK: The printer

    /// The most print-outs the printer keeps. Past this, the oldest fall off.
    /// Bigger = a longer roll to scroll back through.
    public static let printerKeeps: Int = 500

    // MARK: The fading paper

    /// How many times the app can be closed before a print-out has faded off
    /// the paper and is gone (Evan, Nov 23: 33). A fresh copy from Bess starts
    /// the count over. Bigger = print-outs last longer.
    public static let fadeCloses: Int = 33

    /// The faintest the ink gets before a slip disappears, from 0 (invisible)
    /// to 1 (never fades). It's a floor so that a nearly-gone slip can still be
    /// read by someone with low vision. Lower = ghostlier, harder to read.
    /// (Proposed by Claude; Evan to tune by eye. It was 0.45 when print was light
    /// on black. Brown ink on paper needs 0.75 to stay easy to read.)
    public static let fadeFloor: Double = 0.75

    // MARK: The "new print-out" cue

    /// Whether the cue plays at all. false = print-outs arrive silently.
    public static let cueEnabled: Bool = true

    /// The first transmission whose print-outs get the cue (Evan, Nov 23: it
    /// only matters once Asunder is introduced, about 30 transmissions in).
    /// Placeholder: set it to the real transmission once Evan has it.
    /// Lower = the cue starts earlier in the story.
    public static let cueFromTransmission: Int = 30

    /// How long the visual cue (the glow on the page switch) lasts, in seconds.
    /// Longer = harder to miss, less subtle.
    public static let cueGlowSeconds: Double = 4

    // MARK: The live print-out

    /// How fast the printer types while a transmission plays, in characters a
    /// second. Bigger = each line rattles out faster; smaller = the words crawl
    /// out behind the voice. (Ordinary speech is about 15 characters a second.)
    public static let printCharsPerSecond: Double = 30

    /// How many times a second the printer checks the tape while it's typing.
    /// Bigger = smoother typing, a little more work for the phone.
    public static let printChecksPerSecond: Double = 20
}

// LINE TUNING: the analyzer's LINE input (a phone line patched into it).
//
// Change these freely. The "stand-in voice" numbers only matter until there
// are real recordings.
public enum LineTuning {
    // MARK: The screen

    /// The lowest and highest frequency on the LINE screen, in Hz, left to
    /// right. A phone line carries roughly 300 to 3,400 Hz; this is wider so
    /// the low pitch of a voice and its upper detail both fit.
    public static let lowHz: Double = 60
    public static let highHz: Double = 6_000

    /// How long one sweep across the LINE screen takes, in seconds. Shorter =
    /// the picture keeps up with speech; longer = you watch it paint.
    public static let sweepSeconds: Double = 0.08

    /// The most sweeps worked out in one frame, so a long pause can't stall the screen.
    public static let maxSweepsPerFrame: Int = 2

    // MARK: The empty line

    /// The level of an empty line's hiss, in dB. Higher = a noisier line.
    public static let floorDb: Double = -92

    /// How far the hiss flickers up and down, in dB.
    public static let grassDb: Double = 8

    /// How many times a second the hiss flickers.
    public static let grassRate: Double = 12

    /// How much quieter the screen is with nothing patched in, in dB.
    public static let unpatchedDropDb: Double = 12

    // MARK: The stand-in voices

    /// The level of a stand-in voice's strongest harmonic, in dB.
    public static let voicePeakDb: Double = -48

    /// How many syllables a second a stand-in voice speaks.
    public static let syllablesPerSecond: Double = 3.5

    /// How far the pitch wanders between syllables (0.12 = 12% up or down).
    public static let pitchWander: Double = 0.12

    /// How wide each harmonic spike is, in Hz. Bigger = fatter spikes.
    public static let harmonicWidthHz: Double = 9

    /// How wide each formant bump is, as a fraction of its frequency.
    public static let formantWidth: Double = 0.16

    /// How fast a voice gets weaker going up, in dB per doubling of frequency.
    public static let tiltDbPerOctave: Double = 6
}

// TUNE-IN TUNING: finding a transmission on the band (Evan, Nov 25).
//
// Every transmission sits at ONE fixed frequency, the same on every phone,
// somewhere among the band's hundreds of notches. Finding it is the skill:
//   - far off, the analyzer shows it as a faint bump above the static,
//   - tuning closer, the bump sharpens into the speaker's voiceprint and the
//     static thins out,
//   - resting right on it (locked) for a moment makes Bess print it.
// Where each transmission lives is in TransmissionSchedule.swift; these
// numbers are only about how finding one FEELS. Change these freely.
public enum TuneInTuning {
    // MARK: While building

    /// true = every transmission in the schedule is on the band right now,
    /// whatever day it is, so you can try them all while building. Set it to
    /// false and each one only appears from its own `onBandFromDay`.
    /// Like FieldLogTuning.unlockedThrough: turn this off before shipping.
    public static let everythingOnTheBand: Bool = true

    // CONFIRMED (Evan, Nov 25): once a transmission is on the band it STAYS
    // there for good. The band has room for the whole story, and the story,
    // like time, sits scrambled across it: past, present and future side by
    // side. So there is no "only at certain times" switch here.

    // MARK: How it looks on the analyzer

    /// How wide a transmission is on the band, in notches either side of its
    /// center. Wider = a broader bump, and more room for its voiceprint when
    /// you zoom in (narrowest SPAN shows about 7 notches across).
    public static let signalHalfWidthDetents: Double = 1.5

    /// How wide a THIN transmission is, in MHz (a wide one is about 0.35). Only
    /// the COMB page can land on a thin one. Smaller = more of them fit on the
    /// band and each is harder to spot: at 0.03, about 9,000 would fit side by
    /// side. Below 0.01 they'd be thinner than one tooth of COMB's ruler.
    public static let thinSignalMHz: Double = 0.03

    /// How tall the bump is when you're nowhere near it, in dB. The static
    /// floor sits around -94 to -102, so -90 is a faint bump you have to look
    /// for. Higher = easier to spot from far away.
    public static let faintDb: Double = -90

    /// How tall it is when you're locked on, in dB (the voice's loudest
    /// harmonic). It climbs from faintDb to this as you tune in.
    /// (The Carrier's line is -62, for comparison.)
    public static let lockedDb: Double = -64

    /// What's left of the bump between syllables when locked on, 0 to 1 of its
    /// full height. Keeps a faint outline so it doesn't vanish when nobody's
    /// talking. 0 = it goes completely dark between words.
    public static let silentShare: Double = 0.06

    /// How fat each harmonic of the voiceprint is on the band, as a share of
    /// the voice's pitch. Fatter = a bolder comb that's easy to read; thinner =
    /// finer, closer to the LINE screen, but spikes can slip between points.
    public static let bandHarmonicShare: Double = 0.18

    /// How much the voiceprint is lifted on the band, in dB. A voice's
    /// harmonics mostly sit well below its single loudest one, so without a
    /// lift the print hides under the bump's outline. Bigger = a bolder,
    /// spikier print when locked on.
    public static let voiceprintLiftDb: Double = 16

    // MARK: The zoom window

    /// The analyzer's ZOOM WINDOW (Evan, Nov 25: always on, like a real
    /// analyzer's zone span): a small second trace in the corner that always
    /// shows just the few notches around the dial, magnified. It's where a
    /// voiceprint becomes readable without touching SPAN.
    /// This is how many notches it shows across. A transmission is about 3
    /// notches wide, so 6 puts it in the middle half. Smaller = more magnified.
    public static let zoomNotches: Double = 6

    /// How many points across the zoom trace. More = finer, a bit more work per frame.
    public static let zoomPoints: Int = 141

    /// The zoom window's own RBW (see the analyzer notes: narrower = lower
    /// floor but a slower sweep). 1e-4 sweeps the window about 6 times a
    /// second, quick enough to follow speech.
    public static let zoomRbw: Double = 1e-4

    /// The zoom window magnifies level too. Its top edge is this many dB below
    /// the screen's reference level (REF), and it shows zoomRangeDb from top to
    /// bottom (the big trace shows 100). Smaller range = taller voiceprint, but
    /// a strong signal can run off the top.
    public static let zoomTopDropDb: Double = 15
    public static let zoomRangeDb: Double = 62

    /// How big the window is, 0 to 1: a share of the glass's width, and of its
    /// lower half (the spectrogram). Taller = easier to read, but it covers
    /// more of the spectrogram. Above about 0.9 it touches the main trace.
    public static let zoomWidthShare: Double = 0.4
    public static let zoomHeightShare: Double = 0.85

    // MARK: How close counts

    /// How quickly "clarity" (the voiceprint, the thinning static) falls off as
    /// you tune away, in notches. About 60% clear at this many notches off,
    /// nearly nothing past three times this. Bigger = you can be sloppier.
    public static let clarityWidthDetents: Double = 2

    /// At this clarity (0 to 1) or more, you're "close": the voiceprint is half
    /// formed and the sound starts to clear. Below it, it's just a bump.
    /// OPEN (Evan): what close-but-not-locked should give you. Built: a
    /// partial voiceprint and partly cleared sound.
    public static let closeFromClarity: Double = 0.3

    /// How long you have to sit locked on before Bess prints it, in seconds.
    /// Locked means within Tuning.lockDistance of the center (the same
    /// closeness the Carrier's lock pulse uses). Longer = more deliberate.
    public static let lockHoldSeconds: Double = 1.5

    /// How many times a second the app checks whether you're locked on.
    public static let checksPerSecond: Double = 8

    // MARK: How it sounds

    /// How much the static quiets when you're locked on, 0 to 1 (0.6 = 60%
    /// quieter). Close-but-not-locked gets part of this. There's no voice in
    /// the speaker yet (nothing's recorded); the real voice track comes in here.
    public static let staticQuieting: Double = 0.6

    // MARK: The clue print-out

    /// The word at the top of the bare slip Bess prints when a new transmission
    /// comes onto the band (a rough range and a time, no words). Evan's to change.
    public static let noticeWord: String = "SIGNAL"

    /// How rough the range on that slip is, in MHz. 1 turns
    /// 142.3 MHz into "142–143", about 9 notches to search. 10 would be
    /// "140–150" (much harder to find); 0.1 gives it away.
    public static let noticeWidthMHz: Double = 1
}

// SCOPE TUNING: the CRT screen on the bench (see Scope.swift).
//
// Every number here is a first guess by Claude, for Evan
// to tune by eye. "Clarity" is how well the dial is tuned, 0 (lost) to 1
// (dead on).
public enum ScopeTuning {
    // MARK: How the picture comes in as you tune

    /// The clarity where the picture first starts to show through the snow.
    /// Below it you see only snow. Higher = you have to tune in closer before
    /// anything appears.
    public static let pictureFrom: Double = 0.15

    /// How far into the picture's fade-in the color starts to come back, 0 to 1.
    /// Before that it's black and white. Higher = color only when dead on.
    public static let colorFrom: Double = 0.5

    /// How much snow there is with no signal at all, 0 to 1.
    public static let snowLost: Double = 1

    /// How much snow is left when tuned dead on, 0 to 1. A little keeps it
    /// looking like a broadcast. 0 = a perfectly clean picture.
    public static let snowClear: Double = 0.16

    /// How far the picture smears sideways when barely tuned, as a fraction of the screen width.
    public static let smearLost: Double = 0.02

    /// How far scanlines shake sideways when barely tuned, as a fraction of the screen width.
    public static let jitterLost: Double = 0.03

    /// How far scanlines shake when tuned dead on. A tiny bit reads as "alive".
    public static let jitterClear: Double = 0.004

    /// How fast the picture rolls up the screen when barely tuned, in screens a
    /// second (the "vertical hold" slipping). 0 = it never rolls.
    public static let rollLost: Double = 0.6

    /// How fast the vertical hold pulls a rolling picture back upright once
    /// you're tuned in (per second). Bigger = it snaps into place; smaller = it
    /// slides home slowly.
    public static let rollLock: Double = 4

    // MARK: The tube

    /// How many scanlines the picture has. Fewer = chunkier lines and a rougher
    /// picture. (Old US TV: about 480 visible. Evan, Nov 25: it looked too
    /// clean, so down from 240.)
    public static let scanlines: Int = 80

    /// How many blocks across the picture is cut into. Fewer = blockier, more
    /// pixelated. A big number (like 2000) = no blocks at all. Together with
    /// `scanlines` this is the picture's resolution: 136 x 80 here.
    public static let pictureColumns: Int = 136

    /// How dark the gaps between scanlines are, 0 (no lines) to 1 (black gaps).
    public static let scanlineDepth: Double = 0.5

    /// How much the glass bulges, 0 = flat. Bigger = more curve at the edges.
    public static let bulge: Double = 0.12

    /// How much the corners darken, 0 = not at all.
    public static let vignette: Double = 0.45

    /// How much the bright parts bloom outward, 0 = no glow.
    public static let glow: Double = 0.35

    /// How fast the snow flickers, in new frames of snow a second.
    public static let snowRate: Double = 30

    // MARK: The XY line drawing (vector art)

    /// The beam's color, like the green phosphor of an old lab scope.
    public static let xyColor: String = "#7dffb0"

    /// How thick the beam's bright core is, in screen points.
    public static let xyLineWidth: Double = 1.6

    /// How wide the glow around the beam spreads, in screen points. Bigger = hazier.
    public static let xyGlow: Double = 6

    /// How far the beam wobbles off the line when barely tuned, as a fraction of the screen width.
    public static let xyWobbleLost: Double = 0.02

    /// How far it wobbles when tuned dead on. A tiny bit reads as "alive".
    public static let xyWobbleClear: Double = 0.003

    /// How much of the grass (fuzz) is left when tuned dead on, 0 to 1.
    public static let xyGrassClear: Double = 0.2

    /// How long the bright spot takes to trace the whole drawing once, in seconds.
    public static let xyTraceSeconds: Double = 2.5

    /// How much of the drawing the bright spot covers at once, 0 to 1.
    public static let xyTraceLength: Double = 0.04

    /// How much empty space is left around the drawing, as a fraction of the screen.
    public static let xyMargin: Double = 0.1

    // MARK: The signal (the sound the scope draws)

    /// With nothing on its input, a real scope in XY mode shows a single dot.
    /// Evan asked for the flat line in every mode (Nov 25). true = flat line in
    /// XY too; false = the dot, to try it.
    public static let idleFlatLineInXY: Bool = true

    /// How tall the fuzz is when the dial is nowhere near the signal, where 1
    /// is the loudest a voice gets. Bigger = a wilder trace off the signal.
    public static let signalFuzz: Double = 0.3

    /// How fine the fuzz and the breath in a stand-in voice are: how many new
    /// random values a second. Higher = a finer, hissier fuzz; lower = a
    /// slower, lumpier wobble.
    public static let signalGrainHz: Double = 8_000

    /// How many harmonics (multiples of the pitch) a stand-in voice's wave is
    /// built from. More = a spikier, more detailed wave, and more work for the
    /// phone each frame. Only matters until there are real recordings.
    public static let signalHarmonics: Int = 24

    // MARK: The closer view (what MARK opens, CloserView.swift)

    /// Which voice each beam draws: channel 1 (this reality), then channel 2
    /// (Asunder's). Hers is the higher stand-in voice (Evan, Dec 21). Real
    /// recordings will need their own voice names here.
    public static let closerViewVoices: [String] = ["voice-1", "voice-2"]

    /// How clear the closer view is, dead on, before you've built any CLARITY, 0
    /// to 1. Lower = more fuzz to clear with the joystick. 1 = clear straight away.
    public static let closerViewStart: Double = 0.45

    // MARK: Waveform mode (the wave of the sound, left to right)

    /// How many squares (divisions) the grid has across and up. A real scope has 10 by 8.
    public static let gridAcross: Double = 10
    public static let gridUp: Double = 8

    /// How bright the grid is, 0 (invisible) to 1.
    public static let gridOpacity: Double = 0.22

    /// Time/div: how much time one square is wide, in seconds. This is where
    /// the knob STARTS (it snaps to the nearest of timeSteps). Smaller = zoomed in on the wave;
    /// bigger = more wave squeezed onto the screen. 0.002 = 2 milliseconds a
    /// square, so the whole screen is 1/50 of a second: two or three cycles of
    /// a low voice.
    public static let timePerDivision: Double = 0.002

    /// Volts/div: how much signal one square is tall, where 1 is the loudest a
    /// voice gets. Where both Volts/div knobs START (snapped to the nearest of
    /// voltsSteps). Smaller = a taller wave.
    /// 0.1 = a stand-in voice stands two or three squares tall. (0.25 would fit
    /// the very loudest sound exactly between the top and bottom edges.)
    public static let voltsPerDivision: Double = 0.1

    /// Where the trigger knob starts: the height the wave has to climb through
    /// before each sweep starts (see ScopeTrace.swift), in grid squares above the
    /// middle line. Inside the wave's height = the wave holds still. Above its
    /// peaks = it slides.
    public static let startTriggerSquares: Double = 1.25

    /// How many points the wave is drawn with across the screen. More = a
    /// smoother line and more work each frame.
    public static let tracePoints: Int = 300

    // MARK: XY mode driven by sound (ScopeXY.swift)

    /// The placeholder figure's pitch on the left channel, in Hz. Higher = the
    /// beam laps the figure more times a second (a steadier, more solid line).
    /// PLACEHOLDER: the real XY sounds are Evan's.
    public static let xyFigureHz: Double = 110

    /// The right channel's pitch as a multiple of the left's. 2 = a
    /// figure-eight, 1 = a circle or oval, 3 = three loops, 1.5 = a pretzel.
    public static let xyFigureRatio: Double = 2

    /// How fast the figure appears to turn, in turns a second. 0 = it holds still.
    public static let xyFigureTurnsPerSecond: Double = 0.1

    /// How big the figure is, where 1 is the loudest a sound gets.
    public static let xyFigureLevel: Double = 0.3

    /// How much sound XY mode draws each frame, in seconds. Longer = more laps
    /// drawn on top of each other (a fuller figure, like longer afterglow).
    public static let xyWindowSeconds: Double = 0.03

    /// How many points XY mode draws each frame. More = smoother curves, more work.
    public static let xyPoints: Int = 480

    /// How far the beam can move between two points (in grid squares) before
    /// it's only half as bright. Smaller = fast strokes fade out sooner, so the
    /// turning points stand out more.
    public static let xyDwellSquares: Double = 0.12

    /// The dimmest a fast stroke gets, 0 to 1. 0 = fast strokes vanish.
    public static let xyDimmest: Double = 0.15

    /// How many steps of brightness the beam is drawn in. More = smoother shading, more work.
    public static let xyBrightnessLevels: Int = 4

    // MARK: The knobs (ScopePanel.swift)

    /// Evan's call, still open: does the TV-style Picture mode stay on the mode
    /// switch? Decided Nov 25: it stays. false = the switch only has Waveform
    /// and XY.
    public static let keepPictureMode: Bool = true

    /// WHICH WAY THE SCOPE DRAWS EACH PHONE LINE (Dec 20: the MODE switch left
    /// the panel, so the scope picks by the line patched into it).
    ///   .waveform  the sound on the line as a wave
    ///   .xy        the stereo sound drawing a figure
    ///   .picture   the line's picture (TV tube, or a line drawing for vector art)
    /// A line left out, or nothing patched in, draws as a waveform.
    /// PLACEHOLDER: which line shows which is Evan's to set. The mix below is
    /// only there so all three ways can still be seen.
    public static let lineModes: [String: ScopeDrawMode] = [
        "line-1": .waveform,
        "line-2": .picture,
        "line-3": .waveform,
        "line-4": .picture,
        "line-5": .xy,
        "line-6": .picture,
    ]

    /// The values Time/div clicks through, in seconds per square, shortest
    /// first. The 1-2-5 pattern is what real scopes use. Add or remove values
    /// to change how far the knob zooms.
    public static let timeSteps: [Double] = [0.0001, 0.0002, 0.0005, 0.001, 0.002, 0.005, 0.01, 0.02, 0.05, 0.1]

    /// The values both Volts/div knobs click through, smallest (tallest wave) first.
    public static let voltsSteps: [Double] = [0.01, 0.02, 0.05, 0.1, 0.2, 0.5, 1]

    /// How far one click of a position knob moves the trace, in grid squares. Smaller = finer.
    public static let positionStep: Double = 0.25

    /// How far one click of the trigger knob moves the level, in grid squares.
    public static let triggerStep: Double = 0.25

    /// Where Intensity starts (0 to 1), how much one click changes it, and how dim it can go.
    public static let startIntensity: Double = 0.8
    public static let intensityStep: Double = 0.1
    public static let lowestIntensity: Double = 0.1

    /// Where Focus starts (0 = soft blur, 1 = sharp) and how much one click changes it.
    public static let startFocus: Double = 0.9
    public static let focusStep: Double = 0.1

    /// How blurry the beam gets with Focus all the way down, in screen points,
    /// and how many times thicker it gets.
    public static let focusBlur: Double = 5
    public static let focusSpread: Double = 3

    /// How far the scope's knob turns for one click, in degrees. Smaller = a
    /// twitchier knob.
    public static let knobDegreesPerStep: Double = 24

    // MARK: Asunder's override

    /// How many big square pixels across the screen when Asunder takes it
    /// over. Fewer = chunkier pixels. PLACEHOLDER: what she shows is Evan's.
    public static let overridePixels: Int = 64

    /// How long she takes to snap the screen over, in seconds. Shorter = more sudden.
    public static let overrideInSeconds: Double = 0.08

    /// How long she takes to let go, in seconds.
    public static let overrideOutSeconds: Double = 0.6
}

// MARK: - The bench's joystick, MARK key and CLARITY gauge

/// THE JOYSTICK, THE MARK KEY AND THE CLARITY GAUGE (wireframe of Dec 20):
/// one joystick took the place of the two round knobs.
///   - Left/right tunes the dial: light push creeps, full push travels (Joystick.swift).
///   - Up/down builds CLARITY while you hold on a transmission (Clarity.swift).
///
/// EVERY NUMBER HERE IS A PLACEHOLDER for Evan to set by feel.
public enum BenchTuning {
    // MARK: The joystick

    /// How far the stick has to leave the middle before it does anything, as a
    /// share of its full travel (0 to 1). Bigger = a lazier middle, harder to
    /// nudge by accident.
    public static let stickDeadZone: Double = 0.15

    /// How the push grows from the dead zone out to the edge. 1 = even all the
    /// way. 2 = very gentle near the middle and quick only at the edge.
    /// This is for pushing up and down; tuning has its own, stickTuneCurve.
    public static let stickCurve: Double = 1

    /// How fast a full sideways push tunes, in notches per second. 40 is about
    /// 5 MHz a second, so the whole band takes about a minute.
    /// Bigger = quicker trips, but a light push gets quicker too.
    public static let stickNotchesPerSecond: Double = 40

    /// Like stickCurve, but for tuning only. Higher = more of the stick's
    /// travel is spent creeping. At 3, half a push is about 0.3 MHz a second.
    public static let stickTuneCurve: Double = 3

    /// Close to a transmission or the Carrier the stick can't tune faster than
    /// this, in notches per second, so you don't fly past before you can let go.
    /// Smaller = stickier signals. As big as stickNotchesPerSecond = no slowing.
    public static let stickSpeedNearSignal: Double = 6

    /// How close that is, in notches either side. 4 is about 0.5 MHz.
    public static let stickSlowNotches: Double = 4

    /// Let go of the stick this close to a transmission or the Carrier, in
    /// notches, and the dial pulls itself exactly onto it. 3 is about 0.35 MHz.
    /// Bigger = more forgiving; smaller = you have to land it yourself.
    /// (The wheel has its own, tighter pull: Tuning.snapToFeature.)
    public static let stickSnapNotches: Double = 3

    /// How big the joystick is on the bench, in screen points across. 112 is
    /// about a thumb and a half (it was 68, which Evan found too small to
    /// feel good). Bigger = easier to hold, but give the joystick more
    /// slots too (RackTuning.regularSlots): it never gets bigger than its place in the rack.
    public static let joystickSize: Double = 112

    /// How far the thumb moves from where it came down to reach a full push,
    /// as a share of the joystick's size. 0.3 of 112 is about 34 points, so a
    /// full push ends inside the joystick and the thumb doesn't cover the
    /// scope. Smaller = a shorter throw. Keep it under 0.5.
    public static let stickFullPushShare: Double = 0.3

    /// How wide the joystick's head (the darker disc that moves) is, as a
    /// share of the joystick's size. 0.56 of 112 is about 63 points (it was
    /// 0.4, which Evan found read as a small dot on a screen, not a stick).
    /// Bigger = a chunkier head. Past about 0.4 it leans out over the rim at
    /// a full push, the way a real stick's head does.
    public static let stickHeadShare: Double = 0.56

    /// How wide the lighter circle in the middle of the head is, as a share
    /// of the head. 0.55 leaves a clear darker band around it. Bigger = more
    /// light circle, thinner band.
    public static let stickHeadCenterShare: Double = 0.55

    /// How strong the tap is when the stick reaches a full push, 0 to 1. It's
    /// the "stop, that's all there is" you'd feel on a real stick. 0 = no tap.
    public static let stickEdgeTapStrength: Double = 0.5

    /// How long the stick takes to spring back to the middle when let go, in seconds.
    public static let stickReturnSeconds: Double = 0.08

    // MARK: The CLARITY gauge

    /// How long a full push up takes to fill CLARITY from empty, in seconds,
    /// while the dial is locked on a transmission. Longer = more patience asked.
    public static let clarityRiseSeconds: Double = 6

    /// How long a full CLARITY takes to drain once you let go (or lose the lock), in seconds.
    public static let clarityFallSeconds: Double = 5

    /// How long a full CLARITY takes to drain with the stick pulled all the way down, in seconds.
    public static let clarityPullDownSeconds: Double = 1

    // ENTROPY (the right-hand bar). The rules are in Clarity.swift.

    /// How long ENTROPY takes to climb from empty to its peak while CLARITY
    /// sits at full, in seconds. It climbs in step with CLARITY: half the
    /// clarity, half the speed. Shorter = observing costs more.
    /// 90 leaves a minute and a half at full clarity to take in what's there
    /// (it was 20, which Evan found crept up too fast).
    public static let entropyRiseSeconds: Double = 90

    /// LOOKING ELSEWHERE. How far the dial has to be from every transmission
    /// before ENTROPY starts to fall, in notches. 10 is about 1.2 MHz.
    /// Bigger = you really have to go somewhere else; lingering nearby doesn't count.
    /// (Being on the DESK page counts as looking elsewhere wherever the dial is.)
    public static let entropyAwayNotches: Double = 10

    /// How long a full ENTROPY takes to fall to nothing while you look
    /// elsewhere, in seconds. 60 is slow but you can see it move.
    /// 0 = looking elsewhere never helps.
    public static let entropyLookAwaySeconds: Double = 60

    /// TIME AWAY. How long the app has to be closed to clear a full ENTROPY, in
    /// seconds. Relief grows evenly up to this: at 3600 (an hour), ten seconds
    /// away gives back about a quarter of one percent. 0 = closing never helps.
    public static let entropyClearSeconds: Double = 3600

    /// Coming back sooner than this, in seconds, with ENTROPY still up, counts
    /// as a quick return. Each quick return halves the relief of the next one.
    /// 600 is ten minutes. Bigger = harder to cheat by closing and reopening.
    public static let entropyQuickReturnSeconds: Double = 600

    /// How long the app has to be left alone before the quick returns are all
    /// forgotten and time away pays in full again, in seconds. 10800 is three hours.
    public static let entropyForgiveSeconds: Double = 10800

    /// The app can't see itself being closed, so it notices on the way back: a
    /// gap this long, in seconds, since the gauge was last worked out means the
    /// app was away (in the background or closed), and counts as time away.
    public static let entropyGapSeconds: Double = 5

    // MORE THAN ONE TRANSMISSION (Evan, Dec 21; rules in BandEntropy.swift).
    // Observing one transmission disturbs the others, more the closer they
    // are in the story. All three numbers are placeholders.

    /// The share of a climb that spills onto a transmission right beside it in
    /// the story, 0 to 1. 0.5 = the next scene clouds half as fast as the one
    /// you're observing. 0 = transmissions never disturb each other.
    public static let entropySpillMost: Double = 0.5

    /// How far apart in the story, in story days, before that share halves
    /// (and halves again for each one further). 30 = a month apart takes a
    /// quarter, a year apart takes almost nothing. Bigger = her whole
    /// timeline clouds together; smaller = only the scenes right beside it.
    public static let entropySpillHalfStoryDays: Double = 30

    /// The highest that spilling over can push another transmission's
    /// ENTROPY, 0 to 1. Below 1, so only observing a moment itself can peak
    /// it. 0.8 = it can arrive clouded but never closed.
    public static let entropySpillCeiling: Double = 0.8

    /// How much CLARITY it takes before the FOCUS key can catch the signal, 0
    /// to 1. Higher = hold the stick longer first, and ENTROPY drains faster
    /// while it's held. 0.6 is about 4 seconds of holding.
    public static let focusFromClarity: Double = 0.6

    /// Once FOCUS is ready, it stays ready until CLARITY falls below this, 0 to 1.
    /// It's the time you get to let go of the stick and press the key: about
    /// 2 seconds here. Lower = longer. Keep it below focusFromClarity.
    public static let focusUntilClarity: Double = 0.2

    /// How sharp the scope's beam is with CLARITY at zero, as a share of its
    /// full sharpness, ScopeTuning.startFocus (0 to 1). CLARITY takes it the rest of the way.
    /// Smaller = a blurrier scope until you hold on her.
    public static let focusWithoutClarity: Double = 0.5

    /// How many times a second the gauge is worked out. More = smoother bars.
    public static let clarityChecksPerSecond: Double = 20

    // MARK: The MARK key

    /// The word on a MARK slip. PLACEHOLDER: what Bess prints is Evan's to write.
    public static let markWord = "MARK"

    /// How close the dial has to be to a marker to count as "on it", in
    /// notches either side. On a marker, MARK takes it off instead of adding one.
    /// 2 is about 0.25 MHz. Bigger = easier to pick a marker back up, but you
    /// can't put two markers closer together than this.
    public static let markReachNotches: Double = 2

    /// How strong the tap in the hand is when the dial passes over one of your
    /// markers, 0 to 1. It's meant to be subtle: "there's something here".
    /// (A transmission's own pulse is the full, distinct one.) 0 = no cue.
    public static let markCueStrength: Double = 0.6
}

/// The recorder: the REC side of the TRIG/REC key, and the tape deck on the
/// desk. Everything here is a placeholder for Evan to set. The rules are in
/// Recorder.swift, HiddenDetail.swift and TapeSound.swift.
public enum RecTuning {
    // MARK: Waiting for something

    /// How often each transmission makes a clean pass that REC can catch, in
    /// seconds. 120 (two minutes) is short so it can be tried out.
    /// Bigger = a real wait: 86_400 is once a day at the same time.
    /// THIS ONE IS SHARED: every phone needs the same number, or they disagree
    /// about when she comes through.
    public static let secondsBetweenPasses: Double = 120

    /// How close to a transmission the recorder has to be armed to catch it, in
    /// notches. 1 is about 0.12 MHz, or about 0.01 for a thin one (which also
    /// has to be armed from COMB). Bigger = more forgiving.
    public static let reachNotches: Double = 1

    /// How much ENTROPY one recording adds, 0 to 1, whether or not anyone
    /// listens back. 0.1 is a light touch: about 9 seconds of watching at full
    /// CLARITY. 0 = recording is free. Playing it back adds nothing.
    public static let entropyPerRecording: Double = 0.1

    /// How many times a second the recorder is checked while the app is open.
    public static let checksPerSecond: Double = 2

    /// The word in front of the frequency on the notification. PLACEHOLDER: Evan's to write.
    public static let pingWord = "SIGNAL"

    // MARK: The tape deck

    /// The speeds the SPEED key steps through. 1 = as recorded; each one after
    /// is an octave lower and twice as long.
    public static let speeds: [Double] = [1, 0.5, 0.25, 0.125]

    /// How much of the tape the deck's screen shows at full speed, in seconds.
    /// It zooms in with the speed: an eighth of the speed shows an eighth of this.
    public static let screenSeconds: Double = 2

    /// How tall the wave is on the deck's screen. 1 = the loudest sound there
    /// could be just touches the edges; bigger = taller, and loud parts clip.
    public static let screenGain: Double = 2.5

    /// How loud playback is. The stand-in voices are recorded quietly, so this is over 1.
    public static let playbackLevel: Double = 1.4

    /// How much static is on a recording, set as how clearly it was received,
    /// 0 to 1. 1 = none. Lower = more hiss to hear through.
    public static let tapeClarity: Double = 0.95

    /// How many samples a second a recording is made of. Higher = more top end
    /// and longer to get ready. It has to be over twice pipHz.
    public static let tapeRate: Double = 16_000

    // MARK: The hidden detail

    /// How high the pips are, in Hz. At an eighth of the speed 4,000 is
    /// heard as 500. Well above the voice, so slowing down pulls the two apart.
    public static let pipHz: Double = 4_000

    /// How long one pip lasts, in seconds, and the gap before the next one.
    /// Shorter = the tape has to be slowed further before you can count them.
    public static let pipSeconds: Double = 0.014
    public static let pipGapSeconds: Double = 0.014

    /// The extra gap between one group of pips and the next, in seconds.
    public static let pipGroupGapSeconds: Double = 0.03

    /// How loud a pip is, where 1 is the loudest a sound gets. Smaller = harder
    /// to pick out of the voice, by ear and by eye.
    public static let pipLevel: Double = 0.15

    /// The FLAG key only counts at this speed or slower, so you have to have
    /// slowed the tape down to find the detail. 1 = any speed.
    public static let flagFromSpeed: Double = 0.25

    /// How far off the detail the tape can be when you press FLAG, in seconds of
    /// tape. Bigger = more forgiving. (At an eighth of the speed, 0.1 of tape is
    /// nearly a second of listening.)
    public static let flagSlackSeconds: Double = 0.1
}

// COMB TUNING: the page for hunting (Evan, Dec 24). It shows a narrow stretch of
// the band on a tall analyzer, and you tune by dragging the glass sideways. The
// rules are in Comb.swift; these numbers are how it feels.
public enum CombTuning {
    /// How much band is across the glass, in MHz, widest first. The SPAN key steps
    /// through them. The ruler always has 100 teeth, so at 1 MHz a tooth is
    /// 0.01 MHz and at 20 MHz it's 0.2. Narrower = finer tuning and thin signals
    /// stand out more, but it's a longer trip round the band.
    /// Keep them to 1, 2, 5, 10, 20 so the teeth land on round numbers.
    public static let spansMHz: [Double] = [20, 5, 2, 1]

    /// The span when the app opens (one of spansMHz).
    public static let startSpanMHz: Double = 5

    /// Thin signals can be landed on at this span or narrower, in MHz. At wider
    /// spans they slide past under your finger. Bigger = easier to catch one by luck.
    public static let thinCatchSpanMHz: Double = 2

    // THE HINT (Evan, Dec 24: thin signals "should be able to be felt on the main
    // screen"): a soft swell in the hand as the dial goes by one it can't land on.

    /// How close the dial has to come to a thin signal to feel it, in the wheel's
    /// notches (a notch is about 0.12 MHz). Bigger = easier to feel, but it tells
    /// you less about where it is, so there's more left to search in COMB.
    public static let hintReachNotches: Double = 1

    /// How strong the swell is, 0 to 1. 0 = no hint.
    public static let hintIntensity: Float = 0.4

    /// How crisp it is, 0 to 1. Low = a dull rumble from far off, so it can't be
    /// mistaken for a tick or a marker's tap.
    public static let hintSharpness: Float = 0.05

    /// How long it lasts, in seconds. Much longer than a tick, which is an instant.
    public static let hintSeconds: Double = 0.18

    /// How loud the hint's sound is, 0 to 1, once there's a ThinHint.wav
    /// (Asunder/Audio/HintSound.swift). 1 = as loud as the file was made.
    public static let hintVolume: Float = 0.7

    /// The furthest a signal pulls the needle onto itself here, in MHz. 0.03 is
    /// three teeth at the 1 MHz span. Bigger = less careful aiming needed.
    public static let snapReachMHz: Double = 0.03

    /// How much of the glass one detent of feel takes up. Flicks, holds and the
    /// lift of a finger all go by it. 0.04 is about 14 points, the same as the
    /// bench's wheel, so your finger already knows it. Bigger = a signal holds on
    /// for longer as you drag away.
    public static let feelShare: Double = 0.04

    /// The fastest the joystick tunes here, in glass-widths per second. Bigger =
    /// a full push travels faster. A light push always creeps.
    public static let stickGlassPerSecond: Double = 0.4

    /// How sharp the analyzer is here: RBW is the span divided by this. Bigger =
    /// a lower floor, so faint signals stand out sooner, but slower sweeps
    /// (at 40, about a quarter of a second at the 1 MHz span).
    public static let spanPerRbw: Double = 40

    /// How close the dial has to be to a marker to count as "on it", in teeth.
    /// Markers can sit this much closer together here than on the bench.
    public static let markReachTeeth: Double = 2

    /// The level at the top of COMB's glass, in dB. Its floor is lower than the
    /// bench's, so its top is too. Lower = everything on the glass moves up.
    public static let referenceDb: Double = -50

    /// How strong a tick per tooth feels next to one of the wheel's notches, 0
    /// to 1. There are about four teeth to a notch's worth of finger, so full
    /// strength is a buzz.
    public static let tickStrength: Double = 0.5

    /// How the page's height is shared: the analyzer's part of what's left above
    /// the joystick, 0 to 1. The scope gets the rest.
    public static let analyzerShare: Double = 0.6

    /// How much of the glass the trace gets, 0 to 1. The ruler sits under it and
    /// the spectrogram takes the rest.
    public static let traceShare: Double = 0.55
}

// RACK TUNING: the Physicist's rack, and how it feels to move gear around in it
// (Evan, Dec 24). The rules are in Rack.swift. Every number is a PLACEHOLDER.
public enum RackTuning {
    /// How many slots the rack has, top to bottom. On most iPhones a slot comes out
    /// about 30 points tall. (The Figma drawing has 12; these are its halves, so
    /// the scope can keep the height Evan gave it on Dec 24.)
    /// The regular sizes below add up to exactly this, so AS FOUND has no gaps.
    public static let slots = 24

    /// How many slots each part takes up. Bigger = more room for it, and less for
    /// the rest. If you change one, change another so they still add up to `slots`.
    /// (The joystick needs 4: any less and the stick itself gets smaller.)
    public static let regularSlots: [RackPart: Int] = [
        .analyzer: 8, .scope: 5, .stick: 4, .frequency: 2, .scales: 3, .wheel: 2,
    ]

    /// The parts that also come in a big size, and how many slots that takes.
    public static let bigSlots: [RackPart: Int] = [.analyzer: 12, .scope: 8, .wheel: 4]

    /// The space between one part and the next, in points.
    public static let gap: Double = 8

    /// How long you hold a part before its screws are out and it lifts, in seconds.
    /// Longer = the gear feels heavier, and it's harder to lift one by accident.
    public static let unscrewSeconds: Double = 0.45

    /// How far a screw turns coming out or going in, in degrees. 360 = one full turn.
    public static let screwTurnDegrees: Double = 540

    /// How many ticks you feel in the hand while the screws turn.
    public static let screwTicks = 4

    /// How strong each of those ticks is, 0 to 1. The last one, when the part comes
    /// free or is bolted down, is always full strength.
    public static let screwTickStrength: Double = 0.35

    /// How long the others take to slide out of the way, in seconds. Longer = heavier gear.
    public static let slideSeconds: Double = 0.2

    /// How much bigger a lifted part is drawn, and how far it tilts in degrees, so it
    /// reads as being in your hand. 1 and 0 = it stays flat.
    public static let liftScale: Double = 1.03
    public static let liftTiltDegrees: Double = 1.5

    /// How much the rack shrinks while you rearrange it, to make room for the drawer.
    /// 0.8 = four fifths of its size.
    public static let openScale: Double = 0.8

    /// How dim the gear is while you rearrange, 0 to 1, so the rack itself stands out. 1 = not dimmed.
    public static let openBrightness: Double = 0.55
}
