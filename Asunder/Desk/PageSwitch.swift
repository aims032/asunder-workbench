import SwiftUI
import AsunderCore

/// The pages you can switch between. The terminal will join them later.
enum Page {
    /// The whole bench: dial, analyzer, scope.
    case bench
    /// The bench turned into its hunting arrangement: a finer analyzer, the scope
    /// and the joystick (Asunder/Comb, Rack/RackView.swift).
    case comb
    /// The switchboard and the printer.
    case desk
}

/// PLACEHOLDER page switch: three words at the top, BENCH, COMB and DESK. How you
/// really move between screens (swipe, a button on the hardware, something
/// in the drawing) is still to be decided.
///
/// This is also where the "new print-out" cue shows: when the printer fires
/// its cue, DESK glows for DeskTuning.cueGlowSeconds and the cue sound plays
/// (silent for now). A small dot stays while anything is unread.
struct PageSwitch: View {
    @Binding var page: Page
    let printer: PrinterModel

    @State private var glowing = false
    @State private var glowEnds = Date.distantPast

    var body: some View {
        HStack(spacing: 8) {
            Button { page = .bench } label: {
                word("BENCH", color: page == .bench ? Self.current : Self.dim)
            }
            word("·", color: Self.dim)
            Button { page = .comb } label: {
                word("COMB", color: page == .comb ? Self.current : Self.dim)
            }
            word("·", color: Self.dim)
            Button { page = .desk } label: {
                word("DESK" + (printer.log.unreadCount > 0 ? " •" : ""),
                     color: glowing ? Self.glow : page == .desk ? Self.current : Self.dim)
            }
        }
        .buttonStyle(.plain)
        .padding(.top, 8)
        .onAppear {
            // Listen for the printer's cue.
            printer.onCue { printout in
                PrintoutCueSound.play(printout)
                glowing = true
                let ends = Date().addingTimeInterval(DeskTuning.cueGlowSeconds)
                glowEnds = ends
                DispatchQueue.main.asyncAfter(deadline: .now() + DeskTuning.cueGlowSeconds) {
                    // Only the latest cue's timer turns the glow off.
                    if glowEnds == ends { glowing = false }
                }
            }
        }
    }

    private func word(_ text: String, color: Color) -> some View {
        Text(text)
            .font(Look.engraved)
            .foregroundStyle(color)
            // The word is small, so what you can tap reaches past it (without
            // taking any room from the bench).
            .padding(.vertical, Self.reach)
            .contentShape(Rectangle())
            .padding(.vertical, -Self.reach)
    }

    private static let dim = Look.quietLabel
    private static let current = Look.label
    private static let glow = Look.lamp
    /// How far above and below each word a tap still counts, in points.
    private static let reach: CGFloat = 16
}

/// THE CUE'S SOUND: a placeholder that plays nothing.
///
/// Evan, Nov 23: the cue should be subtle, and it only matters about 30
/// transmissions in, so the sound is still to be chosen. When it is, it goes
/// here (most likely a short sound on the same audio engine as the static, so
/// it sits inside the radio's mix rather than on top of it). The printer
/// already calls this at the right moment.
enum PrintoutCueSound {
    static func play(_ printout: Printout) {
        // Intentionally silent for now.
    }
}
