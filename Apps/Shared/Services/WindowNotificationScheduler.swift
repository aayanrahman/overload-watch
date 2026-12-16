import Foundation
import OverloadCore
import UserNotifications

/// Posts a local closing-soon notification on Apple Watch. Other platforms do nothing.
enum WindowNotificationScheduler {
    static func postClosingWarning(for stats: [Stat]) {
#if os(watchOS)
        let names = stats.map(\.cardTitle).joined(separator: ", ")
        Task {
            let center = UNUserNotificationCenter.current()
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            guard granted else { return }

            let content = UNMutableNotificationContent()
            content.title = "Window closing soon"
            content.body = "\(names): finish a set to keep your window."
            let request = UNNotificationRequest(
                identifier: "overload.window-closing.\(UUID().uuidString)",
                content: content,
                trigger: nil
            )
            try? await center.add(request)
        }
#endif
    }
}
