import Foundation

// THE PHYSICIST'S RACK (Evan, Dec 24): the bench's parts are gear bolted into a
// rack, and whoever finds it can rearrange them.
//
//   - The rack is a column of slots (RackTuning.slots). Every part takes up a
//     few whole slots, the way studio gear takes up rack units.
//   - A part you don't want goes in the drawer. The analyzer, scope and wheel
//     also come in a big size, and the drawer holds whichever one isn't in use.
//   - Drop a part and the others make room, moving no further than they have to.
//     If there isn't enough room for it, it doesn't go in: put something away first.
//   - AS FOUND is how the rack was when it was found: the usual bench.
//
// No drawing here: just what's where. The screens are in Asunder/Rack, and the
// sizes and feel numbers are RackTuning in Tuning.swift.

/// The parts that can be bolted in.
public enum RackPart: String, Codable, CaseIterable {
    case analyzer, scope
    /// The joystick, with the keys beside it.
    case stick
    /// The frequency window, with MUTE.
    case frequency
    /// The two printed scales.
    case scales
    case wheel
}

public enum RackSize: String, Codable {
    case regular, big
}

/// One thing you can bolt in: a part, in one of its sizes.
public struct RackGear: Hashable {
    public let part: RackPart
    public let size: RackSize

    public init(_ part: RackPart, _ size: RackSize = .regular) {
        self.part = part
        self.size = size
    }

    /// How many slots it takes up. nil if the part doesn't come in this size.
    public var slotsIfMade: Int? {
        (size == .big ? RackTuning.bigSlots : RackTuning.regularSlots)[part]
    }
    /// The same, for gear that's known to exist.
    public var slots: Int { slotsIfMade ?? 0 }

    /// Everything there is, regular sizes first.
    public static let all: [RackGear] =
        (RackPart.allCases.map { RackGear($0) } + RackPart.allCases.map { RackGear($0, .big) })
        .filter { $0.slotsIfMade != nil }
}

/// A part bolted into the rack.
public struct MountedGear: Codable, Equatable {
    public let part: RackPart
    public let size: RackSize
    /// The slot its top edge is in, counted from 0 at the top of the rack.
    public let top: Int

    public init(_ gear: RackGear, top: Int) {
        part = gear.part
        size = gear.size
        self.top = top
    }

    public var gear: RackGear { RackGear(part, size) }
    /// The first slot below it.
    public var bottom: Int { top + gear.slots }
}

/// The whole rack.
public struct Rack: Equatable {
    /// What's bolted in, top to bottom. Never overlapping, never off the end.
    public private(set) var mounted: [MountedGear]

    /// How the rack was found: every part in its regular size, no gaps.
    public static let asFound: Rack = {
        var top = 0
        return Rack(mounted: RackPart.allCases.map { part in
            let gear = RackGear(part)
            defer { top += gear.slots }
            return MountedGear(gear, top: top)
        })
    }()

    // MARK: What's where

    /// Which size of this part is bolted in, or nil if it's in the drawer.
    public func size(of part: RackPart) -> RackSize? {
        mounted.first { $0.part == part }?.size
    }

    /// Everything that isn't bolted in.
    public var drawer: [RackGear] {
        RackGear.all.filter { gear in !mounted.contains { $0.gear == gear } }
    }

    /// The empty stretches of slots. Each gets a blank plate.
    public var gaps: [Range<Int>] {
        var gaps: [Range<Int>] = []
        var next = 0
        for gear in mounted {
            if gear.top > next { gaps.append(next..<gear.top) }
            next = gear.bottom
        }
        if next < RackTuning.slots { gaps.append(next..<RackTuning.slots) }
        return gaps
    }

    // MARK: Rearranging

    /// The rack with this part put away in the drawer.
    public func stowing(_ part: RackPart) -> Rack {
        Rack(mounted: mounted.filter { $0.part != part })
    }

    /// How many more slots would have to be free for this to fit. 0 = it fits.
    /// (The other size of the same part comes out first, so its slots count as free.)
    public func shortfall(for gear: RackGear) -> Int {
        let taken = stowing(gear.part).mounted.reduce(0) { $0 + $1.gear.slots }
        return max(0, taken + gear.slots - RackTuning.slots)
    }

