import Foundation
import Observation
import AsunderCore

/// THE LIVE SWITCHBOARD: the board, changed only through the four messages
/// (set, patch, unpatch, load; see AsunderCore/Switchboard.swift). Because every
/// change is a message, the same messages could later come from Evan's patch
/// bay or go out to a server without changing this file.
@Observable
final class SwitchboardModel {
    let layout: SwitchboardLayout
    private(set) var board: SwitchboardState {
        didSet { if board != oldValue { onChange?(board) } }
    }
    /// Told whenever the board changes (Bench.swift wires it to the analyzer).
    @ObservationIgnored var onChange: ((SwitchboardState) -> Void)?

    init(layout: SwitchboardLayout = .standard) {
        self.layout = layout
        board = .empty(layout)
    }

    /// Apply a change. Gives back why it was refused, or nil if it worked.
    @discardableResult
    func apply(_ change: SwitchboardChange) -> String? {
        switch board.applying(change, layout: layout) {
        case .success(let next):
            board = next
            return nil
        case .failure(let refusal):
            return refusal.reason
        }
    }
}
