import Foundation
import UserNotifications
import SelahCore

/// Schedules the next 14 mornings of local notifications. Fully on-device; no push backend.
enum NotificationScheduler {
    static let horizonDays = 14
    private static let prefix = "selah.morning."

    static func requestAccess() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func cancelAll() {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { reqs in
            center.removePendingNotificationRequests(
                withIdentifiers: reqs.map(\.identifier).filter { $0.hasPrefix(prefix) })
        }
    }

    /// Rebuilds the whole window so a changed reading mode, translation or time takes effect.
    static func reschedule(hour: Int, minute: Int, verseFor: (Int) -> (key: String, verse: Verse)?, translation: String) {
        cancelAll()
        let center = UNUserNotificationCenter.current()
        let cal = Calendar(identifier: .gregorian)
        for offset in 0..<horizonDays {
            guard let entry = verseFor(offset) else { continue }
            let parts = entry.key.split(separator: "-").compactMap { Int($0) }
            guard parts.count == 3 else { continue }
            var when = DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: hour, minute: minute)
            when.calendar = cal
            if let date = cal.date(from: when), date < Date() { continue }

            let content = UNMutableNotificationContent()
            content.title = "Morning Verse"
            content.subtitle = "— \(entry.verse.reference)"
            content.body = "Tap to open today’s reflection"
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: false)
            center.add(UNNotificationRequest(identifier: prefix + entry.key, content: content, trigger: trigger))
        }
    }
}
