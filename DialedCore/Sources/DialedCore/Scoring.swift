import Foundation

/// The numbers the scoring rules depend on. See design/README.md.
public struct ScoringRules: Sendable, Equatable {
    /// A habit is judged over this many days, ending today.
    public var windowDays: Int
    /// At or above this share of the target a habit is okay. It is also the share a habit's streak
    /// asks for, unless the habit sets its own.
    public var floor: Double
    /// At or above this overall score the verdict is "on track".
    public var onTrackFrom: Double

    public init(windowDays: Int = 28, floor: Double = 0.9, onTrackFrom: Double = 0.85) {
        self.windowDays = windowDays
        self.floor = floor
        self.onTrackFrom = onTrackFrom
    }

    public static let standard = ScoringRules()
}

/// How often a habit should be done.
public enum TargetPeriod: String, Sendable, CaseIterable {
    case week
    case month

    /// Average length in days.
    public var days: Double {
        switch self {
        case .week: return 7
        case .month: return 365.25 / 12
        }
    }
}

/// One habit's answers, with days as whole numbers (any fixed day count works, as long as
/// consecutive calendar days differ by one).
///
/// A habit counts from its first answer, so a habit without answers has no score yet. From then
/// on it is judged like any other: days before the first answer count as not done.
///
/// Codable so the app can hand it to the Home Screen widget, which scores it itself.
public struct HabitHistory: Sendable, Equatable, Codable {
    /// Times per day the target asks for, for example 5.0 / 7 for five times a week.
    public var ratePerDay: Double
    /// The share of the target that keeps the habit's streak, for example 0.9.
    public var successShare: Double
    /// Days answered Yes.
    public private(set) var doneDays: Set<Int>
    /// Days answered at all, Yes or No.
    public private(set) var answeredDays: Set<Int>
    /// The first answered day, where the habit starts counting. Nil until something is answered.
    public private(set) var startDay: Int?

    public init(
        ratePerDay: Double,
        successShare: Double = ScoringRules.standard.floor,
        doneDays: Set<Int> = [],
        answeredDays: Set<Int> = []
    ) {
        self.ratePerDay = ratePerDay
        self.successShare = successShare
        self.doneDays = doneDays
        self.answeredDays = answeredDays.union(doneDays)
        startDay = self.answeredDays.min()
    }

    public init(
        count: Int,
        per period: TargetPeriod,
        successShare: Double = ScoringRules.standard.floor,
        doneDays: Set<Int> = [],
        answeredDays: Set<Int> = []
    ) {
        self.init(
            ratePerDay: Double(count) / period.days,
            successShare: successShare,
            doneDays: doneDays,
            answeredDays: answeredDays
        )
    }

    /// The same answers with `day` answered Yes (done) or No.
    public func answering(_ day: Int, done: Bool) -> HabitHistory {
        var answered = self
        answered.answeredDays.insert(day)
        if done {
            answered.doneDays.insert(day)
        } else {
            answered.doneDays.remove(day)
        }
        answered.startDay = min(startDay ?? day, day)
        return answered
    }
}

public enum Tier: Sendable, Equatable {
    /// 100% of the target or more.
    case onPace
    /// At or above the floor, below 100%.
    case okay
    /// Below the floor.
    case below
}

public enum Verdict: Sendable, Equatable {
    case spectacular
    case onTrack
    case needsToImprove
}

/// Where a habit stands at the end of a day: the 4-week percentage and its tier. A new habit is
/// judged the same way, so its percentage grows over its first 4 weeks.
/// The overall score as Today and the widget show it.
public struct TodayScore: Sendable, Equatable {
    public var overall: Double
    /// In points, from the score at the end of the day 7 days ago. 0 when there was no score then.
    public var change: Int

    public init(overall: Double, change: Int) {
        self.overall = overall
        self.change = change
    }
}

public struct Standing: Sendable, Equatable {
    /// Times done divided by what the target asks for over the whole window.
    public var ratio: Double
    public var tier: Tier
}

/// What one day looks like in a week strip or month grid.
public struct DayState: Sendable, Equatable {
    public var answered: Bool
    public var done: Bool
    /// The habit's tier at the end of that day. Nil while the day is unanswered.
    public var tier: Tier?
    /// The 4-week percentage at the end of that day, which picks the day's colour on the scale from 0%
    /// to 100%. Nil while the day is unanswered.
    public var ratio: Double?
    /// The day is part of a streak. False while the day is unanswered.
    public var inStreak: Bool
}

/// A straight stretch of a habit's trend line that stays in one tier. Positions count from the
/// oldest value shown, so they match the indices of `HabitTrend.values`.
public struct TrendStretch: Sendable, Equatable {
    public var fromPosition: Double
    public var fromRatio: Double
    public var toPosition: Double
    public var toRatio: Double
    public var tier: Tier

    public init(fromPosition: Double, fromRatio: Double, toPosition: Double, toRatio: Double, tier: Tier) {
        self.fromPosition = fromPosition
        self.fromRatio = fromRatio
        self.toPosition = toPosition
        self.toRatio = toRatio
        self.tier = tier
    }
}

