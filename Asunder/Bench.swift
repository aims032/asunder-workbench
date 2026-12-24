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
    /// How the bench's parts are arranged, and the drawer (Rack/RackModel.swift).
    let rack: RackModel
    /// The scope's TRIG/REC key: plays what FOCUS is holding.
    let trigger: TriggerModel
    /// The same key's REC side, and everything it has caught (Recorder/).
    let recorder: RecorderModel
    /// Plays the recordings, on the desk.
    let tapeDeck: TapeDeckModel

    /// Where the dial sits when the app opens: mid-band.
    /// Whether it should remember where you left it is OPEN (Instruments §9 #8).
    static let dialStart = 0.5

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
        let recorder = RecorderModel(clarity: clarity, haptics: haptics, needle: { dial.needle },
                                     canLandOn: { dial.canLandOn($0) })
        self.recorder = recorder
        tapeDeck = TapeDeckModel(recorder: recorder, printer: printer, audio: audio)
        trigger = TriggerModel(tuneIn: tuneIn, clarity: clarity, player: player, printer: printer,
                               recorder: recorder)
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

        rack = RackModel(haptics: haptics)
        rack.onChange = { [weak self] in self?.updateWhatShows() }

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

    /// The page on screen.
    private var page = Page.bench

    /// The page on screen changed.
    func turned(to page: Page) {
        letGoOfStick()
        self.page = page
        // Gears the dial for COMB, or back.
        comb.isShowing = page == .comb
        // The tape only runs while you're at the desk.
        tapeDeck.deskOnScreen = page == .desk
        updateWhatShows()
    }

    /// The screw at the top of the bench: opens the rack to be rearranged.
    func openRack() {
        letGoOfStick()
        rack.open()
    }

    /// Runs only what can be seen, on this page and in this rack.
    private func updateWhatShows() {
        // One analyzer sweeps at a time, and none does from inside the drawer.
        analyzer.isRunning = page != .comb && rack.rack.size(of: .analyzer) != nil
        // On the desk, or with the scope in the drawer, you aren't looking at the
        // scope, so ENTROPY falls. (COMB always has its scope.)
        clarity.scopeInDrawer = page == .bench && rack.rack.size(of: .scope) == nil
        clarity.scopeOnScreen = page == .comb || (page == .bench && rack.rack.size(of: .scope) != nil)
        // Whatever the joystick was doing stops if it was just put away.
        if rack.rack.size(of: .stick) == nil { letGoOfStick() }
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
