import Foundation
import Observation
import AsunderCore

/// THE LIVE ANALYZER: owns the trace and moves the sweep on every frame.
///
/// It follows the dial's needle and runs on its own frame ticker, which
/// starts when the bench is made and keeps going (the sweep never stops,
/// like the real instrument, except while the COMB page's own analyzer is up). The panel writes `settings`, `input` and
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

    /// Where the panel's keys are set. Kept here, not in the panel, so they're
    /// still set the same when the analyzer comes back out of the drawer.
    var keys = AnalyzerPanelState()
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
    private(set) var readoutMarkerDb: Double = -200

    @ObservationIgnored private let needle: () -> BandPosition
    /// Where the dial's needle is this frame (for drawing things that must
    /// keep up with it, like the MARK pin).
    var readoutNeedle: BandPosition { needle() }
    @ObservationIgnored private let clock = AsunderClock()
    @ObservationIgnored private let ticker = FrameTicker()
    @ObservationIgnored private var clearRequested = false
    @ObservationIgnored private var inputSeen: AnalyzerInput = .band
    @ObservationIgnored private var lineSeen: String?
    @ObservationIgnored private var sinceReadout: Double = 0

    /// False while its page isn't showing, so only one analyzer sweeps at a time.
    @ObservationIgnored var isRunning = true {
        didSet { if isRunning { ticker.start() } else { ticker.stop() } }
    }
    /// Whether it also sweeps the zoom window (COMB's has none).
    @ObservationIgnored private let hasZoom: Bool

    /// `needle` tells the analyzer where the dial points, each frame.
    init(settings: AnalyzerSettings, start: BandPosition, hasZoom: Bool = true,
         needle: @escaping () -> BandPosition) {
        self.hasZoom = hasZoom
        self.settings = settings
        self.needle = needle
        traces = Traces(start: start, span: settings.span)
        readoutCenter = start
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
                box.trace = AnalyzerTrace(points: box.trace.points, rows: box.trace.rows,
                                          center: here.value, span: settings.span)
                box.zoom.center = here.value
                box.zoom.clear()
            }
            nudge = box.trace.follow(dial: here, rbw: settings.rbw, now: now, clock: clock)
            box.trace.advance(by: dt, settings: settings, now: now, clock: clock)

            // The zoom window: the same band, the same moment, just a much narrower
            // stretch around the dial, swept on its own.
            if hasZoom {
                let zoomSettings = AnalyzerSettings(span: Self.zoomSpan, rbw: TuneInTuning.zoomRbw,
                                                    traceMode: settings.traceMode)
                zoomNudge = box.zoom.follow(dial: here, rbw: zoomSettings.rbw, now: now, clock: clock)
                box.zoom.advance(by: dt, settings: zoomSettings, now: now, clock: clock)
            }
        }
        frameCount += 1

        // The numbers on the screen only update a few times a second.
        sinceReadout += dt
        if sinceReadout >= 1 / AnalyzerTuning.markerReadoutRate {
            sinceReadout = 0
            readoutCenter = here
            readoutMarkerDb = box.trace.values[(box.trace.points - 1) / 2]
        }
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
