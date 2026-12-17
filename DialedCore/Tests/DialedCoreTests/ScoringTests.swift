import XCTest
@testable import DialedCore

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
        scoring.currentStanding(habit, today: today)!.ratio
    }

    /// The ratio today would end on, answered Yes or No.
    func ratio(_ habit: HabitHistory, ifDone done: Bool) -> Double {
        scoring.standing(habit, today: today, ifDone: done).ratio
    }

    /// A habit's standing at `ratio`, for the overall score.
    func standing(_ ratio: Double) -> Standing {
        Standing(ratio: ratio, tier: scoring.tier(ratio))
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
        XCTAssertEqual(Scoring.percent(ratio(running, ifDone: true)), 105)
        XCTAssertEqual(Scoring.percent(ratio(running, ifDone: false)), 100)

        let answeredNo = history(perWeek: 5, doneBackFromYesterday: spread(20), answeredToday: false)
        XCTAssertEqual(current(answeredNo), 1.0, accuracy: 1e-9)
    }

    func testDailyHabitWithOneMiss() {
        // Reading: every day, 26 of the last 27 days.
        let reading = history(perWeek: 7, doneBackFromYesterday: spread(26))
        XCTAssertEqual(Scoring.percent(current(reading)), 96)
        XCTAssertEqual(Scoring.percent(ratio(reading, ifDone: false)), 93)
    }

    func testDaysOlderThanTheWindowDoNotCount() {
        var done = spread(10)
        done.append(contentsOf: Array(repeating: true, count: 60))
        let habit = history(perWeek: 5, doneBackFromYesterday: done)
        XCTAssertEqual(ratio(habit, ifDone: false), 10.0 / 20.0, accuracy: 1e-9)
    }

    func testMonthlyTarget() {
        // 13 times a month is 13 / 30.4375 a day, so about 11.96 in 28 days.
        let habit = HabitHistory(count: 13, per: .month, doneDays: Set(73...84), answeredDays: Set(73...100))
        XCTAssertEqual(scoring.standing(habit, endOf: today)!.ratio, 12 / (13 / 30.4375 * 28), accuracy: 1e-9)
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
        XCTAssertEqual(scoring.currentStanding(habit, today: today)?.tier, .okay)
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

    // MARK: Streak

    func testDoingItStartsAStreak() {
        // Stretching: 3 a week, never done until yesterday.
        let habit = history(perWeek: 3, doneBackFromYesterday: [true] + Array(repeating: false, count: 20))
        XCTAssertEqual(scoring.streak(habit, today: today), 1)
        XCTAssertTrue(scoring.dayState(habit, day: today - 1).inStreak)
        XCTAssertFalse(scoring.dayState(habit, day: today - 2).inStreak)
    }

    func testAStreakLastsWhileTheHabitIsAtTheFloorSinceItStarted() {
        // 3 a week at 90% asks for 0.39 a day. Done once, then a rest day: 1 against 0.77.
        let habit = history(perWeek: 3, doneBackFromYesterday: [false, true] + Array(repeating: false, count: 20))
        XCTAssertEqual(scoring.streak(habit, today: today), 2)
        // A second rest day makes it 1 against 1.16; doing it keeps the streak going.
        XCTAssertEqual(scoring.streak(habit.answering(today, done: false), today: today), 0)
        XCTAssertEqual(scoring.streak(habit.answering(today, done: true), today: today), 3)
    }

    func testANewDailyHabitLosesTheStreakOnAMissAndStartsOneTheNextTime() {
        // 2 of 3 days against the 2.7 that 90% asks for.
        let reading = history(perWeek: 7, doneBackFromYesterday: [false, true, true])
        XCTAssertEqual(scoring.streak(reading, today: today), 0)
        XCTAssertEqual(scoring.streak(reading.answering(today, done: true), today: today), 1)
    }

    func testAtTheFloorOrAboveEveryDayCounts() {
        // Reading: every day for 4 weeks but one miss 3 days ago, so 93%.
        var done = spread(27)
        done[2] = false
        let reading = history(perWeek: 7, doneBackFromYesterday: done)
        XCTAssertTrue(scoring.dayState(reading, day: today - 3).inStreak)
        XCTAssertEqual(scoring.streak(reading, today: today), 27)
    }

    func testAnOldStreakFollowsTheFourWeeks() {
        // 3 a week, done every day for 6 weeks, then nothing. The 4 weeks stay at 90% while they
        // hold 11 of the 12 times, which is 17 days of rest.
        let sixWeeks = Array(repeating: true, count: 42)
        let seventeenDaysOff = history(perWeek: 3, doneBackFromYesterday: Array(repeating: false, count: 17) + sixWeeks)
        XCTAssertEqual(scoring.streak(seventeenDaysOff, today: today), 59)
        let eighteenDaysOff = history(perWeek: 3, doneBackFromYesterday: Array(repeating: false, count: 18) + sixWeeks)
        XCTAssertEqual(scoring.streak(eighteenDaysOff, today: today), 0)
    }

    func testAnUnansweredDayIsInNoStreak() {
        let habit = history(perWeek: 3, doneBackFromYesterday: spread(27))
        XCTAssertFalse(scoring.dayState(habit, day: today).inStreak)
        XCTAssertEqual(scoring.streak(habit, today: today), 27)
    }

    func testARestDayOnPaceKeepsTheStreak() {
        // Five days on, two days off, for a long time: 20 of the last 27 days, and every
        // 28-day window holds exactly 20.
        let done = (0..<227).map { $0 % 7 < 5 }
        let running = history(perWeek: 5, doneBackFromYesterday: done)
        XCTAssertEqual(scoring.progress(running, today: today).done, 20)
        XCTAssertGreaterThan(scoring.streak(running, today: today), 27)
        XCTAssertEqual(
            scoring.streak(running, today: today, ifDone: false),
            scoring.streak(running, today: today) + 1
        )
    }

    func testADailyHabitKeepsItsStreakThroughTwoMissesIn28Days() {
        // The 90% floor allows 2 misses in 28 days for a daily habit (26 of 28 is 92.9%).
        var done = Array(repeating: true, count: 200)
        done[3] = false
        done[10] = false
        let reading = history(perWeek: 7, doneBackFromYesterday: done)
        XCTAssertGreaterThan(scoring.streak(reading, today: today), 27)

        // A third miss takes it to 25 of 28, 89.3%, and ends the streak on that day.
        done[1] = false
        let third = history(perWeek: 7, doneBackFromYesterday: done)
        XCTAssertEqual(scoring.streak(third, today: today), 1)
    }

    func testAHabitsOwnSuccessShareDecidesItsStreak() {
        // Every day, done three days and then missed yesterday: 3 of 4 since the streak started.
        func streak(successShare: Double) -> Int {
            let habit = HabitHistory(
                count: 7, per: .week, successShare: successShare,
                doneDays: [today - 4, today - 3, today - 2], answeredDays: [today - 1]
            )
            return scoring.streak(habit, today: today)
        }
        XCTAssertEqual(streak(successShare: 0.75), 4)
        XCTAssertEqual(streak(successShare: 0.9), 0)
        XCTAssertEqual(streak(successShare: 1), 0)
    }

    // MARK: Last 7 days

    func testTheWeeksTargetDoneInTheLast7DaysIs100Percent() {
        // 5 a week, done on 5 of the 7 days ending today.
        let habit = HabitHistory(count: 5, per: .week, doneDays: Set([0, 1, 3, 4, 6].map { today - $0 }))
        XCTAssertEqual(scoring.weekRatio(habit, today: today)!, 1, accuracy: 1e-9)
    }

    func testAnOpenTodayCountsAsNotDoneInTheLast7Days() {
        // 3 a week, done 1 and 3 days ago, today open: 2 of 3.
        let open = HabitHistory(count: 3, per: .week, doneDays: [today - 3, today - 1])
        XCTAssertEqual(scoring.weekRatio(open, today: today)!, 2.0 / 3, accuracy: 1e-9)
        XCTAssertEqual(scoring.weekRatio(open.answering(today, done: false), today: today)!, 2.0 / 3, accuracy: 1e-9)
        XCTAssertEqual(scoring.weekRatio(open.answering(today, done: true), today: today)!, 1, accuracy: 1e-9)
    }

    func testOnlyTheLast7DaysCount() {
        // Done 7 days ago and before: none of it is in the 7 days ending today.
        let habit = HabitHistory(count: 3, per: .week, doneDays: [today - 9, today - 8, today - 7], answeredDays: [today - 1])
        XCTAssertEqual(scoring.weekRatio(habit, today: today)!, 0, accuracy: 1e-9)
        XCTAssertNil(scoring.weekRatio(HabitHistory(count: 3, per: .week), today: today))
    }

    // MARK: New habits

    func testNoScoreBeforeTheFirstAnswer() {
        let habit = HabitHistory(count: 5, per: .week)
        XCTAssertNil(scoring.currentStanding(habit, today: today))
        XCTAssertEqual(scoring.streak(habit, today: today), 0)
        XCTAssertEqual(scoring.progress(habit, today: today).pace, 0)
    }

    func testANewHabitIsJudgedLikeAnyOther() {
        let habit = HabitHistory(count: 5, per: .week)
        // Done on day one is 1 of the 20 that 4 weeks ask for, far below the floor; the day done
        // still starts a streak.
        let yes = scoring.standing(habit, today: today, ifDone: true)
        XCTAssertEqual(yes.ratio, 1.0 / 20, accuracy: 1e-9)
        XCTAssertEqual(yes.tier, .below)
        XCTAssertEqual(scoring.streak(habit, today: today, ifDone: true), 1)
        let no = scoring.standing(habit, today: today, ifDone: false)
        XCTAssertEqual(no.ratio, 0)
        XCTAssertEqual(no.tier, .below)
        XCTAssertEqual(scoring.streak(habit, today: today, ifDone: false), 0)
    }

    func testANewHabitsPercentageCountsTheWholeFourWeeks() {
        // 3 a week since 10 days ago, done 4 times, today still open: 4 of the 11.6 that the last
        // 27 days ask for, and the pace says so too.
        let habit = HabitHistory(count: 3, per: .week, doneDays: [90, 92, 95, 97], answeredDays: Set(90..<100))
        let standing = scoring.currentStanding(habit, today: today)!
        XCTAssertEqual(standing.ratio, 4 / (3.0 / 7 * 27), accuracy: 1e-9)
        XCTAssertEqual(standing.tier, .below)
        let progress = scoring.progress(habit, today: today)
        XCTAssertEqual(progress.done, 4)
        XCTAssertEqual(progress.pace, 3.0 / 7 * 27, accuracy: 1e-9)
        // Since it started it kept 90% of its pace (4 against the 3.9 that 10 days ask for), so the
        // streak is all 10 days, whatever the 4 weeks say.
        XCTAssertEqual(scoring.streak(habit, today: today), 10)
    }

    func testNewHabitFallsBelowTheFloorWhenNeglected() {
        // Answered for the last 14 days and never done.
        let habit = HabitHistory(count: 5, per: .week, answeredDays: Set((today - 14)..<today))
        XCTAssertEqual(scoring.currentStanding(habit, today: today)?.tier, .below)
        XCTAssertEqual(scoring.streak(habit, today: today), 0)
    }

    // MARK: Overall score

    func testOverallCapsEachHabitAt100Percent() {
        // The four example habits: 104%, 96.3%, 104%, 77.8%.
        let ratios = [20 / (5.0 / 7 * 27), 26.0 / 27, 8 / (2.0 / 7 * 27), 15 / (5.0 / 7 * 27)]
        let overall = scoring.overall(ratios.map(standing))
        XCTAssertEqual(Scoring.percent(overall!), 94)
        XCTAssertNil(scoring.overall([]))
    }

    func testOverallCountsEveryHabitWithAnswers() {
        XCTAssertEqual(scoring.overall([standing(0.8), standing(0.3)])!, 0.55, accuracy: 1e-9)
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
        XCTAssertEqual(trend.count, 84)
        XCTAssertEqual(try XCTUnwrap(trend.last ?? nil), current(running), accuracy: 1e-9)
        // Twelve weeks ago the habit had no answers yet.
        XCTAssertNil(trend.first ?? nil)
        // A value a day: yesterday's is where it stood at the end of yesterday.
        XCTAssertEqual(try XCTUnwrap(trend[82]), try XCTUnwrap(scoring.standing(running, endOf: today - 1)).ratio, accuracy: 1e-9)
    }

    func testTrendCoversTheDaysSinceTheFirstAnswerButAtLeastFourWeeks() {
        XCTAssertEqual(scoring.trendDays(since: today - 2, today: today), 28)
        XCTAssertEqual(scoring.trendDays(since: today - 39, today: today), 40)
        XCTAssertEqual(scoring.trendDays(since: today - 200, today: today), 84)
        XCTAssertEqual(scoring.trendDays(since: nil, today: today), 28)
    }

    func testTrendStretchesChangeTierWhereTheLineCrossesAThreshold() throws {
        // Every day: 4 of 7 done for 7 weeks (57%), then every day for the last 5. The 4-week ratio
        // climbs from 57% through the floor to 100%, and stays there for the last week.
        let days = (0..<84).map { $0 < 35 || $0 % 7 < 4 }
        let reading = history(perWeek: 7, doneBackFromYesterday: days, answeredToday: true)
        let habitTrend = scoring.habitTrend(reading, today: today)
        let stretches = habitTrend.stretches
        let trend = habitTrend.values
        XCTAssertEqual(trend, scoring.trend(reading, today: today))

        // The stretches join up into the trend line, with no gaps.
        XCTAssertEqual(stretches.first?.fromPosition, 0)
        XCTAssertEqual(try XCTUnwrap(stretches.first).fromRatio, try XCTUnwrap(trend[0]), accuracy: 1e-9)
        XCTAssertEqual(stretches.last?.toPosition, 83)
        XCTAssertEqual(try XCTUnwrap(stretches.last).toRatio, try XCTUnwrap(trend[83]), accuracy: 1e-9)
        for (stretch, next) in zip(stretches, stretches.dropFirst()) {
            XCTAssertEqual(stretch.toPosition, next.fromPosition, accuracy: 1e-9)
            XCTAssertEqual(stretch.toRatio, next.fromRatio, accuracy: 1e-9)
        }

        // Below, then dialed in from the floor on, then locked in once it is flat at 100%.
        XCTAssertEqual(stretches.map(\.tier).reduce(into: [Tier]()) { if $0.last != $1 { $0.append($1) } }, [.below, .okay, .onPace])
        let firstOkay = try XCTUnwrap(stretches.first { $0.tier == .okay })
        XCTAssertEqual(firstOkay.fromRatio, scoring.rules.floor, accuracy: 1e-9)
    }

    func testANewHabitsTrendGrowsWithItsPercentage() {
        // Done every day since the first answer 5 weeks ago: the percentage grew from one day's
        // worth to 100%, below the floor until it reached it.
        let fresh = history(perWeek: 7, doneBackFromYesterday: Array(repeating: true, count: 35), answeredToday: true)
        let stretches = scoring.habitTrend(fresh, today: today).stretches
        XCTAssertEqual(stretches.first?.fromRatio ?? 1, 1.0 / 28, accuracy: 1e-9)
        XCTAssertEqual(stretches.first?.tier, .below)
        XCTAssertEqual(stretches.last?.tier, .onPace)
    }

    func testOverallTrendLeavesOutHabitsNotAnsweredYet() throws {
        let running = history(perWeek: 5, doneBackFromYesterday: spread(20))
        let fresh = HabitHistory(count: 3, per: .week)
        let trend = scoring.overallTrend([running, fresh], today: today)
        XCTAssertEqual(try XCTUnwrap(trend.last ?? nil), 1, accuracy: 1e-9)
        // A week ago Running had 3 weeks of answers, judged over the full 4.
        XCTAssertNotNil(trend[76])
        XCTAssertNil(trend.first ?? nil)

        // A habit answered for the first time 3 days ago has a value for each of those days.
        let started = history(perWeek: 7, doneBackFromYesterday: [true, true, true])
        let recent = scoring.overallTrend([started], today: today, days: 7)
        XCTAssertEqual(recent.map { $0 != nil }, [false, false, false, true, true, true, true])
    }

    // MARK: Today's score

    func testTodayScoreGivesTheChangeFromAWeekAgo() throws {
        // Running every day for the last 2 weeks, after 2 weeks without: 14 of 27 today, 8 of 28 at the end of the day a week ago.
        let running = history(perWeek: 7, doneBackFromYesterday: (0..<28).map { $0 < 14 })
        let score = try XCTUnwrap(scoring.todayScore([running, HabitHistory(count: 3, per: .week)], today: today))
        XCTAssertEqual(Scoring.percent(score.overall), 52)
        XCTAssertEqual(score.change, 52 - 29)
    }

    func testTodayScoreHasNoChangeWithoutAScoreAWeekAgo() throws {
        let started = history(perWeek: 7, doneBackFromYesterday: [true, true])
        XCTAssertEqual(try XCTUnwrap(scoring.todayScore([started], today: today)).change, 0)
        XCTAssertNil(scoring.todayScore([HabitHistory(count: 3, per: .week)], today: today))
    }

    func testAHistoryKeepsItsAnswersThroughCoding() throws {
        let running = history(perWeek: 5, doneBackFromYesterday: spread(20), answeredToday: false)
        let decoded = try JSONDecoder().decode(HabitHistory.self, from: JSONEncoder().encode(running))
        XCTAssertEqual(decoded, running)
    }
}
