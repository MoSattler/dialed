import XCTest
@testable import DaymarkCore

/// The examples come from the design canvas (design/Main.dc.html), where today is day 100
/// and the habits have a long history.
final class ScoringTests: XCTestCase {
    let scoring = Scoring()
    let today = 100

    /// A habit answered every day for `done.count` days up to yesterday, with `done` marking the days
    /// done counted back from yesterday: index 0 is yesterday, index 1 the day before, and so on.
    func history(perWeek: Int, doneBackFromYesterday done: [Bool], answeredToday: Bool? = nil) -> HabitHistory {
        var doneDays = Set<Int>()
        var answered = Set<Int>()
        for (offset, wasDone) in done.enumerated() {
            let day = today - 1 - offset
            answered.insert(day)
            if wasDone { doneDays.insert(day) }
        }
        if let answeredToday {
            answered.insert(today)
            if answeredToday { doneDays.insert(today) }
        }
        return HabitHistory(count: perWeek, per: .week, doneDays: doneDays, answeredDays: answered)
    }

    /// Today's ratio, for habits that have answers.
    func current(_ habit: HabitHistory) -> Double {
        scoring.currentRatio(habit, today: today)!
    }

    /// `count` done days spread over the last `span` days before today.
    func spread(_ count: Int, over span: Int = 27) -> [Bool] {
        (0..<span).map { $0 < count }
    }

    // MARK: Ratio

    func testBeforeTodayIsAnsweredTheWindowIs27Days() {
        // Running: 5 a week, 20 runs in the last 27 days. 5/7 * 27 = 19.29.
        let running = history(perWeek: 5, doneBackFromYesterday: spread(20))
        XCTAssertEqual(Scoring.percent(current(running)), 104)
    }

    func testAnsweringTodayUsesTheFull28Days() {
        let running = history(perWeek: 5, doneBackFromYesterday: spread(20))
        XCTAssertEqual(Scoring.percent(scoring.ratio(running, today: today, ifDone: true)), 105)
        XCTAssertEqual(Scoring.percent(scoring.ratio(running, today: today, ifDone: false)), 100)

        let answeredNo = history(perWeek: 5, doneBackFromYesterday: spread(20), answeredToday: false)
        XCTAssertEqual(current(answeredNo), 1.0, accuracy: 1e-9)
    }

    func testDailyHabitWithOneMiss() {
        // Reading: every day, 26 of the last 27 days.
        let reading = history(perWeek: 7, doneBackFromYesterday: spread(26))
        XCTAssertEqual(Scoring.percent(current(reading)), 96)
        XCTAssertEqual(Scoring.percent(scoring.ratio(reading, today: today, ifDone: false)), 93)
    }

    func testDaysOlderThanTheWindowDoNotCount() {
        var done = spread(10)
        done.append(contentsOf: Array(repeating: true, count: 60))
        let habit = history(perWeek: 5, doneBackFromYesterday: done)
        XCTAssertEqual(scoring.ratio(habit, today: today, ifDone: false), 10.0 / 20.0, accuracy: 1e-9)
    }

    func testMonthlyTarget() {
        // 13 times a month is 13 / 30.4375 a day, so about 11.96 in 28 days.
        let habit = HabitHistory(count: 13, per: .month, doneDays: Set(73...84), answeredDays: Set(73...100))
        XCTAssertEqual(scoring.ratio(habit, endOf: today)!, 12 / (13 / 30.4375 * 28), accuracy: 1e-9)
    }

    // MARK: Tiers

    func testTiers() {
        XCTAssertEqual(scoring.tier(1.04), .onPace)
        XCTAssertEqual(scoring.tier(1.0), .onPace)
        XCTAssertEqual(scoring.tier(0.96), .okay)
        XCTAssertEqual(scoring.tier(0.89), .below)
    }

    func testExactlyOnTheFloorIsOkay() {
        // 18 of 20 is 90%, which must not fall below the floor through rounding.
        let habit = history(perWeek: 5, doneBackFromYesterday: spread(18), answeredToday: false)
        XCTAssertEqual(scoring.tier(current(habit)), .okay)
    }

    // MARK: Day states

    func testDayStateShowsTheAverageAndWhetherItWasDone() {
        // Alcohol-free day: 5 a week, 15 in the last 27 days, so well below the floor.
        var done = spread(15)
        done[0] = true
        let habit = history(perWeek: 5, doneBackFromYesterday: done)
        let yesterday = scoring.dayState(habit, day: today - 1)
        XCTAssertTrue(yesterday.answered)
        XCTAssertTrue(yesterday.done)
        XCTAssertEqual(yesterday.tier, .below)

        let unanswered = scoring.dayState(habit, day: today)
        XCTAssertFalse(unanswered.answered)
        XCTAssertNil(unanswered.tier)
    }

    // MARK: Chain

    func testRestDayOnPaceKeepsTheChain() {
        // Five days on, two days off, for a long time: 20 of the last 27 days, and every
        // 28-day window holds exactly 20.
        let done = (0..<227).map { $0 % 7 < 5 }
        let running = history(perWeek: 5, doneBackFromYesterday: done)
        XCTAssertEqual(scoring.progress(running, today: today).done, 20)
        XCTAssertGreaterThan(scoring.chain(running, today: today), 27)
        XCTAssertEqual(
            scoring.chain(running, today: today, ifDone: false),
            scoring.chain(running, today: today) + 1
        )
    }

