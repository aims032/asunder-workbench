import SwiftUI
import AsunderCore

/// THE PHYSICIST'S RACK (Evan, Dec 24): the bench's parts, bolted in from top to
/// bottom, with blank plates over any empty slots.
///
/// Open it (the screw at the top of the bench) and it steps back to show its
/// rails, with the drawer of put-away parts under it. Then hold a part to
/// unscrew it, and drag it. RackModel has how that works; this file only turns
/// slots into points and touches into slots.
///
/// COMB is this same rack: the analyzer, scope and joystick glide and grow into
/// COMB's arrangement (Rack.forComb), and the dial's parts fade out under them.
///
/// The parts are the same live instruments in every state. They're drawn once
/// and only moved, so nothing restarts when you rearrange them.
struct RackView: View {
    let bench: Bench
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var model: RackModel { bench.rack }
    /// True while the bench is turned into COMB.
    private var isComb: Bool { bench.comb.isLaidOut }
    /// What's on screen when nothing is in your hand.
    private var rack: Rack { isComb ? model.rack.forComb : model.rack }
    /// How the parts move between the bench and COMB. They cut straight there if the
    /// phone is set to reduce motion.
    private var glide: Animation? {
        reduceMotion ? nil : .easeInOut(duration: CombTuning.glideSeconds)
    }

    /// True from the moment a finger comes down until it lifts. It goes back to
    /// false by itself even if iOS takes the touch away (a phone call, say).
    @GestureState private var isTouching = false
    /// This touch has been given to a part, or landed on nothing.
    @State private var touchBegan = false

    var body: some View {
        GeometryReader { geo in
            let layout = RackLayout(size: geo.size, isOpen: model.isOpen)
            ZStack(alignment: .topLeading) {
                rails(layout)
                gear(layout)
                    .accessibilityHidden(model.isOpen)
                if model.isOpen {
                    drawer(layout)
                    if let hand = model.hand, hand.isLifted, !hand.fromRack {
                        plateInHand(hand, layout)
                    }
                    touchLayer(layout)
                }
            }
            .animation(.easeInOut(duration: RackTuning.slideSeconds), value: model.isOpen)
            .animation(glide, value: isComb)
        }
    }

    // MARK: The parts

    /// One part on screen, and where: normally the slot it's in, or wherever your finger has it.
    private struct Shown: Identifiable {
        let gear: RackGear
        let top: Double
        let isLoose: Bool
        let isLifted: Bool
        var id: RackPart { gear.part }
    }

    private var shown: [Shown] {
        let hand = model.hand
        let held = hand.flatMap { $0.fromRack ? $0.gear : nil }
        var shown = (hand?.preview ?? rack).mounted
            // What's in your hand is drawn there, not in the rack.
            .filter { $0.gear != hand?.gear || hand?.isLifted != true }
            .map { Shown(gear: $0.gear, top: Double($0.top), isLoose: $0.gear == held, isLifted: false) }
        if let hand, hand.fromRack, hand.isLifted {
            shown.append(Shown(gear: hand.gear, top: hand.top, isLoose: true, isLifted: true))
        }
        return shown
    }

    /// The parts and the blank plates, drawn at full size and shrunk together while the rack is open.
    private func gear(_ layout: RackLayout) -> some View {
        ZStack(alignment: .top) {
            Color.clear
            if !model.isOpen {
                ForEach(rack.gaps, id: \.lowerBound) { gap in
                    BlankPlate()
                        .frame(height: layout.height(slots: gap.count))
                        .padding(.horizontal, 10)
                        .offset(y: layout.y(slot: Double(gap.lowerBound)))
                }
                .transition(.opacity)
            }
            ForEach(shown) { part in
                RackPartView(bench: bench, gear: part.gear, height: layout.height(slots: part.gear.slots),
                             rack: rack, isComb: isComb)
                    .padding(.horizontal, 10)
                    .opacity(model.isOpen && !part.isLifted ? RackTuning.openBrightness : 1)
                    // So nothing shows through a part that has no faceplate.
                    .background(Look.room)
                    .background { ears(part, layout) }
                    .rotationEffect(.degrees(part.isLifted ? RackTuning.liftTiltDegrees : 0))
                    .scaleEffect(part.isLifted ? RackTuning.liftScale : 1)
                    .offset(y: layout.y(slot: part.top))
                    // A lifted part sticks to the finger, and the others slide out of its
                    // way. With the rack closed, the only thing that moves them is COMB.
                    .animation(part.isLifted ? nil : model.isOpen ? .easeOut(duration: RackTuning.slideSeconds) : glide,
                               value: part.top)
                    // The dial's parts are at the back, so COMB's glide over them.
                    .zIndex(part.isLifted ? 2 : Rack.combParts.contains(part.gear.part) ? 1 : 0)
                    .transition(.opacity)
            }
        }
        .allowsHitTesting(!model.isOpen)
        .frame(width: layout.size.width, height: layout.size.height)
        .scaleEffect(layout.scale, anchor: .top)
    }

