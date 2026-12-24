import Foundation

// TUNING IN A TRANSMISSION: the rules for finding one on the band.
//
// (Evan, Nov 25.) Each transmission sits at one fixed frequency, the same on
// every phone (TransmissionSchedule.swift). Off it, the band is ordinary
// static. What happens as you tune toward one, step by step:
//
//   1. ANYWHERE   The analyzer shows it as a faint, smooth bump just above the
//                 static floor (TuneInTuning.faintDb). You have to look for it.
//   2. CLOSE      A couple of notches off, the bump grows and starts to show
//                 the speaker's VOICEPRINT: the comb of harmonics and the
//                 formant bumps you see on the LINE input, spread across the
//                 width of the signal. The static thins and the sound opens
//                 up, part way. (Zoom the SPAN all the way in to read it.)
//   3. LOCKED     Right on it (within Tuning.lockDistance, the same closeness
//                 as the Carrier's lock pulse), the voiceprint is sharp, the
//                 dial gives the lock pulse, and after TuneInTuning.lockHoldSeconds
//                 Bess prints the transmission (see the app's TuneInWatcher).
//
// One number, CLARITY (0 to 1), drives all of it: 1 dead on, falling away as
// a bell curve the further off you are (TuneInTuning.clarityWidthDetents).
//
// This file has no screen and no sound hardware in it. The analyzer
// (Analyzer.swift) adds `bandPower` to what it measures, the sound calls
// `adjust(_:dial:now:clock:)`, and the app's watcher uses the rest.

/// The three steps of tuning in (see the top of this file).
public enum SignalStage: String {
    case faint, close, locked
}

public enum TuningIn {

    // MARK: Where they are and whether they're on

    /// Where a transmission sits on the band (0 to 1).
    public static func position(of entry: ScheduledTransmission) -> BandPosition {
        VHFBandDisplay().position(ofHz: entry.frequencyHz)
    }

    /// Is this transmission on the band at this moment? From its day onward it
    /// stays for good (Confirmed, Evan, Nov 25). While building,
    /// TuneInTuning.everythingOnTheBand puts them all on.
    public static func isOnBand(_ entry: ScheduledTransmission, now: Double, clock: AsunderClock) -> Bool {
        if TuneInTuning.everythingOnTheBand { return true }
        return clock.dayIndex(at: Date(timeIntervalSince1970: now)) >= entry.onBandFromDay
    }

    /// How far the dial is from a transmission, in notches. Positive = the
    /// transmission is above the dial. Takes the short way round the loop.
    public static func detentsAway(_ entry: ScheduledTransmission, dial: BandPosition) -> Double {
        dial.distance(to: position(of: entry)) / Tuning.detentSpacing
    }

    /// How big a transmission is next to an ordinary, wide one: 1 for wide, a
    /// small share for thin. A thin one is the same thing with every distance
    /// shrunk by this much.
    public static func sizeShare(_ entry: ScheduledTransmission) -> Double {
        guard entry.width == .thin else { return 1 }
        let wideHz = 2 * TuneInTuning.signalHalfWidthDetents * Tuning.detentSpacing * VHFBandDisplay().widthHz
        return TuneInTuning.thinSignalMHz * 1e6 / wideHz
    }

    /// How far the dial is from a transmission, measured against its own size:
    /// in notches for a wide one, in much smaller steps for a thin one. This is
    /// the number that `clarity` and `stage` go by.
    public static func ownDetentsAway(_ entry: ScheduledTransmission, dial: BandPosition) -> Double {
        detentsAway(entry, dial: dial) / sizeShare(entry)
    }

    /// How clear a transmission is with the dial here: 1 dead on, toward 0 far away.
    public static func clarity(_ entry: ScheduledTransmission, dial: BandPosition) -> Double {
        clarity(detentsAway: ownDetentsAway(entry, dial: dial))
    }

    /// Which step of tuning in to it you're at.
    public static func stage(_ entry: ScheduledTransmission, dial: BandPosition) -> SignalStage {
        stage(detentsAway: ownDetentsAway(entry, dial: dial))
    }

    /// How clear a transmission is from `detentsAway` notches off: 1 dead on, toward 0 far away.
    public static func clarity(detentsAway: Double) -> Double {
        bellStrength(distance: detentsAway, width: TuneInTuning.clarityWidthDetents)
    }

