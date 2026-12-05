import SwiftUI
import UserNotifications

/// One daily notification that asks for the check-in. It covers all habits, not one each.
enum Reminder {
    private static let identifier = "daily-check-in"
    private static let defaultsKey = "reminderOn"
    private static let hour = 21
    /// Asked for by the reminder and the number on the app icon alike, so one prompt covers both.
    static let authorizationOptions: UNAuthorizationOptions = [.alert, .sound, .badge]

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

        let granted = (try? await center.requestAuthorization(options: authorizationOptions)) ?? false
        guard granted else {
            UserDefaults.standard.set(false, forKey: defaultsKey)
            return false
        }

        let content = UNMutableNotificationContent()
        content.title = "Dialed"
        content.body = "Time to check in."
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

/// The on/off switch for the daily reminder, as a card. Asks for permission when switched on,
/// and says how to allow notifications if they are off.
struct ReminderToggle: View {
    @State private var isOn = Reminder.isOn
    @State private var denied = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Daily check-in reminder")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(isOn ? "\(Reminder.timeText), all habits" : "Off")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
            }
        }
        .tint(Theme.blue)
        .card(padding: 14)
        .onChange(of: isOn) { _, on in
            Task {
                let granted = await Reminder.set(on)
                if on && !granted {
                    isOn = false
                    denied = true
                }
            }
        }
        .alert("Notifications are off for Dialed", isPresented: $denied) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            Button("Not now", role: .cancel) {}
        } message: {
            Text("Allow them in the Settings app to get the reminder.")
        }
    }
}
