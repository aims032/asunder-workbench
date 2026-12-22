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
// PLACEHOLDERS, Evan's to decide: how many markers you can keep
// (BenchTuning.markLimit), and what happens when you drop one more than that
// (for now the oldest is taken off to make room).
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

    public init(position: Double, transmissionId: String? = nil) {
        self.position = position
        self.transmissionId = transmissionId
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
    /// BenchTuning.markReachNotches. Gives back its place in `marks`.
    public func index(under dial: BandPosition) -> Int? {
        var best: Int?
        var bestNotches = BenchTuning.markReachNotches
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
    public func mark(under dial: BandPosition) -> BandMark? {
        index(under: dial).map { marks[$0] }
    }

    /// The MARK key was pressed with the dial at `dial`. If the dial is on a
    /// marker, that one comes off. Otherwise a new one goes down, at `position`
    /// (normally the dial; a locked transmission's own frequency when there is
    /// one, so the marker lands dead on it). `added` says which happened.
    public func pressing(dial: BandPosition, position: BandPosition,
                         transmissionId: String?) -> (marks: BandMarks, added: Bool) {
        var next = self
        if let here = index(under: dial) {
            next.marks.remove(at: here)
            return (next, false)
        }
        next.marks.append(BandMark(position: position.value, transmissionId: transmissionId))
        // Full? The oldest ones make room. (Placeholder rule.)
        let limit = max(1, BenchTuning.markLimit)
        if next.marks.count > limit {
            next.marks.removeFirst(next.marks.count - limit)
        }
        return (next, true)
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
