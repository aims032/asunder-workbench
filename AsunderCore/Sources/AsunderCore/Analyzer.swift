import Foundation

// THE SPECTRUM ANALYZER: what it measures and how its trace is swept.
// Pure logic, no drawing. The app's analyzer screen draws it, once per frame.
//
// WHERE THE PICTURE COMES FROM (Confirmed Nov 20: "swept from the band").
//
// The analyzer does NOT listen to the speaker. The phone's sound only holds
// 0 to 24 kHz, and the band runs from 3 kHz to 1,000 THz, so a picture of the
// sound could only ever show a sliver right around the dial. Instead, for each
// point across the screen, the analyzer asks the band "how much energy is
// here, right now?", using the same clock and the same laws as the sound
// (the day's temperature, the Carrier and its dropout). Every phone at the
// same settings draws the same picture.
//
// It works like a real swept analyzer (the Keysight N9032B in its swept mode):
//
//   - The trace is drawn left to right, one point at a time. Each point is
//     measured at the moment the sweep reaches it.
//   - RBW (resolution bandwidth) is how wide a slice of the band each
//     measurement hears. Narrow RBW: sharp lines and a lower noise floor, so a
//     faint line stands out, but the sweep has to go slower. Wide RBW: a fast
//     sweep, but lines blur and the floor rises. You can't have both. That's
//     real signal processing (the Gabor/Fourier limit), not quantum.
//   - The noise floor's ragged "grass" is measurement noise: random, but
//     seeded from the band position and the clock, so it's the same on every
//     phone. Averaging calms it; max hold keeps the peaks.
//
// UNITS. Positions, span and RBW are fractions of the whole band (the same
// 0-to-1 loop as the dial; 1 detent is 1/2300). Levels are in dB, labelled
// dBm the way the Keysight labels them. The dB numbers are made up (there are
// no real watts in this band), but they behave the way real ones do: +10 dB
// is ten times the power, and powers add, not dB.
//
// TIME. Moments here are plain seconds since 1970 (`now`), like
// `Date().timeIntervalSince1970`, because the sweep does arithmetic on them.

public enum Analyzer {

    // MARK: Measurement noise

    /// How many cells the band is cut into for the noise: each cell gets its own
    /// grass. Fine enough that even the narrowest span never shows two points
    /// sharing a cell. 2^24.
    static let noiseCells: Double = 16_777_216

    /// The noise's size at one band position and one moment, as a multiple of the
    /// average noise power. Most samples are a bit under 1, a few spike well
    /// above it: an "exponential" spread, which is what real noise looks like
    /// through an analyzer's detector. Averages out to 1.
    ///
    /// The noise is fixed for each cell of the band for 1/AnalyzerTuning.grassRate
    /// of a second, then it rolls on.
    public static func noiseFactor(position: BandPosition, now: Double) -> Double {
        let cell = (position.value * noiseCells).rounded(.down)
        let tick = (now * AnalyzerTuning.grassRate).rounded(.down)
        // +1 then divide by 2^32 + 1: a number strictly between 0 and 1, never 0
        // (log of 0 would be minus infinity).
        let u = (Double(analyzerHash(cell, tick)) + 1) / 4_294_967_297
        return -log(u)
    }

    // MARK: What's on the band

    /// The noise floor at a given RBW and noise temperature (0 = Still, 1 = moving),
    /// in dB. A wider RBW hears a wider slice of noise, so the floor rises 10 dB for
    /// every tenfold widening (that's real). Temperature lifts the whole floor: the
    /// day turn shows up as the floor stepping up or down.
    public static func floorDb(rbw: Double, temperature: Double) -> Double {
        let t = AnalyzerTuning.self
        let atReference = t.coldFloorDb + (t.hotFloorDb - t.coldFloorDb) * temperature
        return atReference + 10 * log10(rbw / t.referenceRbw)
    }