    func testRestDayBelowTheFloorBreaksTheChain() {
        // 5 a week, done yesterday and the day before, nothing else recently.
        var done = [true, true]
        done.append(contentsOf: Array(repeating: false, count: 40))
        let habit = history(perWeek: 5, doneBackFromYesterday: done)
        XCTAssertEqual(scoring.chain(habit, today: today), 2)
        XCTAssertEqual(scoring.chain(habit, today: today, ifDone: true), 3)
        XCTAssertEqual(scoring.chain(habit, today: today, ifDone: false), 0)
    }

    func testDailyHabitKeepsItsChainThroughTwoMissesIn28Days() {
        // The 90% floor allows 2 misses in 28 days for a daily habit (26 of 28 is 92.9%).
        var done = Array(repeating: true, count: 200)
        done[3] = false
        done[10] = false
        let reading = history(perWeek: 7, doneBackFromYesterday: done)
        XCTAssertGreaterThan(scoring.chain(reading, today: today), 27)

        // A third miss takes it to 25 of 28, 89.3%, and breaks the chain on that day.
        done[1] = false
        let third = history(perWeek: 7, doneBackFromYesterday: done)
        XCTAssertEqual(scoring.chain(third, today: today), 1)
    }

    // MARK: New habits

    func testNoScoreBeforeTheFirstAnswer() {
        let habit = HabitHistory(count: 5, per: .week)
        XCTAssertNil(scoring.currentRatio(habit, today: today))
        XCTAssertEqual(scoring.chain(habit, today: today), 0)
        XCTAssertEqual(scoring.progress(habit, today: today).pace, 0)
    }

    func testDaysBeforeTheFirstAnswerDoNotCount() {
        // 3 a week, answered No three days ago and nothing since: 0 done of 3/7 * 3 = 1.29.
        let habit = HabitHistory(count: 3, per: .week, answeredDays: [today - 3])
        XCTAssertEqual(current(habit), 0)
        XCTAssertEqual(scoring.progress(habit, today: today).pace, 9.0 / 7, accuracy: 1e-9)
        XCTAssertEqual(scoring.dayState(habit, day: today - 3).tier, .below)
    }

    func testTheFirstAnswerDecidesTheFirstScore() {
        let habit = HabitHistory(count: 5, per: .week)
        XCTAssertEqual(scoring.ratio(habit, today: today, ifDone: true), 7.0 / 5, accuracy: 1e-9)
        XCTAssertEqual(scoring.chain(habit, today: today, ifDone: true), 1)
        XCTAssertEqual(scoring.ratio(habit, today: today, ifDone: false), 0)
        XCTAssertEqual(scoring.chain(habit, today: today, ifDone: false), 0)
    }

    func testNewHabitFallsBelowTheFloorWhenNeglected() {
        // Answered for the last 14 days and never done.
        let habit = HabitHistory(count: 5, per: .week, answeredDays: Set((today - 14)..<today))
        XCTAssertEqual(scoring.tier(current(habit)), .below)
        XCTAssertEqual(scoring.chain(habit, today: today), 0)
    }

    func testProgressCountsOnlyDaysSinceTheFirstAnswer() {
        let habit = HabitHistory(count: 7, per: .week, doneDays: [today - 3, today - 1])
        let progress = scoring.progress(habit, today: today)
        XCTAssertEqual(progress.done, 2)
        XCTAssertEqual(progress.pace, 3, accuracy: 1e-9)
    }

    // MARK: Overall score

    func testOverallCapsEachHabitAt100Percent() {
        // The four example habits: 104%, 96.3%, 104%, 77.8%.
        let overall = scoring.overall([20 / (5.0 / 7 * 27), 26.0 / 27, 8 / (2.0 / 7 * 27), 15 / (5.0 / 7 * 27)])
        XCTAssertEqual(Scoring.percent(overall!), 94)
        XCTAssertNil(scoring.overall([]))
    }

    func testVerdicts() {
        XCTAssertEqual(scoring.verdict(1.0), .spectacular)
        XCTAssertEqual(scoring.verdict(0.996), .spectacular)
        XCTAssertEqual(scoring.verdict(0.94), .onTrack)
        XCTAssertEqual(scoring.verdict(0.85), .onTrack)
        XCTAssertEqual(scoring.verdict(0.844), .needsToImprove)
    }

    // MARK: Trend

    func testTrendEndsOnTodaysRatio() throws {
        let running = history(perWeek: 5, doneBackFromYesterday: spread(20))
        let trend = scoring.trend(running, today: today)
        XCTAssertEqual(trend.count, 12)
        XCTAssertEqual(try XCTUnwrap(trend.last ?? nil), current(running), accuracy: 1e-9)
        // Twelve weeks ago the habit had no answers yet.
        XCTAssertNil(trend.first ?? nil)
    }

    func testOverallTrendLeavesOutHabitsNotAnsweredYet() throws {
        let running = history(perWeek: 5, doneBackFromYesterday: spread(20))
        let fresh = HabitHistory(count: 3, per: .week)
        let trend = scoring.overallTrend([running, fresh], today: today)
        XCTAssertEqual(try XCTUnwrap(trend.last ?? nil), 1, accuracy: 1e-9)
        XCTAssertNil(trend.first ?? nil)
    }
}
