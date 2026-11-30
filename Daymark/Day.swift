import Foundation

/// Calendar days as whole numbers, so the scoring rules can count days without time zones.
///
/// A day number names the date on the user's calendar (29 November stays 29 November after
/// a flight), not a moment in time.
enum Day {
    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private static let reference = utc.date(from: DateComponents(year: 2001, month: 1, day: 1))!

    /// The day number of the calendar date that `date` falls on in the user's time zone.
    static func number(for date: Date, timeZone: TimeZone = .current) -> Int {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = timeZone
        let parts = local.dateComponents([.year, .month, .day], from: date)
        let sameDateInUTC = utc.date(from: DateComponents(year: parts.year, month: parts.month, day: parts.day))!
        return utc.dateComponents([.day], from: reference, to: sameDateInUTC).day!
    }

    static var today: Int { number(for: .now) }

    private static func formatter(_ template: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = utc
        formatter.timeZone = utc.timeZone
        formatter.locale = .current
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter
    }

    private static let weekdayLetter = formatter("EEEEE")
    private static let dayOfMonth = formatter("d")
    private static let longDate = formatter("EEEEdMMMM")
    private static let dayAndMonth = formatter("dMMMM")
    private static let weekday = formatter("EEEE")

    private static func date(for number: Int) -> Date {
        utc.date(byAdding: .day, value: number, to: reference)!.addingTimeInterval(12 * 3600)
    }

    /// "M", "T", "W" and so on.
    static func weekdayLetter(_ number: Int) -> String { weekdayLetter.string(from: date(for: number)) }
    /// "29"
    static func dayOfMonth(_ number: Int) -> String { dayOfMonth.string(from: date(for: number)) }
    /// "Sunday"
    static func weekday(_ number: Int) -> String { weekday.string(from: date(for: number)) }
    /// "Sunday 29 November", in the user's language and order.
    static func longDate(_ number: Int) -> String { longDate.string(from: date(for: number)) }
    /// "29 November", in the user's language and order.
    static func dayAndMonth(_ number: Int) -> String { dayAndMonth.string(from: date(for: number)) }
}
