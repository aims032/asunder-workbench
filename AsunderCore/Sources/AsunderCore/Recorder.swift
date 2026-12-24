import Foundation

// THE REC KEY (Evan, Dec 21 and 22): leave a recorder running on a frequency,
// go away, and get a ping when something came through.
//
// HOW IT WORKS
//   1. ARM. Press TRIG/REC and the recorder is set to the dial's frequency.
//      Press again to switch it off. It stays on that frequency when you tune
//      away, and while the app is closed.
//   2. A PASS. Now and then a transmission comes through cleanly from start to
//      end: a PASS. When the passes are comes from the shared clock, so they
//      are the same on every phone, and no server is needed. The phone can
//      work out the next one ahead of time and set its own notification.
//   3. CAUGHT. When a pass on the armed frequency ends, there's a recording
//      and the recorder switches itself off: one press, one recording.
//      Armed on an empty frequency, nothing ever comes.
//
// THIN SIGNALS are for COMB to find, so REC mustn't be a way round the search.
// The recorder remembers which ones the dial couldn't land on where it was
// armed, and never catches those. The key looks the same either way.
//
// A RECORDING HOLDS NO SOUND, only which transmission it was and when. The
// band is the same every time it's worked out, so playing it back makes that
// moment again (TapeSound.swift). That also means "catching" one while the app
// was closed is just arithmetic done on the way back in (`caughtUp`).
//
// RECORDING COUNTS AS OBSERVING: each one raises ENTROPY, whether or not
// anyone listens back (RecTuning.entropyPerRecording, BandEntropy.disturbed).
//
// No sound, screen or files in here. The numbers are in RecTuning.

/// One clean run of a transmission, start to end.
public struct RecPass: Equatable {
    public var transmissionId: String
    /// In Unix seconds.
    public var startsAt: Double
    public var endsAt: Double
}

/// One recording on the desk.
public struct Recording: Codable, Equatable, Identifiable {
    /// Which transmission it's of (its schedule id).
    public var transmissionId: String
    /// Where the recorder was tuned, 0 to 1 on the band.
    public var position: Double
    /// When the pass began, in Unix seconds.
    public var startedAtSeconds: Double
    /// Whether it has been played yet.
    public var played = false
    /// Whether its hidden detail has been found (HiddenDetail.swift).
    public var detailFound = false

    public var id: String { "\(transmissionId)-\(Int(startedAtSeconds))" }

    /// The transmission on it, or nil if it's no longer in the schedule.
    public func entry(in schedule: [ScheduledTransmission] = transmissionSchedule) -> ScheduledTransmission? {
        schedule.first { $0.id == transmissionId }
    }
}

public enum RecPasses {
    /// The first pass of one transmission that starts at or after `from` (Unix seconds).
    public static func next(of entry: ScheduledTransmission, from: Double, clock: AsunderClock) -> RecPass {
        // Before its day it isn't on the band, so there's nothing to come through.
        let onBand = TuneInTuning.everythingOnTheBand ? from : max(from, clock.startOfDay(entry.onBandFromDay))
        // Passes are evenly spaced, counted from the epoch. Each transmission is
        // shifted by its own amount so they don't all come through together.
        let every = RecTuning.secondsBetweenPasses
        let first = clock.epoch.timeIntervalSince1970 + hashUnit(Double(entry.number), 41) * every
        let start = first + ((onBand - first) / every).rounded(.up) * every
        return RecPass(transmissionId: entry.id, startsAt: start,
                       endsAt: start + entry.recording.durationSeconds)
    }
}

/// The recorder: what it's armed on, and everything it has caught.
public struct Recorder: Codable, Equatable {
    /// Where it's armed and since when, or nil when it's off.
    public struct Armed: Codable, Equatable {
        /// 0 to 1 on the band.
        public var position: Double
        /// In Unix seconds.
        public var sinceSeconds: Double
        /// The transmissions the dial couldn't land on when it was armed (their
        /// ids): thin ones, on the bench. They go by without being recorded.
        public var outOfReach: [String] = []
    }

    public private(set) var armed: Armed?
    /// Every recording, oldest first.
    public private(set) var recordings: [Recording]

    public init(armed: Armed? = nil, recordings: [Recording] = []) {
        self.armed = armed
        self.recordings = recordings
    }