    /// The rack with this gear dropped in with its top edge at slot `wanted`, and
    /// the others moved out of its way. nil if there isn't room for it.
    public func placing(_ gear: RackGear, at wanted: Int) -> Rack? {
        guard shortfall(for: gear) == 0 else { return nil }
        let others = stowing(gear.part).mounted
        let lowest = RackTuning.slots - gear.slots
        let drop = max(0, min(lowest, wanted))

        // WHO GOES ABOVE IT, AND WHO BELOW. Another part goes above if its middle is
        // above a point on the dropped one. That point is its top edge at the top of
        // the rack and slides to its bottom edge at the bottom of the rack, so even
        // the tallest part can be dropped past the smallest one at either end.
        let point = Double(drop) + Double(gear.slots) * Double(drop) / Double(max(1, lowest))
        var above = others.filter { Double($0.top + $0.bottom) / 2 < point }
        var below = others.filter { Double($0.top + $0.bottom) / 2 >= point }

        // Leave enough room for each group on its own side.
        let top = max(Self.slots(above), min(lowest - Self.slots(below), drop))

        // Going up from the drop, push each one up only if it's in the way. That can
        // push the highest ones off the top, so then come back down and fix those.
        var limit = top
        for i in above.indices.reversed() {
            above[i] = MountedGear(above[i].gear, top: min(above[i].top, limit - above[i].gear.slots))
            limit = above[i].top
        }
        limit = 0
        for i in above.indices {
            above[i] = MountedGear(above[i].gear, top: max(above[i].top, limit))
            limit = above[i].bottom
        }

        // The same going down, then back up from the bottom.
        limit = top + gear.slots
        for i in below.indices {
            below[i] = MountedGear(below[i].gear, top: max(below[i].top, limit))
            limit = below[i].bottom
        }
        limit = RackTuning.slots
        for i in below.indices.reversed() {
            below[i] = MountedGear(below[i].gear, top: min(below[i].top, limit - below[i].gear.slots))
            limit = below[i].top
        }
        return Rack(mounted: above + [MountedGear(gear, top: top)] + below)
    }

    /// The rack with this part moved the smallest step up or down that changes
    /// anything: one slot if there's room, or past its neighbor if there isn't.
    /// (For VoiceOver, which can't drag.) At the end of the rack it stays put.
    public func nudging(_ part: RackPart, down: Bool) -> Rack {
        guard let here = mounted.first(where: { $0.part == part }) else { return self }
        for step in 1...RackTuning.slots {
            if let moved = placing(here.gear, at: here.top + (down ? step : -step)), moved != self {
                return moved
            }
        }
        return self
    }

    // MARK: COMB

    /// The parts COMB uses, in the order they were found.
    public static let combParts: [RackPart] = [.analyzer, .scope, .stick]

    /// The rack as COMB shows it: the same analyzer, scope and joystick, in the
    /// order you have them on the bench, with the two screens in their big sizes.
    /// The dial's parts step aside. Something COMB needs that's in your drawer comes
    /// out for it, and then they're in the order they were found.
    /// It's only a way of showing the rack. Your own arrangement isn't changed.
    public var forComb: Rack {
        let yours = mounted.map(\.part).filter(Self.combParts.contains)
        var top = 0
        return Rack(mounted: (yours.count == Self.combParts.count ? yours : Self.combParts).map { part in
            let big = RackGear(part, .big)
            let gear = big.slotsIfMade == nil ? RackGear(part) : big
            defer { top += gear.slots }
            return MountedGear(gear, top: top)
        })
    }

    private static func slots(_ gear: [MountedGear]) -> Int { gear.reduce(0) { $0 + $1.gear.slots } }

    // MARK: Which controls go where

    // Some controls belong to one instrument but sit on another's plate (as found,
    // the scope's keys are beside the joystick). When their neighbor is put away or
    // comes in its big size, they move, so nothing you need gets lost.

    /// What's on the plate around the joystick.
    public enum StickPanel {
        /// As found: the scope's four keys, the gauge, the joystick.
        case scopeKeys
        /// The same, with the joystick's two switch keys where the gauge was (as on
        /// COMB). For when the scope has the gauge beside its screen, or the frequency
        /// window, which has the other switch, is in the drawer.
        case switchKeys
    }

    /// nil if the joystick is in the drawer.
    public var stickPanel: StickPanel? {
        guard size(of: .stick) != nil else { return nil }
        return size(of: .scope) == .regular && size(of: .frequency) != nil ? .scopeKeys : .switchKeys
    }

    /// Is the CLARITY gauge beside the scope's screen? Otherwise it's by the joystick.
    public var gaugeBesideScope: Bool { size(of: .scope) != nil && stickPanel != .scopeKeys }

    /// Are the scope's keys in a row under its screen? Only when the joystick, whose
    /// plate they're normally on, is in the drawer.
    public var keysUnderScope: Bool { size(of: .scope) != nil && size(of: .stick) == nil }

    /// Is the joystick's ANLZ / SCOPE switch beside the frequency window?
    public var switchBesideFrequency: Bool { stickPanel == .scopeKeys }

    // MARK: Saving

    /// The rack as text, for the app to save.
    public func toText() -> String {
        let data = (try? JSONEncoder().encode(mounted)) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }

    /// The rack back from saved text. Text that's missing or damaged, or a rack that
    /// couldn't exist (say, because a part's size changed since), gives AS FOUND.
    public static func fromText(_ text: String?) -> Rack {
        guard let text,
              let saved = try? JSONDecoder().decode([MountedGear].self, from: Data(text.utf8)) else {
            return asFound
        }
        let mounted = saved.sorted { $0.top < $1.top }
        var next = 0
        for gear in mounted {
            guard gear.gear.slotsIfMade != nil, gear.top >= next else { return asFound }
            next = gear.bottom
        }
        guard next <= RackTuning.slots, Set(mounted.map(\.part)).count == mounted.count else { return asFound }
        return Rack(mounted: mounted)
    }
}
