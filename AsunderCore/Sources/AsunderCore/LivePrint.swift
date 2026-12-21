import Foundation

// THE LIVE PRINT-OUT: the printer typing a transmission's script in step
// with the sound, and the "tape" that says where in the transmission we are.
// Pure arithmetic, no screen: the printer panel draws it.
//
// The idea (Evan, Nov 23): as a transmission plays, the printer types each
// line at the moment it's spoken, stamped with the time and which phone it
// came over. Tap a printed line and the transmission jumps back to it.
//
// Two things are kept apart here:
//   WHERE THE TAPE IS      the moment being heard right now. It loops, and a
//                          tap can move it.
//   HOW FAR THE PAPER GOT  the furthest moment the tape has ever reached.
//                          Paper can't un-print, so this only goes up.
// So after jumping back, everything already printed stays on the paper and
// only the "now" mark moves.
//
// Nothing here knows any words. It only decides how MUCH of a line shows.

/// Where a transmission is in its playing.
public struct Tape: Equatable {
    /// The clock time (seconds since 1970) at which the tape was, or would have been, at 0.
    public var startedAtSeconds: Double
    /// The furthest the tape has reached, in seconds from its start.
    public var printedThroughSeconds: Double
    /// Where the tape was the last time anyone looked (used to notice it looping).
    public var lastSeconds: Double

    public init(startedAtSeconds: Double, printedThroughSeconds: Double, lastSeconds: Double) {
        self.startedAtSeconds = startedAtSeconds
        self.printedThroughSeconds = printedThroughSeconds
        self.lastSeconds = lastSeconds
    }

    /// A tape starting from the beginning right now.
    public static func start(now: Double) -> Tape {
        Tape(startedAtSeconds: now, printedThroughSeconds: 0, lastSeconds: 0)
    }

    /// Where the tape is right now, in seconds from its start. It loops at `duration`.
    public func seconds(duration: Double, now: Double) -> Double {
        guard duration > 0 else { return 0 }
        let since = now - startedAtSeconds
        return since - (since / duration).rounded(.down) * duration
    }

    /// Time has passed: note how far the paper has got. Call this often (the
    /// printer panel does, several times a second). If the tape has looped back
    /// to the start by itself, everything has been printed.
    public func advanced(duration: Double, now: Double) -> Tape {
        let at = seconds(duration: duration, now: now)
        // (The second check covers a tape nobody looked at for a whole loop: TRIG
        // starts it on the bench, and the paper is on the desk.)
        let looped = at < lastSeconds || now - startedAtSeconds >= duration
        let through = looped ? duration : max(printedThroughSeconds, at)
        return Tape(startedAtSeconds: startedAtSeconds, printedThroughSeconds: through, lastSeconds: at)
    }

    /// Move the tape so that right now it is at `to` seconds. You can only jump to
    /// something already printed, so a jump never lets the sound run ahead of the
    /// paper: a target past the printed part is pulled back to it.
    public func jumped(now: Double, to target: Double) -> Tape {
        let to = max(0, min(target, printedThroughSeconds))
        return Tape(startedAtSeconds: now - to, printedThroughSeconds: printedThroughSeconds, lastSeconds: to)
    }
}

public enum LivePrint {

    /// How much of each line of a print-out is on the paper when the paper has
    /// got as far as `throughSeconds`: one string per line, in order. A line that
    /// hasn't started is "" and one being typed is cut short. The printer types
    /// `charsPerSecond` characters a second from the moment a line starts.
    /// A line with no time on it is there from the start.
    public static func shown(_ printout: Printout, through throughSeconds: Double, charsPerSecond: Double) -> [String] {
        printout.lines.map { line in
            guard let at = line.atSeconds else { return line.text }
            let typing = throughSeconds - at
            guard typing >= 0 else { return "" }
            let count = Int((typing * charsPerSecond).rounded(.down))
            return String(line.text.prefix(count))
        }
    }

    /// The print-out with only the lines that have started by `throughSeconds`:
    /// what's kept on the roll if the tape stops there.
    public static func heard(_ printout: Printout, through throughSeconds: Double) -> Printout {
        var part = printout
        part.lines = printout.lines.filter { ($0.atSeconds ?? 0) <= throughSeconds }
        return part
    }

    /// The line being heard at `atSeconds`: the last one that has started.
    /// nil before the first line (or if no line has a time on it).
    public static func nowLine(_ printout: Printout, at atSeconds: Double) -> Int? {
        var now: Int?
        for (i, line) in printout.lines.enumerated() {
            if let at = line.atSeconds, at <= atSeconds {
                now = i
            }
        }
        return now
    }

    /// A moment as the printer stamps it: minutes and seconds, like 01:07.
    public static func stamp(_ seconds: Double) -> String {
        let whole = Int(max(0, seconds).rounded(.down))
        let minutes = whole / 60
        let rest = whole % 60
        return "\(minutes < 10 ? "0" : "")\(minutes):\(rest < 10 ? "0" : "")\(rest)"
    }
}
