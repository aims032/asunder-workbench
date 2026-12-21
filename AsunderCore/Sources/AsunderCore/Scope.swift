import Foundation

// THE SCOPE: the CRT screen on the bench that shows pictures.
//
// WHAT THIS FILE DECIDES (and what it leaves to the screen)
//
// The scope turns Evan's own media (phone clips, photographs, and later his
// vector art) into a picture on an old TV tube. What follows is only the
// numbers: how clear the picture is, how much snow covers it, how much it
// rolls and shakes. The app's scope screen turns those numbers into the picture.
//
// Three ways the screen can draw (Evan, Nov 23):
//   1. CRT: a TV-style picture with scanlines, glow and snow, for photos and
//      clips.
//   2. XY: a glowing line drawing, for vector art (SVG files, see
//      VectorArt.swift). A line carrying vector art switches the scope to XY.
//   3. The override: Asunder takes the screen over and shows crisp, perfect
//      pixels that an old tube shouldn't be able to show. When it happens and
//      what she shows is Evan's story call; only the switch is built here.
//
// Where the picture comes from (assumed, Claude, Nov 23; Evan to confirm):
// the phone line patched into the switchboard's SCOPE jack. Each line is a
// place in the mill, so each line carries that place's scene feed. With
// nothing patched in, the scope shows only snow.
// How clear the picture is follows how well the dial is tuned: a cleaner
// signal makes a clearer picture (Evan, Nov 23).

/// Everything the screen needs to draw one frame of the CRT picture.
public struct ScopeLook: Equatable {
    /// How much of the picture shows through, 0 (none) to 1 (all).
    public var picture: Double
    /// How much snow covers it, 0 to 1.
    public var snow: Double
    /// How much the picture smears sideways, in fractions of the screen width.
    public var smear: Double
    /// How far each scanline can shake sideways, in fractions of the screen width.
    public var jitter: Double
    /// How fast the picture rolls up the screen, in screens per second.
    public var rollSpeed: Double
    /// How much color is left, 0 (black and white) to 1 (full color).
    public var color: Double
    /// How hard the vertical hold pulls a rolling picture back into place,
    /// 0 (not at all) to 1 (fully). Tuned in, the picture locks upright.
    public var hold: Double
}

/// Everything the screen needs to draw one frame of the XY line drawing.
public struct ScopeXYLook: Equatable {
    /// How bright the beam is, 0 (dark) to 1 (full).
    public var brightness: Double
    /// How far the beam wobbles off the line, as a fraction of the screen width.
    public var wobble: Double
    /// How much the beam's grass (the fuzz on an empty scope) shows, 0 to 1.
    public var grass: Double
}

/// One time Asunder takes over the screen.
public struct ScopeOverride: Equatable {
    /// When it starts, in clock time (seconds since 1970).
    public var startsAt: Double
    /// How long it lasts, in seconds.
    public var seconds: Double
    /// Which picture she shows (a key into the app's list of pictures).
    public var picture: String

    public init(startsAt: Double, seconds: Double, picture: String) {
        self.startsAt = startsAt
        self.seconds = seconds
        self.picture = picture
    }
}

/// Whether an override is on screen right now, and how far.
public struct ScopeOverrideState: Equatable {
    /// How fully she has the screen, 0 (not at all) to 1 (completely).
    public var amount: Double
    /// The picture she's showing, or nil when she isn't.
    public var picture: String?
}

/// A number pulled into 0...1.
func clamp01(_ x: Double) -> Double {
    x < 0 ? 0 : x > 1 ? 1 : x
}

/// Straight-line blend from `a` (at t = 0) to `b` (at t = 1).
func mix(_ a: Double, _ b: Double, _ t: Double) -> Double {
    a + (b - a) * t
}

public enum Scope {

    /// The switchboard jack that feeds the scope.
    public static let jack = "scope"

    /// How clear the signal is where the dial sits, 0 (lost in the static) to 1
    /// (dead on). PLACEHOLDER: for now it is the Carrier's clarity, because the
    /// Carrier is the only signal on the band. Once transmissions carry their own
    /// signal, this should read that signal instead.
    public static func clarity(dial: BandPosition) -> Double {
        Carrier.clarity(detentsAway: Carrier.detentsAway(from: dial))
    }

