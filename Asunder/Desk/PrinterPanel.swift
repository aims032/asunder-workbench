import SwiftUI
import AsunderCore

/// PLACEHOLDER printer: the roll of print-outs, newest at the top, as plain
/// text. Tapping a slip marks it read; what tapping a LINE does is still Open.
/// No paper look, no printing animation yet (Phase 4 / Evan's art).
/// Slips do fade: each one is drawn fainter the more times the app has closed.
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
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(Color(hex: 0x8e8e93))
            #if DEBUG
            testButtons
            #endif
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if log.printouts.isEmpty {
                        Text("nothing printed yet").printerSmall()
                    }
                    ForEach(log.newestFirst) { slip in
                        slipView(slip, log: log)
                    }
                }
            }
        }
        .padding(12)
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
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) { Rectangle().fill(Color(hex: 0x2a2a2a)).frame(height: 1) }
        // The fade: the whole slip gets fainter with each app close.
        .opacity(log.ink(slip.id))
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
            Text(title).printerSmall()
                .padding(.vertical, 6)
                .padding(.horizontal, 8)
                .overlay(Rectangle().stroke(Color(hex: 0x5c5c5c), lineWidth: 1))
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
    /// The printer's small gray lettering (headers, stamps, buttons).
    func printerSmall() -> some View {
        self.font(.system(size: 10, design: .monospaced)).foregroundStyle(Color(hex: 0x8e8e93))
    }

    /// A printed line.
    func printerLine() -> some View {
        self.font(.system(size: 13, design: .monospaced))
            .foregroundStyle(Color(hex: 0xd6d6d6))
            .padding(.top, 4)
    }
}
