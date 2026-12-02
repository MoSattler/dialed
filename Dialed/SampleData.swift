#if DEBUG
import Foundation
import SwiftData
import DialedCore

/// The four example habits from the design canvas, and one still in its first 4 weeks, in a store
/// that is not saved to disk. Launch with `-sampleData` to see every colour and chain state without
/// weeks of answers.
enum SampleData {
    static func container() throws -> ModelContainer {
        let container = try ModelContainer(
            for: Habit.self, Entry.self,
            // Never synced, so the examples don't reach the user's iCloud.
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        let context = ModelContext(container)
        let today = Day.today

        // Each pattern is the last 34 days, oldest first, ending yesterday. Today is left open.
        // Before that, `older` repeats week by week going back.
        let examples: [(name: String, count: Int, recent: String, older: String)] = [
            ("Running", 5, "yynyyyn" + "yynyyyy" + "ynyyyny" + "yyynyyn" + "ynyyny", "yynyyny"),
            ("Reading", 7, "yyyyyyy" + "yyyyyyy" + "yyyyyyy" + "yyyyyyy" + "yyynyy", "yyyyyyy"),
            ("Strength", 2, "nynnynn" + "nynnynn" + "nynnynn" + "nynnynn" + "nynnyn", "nynnynn"),
            ("Alcohol-free day", 5, "yynyyny" + "ynynnyn" + "nynynny" + "ynnynyn" + "yynynn", "ynynnyn"),
        ]

        for (order, example) in examples.enumerated() {
            let habit = Habit(name: example.name, targetCount: example.count, period: .week, createdDay: today - 150, sortOrder: order)
            context.insert(habit)

            let recent = Array(example.recent)
            let older = Array(example.older)
            for daysAgo in 1...150 {
                let answer: Character
                if daysAgo <= recent.count {
                    answer = recent[recent.count - daysAgo]
                } else {
                    answer = older[(daysAgo - recent.count - 1) % older.count]
                }
                let entry = Entry(day: today - daysAgo, done: answer == "y")
                context.insert(entry)
                entry.habit = habit
            }
        }

        // Started 10 days ago, oldest first, ending yesterday: on pace, its percentage still growing.
        let building = Habit(name: "Cardio", targetCount: 3, period: .week, createdDay: today - 10, sortOrder: examples.count)
        context.insert(building)
        for (index, answer) in "ynynnynynn".enumerated() {
            let entry = Entry(day: today - 10 + index, done: answer == "y")
            context.insert(entry)
            entry.habit = building
        }
        try context.save()
        return container
    }
}
#endif
