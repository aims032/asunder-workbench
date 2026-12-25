import SwiftUI

/// The app's screens: the bench (dial, analyzer, scope) and the desk
/// (switchboard, printer), with the placeholder page switch on top.
///
/// COMB isn't a screen of its own. It's the bench with its analyzer, scope and
/// joystick rearranged for finer hunting, so they glide from one to the other
/// (Rack/RackView.swift).
///
/// Both screens stay built the whole time; the one you're not on is only
/// hidden. That way the analyzer keeps its picture and the switchboard keeps
/// its cables when you flip between them.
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
                ContentView(bench: bench)
                    .opacity(page != .desk ? 1 : 0)
                    .allowsHitTesting(page != .desk)
                DeskScreen(bench: bench)
                    .opacity(page == .desk ? 1 : 0)
                    .allowsHitTesting(page == .desk)
            }
        }
        .onAppear {
            let shot = ProcessInfo.processInfo.environment["SHOT"] ?? ""
            bench.settings.stickSide = shot == "left" ? .left : .right
            if shot == "comb" || shot == "left" { page = .comb }
            if shot == "glide" { DispatchQueue.main.asyncAfter(deadline: .now() + 35) { page = .comb } }
        }
        .onChange(of: page, initial: true) { _, page in
            bench.turned(to: page)
        }
        .background(Look.room.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}

#Preview {
    Screens(bench: Bench())
}
