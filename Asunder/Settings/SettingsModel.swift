import Foundation
import Observation

/// Which side of the phone the joystick is on.
enum StickSide: String, CaseIterable {
    case left, right
}

/// WHAT'S CHOSEN ON THE SETTINGS PAGE. Saved on the phone as soon as it changes.
///
/// To add a setting: give it a property here, saved the same way, and a row in
/// SettingsView.
@Observable
final class SettingsModel {
    /// The joystick's side (Evan, Dec 25: for left- and right-handed people). It's
    /// the same on the bench and on COMB. The rack decides how high up it is.
    var stickSide: StickSide {
        didSet { UserDefaults.standard.set(stickSide.rawValue, forKey: Self.stickSideKey) }
    }

    /// The name it's saved under on the phone.
    private static let stickSideKey = "joystickSide"

    init() {
        // The right, until someone chooses.
        stickSide = UserDefaults.standard.string(forKey: Self.stickSideKey).flatMap(StickSide.init) ?? .right
    }
}
