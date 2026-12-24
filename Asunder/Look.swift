import SwiftUI
import AsunderCore

/// THE LOOK: every color, text style and corner in the app, in one place.
/// Change a value here and it changes on every screen.
///
/// What Tuning.swift is for feel, this file is for looks. The design system page
/// shows the same names; if the two ever differ, this file wins and the page
/// gets corrected.
///
/// Apart from the paper and ink, these are PLACEHOLDER values. Evan picks the
/// real ones, and his artwork covers most of them later (docs/Color.md).
///
/// Two rules:
///   - Amber means lit. A lamp, a lit key or a mark on the band can be amber.
///     A label can't, unless it's lit.
///   - Nothing is lettered smaller than 11 points.
enum Look {

    // MARK: Materials

    /// The dark behind the bench.
    static let room = Color(hex: 0x000000)
    /// The front of each instrument. Cream in the end.
    static let faceplate = Color(hex: 0x1c1e20)
    /// Keys, switches and the wheel.
    static let key = Color(hex: 0x2e3134)
    /// Anything sunk into a surface: the joystick's well, a gauge's slot, a jack's hole.
    static let recess = Color(hex: 0x161819)
    /// Rims and darker metal, like the ring around a jack.
    static let edge = Color(hex: 0x5a5e62)
    /// Bright metal: the middle of the joystick's head, plugs.
    static let metal = Color(hex: 0x8e9499)
    /// The instruments' screens when nothing is drawn on them.
    static let glass = Color(hex: 0x07090a)
    /// Faint lines: the grid on the analyzer's glass, dividers between areas.
    static let hairline = Color(hex: 0x2c3236)
    /// Printouts. The brand system's Foolscap.
    static let paper = Color(hex: 0xe8d8b0)

    // MARK: Light

    /// Amber light: lamps, lit keys, marks on the band.
    static let lamp = Color(hex: 0xffb020)
    /// The analyzer's trace. (Its history picture is colored in SpectrogramPicture.)
    static let analyzerGlow = Color(hex: 0xffc23d)
    /// The scope's beam. The value is ScopeTuning.xyColor in Tuning.swift,
    /// beside the numbers for how the beam glows.
    static let scopeGlow = Color(hexString: ScopeTuning.xyColor)
    /// The brightest point of the scope's beam.
    static let scopeSpot = Color(hex: 0xeafff2)
    /// The lit digits in the frequency window. Amber, like the lamps.
    static let readoutGlow = lamp
    /// The white pointer: where you are on the band, or where a plug will land.
    static let needle = Color(hex: 0xffffff)

    // MARK: Lettering colors

    /// Names printed on the hardware, and the main numbers on a screen.
    static let label = Color(hex: 0xd9d9d9)
    /// Settings, units and anything less important than a name.
    static let quietLabel = Color(hex: 0x9aa1a6)
    /// Print on the paper. The brand system's Scorch.
    static let ink = Color(hex: 0x4a2e08)

    // MARK: Lettering

    /// How tall the digits in the frequency window are, in points. They're drawn,
    /// not lettered in a font (Dial/ReadoutWindow.swift).
    static let digitHeight: CGFloat = 30
    /// The same digits on the COMB page's glass, where they're the only readout.
    static let combDigitHeight: CGFloat = 38
    /// Names and settings on keys, switches, lamps and gauges.
    static let engraved = Font.system(size: 11, design: .monospaced)
    /// Numbers and words on the glass of a screen, and on the band's scales.
    static let screen = Font.system(size: 11, design: .monospaced)
    /// A printed line, and the smaller stamps and headers around it.
    /// Courier Prime, the brand system's typewriter face (Asunder/Fonts).
    static let print = Font.custom("CourierPrime-Regular", fixedSize: 13)
    static let printStamp = Font.custom("CourierPrime-Regular", fixedSize: 11)

    // MARK: Shapes

    /// How round the corners are, in points: keys and small plates, faceplates,
    /// and the scope with its rounded tube.
    static let keyCorner: CGFloat = 4
    static let faceplateCorner: CGFloat = 8
    static let tubeCorner: CGFloat = 14
    /// How wide every lamp is.
    static let lampSize: CGFloat = 9
    /// The least height of anything you tap, so a thumb can't miss it.
    static let touchHeight: CGFloat = 44

    // MARK: States

    /// How bright a lamp looks when it's off (0 = invisible, 1 = lit).
    static let lampOff = 0.15
    /// How visible a digit's unlit bars are (0 = invisible, 1 = as bright as lit),
    /// and how strong the glow around the lit ones is (0 = none).
    static let digitUnlit = 0.08
    static let digitGlow = 0.6
    /// How much a key darkens while your finger is on it (0 = not at all, 1 = black).
    static let pressedDarken = 0.25
}

extension Color {
    /// A color from a web-style hex number: Color(hex: 0xffc23d).
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xff) / 255,
                  green: Double((hex >> 8) & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255,
                  opacity: opacity)
    }
}
