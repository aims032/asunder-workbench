import SwiftUI
import AsunderCore

/// THE BENCH: the clock line, and under it the Physicist's rack with the bench's
/// parts in it (Rack/RackView.swift). How the rack is arranged out of the box is
/// Evan's layout of Dec 23 and 24; after that it's up to whoever finds it.
/// Plain drawings only: the real look is Evan's artwork in Phase 4.
struct ContentView: View {
    let bench: Bench
    /// False while the COMB page has the scope (Screens.swift).
    var drawsScope = true
    @Environment(\.scenePhase) private var scenePhase
    private let clock = AsunderClock()

    var body: some View {
        VStack(spacing: 0) {
            clockLine
                .overlay(alignment: .trailing) { rackScrew.offset(x: 34) }
                // While you rearrange the rack, only the rack shows.
                .opacity(bench.rack.isOpen ? 0 : 1)
                .allowsHitTesting(!bench.rack.isOpen)
                .accessibilityHidden(bench.rack.isOpen)
                .padding(.top, 4)
                .padding(.bottom, 6)

            RackView(bench: bench, drawsScope: drawsScope)
        }
        .background(Look.room)
        // The radio turns on when the app opens, and comes back on if something
        // (a call, another app's audio) stopped it while the app was away.
        // If it was turned off on purpose, it stays off until the dial is touched.
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { bench.audio.resumeIfOn() }
            // Leaving the screen: note ENTROPY and the time, so time away can count.
            if phase != .active { bench.clarity.save() }
        }
    }

    /// Opens the rack, to move its parts around. PLACEHOLDER: a lone screw at the
    /// end of the clock line. Where you open it from is Evan's to decide.
    private var rackScrew: some View {
        Button { bench.openRack() } label: {
            Screw(turn: 30)
                // The screw is small, so what you can tap reaches past it.
                .padding(16)
                .contentShape(Rectangle())
                .padding(-16)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Rearrange the rack")
    }

    /// "DAY 17 · WED · S · STILL", refreshed once a second.
    private var clockLine: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date
            let rule = clock.rule(at: now)
            let weekday = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"][clock.dayOfWeek(at: now)]
            Text("DAY \(clock.dayIndex(at: now)) · \(weekday) · \(rule.rawValue) · \(rule.isStill ? "STILL" : "MOVING")")
                .font(Look.engraved)
                .foregroundStyle(Look.quietLabel)
        }
    }
}
