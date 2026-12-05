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

    /// A habit past its first 4 weeks, for the overall score.
    func established(_ ratio: Double) -> Standing {
        Standing(ratio: ratio, ratioSoFar: ratio, tier: scoring.tier(ratio), isBuilding: false)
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

    // MARK: New habits and their first 4 weeks

    func testNoScoreBeforeTheFirstAnswer() {
        let habit = HabitHistory(count: 5, per: .week)
        XCTAssertNil(scoring.currentStanding(habit, today: today))
        XCTAssertNil(scoring.firstDayInOverall(habit))
        XCTAssertEqual(scoring.chain(habit, today: today), 0)
        XCTAssertEqual(scoring.progress(habit, today: today).pace, 0)
    }

    func testTheFirstAnswerStartsFourWeeksOfBuilding() {
        let habit = HabitHistory(count: 5, per: .week)
        // Done on day one is 1 of the 20 that 4 weeks ask for.
        let yes = scoring.standing(habit, today: today, ifDone: true)
        XCTAssertTrue(yes.isBuilding)
        XCTAssertEqual(yes.ratio, 1.0 / 20, accuracy: 1e-9)
        XCTAssertEqual(yes.tier, .onPace)
        XCTAssertEqual(scoring.chain(habit, today: today, ifDone: true), 1)
        // A No on the first day is a pace of nothing so far, whatever the target.
        let no = scoring.standing(habit, today: today, ifDone: false)
        XCTAssertEqual(no.ratio, 0)
        XCTAssertEqual(no.ratioSoFar, 0)
        XCTAssertEqual(no.tier, .below)
        XCTAssertEqual(scoring.chain(habit, today: today, ifDone: false), 0)
    }

    func testWhileBuildingThePercentageCountsAllFourWeeks() {
        // 3 a week since 10 days ago, done 4 times, today still open: dialed in at a pace of 4 of 4.3,
        // but 4 of the 11.6 that the last 27 days ask for.
        let habit = HabitHistory(count: 3, per: .week, doneDays: [90, 92, 95, 97], answeredDays: Set(90..<100))
        let standing = scoring.currentStanding(habit, today: today)!
        XCTAssertTrue(standing.isBuilding)
        XCTAssertEqual(standing.ratio, 4 / (3.0 / 7 * 27), accuracy: 1e-9)
        XCTAssertEqual(standing.tier, .okay)
        XCTAssertEqual(scoring.chain(habit, today: today), 10)
    }

    func testWhileBuildingEveryDayOwesItsExactShare() {
        // Nothing is rounded: even 3 a week owes 3/7 of a time each day, so a rest from the first day
        // already falls below the floor.
        let fromYesterday = HabitHistory(count: 3, per: .week, answeredDays: [today - 1])
        XCTAssertEqual(scoring.currentStanding(fromYesterday, today: today)?.tier, .below)
        let fromThreeDaysAgo = HabitHistory(count: 3, per: .week, answeredDays: [today - 3])
        XCTAssertEqual(scoring.currentStanding(fromThreeDaysAgo, today: today)!.ratioSoFar, 0)
        XCTAssertEqual(current(fromThreeDaysAgo), 0)
        XCTAssertEqual(scoring.dayState(fromThreeDaysAgo, day: today - 3).tier, .below)
        // Done on the first day is ahead of pace.
        let doneFirst = HabitHistory(count: 3, per: .week, doneDays: [today - 1])
        XCTAssertEqual(scoring.currentStanding(doneFirst, today: today)?.tier, .onPace)
    }

    func testAThreeTimesAWeekRhythmIsJudgedOnItsPaceFromTheStart() {
        // Done on days 1, 4 and 6 of each week. Day 3 is the second rest after one run: 1 of the 1.3
        // asked for so far (78%), below the floor, so the chain starts again from day 4. After that
        // every rest stays at or above the floor.
        let done = Set((0..<21).filter { [0, 3, 5].contains($0 % 7) }.map { 79 + $0 })
        let habit = HabitHistory(count: 3, per: .week, doneDays: done, answeredDays: Set(79..<100))
        XCTAssertEqual(scoring.dayState(habit, day: 81).tier, .below)
        // Its colour is the 4-week percentage that day: 1 of the 12 that 4 weeks ask for.
        XCTAssertEqual(scoring.dayState(habit, day: 81).ratio ?? 0, 1.0 / 12, accuracy: 1e-9)
        XCTAssertNil(scoring.dayState(habit, day: 100).ratio)
        XCTAssertEqual(scoring.dayState(habit, day: 80).tier, .onPace)
        XCTAssertEqual(scoring.chain(habit, today: today), 18)
        XCTAssertEqual(scoring.currentStanding(habit, today: today)?.tier, .onPace)
    }

    func testNewHabitFallsBelowTheFloorWhenNeglected() {
        // Answered for the last 14 days and never done.
        let habit = HabitHistory(count: 5, per: .week, answeredDays: Set((today - 14)..<today))
        XCTAssertEqual(scoring.currentStanding(habit, today: today)?.tier, .below)
        XCTAssertEqual(scoring.chain(habit, today: today), 0)
    }

    func testBuildingEndsWhenTheFirstFourWeeksAreComplete() {
        let habit = HabitHistory(count: 7, per: .week, doneDays: Set(80..<100), answeredDays: Set(80..<100))
        XCTAssertEqual(scoring.firstDayInOverall(habit), 107)
        XCTAssertTrue(scoring.standing(habit, endOf: 106)!.isBuilding)
        XCTAssertFalse(scoring.standing(habit, endOf: 107)!.isBuilding)
        // The same on the day itself before it is answered, when the window ends the day before.
        XCTAssertTrue(scoring.currentStanding(habit, today: 106)!.isBuilding)
        XCTAssertFalse(scoring.currentStanding(habit, today: 107)!.isBuilding)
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
        let ratios = [20 / (5.0 / 7 * 27), 26.0 / 27, 8 / (2.0 / 7 * 27), 15 / (5.0 / 7 * 27)]
        let overall = scoring.overall(ratios.map(established))
        XCTAssertEqual(Scoring.percent(overall!), 94)
        XCTAssertNil(scoring.overall([]))
    }

    func testOverallLeavesOutHabitsInTheirFirstFourWeeks() {
        let building = Standing(ratio: 0.3, ratioSoFar: 1, tier: .onPace, isBuilding: true)
        XCTAssertEqual(scoring.overall([established(0.8), building])!, 0.8, accuracy: 1e-9)
        XCTAssertNil(scoring.overall([building]))
    }

    func testWhileDialingInTheScoreAveragesTheHabitsDialingIn() {
        let behind = Standing(ratio: 0.1, ratioSoFar: 0.5, tier: .below, isBuilding: true)
        let ahead = Standing(ratio: 1.2, ratioSoFar: 3, tier: .onPace, isBuilding: true)
        let dialingIn = scoring.dialingIn([behind, ahead, established(0.8)])!
        XCTAssertEqual(dialingIn.score, 0.55, accuracy: 1e-9)
        XCTAssertEqual(dialingIn.soFar, 0.75, accuracy: 1e-9)
        XCTAssertNil(scoring.dialingIn([established(0.8)]))
    }

    func testWhileBuildingTheTierIsThePaceSoFar() {
        // 3 a week from 5 days ago owes 15/7 by yesterday, and 1 is done: a pace of 47%.
        let habit = HabitHistory(count: 3, per: .week, doneDays: [today - 4], answeredDays: [today - 5])
        XCTAssertEqual(scoring.currentStanding(habit, today: today)!.ratioSoFar, 7.0 / 15, accuracy: 1e-9)
        XCTAssertEqual(scoring.currentStanding(habit, today: today)?.tier, .below)
        // Done twice, the same 5 days are 93%.
        let twice = HabitHistory(count: 3, per: .week, doneDays: [today - 4, today - 1], answeredDays: [today - 5])
        XCTAssertEqual(scoring.currentStanding(twice, today: today)!.ratioSoFar, 14.0 / 15, accuracy: 1e-9)
        XCTAssertEqual(scoring.currentStanding(twice, today: today)?.tier, .okay)
    }

    func testWhileBuildingALeadCountsInFull() {
        // 5 a week, done both days since the first answer: 2 of 1.4, a pace of 140%.
        let habit = HabitHistory(count: 5, per: .week, doneDays: [today - 2, today - 1])
        let standing = scoring.currentStanding(habit, today: today)!
        XCTAssertEqual(standing.ratioSoFar, 1.4, accuracy: 1e-9)
        XCTAssertEqual(standing.tier, .onPace)
    }

    func testTheOverallScoreStartsWhenTheFirstHabitHasFourWeeks() {
        let early = HabitHistory(count: 3, per: .week, answeredDays: [95])
        let late = HabitHistory(count: 3, per: .week, answeredDays: [98])
        let fresh = HabitHistory(count: 3, per: .week)
        XCTAssertEqual(scoring.overallStartDay([late, fresh, early]), 122)
        XCTAssertNil(scoring.overallStartDay([fresh]))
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

    func testTrendStretchesChangeTierWhereTheLineCrossesAThreshold() throws {
        // Every day: 4 of 7 done for 7 weeks (57%), then every day for the last 5. The 4-week ratio
        // climbs from 57% through the floor to 100%, and stays there for the last week.
        let days = (0..<84).map { $0 < 35 || $0 % 7 < 4 }
        let reading = history(perWeek: 7, doneBackFromYesterday: days, answeredToday: true)
        let habitTrend = scoring.habitTrend(reading, today: today)
        let stretches = habitTrend.stretches
        let trend = habitTrend.values
        XCTAssertFalse(habitTrend.isDaily)
        XCTAssertEqual(trend, scoring.trend(reading, today: today))

        // The stretches join up into the trend line, with no gaps.
        XCTAssertEqual(stretches.first?.fromPosition, 0)
        XCTAssertEqual(try XCTUnwrap(stretches.first).fromRatio, try XCTUnwrap(trend[0]), accuracy: 1e-9)
        XCTAssertEqual(stretches.last?.toPosition, 11)
        XCTAssertEqual(try XCTUnwrap(stretches.last).toRatio, try XCTUnwrap(trend[11]), accuracy: 1e-9)
        for (stretch, next) in zip(stretches, stretches.dropFirst()) {
            XCTAssertEqual(stretch.toPosition, next.fromPosition, accuracy: 1e-9)
            XCTAssertEqual(stretch.toRatio, next.fromRatio, accuracy: 1e-9)
        }

        // Below, then dialed in from the floor on, then locked in once it is flat at 100%.
        XCTAssertEqual(stretches.map(\.tier).reduce(into: [Tier]()) { if $0.last != $1 { $0.append($1) } }, [.below, .okay, .onPace])
        let firstOkay = try XCTUnwrap(stretches.first { $0.tier == .okay })
        XCTAssertEqual(firstOkay.fromRatio, scoring.rules.floor, accuracy: 1e-9)
    }

    func testTrendStretchesJudgeTheFirstWeeksOnTheDaysSoFar() {
        // Done every day since the first answer 5 weeks ago: the percentage grew from one day's
        // worth to 100%, on pace all along.
        let fresh = history(perWeek: 7, doneBackFromYesterday: Array(repeating: true, count: 35), answeredToday: true)
        let stretches = scoring.habitTrend(fresh, today: today).stretches
        XCTAssertEqual(stretches.count, 5)
        XCTAssertEqual(stretches.first?.fromRatio ?? 1, 1.0 / 28, accuracy: 1e-9)
        XCTAssertTrue(stretches.allSatisfy { $0.tier == .onPace })
    }

    func testWhileDialingInTheTrendRunsDailyOverTheFirstFourWeeks() throws {
        // Every day, first answered 3 days ago and done each day since. Today is still open.
        let fresh = history(perWeek: 7, doneBackFromYesterday: [true, true, true])
        let trend = scoring.habitTrend(fresh, today: today)
        XCTAssertTrue(trend.isDaily)
        // One value per day of the 4 weeks: three answered days, today's so far, then days to come.
        XCTAssertEqual(trend.values.count, 28)
        XCTAssertEqual(try XCTUnwrap(trend.values[0]), 1.0 / 28, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(trend.values[2]), 3.0 / 28, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(trend.values[3]), current(fresh), accuracy: 1e-9)
        XCTAssertNil(trend.values[4])
        // There is a line from the second day on, on pace so far though the percentage is low.
        XCTAssertEqual(trend.stretches.count, 3)
        XCTAssertEqual(trend.stretches.last?.toPosition, 3)
        XCTAssertTrue(trend.stretches.allSatisfy { $0.tier == .onPace })

        // On the first day there is one point and nothing to join yet.
        let firstDay = history(perWeek: 7, doneBackFromYesterday: [], answeredToday: true)
        XCTAssertEqual(scoring.habitTrend(firstDay, today: today).values.compactMap { $0 }, [1.0 / 28])
        XCTAssertEqual(scoring.habitTrend(firstDay, today: today).stretches, [])

        // Before the first answer there is nothing to draw.
        XCTAssertEqual(scoring.habitTrend(HabitHistory(count: 3, per: .week), today: today).values.compactMap { $0 }, [])
    }

    func testOverallTrendLeavesOutHabitsNotAnsweredYet() throws {
        let running = history(perWeek: 5, doneBackFromYesterday: spread(20))
        let fresh = HabitHistory(count: 3, per: .week)
        let trend = scoring.overallTrend([running, fresh], today: today)
        XCTAssertEqual(try XCTUnwrap(trend.last ?? nil), 1, accuracy: 1e-9)
        // A week ago Running was still in its first 4 weeks.
        XCTAssertNil(trend[10])
        XCTAssertNil(trend.first ?? nil)
    }

    func testDialingInTrendRunsDailyFromTheFirstAnswerOverFourWeeks() throws {
        // Started 5 days ago, done every day, today not answered yet.
        let fresh = history(perWeek: 7, doneBackFromYesterday: Array(repeating: true, count: 5))
        let trend = scoring.dialingInTrend([fresh], today: today)
        XCTAssertEqual(trend.count, 28)
        XCTAssertEqual(try XCTUnwrap(trend[0]), 1.0 / 28, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(trend[4]), 5.0 / 28, accuracy: 1e-9)
        // Today, unanswered, matches the score shown.
        XCTAssertEqual(try XCTUnwrap(trend[5]), scoring.dialingIn([scoring.currentStanding(fresh, today: today)!])!.score, accuracy: 1e-9)
        XCTAssertNil(trend[6])
        XCTAssertEqual(scoring.dialingInTrend([HabitHistory(count: 3, per: .week)], today: today), [])
    }
}