    /// Which step you're at, `detentsAway` notches off.
    public static func stage(detentsAway: Double) -> SignalStage {
        if abs(detentsAway) <= Tuning.lockDistance { return .locked }
        return clarity(detentsAway: detentsAway) >= TuneInTuning.closeFromClarity ? .close : .faint
    }

    /// Which transmission on the band is nearest the dial, as its place in the
    /// schedule (`schedule[i]`), or nil if none is on the band.
    /// `counting` can leave some out (the ones you can't land on right now).
    public static func nearest(dial: BandPosition, now: Double, clock: AsunderClock,
                               schedule: [ScheduledTransmission] = transmissionSchedule,
                               counting: (ScheduledTransmission) -> Bool = { _ in true }) -> Int? {
        var best: Int?
        var bestAway = Double.infinity
        for (i, entry) in schedule.enumerated() where isOnBand(entry, now: now, clock: clock) && counting(entry) {
            let away = abs(detentsAway(entry, dial: dial))
            if away < bestAway {
                best = i
                bestAway = away
            }
        }
        return best
    }

    // MARK: What the analyzer sees

    /// One voice's print at one voice frequency, as a share of its loudest
    /// harmonic (0 to 1). The same recipe as the LINE input's stand-in voices
    /// (Voiceprint.swift: harmonics, formants, breath, getting weaker going up),
    /// but with fatter harmonics (TuneInTuning.bandHarmonicShare), because squeezed
    /// into a few notches of band, LINE's hair-thin spikes would slip between the
    /// points on screen.
    public static func voicePrint(_ voice: StandInVoice, hz: Double, at atSeconds: Double) -> Double {
        let loudness = Voiceprint.syllable(voice, at: atSeconds)
        guard loudness > 0.02 else { return 0 }  // between syllables
        let formant = Voiceprint.formantShare(voice, hz: hz)
        let pitch = voice.pitchHz
        let tilt = dbToPower(-LineTuning.tiltDbPerOctave * log2(max(hz, pitch) / pitch))
        let nearest = max(1, roundHalfUp(hz / pitch)) * pitch
        let h = (hz - nearest) / (pitch * TuneInTuning.bandHarmonicShare)
        let harmonic = exp(-0.5 * h * h)
        let shape = harmonic * (1 - voice.breath) + voice.breath * 0.25
        return loudness * loudness * (0.1 + 0.9 * formant) * shape * tilt
    }

    /// The voiceprint's strength at one voice frequency (0 to about 1). Every
    /// voice speaking at that moment, on any line, adds in.
    public static func voiceShare(_ entry: ScheduledTransmission, hz: Double, at atSeconds: Double) -> Double {
        let recording = entry.recording
        var share = 0.0
        for line in recording.script where atSeconds >= line.atSeconds && atSeconds < line.endSeconds {
            if let voice = recording.voice(line.voice) {
                share += voicePrint(voice.standIn, hz: hz, at: atSeconds)
            }
        }
        return share
    }

    /// How much power one transmission adds at a band position, for a dial at
    /// `dial` (plain power, not dB: the analyzer adds it to the static).
    /// `bucket` is how much band one screen point stands for: a point reports the
    /// strongest thing anywhere in its stretch, so a narrow bump can't fall
    /// between two points at a wide span.
    public static func power(of entry: ScheduledTransmission, at position: BandPosition,
                             bucket: Double, dial: BandPosition, now: Double) -> Double {
        let width = TuneInTuning.signalHalfWidthDetents
        // Where this point is across the signal, in notches from its center
        // (smaller steps for a thin one, so the same recipe draws it thin).
        let step = Tuning.detentSpacing * sizeShare(entry)
        let across = self.position(of: entry).distance(to: position) / step
        let halfBucket = bucket / step / 2
        let outside = max(0, abs(across) - halfBucket)
        if outside > width * 3 {
            return 0  // far from this transmission: it adds nothing here
        }
        let clarity = clarity(entry, dial: dial)
        // The smooth bump: what you see from far away.
        let smooth = bellStrength(distance: outside, width: width * 0.6)
        // The voiceprint, spread across the signal's width: its low end on the
        // left, high end on the right, like the LINE screen squeezed into the bump.
        var voice = 0.0
        if clarity > 0.001 && abs(across) < width {
            let hz = Voiceprint.lineHz(at: (across / width + 1) / 2)
            voice = voiceShare(entry, hz: hz, at: entry.recording.loopSeconds(at: now))
        }
        // The voiceprint's window: flat across the signal, rounding off at its
        // edges, nothing outside. So when you're locked on, the smooth hump is
        // gone and what's left is the print itself.
        let x = across / width
        let edge = abs(x) < 1 ? 1 - x * x * x * x : 0
        let lift = dbToPower(TuneInTuning.voiceprintLiftDb)
        let shape = (1 - clarity) * smooth + clarity * (min(1, voice * lift) + TuneInTuning.silentShare) * edge
        let levelDb = TuneInTuning.faintDb + (TuneInTuning.lockedDb - TuneInTuning.faintDb) * clarity
        return dbToPower(levelDb) * shape
    }