    /// How much of a single tone's power one measurement catches, 0...1.
    ///
    /// The RBW filter is shaped like a bell (a Gaussian, the shape real analyzers
    /// use). `rbw` is its full width at half power, the way RBW is quoted.
    ///
    /// Each point on the screen stands for a little stretch of band, `bucket` wide.
    /// Like a real analyzer's "peak" detector, a point reports the loudest thing
    /// anywhere in its stretch, so a narrow line can never fall between two points.
    public static func filterShape(distance: Double, rbw: Double, bucket: Double) -> Double {
        let outside = max(0, abs(distance) - bucket / 2)
        // Full width at half power -> the bell's width ("sigma"): divide by 2.355.
        let sigma = rbw / 2.3548
        guard sigma > 0 else { return outside == 0 ? 1 : 0 }
        let x = outside / sigma
        return exp(-0.5 * x * x)
    }

    /// The level the analyzer measures at one band position, one moment, in dB.
    /// `bucket` is how much band one screen point stands for. `withNoise` false
    /// gives the noise-free average (handy for tests and for reading the floor).
    /// `dial` is where the dial is tuned; leave it out (nil) to see the band
    /// without any transmissions on it.
    public static func measure(position: BandPosition, bucket: Double, rbw: Double,
                               now: Double, clock: AsunderClock, withNoise: Bool,
                               dial: BandPosition? = nil) -> Double {
        let date = Date(timeIntervalSince1970: now)
        let temperature = NoiseTemperature.at(date, clock: clock)
        var power = dbToPower(floorDb(rbw: rbw, temperature: temperature))
        if withNoise {
            power *= noiseFactor(position: position, now: now)
        }

        // The Carrier: one steady line, gone during its day-turn dropout.
        // (Weather features are on hold, Instruments §3, so it's the only one.)
        if Carrier.isOnAir(at: date, clock: clock) {
            let distance = position.distance(to: Carrier.position)
            power += dbToPower(AnalyzerTuning.carrierDb) * filterShape(distance: distance, rbw: rbw, bucket: bucket)
        }
        // The transmissions on the band (TuningIn.swift). How sharp each one looks
        // depends on how close the dial is, so they're only drawn when the dial is
        // given (the trace passes its own center, which follows the dial).
        if let dial {
            power += TuningIn.bandPower(at: position, bucket: bucket, dial: dial, now: now, clock: clock)
        }
        return powerToDb(power)
    }

    // MARK: Sweep time

    /// How long one sweep across the screen takes, in seconds.
    ///
    /// A real analyzer has to linger long enough at each frequency for its filter
    /// to "ring up", and a narrow filter rings up slowly. That gives the classic
    /// rule: sweep time = k x span / RBW^2. Halve the RBW and the sweep takes four
    /// times as long. Clamped to AnalyzerTuning.fastestSweep...slowestSweep so it
    /// never blurs into nothing or takes all day.
    public static func sweepSeconds(span: Double, rbw: Double) -> Double {
        let t = AnalyzerTuning.self
        let raw = (t.sweepFactor * span) / (rbw * rbw)
        guard raw > t.fastestSweep else { return t.fastestSweep }  // also catches NaN
        return min(raw, t.slowestSweep)
    }

    /// The RBW the analyzer picks for itself when RBW is on Auto: the widest of
    /// AnalyzerTuning.rbwSteps that is no wider than span / AnalyzerTuning.spanPerRbw.
    /// (Real analyzers couple RBW to span the same way.)
    public static func autoRbw(span: Double) -> Double {
        let steps = AnalyzerTuning.rbwSteps
        let wanted = span / AnalyzerTuning.spanPerRbw
        var chosen = steps[0]
        for step in steps where step <= wanted * 1.0001 {
            chosen = step
        }
        return chosen
    }
}

// MARK: - The trace

/// What the trace keeps from sweep to sweep (Keysight calls these trace types).
public enum TraceMode: String, CaseIterable {
    case clearWrite, average, maxHold
}

