import XCTest
@testable import AsunderCore

/// The Physicist's rack: which parts are bolted in, where, and what's in the drawer.
final class RackTests: XCTestCase {
    private let asFound = Rack.asFound

    /// "analyzer@0 scope@8 ...", to compare whole racks at a glance.
    private func text(_ rack: Rack?) -> String {
        guard let rack else { return "no room" }
        return rack.mounted.map { "\($0.part.rawValue)\($0.size == .big ? "+" : "")@\($0.top)" }
            .joined(separator: " ")
    }

    /// Nothing hangs off the rack, and no two parts share a slot.
    private func assertFits(_ rack: Rack, _ message: String) {
        var next = 0
        for gear in rack.mounted {
            XCTAssertGreaterThanOrEqual(gear.top, next, message)
            next = gear.bottom
        }
        XCTAssertLessThanOrEqual(next, RackTuning.slots, message)
    }

    // MARK: As found

    func testAsFoundIsTheBenchInItsUsualOrderWithNoGaps() {
        XCTAssertEqual(text(asFound), "analyzer@0 scope@8 stick@13 frequency@17 scales@19 wheel@22")
        XCTAssertEqual(asFound.gaps, [])
    }

    func testTheDrawerHoldsEverythingThatIsNotBoltedIn() {
        XCTAssertEqual(asFound.drawer, [RackGear(.analyzer, .big), RackGear(.scope, .big), RackGear(.wheel, .big)])
        XCTAssertTrue(asFound.stowing(.scales).drawer.contains(RackGear(.scales)))
    }

    // MARK: Moving parts

    func testDroppingAPartOnFreeSlotsLeavesTheOthersAlone() {
        let roomy = asFound.stowing(.scope)
        XCTAssertEqual(text(roomy.placing(RackGear(.wheel), at: 9)),
                       "analyzer@0 wheel@9 stick@13 frequency@17 scales@19")
    }

    func testMovingAPartPastAnotherTradesTheirOrder() {
        XCTAssertEqual(text(asFound.placing(RackGear(.wheel), at: 0)),
                       "wheel@0 analyzer@2 scope@10 stick@15 frequency@19 scales@21")
    }

    func testAPartPushesOthersOnlyAsFarAsItMust() {
        let roomy = asFound.stowing(.scope)  // slots 8 to 13 are free
        // The scales land half over the joystick, whose middle is lower: it moves down.
        XCTAssertEqual(text(roomy.stowing(.wheel).placing(RackGear(.scales), at: 11)),
                       "analyzer@0 scales@11 stick@14 frequency@18")
    }

    func testADropOffTheEndLandsAtTheEnd() {
        let roomy = asFound.stowing(.scope).stowing(.scales)
        XCTAssertEqual(roomy.placing(RackGear(.analyzer), at: 99)?.mounted.last?.bottom, RackTuning.slots)
        XCTAssertEqual(roomy.placing(RackGear(.wheel), at: -5)?.mounted.first?.top, 0)
    }

    func testDroppingAPartWhereItAlreadyIsChangesNothing() {
        for gear in asFound.mounted {
            XCTAssertEqual(asFound.placing(gear.gear, at: gear.top), asFound)
        }
    }

    func testNudgingInAFullRackTradesPlacesWithTheNeighbor() {
        XCTAssertEqual(text(asFound.nudging(.analyzer, down: true)),
                       "scope@0 analyzer@5 stick@13 frequency@17 scales@19 wheel@22")
        // Every part, both ways: exactly one step along, or nothing at the ends.
        let order = asFound.mounted.map(\.part)
        for (i, part) in order.enumerated() {
            for down in [true, false] {
                let next = asFound.nudging(part, down: down).mounted.map(\.part)
                let expected = max(0, min(order.count - 1, i + (down ? 1 : -1)))
                XCTAssertEqual(next.firstIndex(of: part), expected, "\(part) down: \(down)")
            }
        }
    }

    func testNudgingBesideFreeSlotsMovesOneSlot() {
        XCTAssertEqual(text(asFound.stowing(.scope).nudging(.analyzer, down: true)),
                       "analyzer@1 stick@13 frequency@17 scales@19 wheel@22")
    }

    // MARK: Sizes and room

    func testTheBigOneTakesTheRegularOnesPlace() {
        let rack = asFound.stowing(.analyzer).placing(RackGear(.scope, .big), at: 0)
        XCTAssertEqual(rack?.mounted.filter { $0.part == .scope }.count, 1)
        XCTAssertEqual(rack?.size(of: .scope), .big)
        XCTAssertEqual(rack?.drawer.contains(RackGear(.scope)), true)
    }

    func testAPartThatDoesNotFitIsRefusedAndSaysByHowMuch() {
        XCTAssertNil(asFound.placing(RackGear(.analyzer, .big), at: 0))
        XCTAssertEqual(asFound.shortfall(for: RackGear(.analyzer, .big)), 4)
        XCTAssertEqual(asFound.stowing(.scales).shortfall(for: RackGear(.wheel, .big)), 0)
    }

    func testEveryPartFitsWhereverItIsDropped() {
        // Every rack that's one part short, every part, every drop: always tidy or refused.
        for stowed in RackPart.allCases {
            let rack = asFound.stowing(stowed)
            for gear in rack.drawer + rack.mounted.map(\.gear) {
                for top in -2...26 {
                    let placed = rack.placing(gear, at: top)
                    XCTAssertEqual(placed == nil, rack.shortfall(for: gear) > 0)
                    if let placed {
                        assertFits(placed, "\(gear) at \(top) without \(stowed)")
                        XCTAssertEqual(placed.size(of: gear.part), gear.size)
                    }
                }
            }
        }
    }