    /// Every transmission on the band, added up, at one position (see `power(of:)`).
    public static func bandPower(at position: BandPosition, bucket: Double, dial: BandPosition,
                                 now: Double, clock: AsunderClock) -> Double {
        var total = 0.0
        for entry in transmissionSchedule where isOnBand(entry, now: now, clock: clock) {
            total += power(of: entry, at: position, bucket: bucket, dial: dial, now: now)
        }
        return total
    }

    // MARK: What you hear

    /// Adjusts the sound's targets for a nearby transmission: the static quiets
    /// and the EQ path opens with clarity, the way it does at the Carrier.
    /// Call it right after Reception.targets. Creates nothing, so the audio
    /// thread can call it every buffer. There is no voice in the speaker yet:
    /// when there's a real recording, its track fades in here with clarity too.
    public static func adjust(_ targets: inout ReceiverTargets, dial: Double, now: Double, clock: AsunderClock) {
        var clarity = 0.0
        let tuned = BandPosition(dial)
        for entry in transmissionSchedule where isOnBand(entry, now: now, clock: clock) {
            clarity = max(clarity, self.clarity(entry, dial: tuned))
        }
        guard clarity > 0.001 else { return }  // nowhere near one (also catches a NaN)
        let keep = 1 - TuneInTuning.staticQuieting * clarity
        targets.white *= keep
        targets.pink *= keep
        targets.brown *= keep
        targets.highpassHz = Reception.blendHz(targets.highpassHz, Tuning.openHighpassHz, clarity)
        targets.lowpassHz = Reception.blendHz(targets.lowpassHz, Tuning.openLowpassHz, clarity)
    }

    // MARK: The clues, as words

    /// Where it lives, the way the readout shows it: "207.4 MHz", or with the
    /// COMB page's second decimal for a thin one, "211.46 MHz".
    public static func dialLabel(_ entry: ScheduledTransmission) -> String {
        "\(fixed(entry.frequencyHz / 1e6, decimals: entry.width == .thin ? 2 : 1)) MHz"
    }

    /// The header the Physicist writes on a field log entry: "207.4 MHz · 02:10".
    public static func logHeader(_ entry: ScheduledTransmission) -> String {
        "\(dialLabel(entry)) · \(entry.logTime)"
    }

    /// The rough range Bess prints on the bare slip: "207–208 MHz" at
    /// TuneInTuning.noticeWidthMHz = 1. The real frequency is always inside it.
    public static func noticeRange(_ entry: ScheduledTransmission) -> String {
        if let written = entry.noticeRange {
            return "\(written) MHz"
        }
        let width = TuneInTuning.noticeWidthMHz
        let low = (entry.frequencyHz / 1e6 / width + 1e-9).rounded(.down) * width
        let decimals = width < 1 ? 1 : 0
        return "\(fixed(low, decimals: decimals))–\(fixed(low + width, decimals: decimals)) MHz"
    }

    /// A number written with exactly `decimals` digits after the point: 14.2, 7.00.
    /// Built by hand so it reads the same on every platform.
    public static func fixed(_ x: Double, decimals: Int) -> String {
        let scaled = Int64((x * pow(10, Double(decimals))).rounded())
        guard decimals > 0 else { return String(scaled) }
        var text = String(abs(scaled))
        while text.count <= decimals { text = "0" + text }
        let sign = scaled < 0 ? "-" : ""
        return sign + String(text.dropLast(decimals)) + "." + String(text.suffix(decimals))
    }
}
