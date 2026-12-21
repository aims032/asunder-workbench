import Foundation

// A TRANSMISSION, AS A FILE: the one source every instrument reads from.
//
// A transmission is a recording with ONE AUDIO TRACK PER VOICE (never mixed
// together), plus a timed script: who speaks, when, and on which line of the
// mill's phone network. From that one description:
//   - the printer types the script in step with the audio,
//   - the analyzer's LINE input shows whoever is speaking on the patched line,
//   - the scope draws their waveform, and (later) lines bleed into each other.
//
// This file only describes the container. Evan writes every word that goes
// in it. The stand-in at the bottom carries marked placeholders and exists so
// the instruments can be built and tried before anything is recorded.
//
// Decided (Evan, Nov 23): the phones are a fixed network wired through the
// mill, so a LINE belongs to a place, and a voice can move from line to line.

/// A made-up voice for testing, described by the few numbers that make one
/// voice look different from another on an analyzer. Real recordings replace
/// it (see LineInput.swift).
public struct StandInVoice: Equatable {
    /// The pitch of the voice in Hz. Lower = a deeper voice, harmonics closer together.
    public var pitchHz: Double
    /// Where the voice's resonances sit, in Hz: the bumps that make its vowel colour.
    public var formantsHz: [Double]
    /// How breathy it is, 0 to 1: more = more hiss between the harmonics.
    public var breath: Double

    public init(pitchHz: Double, formantsHz: [Double], breath: Double) {
        self.pitchHz = pitchHz
        self.formantsHz = formantsHz
        self.breath = breath
    }
}

/// One voice in a transmission.
public struct TransmissionVoice: Equatable {
    /// A plain id, like "voice-1". Who it belongs to is Evan's to say.
    public var id: String
    /// The voice's own audio file, or nil while there's no recording yet.
    public var audioFile: String?
    /// What to show while there's no recording.
    public var standIn: StandInVoice

    public init(id: String, audioFile: String?, standIn: StandInVoice) {
        self.id = id
        self.audioFile = audioFile
        self.standIn = standIn
    }
}

/// One line of the script: one voice speaking on one phone line for a while.
public struct ScriptLine: Equatable {
    /// When it starts and ends, in seconds from the start of the transmission.
    public var atSeconds: Double
    public var endSeconds: Double
    /// Which phone line it's heard on: one of the switchboard's line jacks.
    public var line: String
    /// Which voice (a TransmissionVoice id).
    public var voice: String
    /// The words. Evan's, or a marked placeholder.
    public var text: String
    /// A sound note for the print-out, like "click". Optional.
    public var note: String?

    public init(atSeconds: Double, endSeconds: Double, line: String, voice: String, text: String, note: String? = nil) {
        self.atSeconds = atSeconds
        self.endSeconds = endSeconds
        self.line = line
        self.voice = voice
        self.text = text
        self.note = note
    }

    /// How this line reads on a print-out: "line-1 · voice-1 · words [click]".
    var printedText: String {
        let noteText = note.map { $0.isEmpty ? "" : " [\($0)]" } ?? ""
        return "\(line) · \(voice) · \(text)\(noteText)"
    }
}

public struct Transmission: Equatable {
    /// Unique and stable.
    public var id: String
    /// 1 = Transmission 001.
    public var number: Int
    public var durationSeconds: Double
    public var voices: [TransmissionVoice]
    /// In order of atSeconds.
    public var script: [ScriptLine]

    public init(id: String, number: Int, durationSeconds: Double, voices: [TransmissionVoice], script: [ScriptLine]) {
        self.id = id
        self.number = number
        self.durationSeconds = durationSeconds
        self.voices = voices
        self.script = script
    }

    /// The voice with this id, or nil.
    public func voice(_ id: String) -> TransmissionVoice? {
        voices.first { $0.id == id }
    }

