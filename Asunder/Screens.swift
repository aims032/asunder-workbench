import SwiftUI

/// The app's two screens: the bench (dial, analyzer, scope) and the desk
/// (switchboard, printer), with the placeholder page switch on top.
///
/// Both screens stay built the whole time; the one you're not on is only
/// hidden. That way the analyzer keeps its picture and the switchboard keeps
/// its cables when you flip between them.
struct Screens: View {
    let bench: Bench
    @State private var page: Page = .bench

    var body: some View {
        VStack(spacing: 0) {
            PageSwitch(page: $page, printer: bench.printer)
            ZStack {
                ContentView(bench: bench)
                    .opacity(page == .bench ? 1 : 0)
                    .allowsHitTesting(page == .bench)
                DeskScreen(bench: bench)
                    .opacity(page == .desk ? 1 : 0)
                    .allowsHitTesting(page == .desk)
            }
        }
        // Tell the CLARITY gauge which page is showing: away from the bench
        // counts as not looking at the scope (ENTROPY falls).
        .onChange(of: page, initial: true) { _, page in
            bench.clarity.benchOnScreen = page == .bench
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}

#Preview {
    Screens(bench: Bench())
}
