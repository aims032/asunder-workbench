import Observation
import AsunderCore

/// THE COMB PAGE'S STATE: its SPAN, and an analyzer of its own.
///
/// It's kept here (made once in Bench.swift) so the page comes back the way you
/// left it. The rules are in AsunderCore/Comb.swift and the feel numbers are
/// CombTuning.
@Observable
final class CombModel {
    private(set) var comb = Comb()
    /// A second analyzer, always on the band, sweeping only while the page shows.
    let analyzer: AnalyzerModel
    /// Whether the bench is turned into COMB. It stays how it was while you're on the
    /// desk, so coming back doesn't replay the change.
    var isLaidOut = false
    @ObservationIgnored private let dial: DialModel

    init(dial: DialModel, start: BandPosition) {
        self.dial = dial
        analyzer = AnalyzerModel(settings: Comb().sweepSettings, start: start, hasZoom: false,
                                 needle: { dial.needle })
        analyzer.isRunning = false
    }

    /// Whether COMB is the page on screen. While it is, the dial is geared for it.
    @ObservationIgnored var isShowing = false {
        didSet {
            dial.comb = isShowing ? comb : nil
            analyzer.isRunning = isShowing
        }
    }

    /// The SPAN key: one step closer in, then back round to the widest.
    func tapSpan() {
        comb = comb.tappingSpan()
        analyzer.settings = comb.sweepSettings
        if isShowing { dial.comb = comb }
    }
}
