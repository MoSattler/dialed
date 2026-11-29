import Foundation
import OSLog
import SwiftData
import DaymarkCore

@Model
final class Habit {
    var name: String
    /// How many times per period.
    var targetCount: Int
    /// `TargetPeriod` raw value.
    var periodRaw: String
    /// The day the habit was added, as a `Day` number.
    var createdDay: Int
    var sortOrder: Int

    @Relationship(deleteRule: .cascade, inverse: \Entry.habit)
    var entries: [Entry] = []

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

    func entry(on day: Int) -> Entry? {
        entries.first { $0.day == day }
    }

    /// The answers in the form the scoring rules work on.
    ///
    /// The habit counts from the day it was added, or from the earliest answer if days before
    /// that were filled in afterwards.
    var history: HabitHistory {
        var done = Set<Int>()
        var answered = Set<Int>()
        for entry in entries {
            answered.insert(entry.day)
            if entry.done { done.insert(entry.day) }
        }
        let startDay = min(createdDay, answered.min() ?? createdDay)
        return HabitHistory(count: targetCount, per: period, startDay: startDay, doneDays: done, answeredDays: answered)
    }

    /// Sets the answer for a day: true for Yes, false for No, nil to erase it.
    func setAnswer(_ done: Bool?, on day: Int, in context: ModelContext) {
        if let existing = entry(on: day) {
            if let done {
                existing.done = done
            } else {
                entries.removeAll { $0.persistentModelID == existing.persistentModelID }
                context.delete(existing)
            }
        } else if let done {
            let entry = Entry(day: day, done: done)
            context.insert(entry)
            entry.habit = self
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
    var day: Int
    var done: Bool
    var habit: Habit?

    init(day: Int, done: Bool) {
        self.day = day
        self.done = done
    }
}
