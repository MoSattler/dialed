import SwiftUI
import DialedCore

/// Everything the screens show about one habit today, worked out once from its answers.
struct HabitSummary {
    let history: HabitHistory
    /// Nil until the habit's first answer, where it starts counting.
    let standing: Standing?
    let chain: Int
    /// Days in a row at the floor or above, measured from the streak's first day.
    let momentumStreak: Int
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
    /// How the percentage has moved, a value a day, over the last 12 weeks or since the first answer.
    let trend: HabitTrend

    init(habit: Habit, today: Int, scoring: Scoring) {
        let history = habit.history
        self.history = history
        standing = scoring.currentStanding(history, today: today)
        chain = scoring.chain(history, today: today)
        momentumStreak = scoring.momentumStreak(history, today: today)
        let progress = scoring.progress(history, today: today)
        done = progress.done
        pace = progress.pace
        answeredToday = history.answeredDays.contains(today)
        ifYes = scoring.standing(history, today: today, ifDone: true).ratio
        ifNo = scoring.standing(history, today: today, ifDone: false).ratio
        chainIfYes = scoring.chain(history, today: today, ifDone: true)
        chainIfNo = scoring.chain(history, today: today, ifDone: false)
        floorPercent = Scoring.percent(scoring.rules.floor)
        trend = scoring.habitTrend(history, today: today, days: scoring.trendDays(since: history.startDay, today: today))
    }

    /// Nil until the habit's first answer. In its first 4 weeks it counts all 4, so it grows.
    var ratio: Double? { standing?.ratio }
    var tier: Tier? { standing?.tier }

    /// No answers yet, so nothing to score.
    var isNew: Bool { standing == nil }

    /// "96%", or "New" before the first answer.
    var percentText: String { ratio.map { "\(Scoring.percent($0))%" } ?? "New" }

    /// The colour of the percentage shown, muted before the first answer.
    var percentColor: Color { ratio.map(PaceScale.text) ?? Theme.muted }

    var chainText: String { HabitSummary.chainText(chain) }

    static func chainText(_ days: Int) -> String {
        days > 0 ? "\(days)-day chain" : "No chain yet"
    }

    /// "20 done, pace 19.3", or "No answers yet".
    var progressText: String {
        if isNew { return "No answers yet" }
        return "\(done) done, pace \(HabitSummary.tidy(pace))"
    }

    /// "24-day chain · 20 done, pace 19.3", or "No answers yet".
    var statLine: String {
        if isNew { return progressText }
        return "\(chainText) · \(progressText)"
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
