import SwiftUI
import SwiftData
import UserNotifications

/// The number on the app icon: how many habits are still unanswered today. Off until switched on
/// in Settings, because it needs permission for notifications.
///
/// The app sets the number while it runs. It is not running at midnight, so a silent notification
/// at 00:00 sets the number to all habits for the new day, since none of them is answered yet.
enum AppBadge {
    private static let identifier = "badge-new-day"
    private static let defaultsKey = "badgeOn"

    static var isOn: Bool { UserDefaults.standard.bool(forKey: defaultsKey) }

    /// Turns the number on or off. Returns false if it was asked on but badges are not allowed.
    static func set(_ on: Bool, open: Int, habits: Int) async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard on else {
            UserDefaults.standard.set(false, forKey: defaultsKey)
            center.removePendingNotificationRequests(withIdentifiers: [identifier])
            try? await center.setBadgeCount(0)
            return true
        }
        // The same options as the reminder, so one permission prompt covers both.
        _ = try? await center.requestAuthorization(options: Reminder.authorizationOptions)
        guard await center.notificationSettings().badgeSetting == .enabled else {
            UserDefaults.standard.set(false, forKey: defaultsKey)
            return false
        }
        UserDefaults.standard.set(true, forKey: defaultsKey)
        await update(open: open, habits: habits)
        return true
    }

    /// Shows `open` on the icon now, and from midnight on, all `habits`. Does nothing while off.
    static func update(open: Int, habits: Int) async {
        guard isOn else { return }
        let center = UNUserNotificationCenter.current()
        try? await center.setBadgeCount(open)
        // No title, body or sound: delivered without a banner, it only sets the number.
        let content = UNMutableNotificationContent()
        content.badge = NSNumber(value: habits)
        let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 0, minute: 0), repeats: true)
        try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }
}

extension View {
    /// Keeps the number on the app icon at the habits still unanswered on `today`.
    func appBadge(habits: [Habit], today: Int) -> some View {
        let open = habits.filter { $0.entry(on: today) == nil }.count
        return task(id: [open, habits.count]) {
            await AppBadge.update(open: open, habits: habits.count)
        }
    }
}

/// The switch for the number on the app icon, as a card. Asks for permission when switched on,
/// and says how to allow badges if they are off.
struct BadgeToggle: View {
    @Query private var habits: [Habit]
    @State private var isOn = AppBadge.isOn
    @State private var denied = false
    /// Badges were switched off for Dialed in iOS Settings after this switch was turned on.
    @State private var blockedByIOS = false
    @Environment(\.openURL) private var openURL

    /// What the icon shows now, so a number hidden by a Focus can be told apart from one that isn't set.
    private var detail: String {
        guard isOn else { return "Off" }
        if blockedByIOS { return "Badges are off for Dialed in iOS Settings" }
        let today = Day.today
        let open = habits.filter { $0.entry(on: today) == nil }.count
        return open == 0 ? "Showing nothing: all answered today" : "Showing \(open): habits left to answer today"
    }

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Number on app icon")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
            }
        }
        .tint(Theme.blue)
        .card(padding: 14)
        // Checked each time Settings is shown, since badges can be switched off in iOS Settings at
        // any time. A Focus that hides badges can't be seen from here.
        .task(id: isOn) {
            let setting = await UNUserNotificationCenter.current().notificationSettings().badgeSetting
            blockedByIOS = isOn && setting != .enabled
        }
        .onChange(of: isOn) { _, on in
            let today = Day.today
            let open = habits.filter { $0.entry(on: today) == nil }.count
            Task {
                let allowed = await AppBadge.set(on, open: open, habits: habits.count)
                if on && !allowed {
                    isOn = false
                    denied = true
                }
            }
        }
        .alert("Badges are off for Dialed", isPresented: $denied) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            Button("Not now", role: .cancel) {}
        } message: {
            Text("Allow notifications and badges for Dialed in the Settings app to see the number.")
        }
    }
}
