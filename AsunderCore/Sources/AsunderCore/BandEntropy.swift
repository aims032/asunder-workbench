import Foundation

// ENTROPY ACROSS THE WHOLE BAND (Evan, Dec 21).
//
// Every transmission is a moment of her story, and each one has its OWN
// ENTROPY. The gauge on the scope shows the one the dial is nearest.
//
// They are all her, so observing one disturbs the others:
//   - When the one you're observing climbs, every other transmission climbs
//     by a share of that rise.
//   - The share depends on how far apart the two are IN THE STORY
//     (`storyDay` in TransmissionSchedule.swift), not on the dial. A moment
//     right next to it in the story takes BenchTuning.entropySpillMost; the
//     share halves for every BenchTuning.entropySpillHalfStoryDays further.
//     So a listener can work out her timeline from what goes cloudy.
//   - Spilling over can never peak another transmission: it stops at
//     BenchTuning.entropySpillCeiling. Only observing a moment itself takes
//     it to the top.
//
// THE THREE WAYS IT COMES DOWN (Clarity.swift), with more than one transmission:
//   1. LOOK ELSEWHERE. While you aren't observing anything (CLARITY at zero),
//      every transmission falls, except one you are lingering beside on the
//      bench. On the DESK page they all fall.
//   2. TIME AWAY. The same relief comes off every transmission.
//   3. THE DAY TURNING clears every transmission.
//
// HOW IT'S KEPT. The transmission the dial is nearest has the full gauge
// (`gauge`: its CLARITY, ENTROPY and FOCUS). The rest only need their
// ENTROPY, so they are a plain list of numbers (`others`).

public struct BandEntropy: Equatable {
    /// The two bars as the scope shows them, for the transmission the dial is nearest.
    public var gauge: ClarityState
    /// Which transmission that is (its schedule id), or nil if none is on the band.
    public var nearestId: String?
    /// ENTROPY of every other transmission, by id, 0 to 1. One that isn't listed is at 0.
    public var others: [String: Double]

    public init(gauge: ClarityState = ClarityState(), nearestId: String? = nil,
                others: [String: Double] = [:]) {
        self.gauge = gauge
        self.nearestId = nearestId
        self.others = others
    }

    /// ENTROPY of one transmission, 0 to 1.
    public func entropy(of id: String) -> Double {
        id == nearestId ? gauge.entropy : others[id] ?? 0
    }

    /// The share of a rise that reaches a transmission `storyDaysApart` away
    /// in the story (either direction).
    public static func spillShare(storyDaysApart: Double) -> Double {
        let t = BenchTuning.self
        guard t.entropySpillHalfStoryDays > 0 else { return 0 }
        return t.entropySpillMost * pow(0.5, abs(storyDaysApart) / t.entropySpillHalfStoryDays)
    }

    /// The gauge turned to face a different transmission: the one it was
    /// showing is put away with the others, and the new one's ENTROPY is
    /// brought out. CLARITY doesn't carry over: it belonged to the old one.
    func facing(_ id: String?) -> BandEntropy {
        guard id != nearestId else { return self }
        var next = self
        if let old = nearestId { next.others[old] = gauge.entropy }
        next.gauge.entropy = id.flatMap { next.others[$0] } ?? 0
        if let id { next.others[id] = nil }
        next.gauge.clarity = 0
        next.gauge.held = false
        next.gauge.ready = false
        next.nearestId = id
        return next
    }

    /// Everything moved on by `dt` seconds, with the app open.
    ///  - `nearestId`: the transmission the dial is nearest right now.
    ///  - `schedule`: every transmission, for where each sits in the story.
    ///  - The rest are what ClarityState.stepped takes, for the nearest one.
    public func stepped(by dt: Double, rawUp: Double, locked: Bool, notchesFromSignal: Double,
                        day: Int?, nearestId: String?,
                        schedule: [ScheduledTransmission] = transmissionSchedule) -> BandEntropy {
        guard dt > 0 else { return self }
        var next = facing(nearestId)
        let before = next.gauge
        next.gauge = before.stepped(by: dt, rawUp: rawUp, locked: locked,
                                    notchesFromSignal: notchesFromSignal, day: day)

        // RULE 3: the day turned. The gauge has cleared its own; clear the rest.
        let dayTurned = ClarityState.dayTurned(from: before.day, to: day)
        if dayTurned { next.others = [:] }

        // Observing: what the nearest one climbed spills onto the others.
        let rise = next.gauge.entropy - (dayTurned ? 0 : before.entropy)
        if rise > 0, let nearestId {
            next.spill(rise, from: nearestId, schedule: schedule)
        }

        // RULE 1: not observing anything, so the ones you aren't beside fall.
        if next.gauge.clarity == 0 {
            let fall = ClarityState.share(dt, BenchTuning.entropyLookAwaySeconds)
            next.others = Self.lowered(next.others, by: fall)
        }
        return next
    }

