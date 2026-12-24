import Foundation
import Observation
import AsunderCore

/// THE TAPE DECK on the desk: plays the recordings REC has caught, at full
/// speed or slowed down, so you can go looking for what's hidden on them.
///
/// Playing one back costs no ENTROPY: that was paid when it was recorded.
/// PLACEHOLDER, Evan's to decide.
@Observable
final class TapeDeckModel {
    /// Which recording is on the deck (its id), or nil if there are none.
    private(set) var pickedId: String?
    /// Its sound, or empty while it's being made.
    private(set) var samples: [Float] = []
    /// Where the tape is, in seconds from its start.
    private(set) var seconds: Double = 0
    /// Which of RecTuning.speeds it's set to.
    private(set) var speedIndex = 0
    private(set) var playing = false
    /// What the last press of FLAG had to say, or nil once the tape has moved on.
    private(set) var flagAnswer: FlagAnswer?

    enum FlagAnswer { case nothingHere, tooFast }

    /// Whether the desk is the page on screen (Screens.swift writes it).
    /// Leaving stops the tape; the sound is only made once you come to look.
    @ObservationIgnored var deskOnScreen = false {
        didSet {
            if deskOnScreen { load() } else { pause() }
        }
    }

    @ObservationIgnored private let recorder: RecorderModel
    @ObservationIgnored private let printer: PrinterModel
    @ObservationIgnored private let audio: ReceiverAudio
    @ObservationIgnored private let speaker = TapeSpeaker()
    @ObservationIgnored private let ticker = FrameTicker()
    /// Which transmission `samples` is of, or is being made of.
    @ObservationIgnored private var loadedId: String?

    init(recorder: RecorderModel, printer: PrinterModel, audio: ReceiverAudio) {
        self.recorder = recorder
        self.printer = printer
        self.audio = audio
        pickedId = recorder.recorder.recordings.last?.id
        ticker.onFrame = { [weak self] _ in self?.follow() }
        recorder.onCaught = { [weak self] new in
            // A new one goes straight on the deck, unless something's playing.
            guard let self, !self.playing else { return }
            self.pick(new.id)
        }
    }

    // MARK: What's on the deck

    var recordings: [Recording] { recorder.recorder.recordings }
    /// The picked recording's place in the list.
    var index: Int? { recordings.firstIndex { $0.id == pickedId } }
    var picked: Recording? { index.map { recordings[$0] } }
    var speed: Double { RecTuning.speeds[speedIndex] }
    var isReady: Bool { !samples.isEmpty }
    /// How long the tape is, in seconds.
    var length: Double { Double(samples.count) / RecTuning.tapeRate }
    /// How much of it the deck's screen shows, in seconds.
    var screenSeconds: Double { RecTuning.screenSeconds * speed }

    /// Put on the one before (-1) or after (+1) this one.
    func step(_ direction: Int) {
        guard let index, recordings.indices.contains(index + direction) else { return }
        pick(recordings[index + direction].id)
    }

    private func pick(_ id: String) {
        pause()
        pickedId = id
        seconds = 0
        flagAnswer = nil
        load()
    }

    /// Make the picked recording's sound, if it isn't made already. It takes a
    /// second or two, so it's done in the background.
    private func load() {
        guard deskOnScreen, let entry = picked?.entry(), entry.id != loadedId else { return }
        loadedId = entry.id
        samples = []
        DispatchQueue.global(qos: .userInitiated).async {
            let made = TapeSound.samples(of: entry)
            DispatchQueue.main.async { [weak self] in
                // Another one may have been picked in the meantime.
                if self?.loadedId == entry.id { self?.samples = made }
            }
        }
    }

    // MARK: The keys

    /// PLAY: start, or stop where it is. From the end, it starts over.
    func pressPlay() {
        if playing { return pause() }
        guard isReady, let picked else { return }
        if seconds >= length - 0.01 { seconds = 0 }
        do {
            try audio.tapeWillPlay()
            try speaker.play(samples, from: seconds * RecTuning.tapeRate, speed: speed)
        } catch {
            // iOS said no (a phone call has the speaker, say). Pressing again tries again.
            print("TapeDeck: couldn't play: \(error)")
            audio.tapeDidStop()
            return
        }
        playing = true
        flagAnswer = nil
        ticker.start()
        recorder.markPlayed(picked.id)
    }

    func pause() {
        guard playing else { return }
        seconds = min(length, speaker.place / RecTuning.tapeRate)
        playing = false
        ticker.stop()
        speaker.stop()
        audio.tapeDidStop()
    }

    /// SPEED: the next slower one, and from the slowest back to full speed.
    func pressSpeed() {
        speedIndex = (speedIndex + 1) % RecTuning.speeds.count
        flagAnswer = nil
        speaker.setSpeed(speed)
    }

    /// Move the tape by hand.
    func move(to target: Double) {
        pause()
        flagAnswer = nil
        seconds = max(0, min(length, target))
    }

    /// FLAG: "there's something here". Right, and Bess prints what it was.
    /// Gives back true if it was right.
    @discardableResult
    func pressFlag() -> Bool {
        guard isReady, let picked, let entry = picked.entry() else { return false }
        if playing { follow() }  // the exact moment of the press
        if let hidden = entry.hidden, hidden.isFound(at: seconds, speed: speed) {
            flagAnswer = nil
            recorder.markDetailFound(picked.id)
            if let slip = TuneInPrints.detail(entry, now: Date().timeIntervalSince1970) {
                printer.receive(slip)
            }
            return true
        }
        flagAnswer = speed > RecTuning.flagFromSpeed ? .tooFast : .nothingHere
        return false
    }

    /// Every frame while it plays: keep up with the sound.
    private func follow() {
        seconds = min(length, speaker.place / RecTuning.tapeRate)
        // Stop at the end, or if iOS took the speaker away.
        if seconds >= length - 0.01 || !speaker.isRunning { pause() }
    }
}
