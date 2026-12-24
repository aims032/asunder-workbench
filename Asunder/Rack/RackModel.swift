import Foundation
import Observation
import AsunderCore

/// THE LIVE RACK: what's bolted in where, and the part in your hand while you
/// rearrange it. The rules are in AsunderCore/Rack.swift, the feel numbers in
/// RackTuning. Everything here is counted in slots, not points; RackView knows
/// how big a slot is.
///
/// MOVING A PART: hold it, and its screws back out (a tick in the hand for each
/// part of a turn). Once they're out it lifts and follows your finger, and the
/// others slide out of its way. Let go and its screws turn back in. Let go
/// before the screws are out, and nothing has happened.
@Observable
final class RackModel {
    /// The rack as it's bolted together. Saved whenever it changes.
    private(set) var rack: Rack
    /// True while the rack is open to be rearranged.
    private(set) var isOpen = false
    /// What you're holding, or nil.
    private(set) var hand: Hand?

    struct Hand {
        let gear: RackGear
        /// Did it come out of the rack? (Otherwise, the drawer.)
        let fromRack: Bool
        /// How far below its top edge the finger is, in slots.
        let grab: Double
        /// Where its top edge is now, in slots from the top of the rack.
        var top: Double
        /// False while its screws are still turning.
        var isLifted = false
        var isOverDrawer = false
        /// The rack as it would be if you let go now.
        var preview: Rack
        /// How many slots short of fitting it is. 0 = it fits.
        var shortfall = 0
    }

    /// Called whenever the rack changes, so the bench knows what's on it.
    @ObservationIgnored var onChange: () -> Void = {}
    @ObservationIgnored private let haptics: Haptics
    @ObservationIgnored private let storage = RackStorage()
    @ObservationIgnored private var screwTimer: Timer?
    @ObservationIgnored private var ticksLeft = 0
    @ObservationIgnored private var whenScrewsStop: () -> Void = {}

    init(haptics: Haptics) {
        self.haptics = haptics
        rack = Rack.fromText(storage.load())
    }

    // MARK: Opening and closing

    func open() {
        isOpen = true
        haptics.tick()
    }

    func close() {
        cancel()
        isOpen = false
        haptics.tick()
    }

    /// Puts everything back how it was found.
    func resetAsFound() {
        cancel()
        haptics.tick()
        change(to: .asFound)
    }

    // MARK: Moving a part by hand

    /// A finger came down on this gear, `grab` slots below its top edge.
    func touch(_ gear: RackGear, fromRack: Bool, grab: Double, top: Double) {
        cancel()
        hand = Hand(gear: gear, fromRack: fromRack, grab: grab, top: top, preview: rack)
        turnScrews { [weak self] in self?.hand?.isLifted = true }
    }

    /// The finger is `slotsDown` slots below the top of the rack.
    func move(slotsDown: Double, overDrawer: Bool) {
        guard var hand, hand.isLifted else { return }
        hand.top = slotsDown - hand.grab
        hand.isOverDrawer = overDrawer
        hand.shortfall = 0
        let before = hand.preview
        if overDrawer {
            hand.preview = hand.fromRack ? rack.stowing(hand.gear.part) : rack
        } else if let placed = rack.placing(hand.gear, at: Int(hand.top.rounded())) {
            hand.preview = placed
        } else {
            hand.preview = rack
            hand.shortfall = rack.shortfall(for: hand.gear)
        }
        // A soft tick each time it lines up with other holes.
        if hand.preview != before { haptics.tick(strength: 0.2) }
        self.hand = hand
    }

    /// The finger lifted: bolt it in where it is, or put it in the drawer.
    func letGo() {
        guard let hand else { return }
        guard hand.isLifted else { return cancel() }
        let isBoltedIn = hand.preview.size(of: hand.gear.part) == hand.gear.size
        self.hand = nil
        change(to: hand.preview)
        if isBoltedIn { turnScrews {} } else { haptics.tick(strength: 0.6) }
    }

    /// Leaves everything as it was.
    func cancel() {
        screwTimer?.invalidate()
        screwTimer = nil
        hand = nil
    }

    // MARK: Moving a part by name (VoiceOver, which can't hold and drag)

    /// Moves a part one step up or down.
    func nudge(_ part: RackPart, down: Bool) {
        cancel()
        change(to: rack.nudging(part, down: down))
        haptics.tick()
    }

    /// Bolts in something from the drawer. Gives back false if there isn't room.
    @discardableResult
    func put(_ gear: RackGear, at top: Int) -> Bool {
        cancel()
        guard let placed = rack.placing(gear, at: top) else { return false }
        change(to: placed)
        haptics.tick()
        return true
    }

    func stow(_ part: RackPart) {
        cancel()
        change(to: rack.stowing(part))
        haptics.tick()
    }

    // MARK: Private

    private func change(to next: Rack) {
        guard next != rack else { return }
        rack = next
        storage.save(next.toText())
        onChange()
    }

    /// Ticks while the screws turn, then a firm one when they're done.
    private func turnScrews(then done: @escaping () -> Void) {
        screwTimer?.invalidate()
        ticksLeft = RackTuning.screwTicks
        whenScrewsStop = done
        let timer = Timer(timeInterval: RackTuning.unscrewSeconds / Double(RackTuning.screwTicks),
                          repeats: true) { [weak self] _ in self?.screwTick() }
        // "common" so it keeps ticking while a finger is down.
        RunLoop.main.add(timer, forMode: .common)
        screwTimer = timer
    }

    private func screwTick() {
        ticksLeft -= 1
        guard ticksLeft <= 0 else { return haptics.tick(strength: Float(RackTuning.screwTickStrength)) }
        screwTimer?.invalidate()
        haptics.tick()
        whenScrewsStop()
    }
}

/// Where the rack is kept between sessions: one small file in the app's own
/// documents folder (the same way the markers are kept).
struct RackStorage {
    var file: URL = URL.documentsDirectory.appending(path: "rack.json")

    func load() -> String? {
        try? String(contentsOf: file, encoding: .utf8)
    }

    func save(_ text: String) {
        // Nothing to do if it fails: the rack just isn't remembered this time.
        try? text.write(to: file, atomically: true, encoding: .utf8)
    }
}
