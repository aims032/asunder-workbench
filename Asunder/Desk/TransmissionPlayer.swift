import Foundation
import Observation
import AsunderCore

/// THE TAPE DECK: which transmission is on the lines and where in it we are.
/// The printer types from it, and the analyzer's LINE input follows it
/// (Bench.swift joins them), so everything agrees about "now".
///
/// There's no sound yet. When there is, this is where it starts, and where a
/// jump tells the audio to move too.
///
/// What's NOT decided (don't build on it): when a transmission starts, whether
/// a listener can replay one, and whether it loops. For now the only thing to
/// play is the stand-in, it loops, and only the desk's test button starts it.
@Observable
final class TransmissionPlayer {
    let transmission: Transmission
    /// The tape, or nil if nothing has been started since the app opened.
    private(set) var tape: Tape? {
        didSet { if tape?.startedAtSeconds != oldValue?.startedAtSeconds { onStartChange?(tape?.startedAtSeconds ?? 0) } }
    }
    /// Told when the tape starts or jumps (Bench.swift wires it to the analyzer).
    @ObservationIgnored var onStartChange: ((Double) -> Void)?

    init(transmission: Transmission = .standIn) {
        self.transmission = transmission
    }

    /// Start the transmission from the beginning.
    func start(now: Double) {
        tape = .start(now: now)
    }

    /// Move to a moment that has already been printed.
    func jump(to seconds: Double, now: Double) {
        guard let tape else { return }
        self.tape = tape.advanced(duration: transmission.durationSeconds, now: now).jumped(now: now, to: seconds)
    }

    /// Time has passed: note how far the paper has got.
    func advance(now: Double) {
        guard let tape else { return }
        let next = tape.advanced(duration: transmission.durationSeconds, now: now)
        if next != tape { self.tape = next }
    }

    /// Where the tape is right now, in seconds from the start (0 if not started).
    func seconds(now: Double) -> Double {
        tape?.seconds(duration: transmission.durationSeconds, now: now) ?? 0
    }
}