/// How a habit's percentage has moved, for drawing it as a line.
public struct HabitTrend: Sendable, Equatable {
    /// The ratio at the end of each day, oldest first. Nil before the first answer.
    public var values: [Double?]
    /// The same line cut into stretches that each stay in one tier.
    public var stretches: [TrendStretch]
}

public struct Scoring: Sendable {
    public let rules: ScoringRules

    public init(rules: ScoringRules = .standard) {
        self.rules = rules
    }

    // Tolerance for comparing ratios that are exactly on a threshold, like 18 of 20 against 0.9.
    private let epsilon = 1e-9

    /// Where the habit stands over the `length` days ending on `lastDay`. Nil before its first answer.
    func standing(_ history: HabitHistory, lastDay: Int, length: Int) -> Standing? {
        guard let startDay = history.startDay, startDay <= lastDay, history.ratePerDay > 0 else { return nil }
        let firstDay = lastDay - length + 1
        let done = (max(firstDay, startDay)...lastDay).filter { history.doneDays.contains($0) }.count
        let ratio = Double(done) / (history.ratePerDay * Double(length))
        return Standing(ratio: ratio, tier: tier(ratio))
    }

    /// Where the habit stands at the end of `day`. An unanswered day counts as not done.
    public func standing(_ history: HabitHistory, endOf day: Int) -> Standing? {
        standing(history, lastDay: day, length: rules.windowDays)
    }

    /// Where the habit stands today, nil until it has an answer. Until today is answered it is
    /// left out, so the window is one day shorter.
    public func currentStanding(_ history: HabitHistory, today: Int) -> Standing? {
        if history.answeredDays.contains(today) {
            return standing(history, endOf: today)
        }
        return standing(history, lastDay: today - 1, length: rules.windowDays - 1)
    }

    /// Where today would end, if it were answered Yes or No.
    public func standing(_ history: HabitHistory, today: Int, ifDone done: Bool) -> Standing {
        // Once today is answered the habit has at least today to count.
        standing(history.answering(today, done: done), endOf: today)!
    }

    public func tier(_ ratio: Double) -> Tier {
        if ratio >= 1 - epsilon { return .onPace }
        if ratio >= rules.floor - epsilon { return .okay }
        return .below
    }

    /// Times done and what the target asks for, over the days that really count today.
    public func progress(_ history: HabitHistory, today: Int) -> (done: Int, pace: Double) {
        guard let startDay = history.startDay else { return (0, 0) }
        let answeredToday = history.answeredDays.contains(today)
        let lastDay = answeredToday ? today : today - 1
        let length = answeredToday ? rules.windowDays : rules.windowDays - 1
        let firstDay = max(lastDay - length + 1, startDay)
        guard firstDay <= lastDay else { return (0, 0) }
        let done = (firstDay...lastDay).filter { history.doneDays.contains($0) }.count
        // The whole window, as for the percentage, also for a habit younger than 4 weeks.
        return (done, history.ratePerDay * Double(length))
    }

    public func dayState(_ history: HabitHistory, day: Int) -> DayState {
        let answered = history.answeredDays.contains(day)
        let standing = answered ? standing(history, endOf: day) : nil
        return DayState(
            answered: answered,
            done: history.doneDays.contains(day),
            tier: standing?.tier,
            ratio: standing?.ratio,
            inStreak: answered && streak(history, lastDay: day) > 0
        )
    }

    /// The streak today: up to today if it is answered, else up to yesterday.
    public func streak(_ history: HabitHistory, today: Int) -> Int {
        streak(history, lastDay: history.answeredDays.contains(today) ? today : today - 1)
    }

    /// The streak today would end on, if it were answered Yes or No.
    public func streak(_ history: HabitHistory, today: Int, ifDone done: Bool) -> Int {
        streak(history.answering(today, done: done), today: today)
    }

    /// The length of the streak at the end of `lastDay`.
    ///
    /// A streak starts on a day the habit is done and lasts while the habit is at its success share or above,
    /// measured from the streak's first day over the window's length at most. So a young streak is
    /// judged by what happened since it started, and an old one by the same 4 weeks as the percentage.
    func streak(_ history: HabitHistory, lastDay: Int) -> Int {
        guard let startDay = history.startDay, startDay <= lastDay, history.ratePerDay > 0 else { return 0 }
        var length = 0
        var doneCounted = 0
        for day in startDay...lastDay {
            let done = history.doneDays.contains(day)
            guard length > 0 || done else { continue }
            if done { doneCounted += 1 }
            // Once the streak is longer than the window, its oldest day drops out.
            if length >= rules.windowDays, history.doneDays.contains(day - rules.windowDays) { doneCounted -= 1 }
            let daysCounted = min(length + 1, rules.windowDays)
            let ratio = Double(doneCounted) / (history.ratePerDay * Double(daysCounted))
            if ratio < history.successShare - epsilon {
                length = 0
                doneCounted = 0
            } else {
                length += 1
            }
        }
        return length
    }

