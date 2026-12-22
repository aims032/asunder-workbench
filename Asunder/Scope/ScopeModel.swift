import Foundation
import Observation
import AsunderCore

/// THE LIVE SCOPE: the things its screen needs every frame, moved on by its
/// own frame ticker. Time counts up, the picture rolls (when it's off the
/// signal), and Asunder's override fades in and out on the shared clock.
///
/// The knobs live in ScopePanel (a view); the line and the tape come from
/// the switchboard and the tape deck, read straight off them.
@Observable
final class ScopeModel {
    /// Seconds, counting up. Kept small (it wraps at 1000) so the graphics
    /// chip's numbers stay precise. Every drawing reads it, so they all
    /// redraw once a frame.
    private(set) var time: Double = 0
    /// How far the TV picture has rolled up the screen, 0 to 1.
    private(set) var roll: Double = 0
    /// How fully Asunder has the screen right now, 0 to 1: a scheduled
    /// override, or the press-and-hold preview.
    private(set) var overrideAmount: Double = 0

    /// TEST ONLY: press and hold the screen to preview Asunder's override for a
    /// few seconds, using the placeholder picture. Real overrides come from
    /// Scope.overrides on the shared clock (AsunderCore/Scope.swift).
    static let previewSeconds: Double = 4
    static let previewPicture = "placeholder"

    let switchboard: SwitchboardModel
    let player: TransmissionPlayer
    private let mark: MarkModel
    private let gauge: ClarityModel
    @ObservationIgnored private let needle: () -> BandPosition
    @ObservationIgnored private let ticker = FrameTicker()
    @ObservationIgnored private var previewStartsAt: Double = -1e9

    init(switchboard: SwitchboardModel, player: TransmissionPlayer, mark: MarkModel, gauge: ClarityModel,
         needle: @escaping () -> BandPosition) {
        self.switchboard = switchboard
        self.player = player
        self.mark = mark
        self.gauge = gauge
        self.needle = needle
        ticker.onFrame = { [weak self] dt in self?.frame(dt) }
        ticker.start()
    }

    /// The phone line patched into the SCOPE jack (nil = nothing).
    var line: String? { switchboard.board.cables[Scope.jack] }
    /// Is that line one that carries a picture?
    var patched: Bool { line.map { ScopePictures.line[$0] != nil } ?? false }
    /// How clear the signal is where the dial is (0 = off it, 1 = dead on).
    var clarity: Double { Scope.clarity(dial: needle()) }
    /// The tube's look (snow, smear, roll...) for the clarity right now.
    var look: ScopeLook { Scope.look(clarity: clarity, patched: patched) }
    /// XY mode's look (vector art).
    var xyLook: ScopeXYLook { Scope.xyLook(clarity: clarity, patched: patched) }
    /// Whether the tape is running, and the clock time it was at 0.
    var playing: Bool { player.tape != nil }
    var tapeStartedAt: Double { player.tape?.startedAtSeconds ?? 0 }

    // THE CLOSER VIEW, opened by the analyzer's MARK key (AsunderCore/CloserView.swift).

    /// The transmission the closer view is showing, or nil when it isn't open.
    var closerView: ScheduledTransmission? {
        guard let id = mark.markedTransmissionId, let entry = transmissionSchedule.first(where: { $0.id == id }),
              CloserView.isOpen(pinned: entry, dial: needle(), linePlaying: playing && line != nil)
        else { return nil }
        return entry
    }

    /// How clear its beams are right now.
    func closerViewClarity(_ entry: ScheduledTransmission) -> Double {
        CloserView.clarity(entry, dial: needle(), gauge: gauge.state.clarity)
    }

    /// The moment of the transmission it's showing: the tape's while TRIG plays
    /// this one, otherwise wherever its endless loop is on the shared clock.
    func closerViewSeconds(_ entry: ScheduledTransmission) -> Double {
        let now = Date().timeIntervalSince1970
        return player.slip?.id == entry.id ? now - tapeStartedAt : entry.recording.loopSeconds(at: now)
    }

    func startPreview() {
        previewStartsAt = Date().timeIntervalSince1970
    }

    private func frame(_ dt: Double) {
        let dt = min(0.1, dt)
        time = (time + dt).truncatingRemainder(dividingBy: 1000)
        roll = Scope.roll(roll, look: look, dt: dt)
        let now = Date().timeIntervalSince1970
        let scheduled = Scope.override(at: now)
        let preview = Scope.override(at: now, overrides: [
            ScopeOverride(startsAt: previewStartsAt, seconds: Self.previewSeconds, picture: Self.previewPicture),
        ])
        overrideAmount = max(scheduled.amount, preview.amount)
    }
}