    // MARK: Blank plates

    func testBlankPlatesFillTheGaps() {
        XCTAssertEqual(asFound.stowing(.scope).gaps, [8..<13])
        XCTAssertEqual(asFound.stowing(.analyzer).stowing(.wheel).gaps, [0..<8, 22..<24])
        XCTAssertEqual(asFound.stowing(.scope).stowing(.stick).gaps, [8..<17])
    }

    // MARK: Which controls go where

    func testAsFoundTheScopesKeysAreBesideTheJoystickAndItsSwitchIsByTheFrequency() {
        XCTAssertEqual(asFound.stickPanel, .scopeKeys)
        XCTAssertFalse(asFound.gaugeBesideScope)
        XCTAssertTrue(asFound.switchBesideFrequency)
    }

    func testTheBigScopeCarriesItsOwnGauge() {
        let rack = asFound.stowing(.analyzer).placing(RackGear(.scope, .big), at: 0)!
        XCTAssertEqual(rack.stickPanel, .switchKeys)
        XCTAssertTrue(rack.gaugeBesideScope)
        XCTAssertFalse(rack.switchBesideFrequency)
    }

    func testTheJoysticksSwitchIsAlwaysOnTheRackExactlyOnceWhileTheJoystickIs() {
        for a in RackPart.allCases {
            for b in RackPart.allCases {
                let rack = asFound.stowing(a).stowing(b)
                let byStick = rack.stickPanel == .switchKeys
                let count = (byStick ? 1 : 0) + (rack.switchBesideFrequency ? 1 : 0)
                XCTAssertEqual(count, rack.size(of: .stick) == nil ? 0 : 1, "without \(a) and \(b)")
            }
        }
    }

    func testTheGaugeIsAlwaysOnTheRackExactlyOnceWhileTheScopeIs() {
        for a in RackPart.allCases {
            for b in RackPart.allCases {
                let rack = asFound.stowing(a).stowing(b)
                let count = (rack.stickPanel == .scopeKeys ? 1 : 0) + (rack.gaugeBesideScope ? 1 : 0)
                XCTAssertEqual(count, rack.size(of: .scope) == nil ? 0 : 1, "without \(a) and \(b)")
            }
        }
    }

    func testTheScopeKeepsItsKeysWhenTheJoystickIsPutAway() {
        XCTAssertFalse(asFound.keysUnderScope)
        XCTAssertTrue(asFound.stowing(.stick).keysUnderScope)
        XCTAssertFalse(asFound.stowing(.stick).stowing(.scope).keysUnderScope)
    }

    // MARK: COMB

    func testCombIsTheSameThreePartsWithBigScreensAndNoGaps() {
        let comb = asFound.forComb
        XCTAssertEqual(comb.mounted.map(\.gear),
                       [RackGear(.analyzer, .big), RackGear(.scope, .big), RackGear(.stick)])
        XCTAssertTrue(comb.gaps.isEmpty, "the sizes in RackTuning should fill the rack")
        XCTAssertLessThanOrEqual(comb.mounted.last!.bottom, RackTuning.slots)
        // The gauge goes beside the screen, and the joystick's switch takes its place.
        XCTAssertEqual(comb.stickPanel, .switchKeys)
        XCTAssertTrue(comb.gaugeBesideScope)
    }

    func testCombKeepsYourOrder() {
        // The joystick moved to the bottom of the bench: it's in the same slots on COMB.
        let low = asFound.placing(RackGear(.stick), at: RackTuning.slots)!
        XCTAssertEqual(low.forComb.mounted.last, low.mounted.last)
        // And at the top.
        let high = asFound.placing(RackGear(.stick), at: 0)!
        XCTAssertEqual(high.forComb.mounted.first, high.mounted.first)
    }

    func testCombHasItsPartsEvenWhenTheyreInYourDrawer() {
        for part in RackPart.allCases {
            XCTAssertEqual(asFound.stowing(part).forComb, asFound.forComb, "without \(part)")
        }
    }

    // MARK: Saving

    func testARackComesBackFromItsText() {
        let rack = asFound.stowing(.analyzer).placing(RackGear(.scope, .big), at: 3)!
        XCTAssertEqual(Rack.fromText(rack.toText()), rack)
        let empty = RackPart.allCases.reduce(asFound) { $0.stowing($1) }
        XCTAssertEqual(Rack.fromText(empty.toText()), empty)
    }

    func testDamagedTextGivesTheRackAsFound() {
        XCTAssertEqual(Rack.fromText(nil), asFound)
        XCTAssertEqual(Rack.fromText("not a rack"), asFound)
        // Two parts in the same slots, one off the end, one part twice, a size that doesn't exist.
        for bad in [
            #"[{"part":"scope","size":"regular","top":0},{"part":"wheel","size":"regular","top":1}]"#,
            #"[{"part":"scope","size":"regular","top":22}]"#,
            #"[{"part":"scope","size":"regular","top":-1}]"#,
            #"[{"part":"wheel","size":"regular","top":0},{"part":"wheel","size":"big","top":8}]"#,
            #"[{"part":"scales","size":"big","top":0}]"#,
        ] {
            XCTAssertEqual(Rack.fromText(bad), asFound, bad)
        }
    }
}
