import Foundation
import UserNotifications

/// One daily notification that asks for the check-in. It covers all habits, not one each.
enum Reminder {
    private static let identifier = "daily-check-in"
    private static let defaultsKey = "reminderOn"
    private static let hour = 21

    static var isOn: Bool { UserDefaults.standard.bool(forKey: defaultsKey) }

    /// "21:00", in the user's time format.
    static var timeText: String {
        let date = Calendar.current.date(from: DateComponents(hour: hour, minute: 0)) ?? .now
        return date.formatted(date: .omitted, time: .shortened)
    }

    /// Turns the reminder on or off. Returns false if it was asked on but notifications are not allowed.
    @discardableResult
    static func set(_ on: Bool) async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard on else {
            center.removePendingNotificationRequests(withIdentifiers: [identifier])
            UserDefaults.standard.set(false, forKey: defaultsKey)
            return true
        }

        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else {
            UserDefaults.standard.set(false, forKey: defaultsKey)
            return false
        }

        let content = UNMutableNotificationContent()
        content.title = "Daymark"
        content.body = "Time for today's check-in."
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: hour, minute: 0), repeats: true)
        do {
            try await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
        } catch {
            UserDefaults.standard.set(false, forKey: defaultsKey)
            return false
        }
        UserDefaults.standard.set(true, forKey: defaultsKey)
        return true
    }
}
