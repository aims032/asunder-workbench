import Foundation
import Observation
import AsunderCore

/// THE LIVE ANALYZER: owns the trace and moves the sweep on every frame.
///
/// It follows the dial's needle and runs on its own frame ticker, which
/// starts when the bench is made and keeps going (the sweep never stops,
/// like the real instrument). The joystick slides its window to either side
/// of the dial to search (`stickAcross`); that never moves the dial itself. The panel writes `settings`, `input` and
/// `clear()`; the screen reads `trace`, `zoom` and the two nudges, and
/// redraws whenever they change (that's what @Observable does).
@Observable
final class AnalyzerModel {
    /// How much band the zoom window shows, as a fraction of the whole band.
    static let zoomSpan = TuneInTuning.zoomNotches * Tuning.detentSpacing

    /// Goes up by 1 every frame the traces change, so the screen knows to redraw.
    /// (The traces themselves sit outside the watching, in `traces`: they're
    /// big, and changing them in place every frame keeps that cheap.)
    private(set) var frameCount = 0
    /// The main trace (with its spectrogram history) and the zoom window's.
    @ObservationIgnored let traces: Traces
    /// The fraction of a point the trace is off center by (see AnalyzerTrace.follow).
    /// The drawing slides the trace by this much so it glides under the marker.
    private(set) var nudge: Double = 0
    /// The same, for the zoom window's trace.
    private(set) var zoomNudge: Double = 0

    /// Where the joystick is, left to right: -1 (hard left) to 1 (hard right),
    /// 0 in the middle. The joystick writes it; the analyzer reads it every
    /// frame and slides its window by it (AsunderCore/Joystick.swift).
    @ObservationIgnored var stickAcross: Double = 0
    /// How far the middle of the window sits from the dial, as a fraction of
    /// the whole band. 0 = centered on the dial. Only the joystick moves it;
    /// turning the wheel by hand brings it back to 0.
    private(set) var windowOffset: Double = 0
    /// The band position in the middle of the screen, this frame.
    var windowCenter: BandPosition { needle().moved(by: windowOffset) }

    /// What the sweep should use. Written from the panel.
    var settings: AnalyzerSettings
    /// BAND or LINE. Written from the panel's INPUT key.
    var input: AnalyzerInput = .band
    /// The phone line patched into the analyzer on the switchboard, or nil if
    /// nothing is. Written whenever the switchboard changes (see Bench.swift).
    var patchedLine: String?
    /// The clock time (Unix seconds) the line's transmission was at its start.
    /// 0 until a tape is started (the desk's TransmissionPlayer sets it).
    var lineStartedAt: Double = 0

    /// The numbers written on the screen. They only update a few times a
    /// second (AnalyzerTuning.markerReadoutRate), so they're readable.
    private(set) var readoutCenter: BandPosition
    /// Where the dial is (the marker's frequency), for the "Mkr1" words.
    private(set) var readoutDial: BandPosition
    private(set) var readoutMarkerDb: Double = -200

    @ObservationIgnored private let needle: () -> BandPosition
    @ObservationIgnored private let clock = AsunderClock()
    @ObservationIgnored private let ticker = FrameTicker()
    @ObservationIgnored private var clearRequested = false
    @ObservationIgnored private var inputSeen: AnalyzerInput = .band
    @ObservationIgnored private var lineSeen: String?
    @ObservationIgnored private var sinceReadout: Double = 0
    /// Where the needle was last frame, to notice the wheel being turned.
    @ObservationIgnored private var needleSeen: BandPosition

    /// `needle` tells the analyzer where the dial points, each frame.
    init(settings: AnalyzerSettings, start: BandPosition, needle: @escaping () -> BandPosition) {
        self.settings = settings
        self.needle = needle
        traces = Traces(start: start, span: settings.span)
        readoutCenter = start
        readoutDial = start
        needleSeen = start
        ticker.onFrame = { [weak self] dt in self?.frame(dt) }
        ticker.start()
    }

    /// Wipe the trace and start again (e.g. a new trace mode).
    func clear() { clearRequested = true }

