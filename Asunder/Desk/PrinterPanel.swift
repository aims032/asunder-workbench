import SwiftUI
import AsunderCore

/// PLACEHOLDER printer: the roll of print-outs, newest at the top, as plain
/// text. Tapping a slip marks it read; what tapping a LINE does is still Open.
/// The paper is a flat color for now, and there's no printing animation yet
/// (Phase 4 / Evan's art). The ink fades: each slip's words are drawn fainter
/// the more times the app has closed. The paper stays.
///
/// THE LIVE PRINT-OUT: the slip of the transmission that's playing types
/// itself out in step with the tape (LiveLines, below). Every other slip is
/// just shown whole.
///
/// The test buttons only appear in debug builds (the ones Xcode puts on your
/// phone), so you can see a print-out arrive before any transmission exists.
/// Two print a plain slip (one from before the cue starts, one from after);
/// LIVE starts the stand-in transmission from the top and prints it as it plays.
struct PrinterPanel: View {
    let model: PrinterModel
    let player: TransmissionPlayer

    var body: some View {
        let log = model.log
        VStack(alignment: .leading, spacing: 8) {
            Text("PRINTER · placeholder")
                .quietWords()
            #if DEBUG
            testButtons
            #endif
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if log.printouts.isEmpty {
                        Text("nothing printed yet").quietWords()
                    }
                    ForEach(log.newestFirst) { slip in
                        slipView(slip, log: log)
                    }
                }
            }
        }
        .padding(8)
    }

    private func slipView(_ slip: Printout, log: PrinterLog) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text((log.isRead(slip.id) ? "  " : "● ") + "TRANSMISSION " + Self.threeDigits(slip.transmission))
                .printerSmall()
            if let live = player.slip, live.id == slip.id {
                LiveLines(slip: live, player: player)
            } else {
                ForEach(slip.lines.indices, id: \.self) { i in
                    Text(slip.lines[i].text).printerLine()
                }
            }
        }
        // The fade: the ink gets fainter with each app close, on paper that stays.
        .opacity(log.ink(slip.id))
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Look.paper)
        // Where one slip ends and the next begins.
        .overlay(alignment: .bottom) { Rectangle().fill(Look.ink.opacity(0.4)).frame(height: 1) }
        .contentShape(Rectangle())
        .onTapGesture { model.markRead(slip.id) }
    }

    /// 7 → "007".
    static func threeDigits(_ n: Int) -> String {
        String(repeating: "0", count: max(0, 3 - String(n).count)) + String(n)
    }

    #if DEBUG
    private var testButtons: some View {
        HStack(spacing: 8) {
            testButton("TEST PRINT (no cue)") { model.receive(Self.testPrintout(transmission: 1)) }
            testButton("TEST PRINT (cue)") {
                model.receive(Self.testPrintout(transmission: DeskTuning.cueFromTransmission))
            }
            testButton("TEST PRINT (LIVE)") {
                let now = Date().timeIntervalSince1970
                let standIn = Transmission.standIn
                let slip = standIn.printout(arrivedAt: now)
                player.play(standIn, slip: slip, now: now)
                model.receive(slip)
            }
        }
    }

    private func testButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).quietWords()
                .padding(.vertical, 6)
                .padding(.horizontal, 8)
                .overlay(Rectangle().stroke(Look.edge, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private static var testCount = 0

    /// A placeholder print-out for the test buttons. No story words.
    private static func testPrintout(transmission: Int) -> Printout {
        testCount += 1
        let now = Date().timeIntervalSince1970
        return Printout(id: "test-\(Int(now * 1000))-\(testCount)", transmission: transmission,
                        arrivedAtSeconds: now, lines: [PrintoutLine(text: "[PRINT-OUT TEXT: Evan]")])
    }
    #endif
}

/// The lines of the slip that's playing right now. Each line appears when the
/// tape reaches it and types out letter by letter, stamped with its time. The
/// line being heard has a mark beside it. Tap a line to hear from there again.
struct LiveLines: View {
    let slip: Printout
    let player: TransmissionPlayer

    var body: some View {
        Group {
            if let tape = player.tape {
                lines(tape)
            }
        }
        // Look at the tape several times a second while this slip is on screen.
        // Each look updates the tape, and that redraws these lines.
        .task {
            while !Task.isCancelled {
                player.advance(now: Date().timeIntervalSince1970)
                try? await Task.sleep(for: .seconds(1 / DeskTuning.printChecksPerSecond))
            }
        }
    }

    private func lines(_ tape: Tape) -> some View {
        let shown = LivePrint.shown(slip, through: tape.printedThroughSeconds,
                                    charsPerSecond: DeskTuning.printCharsPerSecond)
        let nowLine = LivePrint.nowLine(slip, at: tape.lastSeconds)
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(slip.lines.indices, id: \.self) { i in
                let at = slip.lines[i].atSeconds
                // Not reached yet: nothing on the paper.
                if at == nil || tape.printedThroughSeconds >= at! {
                    VStack(alignment: .leading, spacing: 0) {
                        Text((i == nowLine ? "▸ " : "  ") + (at.map(LivePrint.stamp) ?? "")).printerSmall()
                        Text(shown[i]).printerLine().padding(.bottom, 6)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if let at { player.jump(to: at, now: Date().timeIntervalSince1970) }
                    }
                }
            }
        }
    }
}

extension Text {
    /// Quiet words around the printer, not on the paper (its name, the test buttons).
    func quietWords() -> some View {
        self.font(Look.engraved).foregroundStyle(Look.quietLabel)
    }

    /// Small print on the paper: a slip's header, the time stamps.
    func printerSmall() -> some View {
        self.font(Look.printStamp).foregroundStyle(Look.ink)
    }

    /// A printed line.
    func printerLine() -> some View {
        self.font(Look.print)
            .foregroundStyle(Look.ink)
            .padding(.top, 4)
    }
}