    /// The ears on both ends of a part. They only show while the rack is open:
    /// there's no room for them beside a full-size part.
    private func ears(_ part: Shown, _ layout: RackLayout) -> some View {
        HStack(spacing: 0) {
            ForEach(0..<2) { side in
                if side == 1 { Spacer(minLength: 0) }
                RackEar(isShort: part.gear.slots <= 2, isLoose: part.isLoose,
                        restingTurn: Double(part.gear.slots * 37 + side * 70))
                    .frame(width: RackLayout.earWidth)
            }
        }
        // They hang off the part's ends.
        .padding(.horizontal, 6 - RackLayout.earWidth)
        .opacity(model.isOpen ? 1 : 0)
    }

    // MARK: Behind the parts

    @ViewBuilder private func rails(_ layout: RackLayout) -> some View {
        if model.isOpen {
            HStack {
                RackRail().frame(width: 22)
                Spacer()
                RackRail().frame(width: 22)
            }
            .frame(width: layout.rackWidth + 2 * RackLayout.earWidth * layout.scale - 8,
                   height: layout.rackHeight)
            .frame(width: layout.size.width)
            .transition(.opacity)

            // Where the part in your hand would go.
            if let hand = model.hand, hand.isLifted, !hand.isOverDrawer, hand.shortfall == 0,
               let spot = hand.preview.mounted.first(where: { $0.gear == hand.gear }) {
                RoundedRectangle(cornerRadius: Look.faceplateCorner)
                    .stroke(Look.lamp, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    .frame(width: layout.rackWidth, height: layout.height(slots: spot.gear.slots) * layout.scale)
                    .frame(width: layout.size.width)
                    .offset(y: layout.y(slot: Double(spot.top)) * layout.scale)
            }
        }
    }

    // MARK: The drawer

    private func drawer(_ layout: RackLayout) -> some View {
        let plates = model.rack.drawer
        let hand = model.hand
        let isOver = hand?.isLifted == true && hand?.isOverDrawer == true
        return ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(Look.faceplate)
                .overlay(alignment: .top) {
                    Rectangle().fill(isOver ? Look.lamp : Look.hairline).frame(height: isOver ? 2 : 1)
                }
                // 60 more, to reach the bottom edge of the phone.
                .frame(height: layout.size.height - layout.drawerTop + 60)
                .offset(y: layout.drawerTop)
            HStack(spacing: 8) {
                Text(RackWords.drawer).foregroundStyle(Look.quietLabel)
                if let hand, hand.shortfall > 0 {
                    Text(RackWords.noRoom(hand.shortfall)).foregroundStyle(Look.lamp)
                }
            }
            .font(Look.engraved)
            .offset(x: RackLayout.drawerMargin, y: layout.drawerTop + 7)
            ForEach(Array(plates.enumerated()), id: \.element) { index, gear in
                let frame = layout.drawerPlate(index)
                let isHeld = hand?.gear == gear && hand?.fromRack == false
                GearPlate(gear: gear)
                    .frame(width: frame.width, height: frame.height)
                    .opacity(isHeld && hand?.isLifted == true ? 0.25 : 1)
                    .scaleEffect(isHeld ? RackTuning.liftScale : 1)
                    .offset(x: frame.minX, y: frame.minY)
                    .accessibilityElement(children: .combine)
                    .accessibilityAction(named: "Bolt it in") {
                        if !model.put(gear, at: 0) {
                            let short = model.rack.shortfall(for: gear)
                            AccessibilityNotification.Announcement(RackWords.noRoom(short)).post()
                        }
                    }
            }
        }
        .transition(.move(edge: .bottom))
    }

    /// Something out of the drawer, on its way to the rack.
    private func plateInHand(_ hand: RackModel.Hand, _ layout: RackLayout) -> some View {
        GearPlate(gear: hand.gear)
            .frame(width: layout.rackWidth, height: layout.height(slots: hand.gear.slots) * layout.scale)
            .opacity(0.9)
            .rotationEffect(.degrees(RackTuning.liftTiltDegrees))
            .frame(width: layout.size.width)
            .offset(y: layout.y(slot: hand.top) * layout.scale)
            .allowsHitTesting(false)
    }

    // MARK: Touch