    /// Move the analyzer on by `dt` seconds, following the dial's needle.
    private func frame(_ dt: Double) {
        let here = needle()
        let now = Date().timeIntervalSince1970
        let box = traces

        // Switched between BAND and LINE, or a different line was patched in:
        // wipe the screen so the old picture doesn't linger under the new one.
        if inputSeen != input || (input == .line && lineSeen != patchedLine) {
            inputSeen = input
            lineSeen = patchedLine
            box.trace.center = here.value
            box.trace.clear()
        }

        if input == .line {
            // LINE: sweep the patched phone line instead of the band. The dial has
            // no say here, so the trace doesn't slide (nudge stays 0).
            if clearRequested {
                clearRequested = false
                box.trace.clear()
            }
            nudge = 0
            // The line's own time: counted from when its tape started, so a jump on
            // the printer's paper moves what the analyzer shows too.
            box.trace.advanceLine(by: dt, traceMode: settings.traceMode, now: now - lineStartedAt,
                              transmission: .standIn, line: patchedLine)
        } else {
            // A new span, or a Clear: start the trace again where the dial is.
            if box.trace.span != settings.span || clearRequested {
                clearRequested = false
                windowOffset = 0
                box.trace = AnalyzerTrace(points: box.trace.points, rows: box.trace.rows,
                                          center: here.value, span: settings.span)
                box.zoom.center = here.value
                box.zoom.clear()
            }

            // THE JOYSTICK: searching. A sideways push slides the window along the
            // band, away from the dial. Let go and it stays where you left it.
            // Turn the wheel by hand and it glides back to the dial, because
            // tuning is the wheel's job and the screen should show where you are.
            // (That coming-back is a placeholder: BenchTuning.windowReturnSeconds.)
            if Stick.push(stickAcross) != 0 {
                windowOffset = Stick.searched(offset: windowOffset, rawAcross: stickAcross,
                                              span: settings.span, dt: dt)
            } else if here != needleSeen && windowOffset != 0 {
                windowOffset = Stick.returned(offset: windowOffset, span: settings.span, dt: dt)
            }
            needleSeen = here
            let center = here.moved(by: windowOffset)

            nudge = box.trace.follow(dial: center, rbw: settings.rbw, now: now, clock: clock)
            box.trace.advance(by: dt, settings: settings, now: now, clock: clock)

            // The zoom window: the same band, the same moment, just a much narrower
            // stretch around the dial, swept on its own. It always stays on the
            // dial (the joystick doesn't slide it): it's the tuning-in aid.
            let zoomSettings = AnalyzerSettings(span: Self.zoomSpan, rbw: TuneInTuning.zoomRbw,
                                                traceMode: settings.traceMode)
            zoomNudge = box.zoom.follow(dial: here, rbw: zoomSettings.rbw, now: now, clock: clock)
            box.zoom.advance(by: dt, settings: zoomSettings, now: now, clock: clock)
        }
        frameCount += 1

        // The numbers on the screen only update a few times a second.
        sinceReadout += dt
        if sinceReadout >= 1 / AnalyzerTuning.markerReadoutRate {
            sinceReadout = 0
            readoutCenter = input == .line ? here : here.moved(by: windowOffset)
            readoutDial = here
            // The marker sits on the dial, which the joystick may have slid
            // away from the middle, or off the screen (then there's no reading).
            let markerPoint = markerPoint(in: box.trace)
            readoutMarkerDb = markerPoint.map { box.trace.values[$0] } ?? -200
        }
    }

    /// Which point of the trace the dial's marker is on, or nil when the
    /// joystick has slid the window so far that the dial is off the screen.
    func markerPoint(in trace: AnalyzerTrace) -> Int? {
        let middle = Double(trace.points - 1) / 2
        let offset = input == .line ? 0 : windowOffset
        let point = (middle - offset / trace.span * Double(trace.points - 1)).rounded()
        guard point >= 0 && point <= Double(trace.points - 1) else { return nil }
        return Int(point)
    }

    /// The two traces, in a box of their own that's changed in place.
    final class Traces {
        var trace: AnalyzerTrace
        /// The zoom window's own little trace: always the few notches around the
        /// dial (TuneInTuning.zoomNotches), whatever SPAN is set to.
        var zoom: AnalyzerTrace

        init(start: BandPosition, span: Double) {
            trace = AnalyzerTrace(points: AnalyzerTuning.points, rows: AnalyzerTuning.spectrogramRows,
                                  center: start.value, span: span)
            // One row of history is the least a trace can have; the zoom window
            // has no spectrogram, so it needs no more.
            zoom = AnalyzerTrace(points: TuneInTuning.zoomPoints, rows: 1,
                                 center: start.value, span: AnalyzerModel.zoomSpan)
        }
    }
}