/// The settings the sweep needs. The screen owns them.
public struct AnalyzerSettings: Equatable {
    /// How much of the band is on screen, as a fraction of the whole band (1 = all of it).
    public var span: Double
    /// The RBW in use (already worked out, if RBW is on Auto). A fraction of the band.
    public var rbw: Double
    public var traceMode: TraceMode

    public init(span: Double, rbw: Double, traceMode: TraceMode) {
        self.span = span
        self.rbw = rbw
        self.traceMode = traceMode
    }
}

/// The trace and its history. Make one with `AnalyzerTrace(points:rows:center:span:)`
/// and move it on with `advance`. Everything is plain numbers and plain lists,
/// changed in place.
public struct AnalyzerTrace {
    /// How many points across the screen.
    public let points: Int
    /// The band position at the middle point (unwrapped is fine).
    public var center: Double
    /// The span this trace was made for. A new span starts a new trace.
    public let span: Double

    /// The trace as drawn, in dB, one per point.
    public var values: [Double]
    /// How many sweeps each point has been averaged over (for Average mode).
    public var counts: [Int]
    /// Where the sweep is: a point number, with a fraction for "part way to the next".
    public var sweepAt: Double = 0
    /// How many sweeps have finished since the trace began.
    public var sweeps: Int = 0

    /// The spectrogram: a stack of past sweeps, `rows` of them, each `points`
    /// long, one after the other in one list. It's a ring: `newestRow` is the
    /// row being written now, and older rows are the ones before it, wrapping
    /// round. A NaN means "no measurement here" (drawn as dark).
    public let rows: Int
    public var history: [Double]
    public var newestRow: Int = 0

    /// An empty trace (every value very low, no history).
    public init(points: Int, rows: Int, center: Double, span: Double) {
        self.points = points
        self.rows = rows
        self.center = center
        self.span = span
        values = Array(repeating: -200, count: points)
        counts = Array(repeating: 0, count: points)
        history = Array(repeating: .nan, count: points * rows)
    }

    /// How much band one point stands for.
    public var bucket: Double { span / Double(points - 1) }

    /// The band position of point `i` (0 = left edge).
    public func position(ofPoint i: Int) -> BandPosition {
        BandPosition(center + (Double(i) - Double(points - 1) / 2) * bucket)
    }

    /// Fold a new measurement into point `i` the way the trace mode says.
    public mutating func store(_ db: Double, at i: Int, mode: TraceMode) {
        let old = values[i]
        let count = counts[i]
        switch mode {
        case .maxHold:
            values[i] = count == 0 ? db : max(old, db)
        case .average where count > 0:
            // Average in power, like a real "power average": the newest sweep counts
            // for 1/n, up to AnalyzerTuning.averageCount sweeps, then it keeps rolling.
            let n = Double(min(count + 1, AnalyzerTuning.averageCount))
            values[i] = powerToDb(dbToPower(old) + (dbToPower(db) - dbToPower(old)) / n)
        default:
            values[i] = db
        }
        counts[i] = count + 1
    }

    /// Clears the trace and its history (a new span, or Clear/Write pressed again).
    public mutating func clear() {
        for i in 0..<points {
            values[i] = -200
            counts[i] = 0
        }
        for i in history.indices {
            history[i] = .nan
        }
        sweepAt = 0
        sweeps = 0
    }

    /// Writes one measurement into the spectrogram's newest row, and if it was
    /// the last point on the right, starts the next row. True when a sweep finished.
    mutating func recordInHistory(_ db: Double, at i: Int) -> Bool {
        history[newestRow * points + i] = db
        guard i == points - 1 else { return false }
        // The sweep reached the right edge: start the next spectrogram row.
        sweeps += 1
        newestRow = (newestRow + 1) % rows
        for j in 0..<points {
            history[newestRow * points + j] = .nan
        }
        return true
    }

