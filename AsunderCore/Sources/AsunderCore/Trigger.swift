// THE TRIG KEY (Evan's bench flow, Dec 21): plays whatever was found.
//
// The flow it finishes: sweep for a transmission, MARK it, build CLARITY with
// the joystick, hold it with FOCUS, then TRIG plays it. So TRIG only has
// something to play while FOCUS is holding.
//
// The rest of the time the same key is REC (Evan, Dec 22): it arms the recorder
// on the dial's frequency, or switches it off (Recorder.swift).

public enum Trigger {
    /// What pressing the key would do right now.
    public enum Action: Equatable {
        case play, stop, arm, disarm
    }

    /// `held` is whether FOCUS is holding, `found` is the transmission the dial
    /// is on, and `playing` is the one already playing (nil for none).
    /// `armed` is whether the recorder is armed.
    /// Pressing again while it plays stops it. If FOCUS is holding a different
    /// one from the one playing, the new one takes over.
    /// PLACEHOLDER, Evan's to decide: that a second press stops it, and that it
    /// carries on playing if you tune away.
    public static func action(held: Bool, found: String?, playing: String?, armed: Bool) -> Action {
        if held, let found, found != playing { return .play }
        if playing != nil { return .stop }
        return armed ? .disarm : .arm
    }
}
