#if DEBUG
import Foundation
import SwiftData
import DaymarkCore

/// The four example habits from the design canvas, in a store that is not saved to disk.
/// Launch with `-sampleData` to see every colour and chain state without weeks of answers.
enum SampleData {
    static func container() throws -> ModelContainer {
        let container = try ModelContainer(
            for: Habit.self, Entry.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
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
        try context.save()
        return container
    }
}
#endif
