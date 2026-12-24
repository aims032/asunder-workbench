import AVFoundation
import os
import AsunderCore

/// The tape deck's sound: plays one recording at any speed
/// (AsunderCore/TapeSound.swift does the reading along the tape).
///
/// It has its own small audio engine, made fresh for each press of PLAY, so
/// nothing about it can disturb the radio's. While it plays, the radio's
/// static is turned down to nothing (ReceiverAudio.tapeWillPlay).
final class TapeSpeaker {
    /// What the main thread and the audio thread tell each other.
    private struct Shared {
        var speed: Double
        /// Where the tape is, in samples. Written by the audio thread.
        var place: Double
    }

    private let shared = OSAllocatedUnfairLock(initialState: Shared(speed: 1, place: 0))
    private var engine: AVAudioEngine?

    /// Is sound really coming out? iOS stops it for a phone call, or when headphones come out.
    var isRunning: Bool { engine?.isRunning ?? false }
    /// Where the tape is, in samples from its start.
    var place: Double { shared.withLock { $0.place } }

    /// Change speed while it plays.
    func setSpeed(_ speed: Double) {
        shared.withLock { $0.speed = speed }
    }

    /// Play `samples` from `place`.
    func play(_ samples: [Float], from place: Double, speed: Double) throws {
        stop()
        shared.withLock { $0 = Shared(speed: speed, place: place) }
        let engine = AVAudioEngine()
        let hardwareRate = engine.outputNode.inputFormat(forBus: 0).sampleRate
        let rate = hardwareRate > 0 ? hardwareRate : 48_000
        guard let mono = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1) else { return }

        let node = AVAudioSourceNode(format: mono, renderBlock: Self.makeRenderBlock(
            deck: Deck(samples: samples, place: place), shared: shared, outputRate: rate))
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: mono)
        try engine.start()
        self.engine = engine
    }

    func stop() {
        engine?.stop()
        engine = nil
    }

    /// What the audio thread keeps: the tape and the head reading it. The
    /// samples sit in plain memory so reading them never waits for anything.
    private final class Deck {
        let tape: UnsafeMutablePointer<Float>
        let length: Int
        var reader = TapeReader()

        init(samples: [Float], place: Double) {
            length = samples.count
            tape = .allocate(capacity: max(1, samples.count))
            tape.initialize(repeating: 0, count: max(1, samples.count))
            for (i, sample) in samples.enumerated() { tape[i] = sample }
            reader.place = place
        }

        deinit { tape.deallocate() }
    }

    /// Runs on the audio thread: never wait, never make anything new.
    private static func makeRenderBlock(deck: Deck, shared: OSAllocatedUnfairLock<Shared>,
                                        outputRate: Double) -> AVAudioSourceNodeRenderBlock {
        return { _, _, frameCount, audioBufferList in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard let data = buffers.first?.mData else { return noErr }
            // Only *try* to read the speed; if the main thread has it, keep the last one.
            if let speed = shared.withLockIfAvailable({ $0.speed }) {
                deck.reader.speed = speed
            }
            deck.reader.render(into: data.assumingMemoryBound(to: Float.self), count: Int(frameCount),
                               outputRate: outputRate, tape: deck.tape, length: deck.length,
                               tapeRate: RecTuning.tapeRate, level: Float(RecTuning.playbackLevel))
            let place = deck.reader.place
            _ = shared.withLockIfAvailable { $0.place = place }
            return noErr
        }
    }
}