    /// A climb of `rise` in one transmission's ENTROPY disturbs all the others.
    private mutating func spill(_ rise: Double, from id: String, schedule: [ScheduledTransmission]) {
        guard let here = schedule.first(where: { $0.id == id }) else { return }
        for other in schedule where other.id != id {
            let was = entropy(of: other.id)
            let share = Self.spillShare(storyDaysApart: other.storyDay - here.storyDay)
            // Never past the ceiling, and never pulled down to it either.
            setEntropy(max(was, min(BenchTuning.entropySpillCeiling, was + rise * share)), of: other.id)
        }
    }

    private mutating func setEntropy(_ level: Double, of id: String) {
        if id == nearestId {
            gauge.entropy = level
        } else {
            others[id] = level > 0 ? level : nil
        }
    }

    /// One transmission observed all at once, by the recorder and not the
    /// gauge (Recorder.swift): its ENTROPY jumps by `rise`, and the others
    /// are disturbed the same way as when it's watched on the bench.
    public func disturbed(_ id: String, by rise: Double,
                          schedule: [ScheduledTransmission] = transmissionSchedule) -> BandEntropy {
        guard rise > 0 else { return self }
        var next = self
        let was = entropy(of: id)
        next.setEntropy(ClarityState.unit(was + rise), of: id)
        next.spill(next.entropy(of: id) - was, from: id, schedule: schedule)
        return next
    }

    /// RULE 2: everything as it is on coming back after `seconds` with the app
    /// closed. Every transmission gets the same relief (ClarityState.returned
    /// explains how it's worked out), and coming straight back counts as a
    /// quick return if ANY of them had something to shed.
    public func returned(after seconds: Double, day: Int? = nil) -> BandEntropy {
        var next = self
        next.gauge = gauge.returned(after: seconds, day: day)

        let dayTurned = ClarityState.dayTurned(from: gauge.day, to: day)
        let before = dayTurned ? [:] : others
        let away = ClarityState.TimeAway(seconds, quickReturns: gauge.quickReturns)
        next.others = Self.lowered(before, by: away.relief)

        let nearestHad = !dayTurned && gauge.entropy > 0
        let anyHad = nearestHad || before.values.contains { $0 > 0 }
        next.gauge.quickReturns = away.strikes + (anyHad && away.wasQuick ? 1 : 0)
        return next
    }

    /// Every level in the list brought down by `amount`. Ones that reach 0 are dropped.
    private static func lowered(_ levels: [String: Double], by amount: Double) -> [String: Double] {
        levels.compactMapValues { level in
            let now = level - amount
            return now > 0 ? now : nil
        }
    }

    // MARK: Saving (for rule 2: the app has to remember across a close)

    /// What's kept between sessions: every transmission's ENTROPY, the quick
    /// returns, the day, and when it was saved.
    private struct Saved: Codable {
        var levels: [String: Double]
        var quickReturns: Double
        var day: Int?
        var savedAtSeconds: Double
    }

    /// Everything as text, for the app to save. `now` is the time, in Unix seconds.
    public func toText(now: Double) -> String {
        var levels = others
        if let nearestId { levels[nearestId] = gauge.entropy }
        let saved = Saved(levels: levels, quickReturns: gauge.quickReturns, day: gauge.day,
                          savedAtSeconds: now)
        let data = (try? JSONEncoder().encode(saved)) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }

    /// Everything on opening the app: what was saved, with the time away since
    /// then taken off (`returned`). Text that's missing or damaged starts fresh.
    /// The gauge isn't facing any transmission yet; the first `stepped` turns it.
    public static func fromText(_ text: String?, now: Double, day: Int?) -> BandEntropy {
        guard let text, let saved = try? JSONDecoder().decode(Saved.self, from: Data(text.utf8)),
              saved.quickReturns.isFinite else {
            var fresh = BandEntropy()
            fresh.gauge.day = day
            return fresh
        }
        var state = BandEntropy()
        state.others = saved.levels.filter { $0.value.isFinite && $0.value > 0 }
            .mapValues { ClarityState.unit($0) }
        state.gauge.quickReturns = max(0, saved.quickReturns)
        state.gauge.day = saved.day
        return state.returned(after: now - saved.savedAtSeconds, day: day)
    }
}
