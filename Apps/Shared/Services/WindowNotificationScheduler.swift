import Foundation
import OverloadCore
import UserNotifications

/// Local Watch notifications for window transitions: a closing-soon warning and the next window opening.
/// Other platforms do nothing.
enum WindowNotificationScheduler {
    static func postClosingWarning(for stats: [Stat]) {
#if os(watchOS)
        let names = stats.map(\.cardTitle).joined(separator: ", ")
        Task {
            let center = UNUserNotificationCenter.current()
            guard await requestAuthorization(center) else { return }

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

    /// Schedules one pending notification per resting window at the moment its cooldown ends.
    /// Requests reuse a stable identifier per stat, so each call replaces the previous schedule.
    static func scheduleWindowOpenings(_ upcoming: [UpcomingWindowOpening], now: Date) {
#if os(watchOS)
        let openings = upcoming.map {
            OpeningNotice(stat: $0.stat, name: $0.stat.cardTitle, delay: $0.opensAt.timeIntervalSince(now))
        }
        guard !openings.isEmpty else { return }

        Task {
            let center = UNUserNotificationCenter.current()
            guard await requestAuthorization(center) else { return }

            for opening in openings {
                let content = UNMutableNotificationContent()
                content.title = "\(opening.name) window open"
                content.body = "Start a session to fill your ring."
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, opening.delay), repeats: false)
                let request = UNNotificationRequest(
                    identifier: "overload.window-open.\(opening.stat.rawValue)",
                    content: content,
                    trigger: trigger
                )
                try? await center.add(request)
            }
        }
#endif
    }

#if os(watchOS)
    private struct OpeningNotice: Sendable {
        let stat: Stat
        let name: String
        let delay: TimeInterval
    }

    private static func requestAuthorization(_ center: UNUserNotificationCenter) async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }
#endif
}
