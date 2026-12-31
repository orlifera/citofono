import AppKit
import UserNotifications

/// A notification when a session starts to ask. A click on it brings the session's app forward.
@MainActor final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()
    private let center = UNUserNotificationCenter.current()

    /// macOS asks once whether Citofono may notify; after that the answer lives in System Settings.
    func start() { center.delegate = self; center.requestAuthorization(options: [.alert, .sound]) { _, _ in } }
    func asks(_ s: ClaudeSession) {
        guard store.state.notify else { return }
        let c = UNMutableNotificationContent()
        c.title = "\(s.name) asks you"; c.body = s.first ?? "Claude Code is waiting for your answer."; c.sound = .default; c.userInfo = ["session": s.id]
        // One notification for each session: a new question replaces the old one.
        center.add(UNNotificationRequest(identifier: s.id, content: c, trigger: nil))
    }
    /// A session that no longer asks takes its notification away.
    func settled(_ ids: [String]) { if !ids.isEmpty { center.removeDeliveredNotifications(withIdentifiers: ids) } }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .sound] }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
        let id = r.notification.request.content.userInfo["session"] as? String
        await MainActor.run { if let s = ClaudeModel.shared.sessions.first(where: { $0.id == id }) { ClaudeModel.shared.show(s) } }
    }
}
