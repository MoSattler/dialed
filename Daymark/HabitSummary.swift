import Foundation
import DaymarkCore

/// Everything the screens show about one habit today, worked out once from its answers.
struct HabitSummary {
    let history: HabitHistory
    let ratio: Double
    let tier: Tier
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

    init(habit: Habit, today: Int, scoring: Scoring) {
        let history = habit.history
        self.history = history
        ratio = scoring.currentRatio(history, today: today)
        tier = scoring.tier(ratio)
        chain = scoring.chain(history, today: today)
        let progress = scoring.progress(history, today: today)
        done = progress.done
        pace = progress.pace
        answeredToday = history.answeredDays.contains(today)
        ifYes = scoring.ratio(history, today: today, ifDone: true)
        ifNo = scoring.ratio(history, today: today, ifDone: false)
        chainIfYes = scoring.chain(history, today: today, ifDone: true)
        chainIfNo = scoring.chain(history, today: today, ifDone: false)
        floorPercent = Scoring.percent(scoring.rules.floor)
    }

    var percentText: String { "\(Scoring.percent(ratio))%" }

    var chainText: String { HabitSummary.chainText(chain) }

    static func chainText(_ days: Int) -> String {
        days > 0 ? "\(days)-day chain" : "No chain yet"
    }

    /// "24-day chain · 20 done, pace 19.3"
    var statLine: String {
        "\(chainText) · \(done) done, pace \(HabitSummary.tidy(pace))"
    }

    /// What answering today changes. Shown while today is selected and unanswered.
    func todayHint(scoring: Scoring) -> String {
        let yes = Scoring.percent(ifYes)
        let no = Scoring.percent(ifNo)
        switch scoring.tier(ifNo) {
        case .onPace:
            return chain > 0
                ? "On pace. Even a No today keeps your \(chain)-day chain."
                : "On pace. A No today costs nothing."
        case .okay:
            return chain > 0
                ? "A No today leaves you at \(no)%, still above \(floorPercent)%, so your \(chain)-day chain holds. Yes takes you to \(yes)%."
                : "A No today leaves you at \(no)%, still above \(floorPercent)%. Yes takes you to \(yes)%."
        case .below:
            return chain > 0
                ? "Yes takes you to \(yes)% and keeps your \(chain)-day chain. No breaks it."
                : "Yes takes you to \(yes)% and starts a new chain."
        }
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
