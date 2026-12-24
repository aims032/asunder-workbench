import SwiftUI

/// The app's screens: the bench (dial, analyzer, scope), COMB (the same
/// analyzer and scope for finer hunting) and the desk (switchboard, printer,
/// tape deck), with the placeholder page switch on top.
///
/// The bench and the desk stay built the whole time; when you're not on one
/// it's only hidden. That way the analyzer keeps its picture and the switchboard keeps
/// its cables when you flip between them. COMB is built when you open it: what
/// it has to remember is kept in Bench, and there should only be one scope
/// drawing at a time.
struct Screens: View {
    let bench: Bench
    @State private var page: Page = .bench

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                // Only hidden while the rack is open, because it also listens for the printer's cue.
                PageSwitch(page: $page, printer: bench.printer)
                    .opacity(bench.rack.isOpen ? 0 : 1)
                    .allowsHitTesting(!bench.rack.isOpen)
                    .accessibilityHidden(bench.rack.isOpen)
                if bench.rack.isOpen { RackBar(model: bench.rack) }
            }
            ZStack {
                ContentView(bench: bench, drawsScope: page != .comb)
                    .opacity(page == .bench ? 1 : 0)
                    .allowsHitTesting(page == .bench)
                if page == .comb {
                    CombScreen(bench: bench)
                }
                DeskScreen(bench: bench)
                    .opacity(page == .desk ? 1 : 0)
                    .allowsHitTesting(page == .desk)
            }
        }
        .onChange(of: page, initial: true) { _, page in
            bench.turned(to: page)
        }
        // Tapping the recorder's notification opens the desk, where the recording is.
        .onChange(of: bench.recorder.pinger.taps, initial: true) { _, taps in
            guard taps > 0 else { return }
            // The rack's own bar covers the page switch, so bolt it shut first.
            if bench.rack.isOpen { bench.rack.close() }
            page = .desk
        }
        .background(Look.room.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}

#Preview {
    Screens(bench: Bench())
}
