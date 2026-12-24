import Foundation

// THE MARK KEY'S MARKERS (Evan, Dec 21): MARK puts a marker down on the band
// wherever the dial is, and the markers are kept, so you can come back to a
// frequency you found. Like pencil marks on a radio's glass.
//
//   - Press MARK anywhere: a marker goes down at the dial's frequency.
//   - Press MARK while sitting on a marker: that marker is taken off.
//   - Markers are saved, so they're still there the next time the app opens.
//   - A marker dropped while locked on a transmission also remembers which
//     transmission it was (that's what opens the scope's closer view).
//
// There's no limit: keep as many as you wish (Evan, Dec 21). Each one also
// remembers when it was dropped, so the markers can be read back as a log.
//
// No drawing and no files here: just the list and its rules. The app saves
// the text from `toText()` and draws the markers (MarkModel, BandScaleView).

/// One marker on the band.
public struct BandMark: Codable, Equatable {
    /// Where on the band it sits, 0 to 1.
    public var position: Double
    /// The schedule id of the transmission it was dropped on, or nil if it was
    /// dropped on a bare frequency.
    public var transmissionId: String?
    /// When it was dropped, in Unix seconds. (nil for one saved before this was kept.)
    public var droppedAtSeconds: Double?

    public init(position: Double, transmissionId: String? = nil, droppedAtSeconds: Double? = nil) {
        self.position = position
        self.transmissionId = transmissionId
        self.droppedAtSeconds = droppedAtSeconds
    }

    /// The same place, as a band position.
    public var bandPosition: BandPosition { BandPosition(position) }
}

/// All the markers, oldest first.
public struct BandMarks: Codable, Equatable {
    public private(set) var marks: [BandMark]

    public init(marks: [BandMark] = []) {
        self.marks = marks
    }

    /// The marker the dial is sitting on, if any: the nearest one within
    /// `reach` notches (the COMB page passes a smaller one, so markers can sit
    /// closer together there). Gives back its place in `marks`.
    public func index(under dial: BandPosition, reach: Double = BenchTuning.markReachNotches) -> Int? {
        var best: Int?
        var bestNotches = reach
        for (i, mark) in marks.enumerated() {
            let notches = abs(dial.distance(to: mark.bandPosition)) / Tuning.detentSpacing
            if notches <= bestNotches {
                best = i
                bestNotches = notches
            }
        }
        return best
    }

    /// The marker the dial is sitting on, if any.
    public func mark(under dial: BandPosition, reach: Double = BenchTuning.markReachNotches) -> BandMark? {
        index(under: dial, reach: reach).map { marks[$0] }
    }

    /// The MARK key was pressed with the dial at `dial`. If the dial is on a
    /// marker, that one comes off. Otherwise a new one goes down, at `position`
    /// (normally the dial; a locked transmission's own frequency when there is
    /// one, so the marker lands dead on it). `now` is the time, in Unix seconds.
    /// `added` says which happened.
    public func pressing(dial: BandPosition, position: BandPosition,
                         transmissionId: String?, now: Double,
                         reach: Double = BenchTuning.markReachNotches) -> (marks: BandMarks, added: Bool) {
        var next = self
        if let here = index(under: dial, reach: reach) {
            next.marks.remove(at: here)
            return (next, false)
        }
        next.marks.append(BandMark(position: position.value, transmissionId: transmissionId,
                                   droppedAtSeconds: now))
        return (next, true)
    }

    /// How far the dial is from the nearest marker, in notches. Positive means
    /// the marker is above the dial, negative below. With no markers it gives
    /// back a distance far bigger than any on the band.
    /// (The dial uses this for the cue it gives when it passes over a marker.)
    public func notchesToNearest(from dial: BandPosition) -> Double {
        var nearest = 1e6
        for mark in marks {
            let notches = dial.distance(to: mark.bandPosition) / Tuning.detentSpacing
            if abs(notches) < abs(nearest) { nearest = notches }
        }
        return nearest
    }

    // MARK: Saving

    /// The markers as text, for the app to save.
    public func toText() -> String {
        let data = (try? JSONEncoder().encode(marks)) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }

    /// The markers back from saved text. Text that's missing or damaged just
    /// gives no markers.
    public static func fromText(_ text: String?) -> BandMarks {
        guard let text, let saved = try? JSONDecoder().decode([BandMark].self, from: Data(text.utf8)) else {
            return BandMarks()
        }
        // Leave out anything that isn't a real place on the band.
        return BandMarks(marks: saved.filter { $0.position.isFinite })
    }
}