    /// How far into the picture a clarity is: 0 below ScopeTuning.pictureFrom,
    /// rising to 1 dead on. Nothing patched in means nothing to show.
    static func pictureAmount(clarity: Double, patched: Bool) -> Double {
        let from = ScopeTuning.pictureFrom
        return patched ? clamp01((clarity - from) / (1 - from)) : 0
    }

    /// The CRT picture's look for a given clarity.
    /// `patched` is whether a line is patched into the scope at all: with nothing
    /// patched in there's no picture to show, only snow.
    public static func look(clarity: Double, patched: Bool) -> ScopeLook {
        let t = ScopeTuning.self
        // The picture only starts to show once the signal is above the threshold,
        // then comes in fully by clarity 1.
        let c = pictureAmount(clarity: clarity, patched: patched)
        return ScopeLook(
            picture: c,
            // The snow clears quickly at first, then the last of it lingers.
            snow: mix(t.snowLost, t.snowClear, c.squareRoot()),
            smear: mix(t.smearLost, 0, c),
            jitter: mix(t.jitterLost, t.jitterClear, c),
            rollSpeed: mix(t.rollLost, 0, c),
            color: mix(0, 1, clamp01((c - t.colorFrom) / (1 - t.colorFrom))),
            hold: c)
    }

    /// The XY drawing's look for a given clarity. Off the signal the line breaks
    /// up into wobble and grass; tuned in, it settles into a clean glowing line.
    /// With nothing patched in there's no drawing, only the grass.
    public static func xyLook(clarity: Double, patched: Bool) -> ScopeXYLook {
        let t = ScopeTuning.self
        let c = pictureAmount(clarity: clarity, patched: patched)
        return ScopeXYLook(brightness: c,
                           wobble: mix(t.xyWobbleLost, t.xyWobbleClear, c),
                           grass: mix(1, t.xyGrassClear, c.squareRoot()))
    }

    /// Move the roll on by `dt` seconds. The roll is where the picture's top edge
    /// is, 0...1, and wraps. It drifts at the look's rollSpeed, and the vertical
    /// hold pulls it back toward upright (0) as hard as the look's `hold` says.
    public static func roll(_ roll: Double, look: ScopeLook, dt: Double) -> Double {
        var next = (roll + look.rollSpeed * dt).truncatingRemainder(dividingBy: 1)
        if next < 0 { next += 1 }
        // The short way back to upright: down to 0, or up to 1 (the same place).
        let back = next < 0.5 ? -next : 1 - next
        let pull = min(1, ScopeTuning.rollLock * dt) * look.hold
        next += back * pull
        return next >= 1 ? next - 1 : next
    }

    // MARK: The override: Asunder taking over the screen
    //
    // Evan, Nov 23: the scope can also show crisp pixels, as if Asunder can make
    // the display do what it technically shouldn't be able to, because of her
    // relationship to the timeline: her way of answering the forward-moving time
    // of the real world. Each override is a window on the shared clock, so every
    // phone sees it at the same moment. The list is empty: when they happen and
    // what they show is Evan's to write.

    /// The overrides, in order. PLACEHOLDER: [OVERRIDE SCHEDULE: Evan].
    public static let overrides: [ScopeOverride] = []

    /// How far one override has the screen at `now`: it snaps in, holds, then
    /// lets go (ScopeTuning.overrideInSeconds and overrideOutSeconds).
    public static func overrideAmount(_ o: ScopeOverride, now: Double) -> Double {
        let t = ScopeTuning.self
        let elapsed = now - o.startsAt
        guard elapsed >= 0, elapsed < o.seconds else { return 0 }
        let rise = t.overrideInSeconds > 0 ? clamp01(elapsed / t.overrideInSeconds) : 1
        let fall = t.overrideOutSeconds > 0 ? clamp01((o.seconds - elapsed) / t.overrideOutSeconds) : 1
        return min(rise, fall)
    }

    /// Which override (if any) is on screen at `now`. If two overlap, the stronger wins.
    public static func override(at now: Double, overrides: [ScopeOverride] = Scope.overrides) -> ScopeOverrideState {
        var best = ScopeOverrideState(amount: 0, picture: nil)
        for o in overrides {
            let amount = overrideAmount(o, now: now)
            if amount > best.amount {
                best = ScopeOverrideState(amount: amount, picture: o.picture)
            }
        }
        return best
    }
}
