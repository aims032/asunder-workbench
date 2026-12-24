import AsunderCore

/// Everything on the bench, made once when the app opens and kept for as long
/// as it runs. The printer and switchboard live on the second screen (the
/// desk), but they're made here too so they keep running while you're on the
/// bench.
///
/// It lives in AsunderApp (not in a view) because SwiftUI can re-create views
/// whenever it likes, and there must only ever be one radio.
final class Bench {
    let audio: ReceiverAudio
    /// The bench's MUTE key.
    let mute: MuteModel
    /// One haptic engine, shared by everything that taps your finger.
    let haptics: Haptics
    let dial: DialModel
    let analyzer: AnalyzerModel
    /// The COMB page: its SPAN and its own, finer analyzer (Comb/CombModel.swift).
    let comb: CombModel
    let scope: ScopeModel
    let printer: PrinterModel
    let switchboard: SwitchboardModel
    /// The tape of the transmission on the lines (a stand-in until there's a real one).
    let player: TransmissionPlayer
    /// Watches the dial for transmissions: notices, lock-on, printing (TuneIn/).
    let tuneIn: TuneInWatcher
    /// The CLARITY gauge on the scope (BenchControls/ClarityModel.swift).
    let clarity: ClarityModel
    /// The analyzer's MARK key: the saved markers on the band, and so what the scope looks closer at.
    let mark: MarkModel
    /// The switch beside the joystick: which instrument the stick works.
    let stickSwitch = StickSwitchModel()
    /// How the scope's CH keys are set.
    let scopeKeys = ScopeKeys()
    /// The scope's TRIG key: plays what FOCUS is holding.
    let trigger: TriggerModel

    /// Where the dial sits when the app opens: mid-band.
    /// Whether it should remember where you left it is OPEN (Instruments §9 #8).
    static let dialStart = 181.46 / 270

    init() {
        // Each part is made in a local first, because the later parts need the
        // earlier ones (and a class can't read its own properties until all are set).
        let audio = ReceiverAudio()
        let haptics = Haptics()
        let dial = DialModel(start: Self.dialStart, haptics: haptics, audio: audio)
        let analyzer = AnalyzerModel(settings: AnalyzerPanelState().sweepSettings,
                                     start: BandPosition(Self.dialStart),
                                     needle: { dial.needle })
        let printer = PrinterModel()
        let switchboard = SwitchboardModel()
        let player = TransmissionPlayer()
        self.audio = audio
        self.mute = MuteModel(audio: audio)
        self.haptics = haptics
        self.dial = dial
        self.analyzer = analyzer
        comb = CombModel(dial: dial, start: BandPosition(Self.dialStart))
        self.printer = printer
        self.switchboard = switchboard
        self.player = player
        let tuneIn = TuneInWatcher(dial: dial, printer: printer)
        self.tuneIn = tuneIn
        let clarity = ClarityModel(tuneIn: tuneIn)
        self.clarity = clarity
        trigger = TriggerModel(tuneIn: tuneIn, clarity: clarity, player: player, printer: printer)
        let mark = MarkModel(tuneIn: tuneIn, printer: printer, needle: { dial.needle },
                             reach: { dial.markReach })
        self.mark = mark
        // The dial taps your hand when it passes over a marker, so it's told
        // the markers now and again whenever MARK changes them.
        dial.marks = mark.marks
        mark.onChange = { marks in dial.marks = marks }
        // The scope watches MARK and CLARITY too, for the closer view.
        scope = ScopeModel(switchboard: switchboard, player: player, mark: mark, gauge: clarity,
                           needle: { dial.needle })

        // The cable between the two screens: whenever the switchboard changes, tell
        // the analyzer which phone line (if any) is patched into its input jack.
        switchboard.onChange = { board in
            analyzer.patchedLine = board.cables[SwitchboardLayout.analyzerJack]
        }
        // And the tape: when it starts or jumps, the analyzer's LINE input follows,
        // so the paper and the analyzer always agree about "now".
        player.onStartChange = { startedAt in
            analyzer.lineStartedAt = startedAt
        }
    }

    /// The page on screen changed.
    func turned(to page: Page) {
        letGoOfStick()
        // Gears the dial for COMB, or back. One analyzer sweeps at a time.
        comb.isShowing = page == .comb
        analyzer.isRunning = page != .comb
        // On the desk you aren't looking at the scope, so ENTROPY falls.
        clarity.scopeOnScreen = page != .desk
    }

    /// The joystick's switch was flipped: let go of whatever the stick was doing
    /// for the other instrument.
    func stickSwitchFlipped() {
        letGoOfStick()
        haptics.tick()
    }

    private func letGoOfStick() {
        dial.stickAcross = 0
        clarity.stickUp = 0
    }
}