    /// Lies over everything while the rack is open, so one gesture handles the
    /// rack and the drawer, and no instrument is played by accident.
    private func touchLayer(_ layout: RackLayout) -> some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            // What VoiceOver finds: each part, with what can be done to it.
            ForEach(model.rack.mounted, id: \.part) { part in
                Color.clear
                    .frame(height: layout.height(slots: part.gear.slots) * layout.scale)
                    .accessibilityElement()
                    .accessibilityLabel(RackWords.name(part.part))
                    .accessibilityAction(named: "Move up") { model.nudge(part.part, down: false) }
                    .accessibilityAction(named: "Move down") { model.nudge(part.part, down: true) }
                    .accessibilityAction(named: "Put in the drawer") { model.stow(part.part) }
                    .offset(y: layout.y(slot: Double(part.top)) * layout.scale)
            }
        }
        .contentShape(Rectangle())
        .gesture(
            // minimumDistance 0: the screws start turning the instant you touch it.
            DragGesture(minimumDistance: 0)
                .updating($isTouching) { _, isTouching, _ in isTouching = true }
                .onChanged { touch in
                    if !touchBegan {
                        touchBegan = true
                        begin(at: touch.startLocation, layout)
                    }
                    guard let hand = model.hand else { return }
                    let moved = hypot(touch.translation.width, touch.translation.height)
                    if hand.isLifted {
                        model.move(slotsDown: layout.slot(y: touch.location.y),
                                   overDrawer: touch.location.y > layout.drawerTop)
                    } else if moved > Self.slip {
                        model.cancel()  // the finger slid off before the screws were out
                    }
                }
                .onEnded { _ in end() }
        )
        // iOS took the touch away: there's no onEnded then.
        .onChange(of: isTouching) { _, touching in
            if !touching { end() }
        }
    }

    private func end() {
        touchBegan = false
        model.letGo()
    }

    /// How far a finger can slide while the screws turn, in points.
    private static let slip: CGFloat = 14

    /// Works out what the finger came down on, if anything.
    private func begin(at point: CGPoint, _ layout: RackLayout) {
        let slot = layout.slot(y: point.y)
        if point.y > layout.drawerTop {
            guard let index = model.rack.drawer.indices.first(where: { layout.drawerPlate($0).contains(point) })
            else { return }
            let gear = model.rack.drawer[index]
            // Held by its middle.
            let grab = Double(gear.slots) / 2
            model.touch(gear, fromRack: false, grab: grab, top: slot - grab)
        } else if let part = model.rack.mounted.first(where: { Double($0.top) <= slot && slot < Double($0.bottom) }) {
            model.touch(part.gear, fromRack: true, grab: slot - Double(part.top), top: Double(part.top))
        }
    }
}

/// Where things are on screen, in points.
struct RackLayout {
    /// The whole area under the page switch and the clock line.
    let size: CGSize
    let isOpen: Bool

    static let earWidth: CGFloat = 36
    static let drawerMargin: CGFloat = 16
    private static let drawerColumns = 5
    private static let drawerGap: CGFloat = 6

    /// How much smaller than life the rack is drawn.
    var scale: CGFloat { isOpen ? CGFloat(RackTuning.openScale) : 1 }
    var rackWidth: CGFloat { (size.width - 20) * scale }
    var rackHeight: CGFloat { size.height * scale }

    /// These two are at full size; multiply by `scale` for where they are on an open rack.
    func y(slot: Double) -> CGFloat { CGFloat(slot) * slotHeight + CGFloat(RackTuning.gap) / 2 }
    func height(slots: Int) -> CGFloat { max(0, CGFloat(slots) * slotHeight - CGFloat(RackTuning.gap)) }
    private var slotHeight: CGFloat { size.height / CGFloat(RackTuning.slots) }

    /// Which slot a touch is on, counted from the top of the rack.
    func slot(y: CGFloat) -> Double { Double(y / max(1, slotHeight * scale)) }

    var drawerTop: CGFloat { rackHeight + 6 }

    /// Where the drawer's plates lie: rows of five.
    func drawerPlate(_ index: Int) -> CGRect {
        let columns = CGFloat(Self.drawerColumns)
        let width = (size.width - 2 * Self.drawerMargin - (columns - 1) * Self.drawerGap) / columns
        let rowsTop = drawerTop + 26
        let height = max(0, (size.height - rowsTop - Self.drawerGap) / 2)
        return CGRect(x: Self.drawerMargin + CGFloat(index % Self.drawerColumns) * (width + Self.drawerGap),
                      y: rowsTop + CGFloat(index / Self.drawerColumns) * (height + Self.drawerGap),
                      width: width, height: height)
    }
}
