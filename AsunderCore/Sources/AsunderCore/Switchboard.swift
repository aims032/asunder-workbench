import Foundation

// THE SWITCHBOARD: which cables are plugged in where, and where the knobs sit.
// Pure logic, no screen. The desk screen draws it.
//
// It speaks the same four change messages as the video synth's patch engine
// (Evan's handoff, Nov 23), so the two can be joined later:
//   set      turn a knob:                .set(control:, value:)
//   patch    plug a cable in:            .patch(from:, to:)
//   unpatch  pull the cable from a jack: .unpatch(to:)
//   load     replace the whole board:    .load(board)
// "from" is always an OUTPUT jack and "to" an INPUT jack, like a patch bay:
// an output can feed many inputs, but an input takes only one cable, so
// plugging a new cable into a busy input replaces the old one.
//
// What's NOT decided (don't build on it): what the switchboard is in the
// story (the mill's phones, a listener fidget toy, or both), how many jacks
// it has and what they're called, what patching does to the sound, and how
// it looks. The jacks below are a plain placeholder layout so the logic can
// be built and tested. Change `SwitchboardLayout.standard` freely.
// Decided so far (Evan, Nov 23): the outputs are the mill's phone lines, and
// patching one into the analyzer shows that line on the analyzer's LINE input.

/// The jacks and knobs a board has. Names are placeholders.
public struct SwitchboardLayout: Equatable {
    public var outputs: [String]
    public var inputs: [String]
    public var controls: [String]

    public init(outputs: [String], inputs: [String], controls: [String]) {
        self.outputs = outputs
        self.inputs = inputs
        self.controls = controls
    }

    /// The input jack that feeds the spectrum analyzer's LINE input.
    public static let analyzerJack = "analyzer"

    /// Placeholder layout.
    /// Outputs are the mill's phone lines (Evan, Nov 23: a fixed network wired
    /// through the mill, so each line is a place). How many there are and where
    /// each one sits is Evan's to say; until then they're numbered.
    /// Inputs are the instruments a line can be patched into. The analyzer and
    /// the scope listen; the ear is there for what comes next.
    public static let standard = SwitchboardLayout(
        outputs: ["line-1", "line-2", "line-3", "line-4", "line-5", "line-6"],
        inputs: [analyzerJack, Scope.jack, "ear"],
        controls: ["knob-1", "knob-2"])
}

/// Where every cable and knob is right now.
public struct SwitchboardState: Equatable {
    /// input jack -> the output jack its cable comes from.
    public var cables: [String: String]
    /// knob -> where it's turned, 0 (all the way left) to 1 (all the way right).
    public var controls: [String: Double]

    public init(cables: [String: String], controls: [String: Double]) {
        self.cables = cables
        self.controls = controls
    }

    /// A board with no cables and every knob at the middle.
    public static func empty(_ layout: SwitchboardLayout) -> SwitchboardState {
        var controls: [String: Double] = [:]
        for name in layout.controls {
            controls[name] = 0.5
        }
        return SwitchboardState(cables: [:], controls: controls)
    }

    /// How many cables are plugged in.
    public var cableCount: Int { cables.count }

    /// Is every cable and knob in this board one the layout actually has?
    public func fits(_ layout: SwitchboardLayout) -> Bool {
        for (to, from) in cables where !layout.inputs.contains(to) || !layout.outputs.contains(from) {
            return false
        }
        for name in controls.keys where !layout.controls.contains(name) {
            return false
        }
        return true
    }

    /// Apply one change. Returns the new board, or refuses with a reason if the
    /// change names a jack or knob the layout doesn't have, or plugs into the
    /// wrong kind of jack. The old board is never modified.
    public func applying(_ change: SwitchboardChange, layout: SwitchboardLayout) -> Result<SwitchboardState, SwitchboardRefusal> {
        switch change {
        case let .set(control, value):
            guard layout.controls.contains(control) else { return .failure(.init("no knob called \(control)")) }
            var next = self
            next.controls[control] = clampKnob(value)
            return .success(next)

        case let .patch(from, to):
            guard layout.outputs.contains(from) else { return .failure(.init("\(from) is not an output jack")) }
            guard layout.inputs.contains(to) else { return .failure(.init("\(to) is not an input jack")) }
            var next = self
            next.cables[to] = from
            return .success(next)

        case let .unpatch(to):
            guard layout.inputs.contains(to) else { return .failure(.init("\(to) is not an input jack")) }
            var next = self
            next.cables[to] = nil
            return .success(next)

        case let .load(board):
            guard board.fits(layout) else {
                return .failure(.init("that board has jacks or knobs this layout does not"))
            }
            var controls = SwitchboardState.empty(layout).controls
            for (name, value) in board.controls {
                controls[name] = clampKnob(value)
            }
            return .success(SwitchboardState(cables: board.cables, controls: controls))
        }
    }
}

/// One change to the board (see the top of this file).
public enum SwitchboardChange: Equatable {
    case set(control: String, value: Double)
    case patch(from: String, to: String)
    case unpatch(to: String)
    case load(SwitchboardState)
}

/// Why a change was refused, in a plain sentence.
public struct SwitchboardRefusal: Error, Equatable {
    public let reason: String
    init(_ reason: String) { self.reason = reason }
}

/// Keep a knob position between 0 and 1 (and turn "not a number" into 0).
public func clampKnob(_ value: Double) -> Double {
    guard value >= 0 else { return 0 }
    return value > 1 ? 1 : value
}
