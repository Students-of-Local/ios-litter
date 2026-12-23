import Foundation
import UserNotifications

@MainActor
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    var show: (ThreadKey) -> Void = { _ in }
    var complain: (String) -> Void = { _ in }

    func listen() {
        UNUserNotificationCenter.current().delegate = self
    }

    func askPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { @Sendable _, error in
            guard let reason = error?.localizedDescription else { return }
            Task { @MainActor in
                self.complain("Could not turn on notifications: \(reason)")
            }
        }
    }

    func readPermission(_ answer: @escaping @MainActor @Sendable (Bool) -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { @Sendable settings in
            let denied = settings.authorizationStatus == .denied
            Task { @MainActor in
                answer(denied)
            }
        }
    }

    func post(_ key: ThreadKey, title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.threadIdentifier = key.thread
        content.userInfo = ["host": key.host, "thread": key.thread]
        let request = UNNotificationRequest(identifier: key.thread, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { @Sendable error in
            guard let reason = error?.localizedDescription else { return }
            Task { @MainActor in
                self.complain("Could not show a notification: \(reason)")
            }
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let info = response.notification.request.content.userInfo
        if let host = info["host"] as? String, let thread = info["thread"] as? String {
            let key = ThreadKey(host: host, thread: thread)
            Task { @MainActor in
                self.show(key)
            }
        }
        completionHandler()
    }
}