    /// The REC key was pressed with the dial at `dial`: arm there, or switch off if it's armed.
    /// `outOfReach` is what the dial can't land on from the page it's on.
    public func pressing(dial: BandPosition, now: Double, outOfReach: [String] = []) -> Recorder {
        var next = self
        next.armed = armed == nil
            ? Armed(position: dial.value, sinceSeconds: now, outOfReach: outOfReach) : nil
        return next
    }

    /// The pass it's waiting for (or in the middle of recording). nil when it's
    /// off, or when there's nothing on its frequency, so nothing will ever come.
    public func awaited(clock: AsunderClock,
                        schedule: [ScheduledTransmission] = transmissionSchedule) -> RecPass? {
        guard let armed else { return nil }
        let dial = BandPosition(armed.position)
        // Measured in each one's own size, so a thin one has to be hit much more exactly.
        let distance = { (entry: ScheduledTransmission) in abs(TuningIn.ownDetentsAway(entry, dial: dial)) }
        let nearest = schedule.filter { !armed.outOfReach.contains($0.id) }
            .min { distance($0) < distance($1) }
        guard let nearest, distance(nearest) <= RecTuning.reachNotches else {
            return nil
        }
        return RecPasses.next(of: nearest, from: armed.sinceSeconds, clock: clock)
    }

    /// Is a pass coming through and being recorded at this moment?
    public func isRecording(now: Double, clock: AsunderClock,
                            schedule: [ScheduledTransmission] = transmissionSchedule) -> Bool {
        guard let pass = awaited(clock: clock, schedule: schedule) else { return false }
        return now >= pass.startsAt && now < pass.endsAt
    }

    /// The recorder brought up to `now`. If the pass it was waiting for has
    /// ended, the recording joins the list and the recorder switches off.
    /// `caught` is that pass. Works however long ago it was, so it covers the
    /// app having been closed.
    public func caughtUp(now: Double, clock: AsunderClock,
                         schedule: [ScheduledTransmission] = transmissionSchedule)
        -> (recorder: Recorder, caught: RecPass?) {
        guard let armed, let pass = awaited(clock: clock, schedule: schedule), now >= pass.endsAt else {
            return (self, nil)
        }
        var next = self
        next.armed = nil
        next.recordings.append(Recording(transmissionId: pass.transmissionId, position: armed.position,
                                         startedAtSeconds: pass.startsAt))
        return (next, pass)
    }

    /// How many recordings haven't been played yet.
    public var unplayedCount: Int { recordings.filter { !$0.played }.count }

    public func markingPlayed(_ id: String) -> Recorder {
        changing(id) { $0.played = true }
    }

    public func markingDetailFound(_ id: String) -> Recorder {
        changing(id) { $0.detailFound = true }
    }

    private func changing(_ id: String, _ change: (inout Recording) -> Void) -> Recorder {
        guard let i = recordings.firstIndex(where: { $0.id == id }) else { return self }
        var next = self
        change(&next.recordings[i])
        return next
    }

    /// How much ENTROPY a caught pass adds by `now`, 0 to 1. The full amount if
    /// it has only just ended. If it was caught while the app was closed, the
    /// time since then has already eased it, at the same rate time away eases
    /// everything else, and a day turning since has cleared it.
    public static func entropyRise(for pass: RecPass, now: Double, clock: AsunderClock) -> Double {
        let caughtOn = clock.dayIndex(at: Date(timeIntervalSince1970: pass.endsAt))
        let today = clock.dayIndex(at: Date(timeIntervalSince1970: now))
        guard caughtOn == today else { return 0 }
        let eased = ClarityState.share(max(0, now - pass.endsAt), BenchTuning.entropyClearSeconds)
        return max(0, RecTuning.entropyPerRecording - eased)
    }

    // MARK: Saving

    /// The recorder as text, for the app to save.
    public func toText() -> String {
        let data = (try? JSONEncoder().encode(self)) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }

    /// The recorder back from saved text. Missing or damaged text gives an empty one.
    public static func fromText(_ text: String?) -> Recorder {
        guard let text, let saved = try? JSONDecoder().decode(Recorder.self, from: Data(text.utf8)) else {
            return Recorder()
        }
        return saved
    }
}