    /// Slide the whole picture sideways by `shift` points (positive = the band
    /// moves left on screen, because the center went up). What slides off one
    /// edge is dropped; what comes in at the other edge is measured fresh, so the
    /// trace follows the dial at once instead of waiting for the next sweep.
    /// The spectrogram's rows slide with it, so its history stays lined up with
    /// the band underneath; the new strip of old rows is blank (NaN).
    public mutating func shift(by shift: Int, rbw: Double, now: Double, clock: AsunderClock) {
        let n = points
        center += Double(shift) * bucket

        // Slide a list by `shift`, done in the direction that doesn't overwrite
        // what it still has to read.
        func slide<T>(_ list: inout [T], start: Int) {
            if shift > 0 {
                for i in 0..<max(0, n - shift) {
                    list[start + i] = list[start + i + shift]
                }
            } else {
                var i = n - 1
                while i >= -shift {
                    list[start + i] = list[start + i + shift]
                    i -= 1
                }
            }
        }
        slide(&values, start: 0)
        for row in 0..<rows {
            slide(&history, start: row * n)
        }
        slide(&counts, start: 0)

        // Fill the edge that came in.
        let from = shift > 0 ? n - shift : 0
        let to = shift > 0 ? n : -shift
        let dial = BandPosition(center)
        for i in from..<to {
            values[i] = Analyzer.measure(position: position(ofPoint: i), bucket: bucket, rbw: rbw,
                                         now: now, clock: clock, withNoise: true, dial: dial)
            counts[i] = 1
            for row in 0..<rows {
                history[row * n + i] = .nan
            }
        }
    }

    /// Keeps the trace centered on the dial. Slides it by whole points only;
    /// the leftover fraction of a point is handed back, so the screen can nudge
    /// the drawing by that much and the trace glides smoothly under the marker.
    /// A jump of a whole screen or more just starts again.
    @discardableResult
    public mutating func follow(dial: BandPosition, rbw: Double, now: Double, clock: AsunderClock) -> Double {
        let offset = BandPosition(center).distance(to: dial) / bucket
        let whole = offset.rounded(.towardZero)
        if abs(whole) >= Double(points) {
            center = dial.value
            clear()
            return 0
        }
        if whole != 0 {
            shift(by: Int(whole), rbw: rbw, now: now, clock: clock)
        }
        return offset - whole
    }

    /// Moves the sweep on by `dt` seconds: measures every point it passes and
    /// stores it. Gives back how many sweeps finished (each one starts a new
    /// spectrogram row). Never measures more than a few sweeps per call, so a
    /// long pause (the app in the background) doesn't make one frame slow.
    @discardableResult
    public mutating func advance(by dt: Double, settings: AnalyzerSettings,
                                 now: Double, clock: AsunderClock) -> Int {
        let n = Double(points)
        let sweepSeconds = Analyzer.sweepSeconds(span: span, rbw: settings.rbw)
        let pointsToGo = min((max(dt, 0) / sweepSeconds) * n, n * Double(AnalyzerTuning.maxSweepsPerFrame))
        guard pointsToGo > 0 else { return 0 }  // no time passed (or a bad number): nothing to do
        let dial = BandPosition(center)

        var finished = 0
        let end = sweepAt + pointsToGo
        // Each point is measured once, as the sweep crosses it.
        var next = sweepAt.rounded(.up)
        while next < end {
            let i = Int(next.truncatingRemainder(dividingBy: n))
            // When this point was crossed, a moment ago (so even a slow frame
            // measures each point at its own moment, not all at once).
            let when = now - ((end - next) / n) * sweepSeconds
            let db = Analyzer.measure(position: position(ofPoint: i), bucket: bucket, rbw: settings.rbw,
                                      now: when, clock: clock, withNoise: true, dial: dial)
            store(db, at: i, mode: settings.traceMode)
            if recordInHistory(db, at: i) { finished += 1 }
            next += 1
        }
        // Keep the number small: only where in the sweep matters.
        sweepAt = end - (end / n).rounded(.down) * n
        return finished
    }

    // MARK: Reading it

    /// The point with the highest level, for the Peak marker.
    public var peakIndex: Int {
        var best = 0
        for i in 1..<points where values[i] > values[best] {
            best = i
        }
        return best
    }
}
