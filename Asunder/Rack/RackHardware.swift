import SwiftUI
import AsunderCore

// THE RACK'S OWN HARDWARE: ears, screws, rails, blank plates and the drawer's
// labels. All PLACEHOLDER drawings and PLACEHOLDER words: the look is Evan's
// artwork and the wording is Evan's to write.

/// The words on the rack.
enum RackWords {
    static let title = "REARRANGE"
    static let done = "DONE"
    static let asFound = "AS FOUND"
    static let drawer = "DRAWER"

    static func noRoom(_ slots: Int) -> String { "NEEDS \(slots) MORE SLOTS" }

    static func name(_ part: RackPart) -> String {
        switch part {
        case .analyzer: return "ANALYZER"
        case .scope: return "SCOPE"
        case .stick: return "JOYSTICK"
        case .frequency: return "FREQ"
        case .scales: return "SCALES"
        case .wheel: return "WHEEL"
        }
    }

    static func size(_ gear: RackGear) -> String {
        gear.size == .big ? (gear.part == .wheel ? "BIG" : "TALL") : "\(gear.slots) SLOTS"
    }
}

/// One slotted screw. `turn` is how far it's turned, in degrees.
struct Screw: View {
    var turn: Double = 0
    var size: CGFloat = 12

    var body: some View {
        Circle()
            .fill(Look.metal)
            .overlay(Rectangle().fill(Look.recess).frame(width: size * 0.8, height: size * 0.14))
            .frame(width: size, height: size)
            .rotationEffect(.degrees(turn))
    }
}

/// The metal strip at each end of a part, with a screw near its top and bottom
/// (or just one, on a short part).
struct RackEar: View {
    let isShort: Bool
    let isLoose: Bool
    /// So the slots of the screws don't all line up.
    let restingTurn: Double

    var body: some View {
        // Counterclockwise is out.
        let turn = restingTurn - (isLoose ? RackTuning.screwTurnDegrees : 0)
        VStack {
            Screw(turn: turn)
            if !isShort {
                Spacer(minLength: 0)
                Screw(turn: turn * 1.1 + 40)
            }
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Look.key, in: RoundedRectangle(cornerRadius: 2))
        .animation(.linear(duration: RackTuning.unscrewSeconds), value: isLoose)
    }
}

/// The upright behind the ears, with a hole for every slot.
struct RackRail: View {
    var body: some View {
        Canvas { context, size in
            let slot = size.height / CGFloat(RackTuning.slots)
            let hole = min(6, slot * 0.4)
            for k in 0..<RackTuning.slots {
                let middle = (CGFloat(k) + 0.5) * slot
                context.fill(Path(ellipseIn: CGRect(x: (size.width - hole) / 2, y: middle - hole / 2,
                                                    width: hole, height: hole)),
                             with: .color(Look.room))
            }
        }
        .background(Look.faceplate)
        .overlay(Rectangle().stroke(Look.hairline, lineWidth: 1))
    }
}

/// Covers slots with nothing in them.
struct BlankPlate: View {
    var body: some View {
        HStack {
            Screw(turn: 20)
            Spacer()
            Screw(turn: 65)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Look.faceplate, in: RoundedRectangle(cornerRadius: Look.keyCorner))
        .accessibilityHidden(true)
    }
}

/// A part as it's drawn in the drawer, or in your hand on its way out of it: a
/// plain plate with its name.
struct GearPlate: View {
    let gear: RackGear

    var body: some View {
        VStack(spacing: 2) {
            Text(RackWords.name(gear.part)).foregroundStyle(Look.label)
            Text(RackWords.size(gear)).foregroundStyle(Look.quietLabel)
        }
        .font(Look.engraved)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Look.key, in: RoundedRectangle(cornerRadius: Look.keyCorner))
        .overlay(RoundedRectangle(cornerRadius: Look.keyCorner).stroke(Look.edge, lineWidth: 1))
    }
}

/// Takes the page switch's place at the top while the rack is open.
struct RackBar: View {
    let model: RackModel

    var body: some View {
        ZStack {
            Text(RackWords.title).foregroundStyle(Look.label)
            HStack {
                word(RackWords.asFound, color: Look.quietLabel, action: model.resetAsFound)
                Spacer()
                word(RackWords.done, color: Look.lamp, action: model.close)
            }
            .padding(.horizontal, 30)
        }
        .font(Look.engraved)
        .padding(.top, 8)
    }

    /// The word is small, so what you can tap reaches past it.
    private func word(_ text: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .foregroundStyle(color)
                .padding(16)
                .contentShape(Rectangle())
                .padding(-16)
        }
        .buttonStyle(.plain)
    }
}
