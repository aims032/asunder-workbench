import Foundation
import Observation
import UserNotifications

/// THE PING: the notification that says the recorder caught something.
///
/// It's set the moment REC is armed, for the moment the pass will end. The
/// phone already knows when that is (the band runs on the clock), so iOS can
/// deliver it with the app closed and no server is involved.
///
/// The first time REC is armed, iOS asks the listener whether Asunder may send
/// notifications. If they say no, everything else still works: the recording
/// is there the next time they look.
@Observable
final class RecPinger: NSObject, UNUserNotificationCenterDelegate {
    /// Goes up by one each time the ping is tapped. The screens watch it, to open the desk.
    private(set) var taps = 0

    /// The moment the ping is wanted for (Unix seconds), or nil for none.
    @ObservationIgnored private var wantedAt: Double?
    /// There's only ever one waiting, so they all share a name.
    private static let id = "rec-ping"
    private var center: UNUserNotificationCenter { .current() }

    override init() {
        super.init()
        center.delegate = self
    }

    /// REC was armed. `at` is when to ping, or nil if there's nothing to come
    /// (permission is asked for either way, so the question gives nothing away).
    func arm(at: Double?, text: String) {
        wantedAt = at
        center.requestAuthorization(options: [.alert, .sound]) { [weak self] allowed, _ in
            guard allowed else { return }
            DispatchQueue.main.async {
                // It may have been switched off while iOS was asking.
                guard let self, let at, self.wantedAt == at else { return }
                self.schedule(at: at, text: text)
            }
        }
    }

    /// REC was switched off.
    func cancel() {
        wantedAt = nil
        center.removePendingNotificationRequests(withIdentifiers: [Self.id])
    }

    private func schedule(at: Double, text: String) {
        let content = UNMutableNotificationContent()
        content.title = text
        content.sound = .default
        let wait = max(1, at - Date().timeIntervalSince1970)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false)
        center.add(UNNotificationRequest(identifier: Self.id, content: content, trigger: trigger))
    }

    // MARK: What iOS tells us

    /// Show the ping even while the app is open.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner, .sound])
    }

    /// The ping was tapped.
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler done: @escaping () -> Void) {
        DispatchQueue.main.async {
            self.taps += 1
            done()
        }
    }
}