    /// The share of the target done in the 7 days ending today. An unanswered today counts as not
    /// done. Nil before the first answer.
    public func weekRatio(_ history: HabitHistory, today: Int) -> Double? {
        standing(history, lastDay: today, length: 7)?.ratio
    }

    /// The average of the habits with answers, each counting for at most 100%. Nil when there are none.
    public func overall(_ standings: [Standing]) -> Double? {
        average(standings.map(\.ratio))
    }

    /// Each counts for at most 100%, so a strong habit can't hide a weak one.
    private func average(_ ratios: [Double]) -> Double? {
        guard !ratios.isEmpty else { return nil }
        return ratios.reduce(0) { $0 + min($1, 1) } / Double(ratios.count)
    }

    /// The overall score today and its change in points from the end of the day 7 days ago. Nil until
    /// a habit has an answer.
    public func todayScore(_ histories: [HabitHistory], today: Int) -> TodayScore? {
        guard let overall = overall(histories.compactMap { currentStanding($0, today: today) }) else { return nil }
        let weekAgo = overallTrend(histories, today: today, days: 8).first ?? nil
        return TodayScore(overall: overall, change: weekAgo.map { Scoring.percent(overall) - Scoring.percent($0) } ?? 0)
    }

    /// The verdict is taken from the percentage as shown, so 99.6% reads 100% and is spectacular.
    public func verdict(_ overall: Double) -> Verdict {
        let shown = Scoring.percent(overall)
        if shown >= 100 { return .spectacular }
        if Double(shown) >= rules.onTrackFrom * 100 - epsilon { return .onTrack }
        return .needsToImprove
    }

    /// The longest trend, 12 weeks.
    public static let trendDaysMax = 84
    /// The shortest trend, 4 weeks.
    public static let trendDaysMin = 28

    /// The trend's length in days: the last 12 weeks, or since the first answer when that is more recent,
    /// but at least 4 weeks.
    public func trendDays(since startDay: Int?, today: Int) -> Int {
        guard let startDay else { return Self.trendDaysMin }
        return min(max(today - startDay + 1, Self.trendDaysMin), Self.trendDaysMax)
    }

    /// Where the habit stood at the end of each of the last `days` days, oldest first, nil before the
    /// first answer. The last value is today's.
    func dailyStandings(_ history: HabitHistory, today: Int, days: Int) -> [Standing?] {
        (0..<days).map { index in
            let daysBack = days - 1 - index
            if daysBack == 0 { return currentStanding(history, today: today) }
            return standing(history, endOf: today - daysBack)
        }
    }

    /// The ratio at the end of each of the last `days` days, oldest first, nil before the first answer.
    /// The last value is today's.
    public func trend(_ history: HabitHistory, today: Int, days: Int = trendDaysMax) -> [Double?] {
        dailyStandings(history, today: today, days: days).map { $0?.ratio }
    }

    /// A habit's trend line over the last `days` days.
    public func habitTrend(_ history: HabitHistory, today: Int, days: Int = trendDaysMax) -> HabitTrend {
        let standings = dailyStandings(history, today: today, days: days)
        return HabitTrend(values: standings.map { $0?.ratio }, stretches: stretches(standings))
    }

    /// The line through `standings` cut into stretches that each stay in one tier, oldest first.
    /// Between two steps the line is straight, and it changes tier where it crosses the floor or the
    /// target.
    private func stretches(_ standings: [Standing?]) -> [TrendStretch] {
        var stretches: [TrendStretch] = []
        for index in standings.indices.dropFirst() {
            guard let from = standings[index - 1], let to = standings[index] else { continue }
            let change = to.ratio - from.ratio
            // How far along this step each threshold is crossed, in order.
            let crossings = [rules.floor, 1.0]
                .map { ($0 - from.ratio) / change }
                .filter { $0.isFinite && $0 > epsilon && $0 < 1 - epsilon }
                .sorted()
            let cuts = [0] + crossings + [1]
            for (start, end) in zip(cuts, cuts.dropFirst()) {
                let middle = (start + end) / 2
                stretches.append(TrendStretch(
                    fromPosition: Double(index - 1) + start,
                    fromRatio: from.ratio + (to.ratio - from.ratio) * start,
                    toPosition: Double(index - 1) + end,
                    toRatio: from.ratio + (to.ratio - from.ratio) * end,
                    tier: tier(from.ratio + change * middle)
                ))
            }
        }
        return stretches
    }

    /// The overall score at the end of each of the last `days` days, oldest first, over the habits
    /// answered by then. Nil where there were none.
    public func overallTrend(_ histories: [HabitHistory], today: Int, days: Int = trendDaysMax) -> [Double?] {
        let standings = histories.map { dailyStandings($0, today: today, days: days) }
        return (0..<days).map { index in
            overall(standings.compactMap { $0[index] })
        }
    }

    public static func percent(_ ratio: Double) -> Int {
        Int((ratio * 100).rounded())
    }
}
