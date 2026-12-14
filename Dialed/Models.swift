import Foundation
import OSLog
import SwiftData
import DialedCore

/// Synced with iCloud, which needs a default for every property and optional relationships.
@Model
final class Habit {
    var name: String = ""
    /// How many times per period.
    var targetCount: Int = 1
    /// `TargetPeriod` raw value.
    var periodRaw: String = TargetPeriod.week.rawValue
    /// The day the habit was added, as a `Day` number.
    var createdDay: Int = 0
    var sortOrder: Int = 0
    /// The share of the target, in percent, that keeps the habit's streak.
    var successPercent: Int = Habit.defaultSuccessPercent

    static let defaultSuccessPercent = Scoring.percent(ScoringRules.standard.floor)

    @Relationship(deleteRule: .cascade, inverse: \Entry.habit)
    var entries: [Entry]? = []

    init(name: String, targetCount: Int, period: TargetPeriod, createdDay: Int, sortOrder: Int) {
        self.name = name
        self.targetCount = targetCount
        self.periodRaw = period.rawValue
        self.createdDay = createdDay
        self.sortOrder = sortOrder
    }

    var period: TargetPeriod {
        get { TargetPeriod(rawValue: periodRaw) ?? .week }
        set { periodRaw = newValue.rawValue }
    }

    /// The answer for a day. Two devices can each answer the same day before they sync, and iCloud
    /// keeps both, so the one given last counts.
    func entry(on day: Int) -> Entry? {
        (entries ?? []).filter { $0.day == day }.max { $0.answeredAt < $1.answeredAt }
    }

    /// The answers in the form the scoring rules work on. The habit counts from its first answer.
    var history: HabitHistory {
        var latest: [Int: Entry] = [:]
        for entry in entries ?? [] where entry.answeredAt >= latest[entry.day]?.answeredAt ?? .distantPast {
            latest[entry.day] = entry
        }
        let done = Set(latest.values.filter(\.done).map(\.day))
        return HabitHistory(
            count: targetCount,
            per: period,
            successShare: Double(successPercent) / 100,
            doneDays: done,
            answeredDays: Set(latest.keys)
        )
    }

    /// Sets the answer for a day: true for Yes, false for No, nil to erase it. Leaves at most one
    /// answer for the day, also when a sync brought in more than one.
    func setAnswer(_ done: Bool?, on day: Int, in context: ModelContext) {
        var forDay = (entries ?? []).filter { $0.day == day }
        // An answer reuses one entry for the day. Erasing keeps none.
        let kept = done == nil ? nil : forDay.popLast()
        for extra in forDay {
            entries?.removeAll { $0.persistentModelID == extra.persistentModelID }
            context.delete(extra)
        }
        if let done {
            let entry = kept ?? Entry(day: day, done: done)
            if kept == nil {
                context.insert(entry)
                entry.habit = self
            }
            entry.done = done
            entry.answeredAt = .now
        }
        context.saveNow()
    }
}

extension ModelContext {
    /// Writes changes to disk straight away. Autosave alone is delayed, so an answer given just
    /// before the app is closed would be lost.
    func saveNow() {
        do {
            try save()
        } catch {
            Logger(subsystem: "com.mosattler.Daymark", category: "store").error("Could not save: \(error)")
        }
    }
}

/// One answer: whether a habit was done on one day. A day without an entry is unanswered.
@Model
final class Entry {
    /// A `Day` number.
    var day: Int = 0
    var done: Bool = false
    /// When it was answered, to pick the latest when a sync brings in two answers for one day.
    /// Answers from before sync have none and lose to any newer one.
    var answeredAt: Date = Date.distantPast
    var habit: Habit?

    init(day: Int, done: Bool) {
        self.day = day
        self.done = done
    }
}
