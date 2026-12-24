import Foundation
import Observation
import AsunderCore

/// THE LIVE RECORDER: the REC side of the TRIG/REC key, and the list of
/// recordings the tape deck on the desk plays.
///
/// A couple of times a second (RecTuning.checksPerSecond) it asks whether the
/// pass it's waiting for has come and gone. The rules are in
/// AsunderCore/Recorder.swift; nothing here listens to anything, so it works
/// the same whether the app was open, muted or closed at the time. When the
/// app is closed iOS delivers the ping (RecPinger.swift), and the recording
/// is worked out the next time this runs.
@Observable
final class RecorderModel {
    /// What it's armed on and every recording. Saved every time it changes.
    private(set) var recorder: Recorder {
        didSet { if recorder != oldValue { storage.save(recorder.toText()) } }
    }
    /// Whether something is coming through and being recorded right now.
    private(set) var isRecording = false

    @ObservationIgnored private let clarity: ClarityModel
    @ObservationIgnored private let haptics: Haptics
    @ObservationIgnored private let needle: () -> BandPosition
    @ObservationIgnored private let canLandOn: (ScheduledTransmission) -> Bool
    @ObservationIgnored let pinger = RecPinger()
    @ObservationIgnored private let storage: RecorderStorage
    @ObservationIgnored private let clock = AsunderClock()
    @ObservationIgnored private var timer: Timer?
    /// Told when a recording has just been added (the tape deck puts it on).
    @ObservationIgnored var onCaught: ((Recording) -> Void)?

    /// `needle` tells it where the dial points, and `canLandOn` whether the dial
    /// can land on a transmission right now (thin ones only on the COMB page).
    init(clarity: ClarityModel, haptics: Haptics, needle: @escaping () -> BandPosition,
         canLandOn: @escaping (ScheduledTransmission) -> Bool,
         storage: RecorderStorage = RecorderStorage()) {
        self.clarity = clarity
        self.haptics = haptics
        self.needle = needle
        self.canLandOn = canLandOn
        self.storage = storage
        recorder = Recorder.fromText(storage.load())
        check()
        let timer = Timer(timeInterval: 1 / RecTuning.checksPerSecond, repeats: true) { [weak self] _ in
            self?.check()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    deinit { timer?.invalidate() }

    var isArmed: Bool { recorder.armed != nil }

    /// The frequency it's armed on, or nil when it's off. Always two decimals
    /// ("142.30"), so it never gives away whether a thin signal is there.
    var armedLabel: String? {
        recorder.armed.map { Comb.label(at: BandPosition($0.position)) }
    }

    /// The REC key was pressed: arm at the dial, or switch off.
    func press() {
        recorder = recorder.pressing(
            dial: needle(), now: Date().timeIntervalSince1970,
            outOfReach: transmissionSchedule.filter { !canLandOn($0) }.map(\.id))
        isRecording = false
        if let armedLabel {
            // With nothing on this frequency there's no pass, so no ping is set.
            pinger.arm(at: recorder.awaited(clock: clock)?.endsAt,
                       text: "\(RecTuning.pingWord) \(armedLabel) MHz")
        } else {
            pinger.cancel()
        }
    }

    func markPlayed(_ id: String) {
        recorder = recorder.markingPlayed(id)
    }

    func markDetailFound(_ id: String) {
        recorder = recorder.markingDetailFound(id)
    }

    private func check() {
        let now = Date().timeIntervalSince1970
        let result = recorder.caughtUp(now: now, clock: clock)
        if let pass = result.caught {
            recorder = result.recorder
            // Recording is observing, whether or not anyone listens back.
            clarity.disturb(pass.transmissionId, by: Recorder.entropyRise(for: pass, now: now, clock: clock))
            // The ping in the hand, if it happened just now with the app open.
            if now - pass.endsAt < 3 { haptics.lock() }
            if let new = recorder.recordings.last { onCaught?(new) }
        }
        // Only set when it changes, so the screen isn't redrawn for nothing.
        let recording = recorder.isRecording(now: now, clock: clock)
        if recording != isRecording { isRecording = recording }
    }
}

/// Where the recorder is kept between sessions: one small file in the app's
/// own documents folder (the same way the markers are kept).
struct RecorderStorage {
    var file: URL = URL.documentsDirectory.appending(path: "recordings.json")

    func load() -> String? {
        try? String(contentsOf: file, encoding: .utf8)
    }

    func save(_ text: String) {
        // Nothing to do if it fails: the recorder just isn't saved this time.
        try? text.write(to: file, atomically: true, encoding: .utf8)
    }
}
