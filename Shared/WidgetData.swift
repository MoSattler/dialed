import Foundation
import OSLog
import WidgetKit
import DialedCore

/// What the Home Screen widget knows: every habit's answers, which the app writes to the App Group the
/// two share. The widget scores them itself, so its score moves on at midnight without the app opening.
enum WidgetData {
    static let appGroup = "group.com.mosattler.Daymark"
    /// The widget's kind, to reload its timeline.
    static let kind = "Score"
    private static let key = "histories"

    private static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

    /// Keeps the habits' answers for the widget and has it show them.
    static func save(_ histories: [HabitHistory]) {
        do {
            defaults?.set(try JSONEncoder().encode(histories), forKey: key)
            WidgetCenter.shared.reloadTimelines(ofKind: kind)
        } catch {
            log.error("Could not save answers for the widget: \(error)")
        }
    }

    /// The answers the app saved last. None before the app has run.
    static func load() -> [HabitHistory] {
        guard let data = defaults?.data(forKey: key) else { return [] }
        do {
            return try JSONDecoder().decode([HabitHistory].self, from: data)
        } catch {
            log.error("Could not read answers for the widget: \(error)")
            return []
        }
    }

    private static let log = Logger(subsystem: "com.mosattler.Daymark", category: "widget")
}
