import SwiftUI
import DialedCore

/// Everything the screens show about one habit today, worked out once from its answers.
struct HabitSummary {
    let history: HabitHistory
    /// Nil until the habit's first answer, where it starts counting.
    let standing: Standing?
    let chain: Int
    /// Times done and what the target asks for, over the days that count today.
    let done: Int
    let pace: Double
    let answeredToday: Bool
    /// Where today would end if answered Yes or No.
    let ifYes: Double
    let ifNo: Double
    let chainIfYes: Int
    let chainIfNo: Int
    let floorPercent: Int
    /// In its first 4 weeks: which of them today falls in, and the day it joins the overall score.
    let building: (week: Int, joinsOverall: Int)?
    /// How the percentage has moved: over the last 12 weeks, or day by day in its first 4.
    let trend: HabitTrend

    init(habit: Habit, today: Int, scoring: Scoring) {
        let history = habit.history
        self.history = history
        standing = scoring.currentStanding(history, today: today)
        chain = scoring.chain(history, today: today)
        let progress = scoring.progress(history, today: today)
        done = progress.done
        pace = progress.pace
        answeredToday = history.answeredDays.contains(today)
        ifYes = scoring.standing(history, today: today, ifDone: true).ratio
        ifNo = scoring.standing(history, today: today, ifDone: false).ratio
        chainIfYes = scoring.chain(history, today: today, ifDone: true)
        chainIfNo = scoring.chain(history, today: today, ifDone: false)
        floorPercent = Scoring.percent(scoring.rules.floor)
        trend = scoring.habitTrend(history, today: today)
        if standing?.isBuilding == true, let startDay = history.startDay, let joinsOverall = scoring.firstDayInOverall(history) {
            building = (week: (today - startDay) / 7 + 1, joinsOverall: joinsOverall)
        } else {
            building = nil
        }
    }

    /// Nil until the habit's first answer. In its first 4 weeks it counts all 4, so it grows.
    var ratio: Double? { standing?.ratio }
    var tier: Tier? { standing?.tier }

    /// No answers yet, so nothing to score.
    var isNew: Bool { standing == nil }

    /// "96%", or "New" before the first answer.
    var percentText: String { ratio.map { "\(Scoring.percent($0))%" } ?? "New" }

    /// "projected 93%" in the first 4 weeks: where the percentage lands if the pace so far holds.
    /// The same number that gives the tier, so it agrees with the colour. Nil otherwise.
    var projectedText: String? {
        guard let standing, standing.isBuilding else { return nil }
        return HabitSummary.projectedText(standing.ratioSoFar)
    }

    static func projectedText(_ ratioSoFar: Double) -> String {
        "projected \(Scoring.percent(ratioSoFar))%"
    }

    /// The tier's colour, muted before the first answer.
    var percentColor: Color { tier?.text ?? Theme.muted }

    var chainText: String { HabitSummary.chainText(chain) }

    static func chainText(_ days: Int) -> String {
        days > 0 ? "\(days)-day chain" : "No chain yet"
    }

    /// "20 done, pace 19.3", "Dialing in, week 2 of 4", or "No answers yet".
    var progressText: String {
        if isNew { return "No answers yet" }
        if let building { return "Dialing in, week \(building.week) of 4" }
        return "\(done) done, pace \(HabitSummary.tidy(pace))"
    }

    /// "24-day chain · 20 done, pace 19.3", "10-day chain · week 2 of 4", or "No answers yet".
    var statLine: String {
        if isNew { return progressText }
        if let building { return "\(chainText) · week \(building.week) of 4" }
        return "\(chainText) · \(progressText)"
    }

    /// For a habit in its first 4 weeks: "Great start. Joins your score on 18 December."
    var buildingNote: String? {
        guard let building, let tier else { return nil }
        return "\(tier.soFarTitle). Joins your score on \(Day.dayAndMonth(building.joinsOverall))."
    }

    /// One decimal at most, without a trailing ".0".
    static func tidy(_ number: Double) -> String {
        number.formatted(.number.precision(.fractionLength(0...1)))
    }
}

extension Habit {
    /// "5 times a week", "Once a month"
    var targetText: String {
        let unit = period == .week ? "week" : "month"
        switch targetCount {
        case 1: return "Once a \(unit)"
        case 7 where period == .week: return "Every day"
        default: return "\(targetCount) times a \(unit)"
        }
    }

    /// "5 a week", "Every day"
    var shortTargetText: String {
        if period == .week && targetCount == 7 { return "Every day" }
        return "\(targetCount) a \(period == .week ? "week" : "month")"
    }

    /// "20 in any 4 weeks", "about 12 in any 4 weeks"
    var fourWeekText: String {
        Habit.fourWeekText(count: targetCount, period: period)
    }

    static func fourWeekText(count: Int, period: TargetPeriod) -> String {
        switch period {
        case .week:
            return "\(count * 4) in any 4 weeks"
        case .month:
            let inFourWeeks = Double(count) / period.days * 28
            return "about \(Int(inFourWeeks.rounded())) in any 4 weeks"
        }
    }
}