    /// Everything wrong with a transmission file, as a list of plain sentences
    /// (empty = it's fine). `lines` is the switchboard's list of phone lines.
    /// Run this on a new transmission before it goes in the app.
    public func problems(lines: [String]) -> [String] {
        var problems: [String] = []
        if !(durationSeconds > 0) {
            problems.append("the duration must be more than 0 seconds")
        }
        var seen: [String] = []
        for voice in voices {
            if seen.contains(voice.id) {
                problems.append("two voices are both called \(voice.id)")
            }
            seen.append(voice.id)
        }
        var before = -Double.infinity
        for (i, entry) in script.enumerated() {
            let place = "script line \(i + 1)"
            if voice(entry.voice) == nil {
                problems.append("\(place): there is no voice called \(entry.voice)")
            }
            if !lines.contains(entry.line) {
                problems.append("\(place): there is no phone line called \(entry.line)")
            }
            if !(entry.endSeconds > entry.atSeconds) {
                problems.append("\(place): it must end after it starts")
            }
            if entry.atSeconds < 0 || entry.endSeconds > durationSeconds {
                problems.append("\(place): it runs outside the transmission")
            }
            if entry.atSeconds < before {
                problems.append("\(place): it starts before the line above it")
            }
            before = entry.atSeconds
        }
        return problems
    }

    /// Who is speaking on this phone line at this moment (seconds from the start)?
    /// Gives back the voice ids, usually none or one; two if they talk over each
    /// other on the same line.
    public func voicesOn(line: String, at atSeconds: Double) -> [String] {
        var speaking: [String] = []
        for entry in script
        where entry.line == line && atSeconds >= entry.atSeconds && atSeconds < entry.endSeconds {
            if !speaking.contains(entry.voice) {
                speaking.append(entry.voice)
            }
        }
        return speaking
    }

    /// Where this transmission is at a wall-clock moment (seconds since 1970),
    /// in seconds from its start. It loops, so there's always someone speaking
    /// on it sooner or later.
    public func loopSeconds(at now: Double) -> Double {
        let d = durationSeconds
        return now - (now / d).rounded(.down) * d
    }

    /// The transmission as a print-out for the thermal printer: one printed line
    /// per script line, each stamped with the moment it should print.
    public func printout(arrivedAt: Double) -> Printout {
        Printout(id: id, transmission: number, arrivedAtSeconds: arrivedAt,
                 lines: script.map { PrintoutLine(text: $0.printedText, atSeconds: $0.atSeconds) })
    }

    /// A STAND-IN, not a real transmission: two made-up voices taking turns on
    /// two lines, with placeholder words. It loops so there's always something on
    /// the lines to look at. Delete it once a real transmission exists.
    /// (Number 0 so it can never be mistaken for Transmission 001.)
    public static let standIn = Transmission(
        id: "stand-in",
        number: 0,
        durationSeconds: 16,
        voices: [
            TransmissionVoice(id: "voice-1", audioFile: nil,
                              standIn: StandInVoice(pitchHz: 110, formantsHz: [600, 1050, 2400], breath: 0.15)),
            TransmissionVoice(id: "voice-2", audioFile: nil,
                              standIn: StandInVoice(pitchHz: 205, formantsHz: [800, 1700, 2900], breath: 0.35)),
        ],
        script: [
            ScriptLine(atSeconds: 0.5, endSeconds: 4, line: "line-1", voice: "voice-1",
                       text: "[TRANSMISSION TEXT: Evan]", note: "click"),
            ScriptLine(atSeconds: 4.5, endSeconds: 8, line: "line-2", voice: "voice-2",
                       text: "[TRANSMISSION TEXT: Evan]"),
            ScriptLine(atSeconds: 8.5, endSeconds: 11.5, line: "line-1", voice: "voice-1",
                       text: "[TRANSMISSION TEXT: Evan]"),
            ScriptLine(atSeconds: 12, endSeconds: 15.5, line: "line-2", voice: "voice-2",
                       text: "[TRANSMISSION TEXT: Evan]", note: "click"),
        ])
}
