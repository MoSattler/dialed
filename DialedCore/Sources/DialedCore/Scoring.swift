import Foundation

/// The numbers the scoring rules depend on. See design/README.md.
public struct ScoringRules: Sendable, Equatable {
    /// A habit is judged over this many days, ending today.
    public var windowDays: Int
    /// At or above this share of the target a habit is okay and its chain holds.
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
/// A habit counts from its first answer, so a habit without answers has no score yet. Its first
/// 4 weeks it is building; see `Standing`.
public struct HabitHistory: Sendable, Equatable {
    /// Times per day the target asks for, for example 5.0 / 7 for five times a week.
    public var ratePerDay: Double
    /// Days answered Yes.
    public private(set) var doneDays: Set<Int>
    /// Days answered at all, Yes or No.
    public private(set) var answeredDays: Set<Int>
    /// The first answered day, where the habit starts counting. Nil until something is answered.
    public private(set) var startDay: Int?

    public init(ratePerDay: Double, doneDays: Set<Int> = [], answeredDays: Set<Int> = []) {
        self.ratePerDay = ratePerDay
        self.doneDays = doneDays
        self.answeredDays = answeredDays.union(doneDays)
        startDay = self.answeredDays.min()
    }

    public init(count: Int, per period: TargetPeriod, doneDays: Set<Int> = [], answeredDays: Set<Int> = []) {
        self.init(ratePerDay: Double(count) / period.days, doneDays: doneDays, answeredDays: answeredDays)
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

/// Where a habit stands at the end of a day.
///
/// The ratio always counts the whole window. In a habit's first 4 weeks part of the window lies
/// before its first answer, so the ratio grows as the weeks pass. Until then the habit is building:
/// its tier is judged on the days since the first answer, and it is left out of the overall score.
public struct Standing: Sendable, Equatable {
    /// Times done divided by what the target asks for over the whole window.
    public var ratio: Double
    /// Times done divided by what the target asks for on the days since the first answer: the pace so
    /// far, which is where the percentage lands if that pace holds. It gives the tier. The same as
    /// `ratio` once the first 4 weeks are complete.
    public var ratioSoFar: Double
    public var tier: Tier
    /// The window still reaches back before the first answer.
    public var isBuilding: Bool
}

/// What one day looks like in a week strip or month grid.
public struct DayState: Sendable, Equatable {
    public var answered: Bool
    public var done: Bool
    /// The habit's tier at the end of that day. Nil while the day is unanswered.
    public var tier: Tier?
    /// The ratio that gives the tier, which also picks the day's colour on the scale from 0% to 100%.
    /// Nil while the day is unanswered.
    public var pace: Double?
}

/// A straight stretch of a habit's trend line that stays in one tier. Positions count from the
/// oldest value shown, so they match the indices of `HabitTrend.values`.
public struct TrendStretch: Sendable, Equatable {
    public var fromPosition: Double
    public var fromRatio: Double
    public var toPosition: Double
    public var toRatio: Double
    public var tier: Tier
    /// The ratio that gives the colour at each end: the pace so far in a habit's first 4 weeks,
    /// the ratio after that.
    public var fromPace: Double
    public var toPace: Double

    public init(fromPosition: Double, fromRatio: Double, toPosition: Double, toRatio: Double, tier: Tier, fromPace: Double, toPace: Double) {
        self.fromPosition = fromPosition
        self.fromRatio = fromRatio
        self.toPosition = toPosition
        self.toRatio = toRatio
        self.tier = tier
        self.fromPace = fromPace
        self.toPace = toPace
    }
}

/// How a habit's percentage has moved, for drawing it as a line.
public struct HabitTrend: Sendable, Equatable {
    /// The ratio at each step, oldest first. Nil before the first answer and after today.
    public var values: [Double?]
    /// The same line cut into stretches that each stay in one tier, for drawing it in their colours.
    public var stretches: [TrendStretch]
    /// In the habit's first 4 weeks the steps are their days, so the line fills in as they pass.
    /// After that they are weeks.
    public var isDaily: Bool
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
        guard startDay > firstDay else {
            return Standing(ratio: ratio, ratioSoFar: ratio, tier: tier(ratio), isBuilding: false)
        }
        // Building: the times done since the first answer against the exact share the target asks for
        // in those days. Three a week, done once in its first 6 days, is 1 of 2.57: 39%.
        let owed = history.ratePerDay * Double(lastDay - startDay + 1)
        let ratioSoFar = Double(done) / owed
        return Standing(ratio: ratio, ratioSoFar: ratioSoFar, tier: tier(ratioSoFar), isBuilding: true)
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

    /// The day a habit's first 4 weeks are complete and it joins the overall score, whether or not
    /// that day is answered yet. Nil before its first answer.
    public func firstDayInOverall(_ history: HabitHistory) -> Int? {
        history.startDay.map { $0 + rules.windowDays - 1 }
    }

    /// The day the overall score starts: when the first habit has finished its first 4 weeks.
    /// Nil before any answer.
    public func overallStartDay(_ histories: [HabitHistory]) -> Int? {
        histories.compactMap(firstDayInOverall).min()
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
        return (done, history.ratePerDay * Double(lastDay - firstDay + 1))
    }

    public func dayState(_ history: HabitHistory, day: Int) -> DayState {
        let answered = history.answeredDays.contains(day)
        let standing = answered ? standing(history, endOf: day) : nil
        return DayState(
            answered: answered,
            done: history.doneDays.contains(day),
            tier: standing?.tier,
            pace: standing?.ratioSoFar
        )
    }

    /// A day keeps the chain if the habit was done, or if it stayed at or above the floor without it.
    public func keepsChain(_ history: HabitHistory, day: Int) -> Bool {
        if history.doneDays.contains(day) { return true }
        guard let standing = standing(history, endOf: day) else { return false }
        return standing.tier != .below
    }

    /// Days in a row that kept the chain, ending today if it is answered, else yesterday.
    public func chain(_ history: HabitHistory, today: Int) -> Int {
        guard let startDay = history.startDay else { return 0 }
        var day = history.answeredDays.contains(today) ? today : today - 1
        var length = 0
        while day >= startDay, keepsChain(history, day: day) {
            length += 1
            day -= 1
        }
        return length
    }

    /// The chain length today would end on, if it were answered Yes or No.
    public func chain(_ history: HabitHistory, today: Int, ifDone done: Bool) -> Int {
        chain(history.answering(today, done: done), today: today)
    }

    /// The average of the habits past their first 4 weeks, each counting for at most 100%. Nil when
    /// there are none. A habit still building is left out, as its percentage is still growing.
    public func overall(_ standings: [Standing]) -> Double? {
        average(standings.filter { !$0.isBuilding }.map(\.ratio))
    }

    /// Until a habit has finished its first 4 weeks, the overall score is dialing in: the average of
    /// the habits still in them, each counting for at most 100%. The score counts their full 4 weeks,
    /// so it grows as theirs do. `soFar` counts the days since each first answer and gives the verdict
    /// so far. Nil when there are none.
    public func dialingIn(_ standings: [Standing]) -> (score: Double, soFar: Double)? {
        let building = standings.filter(\.isBuilding)
        guard let score = average(building.map(\.ratio)), let soFar = average(building.map(\.ratioSoFar)) else { return nil }
        return (score, soFar)
    }

    /// Each counts for at most 100%, so a strong habit can't hide a weak one.
    private func average(_ ratios: [Double]) -> Double? {
        guard !ratios.isEmpty else { return nil }
        return ratios.reduce(0) { $0 + min($1, 1) } / Double(ratios.count)
    }

    /// The verdict is taken from the percentage as shown, so 99.6% reads 100% and is spectacular.
    public func verdict(_ overall: Double) -> Verdict {
        let shown = Scoring.percent(overall)
        if shown >= 100 { return .spectacular }
        if Double(shown) >= rules.onTrackFrom * 100 - epsilon { return .onTrack }
        return .needsToImprove
    }

    /// Where the habit stood at the end of each of the last `weeks` weeks, oldest first, nil before
    /// the first answer. The last value is today's.
    func weeklyStandings(_ history: HabitHistory, today: Int, weeks: Int) -> [Standing?] {
        (0..<weeks).map { index in
            let weeksBack = weeks - 1 - index
            if weeksBack == 0 { return currentStanding(history, today: today) }
            return standing(history, endOf: today - 7 * weeksBack)
        }
    }

    /// The ratio at the end of each of the last `weeks` weeks, oldest first, nil before the first
    /// answer. The last value is today's.
    public func trend(_ history: HabitHistory, today: Int, weeks: Int = 12) -> [Double?] {
        weeklyStandings(history, today: today, weeks: weeks).map { $0?.ratio }
    }

    /// Where the habit stood at the end of each day of its first 4 weeks, from its first answer to
    /// the day it joins the overall score. Today's is the current one; later days are nil. Empty
    /// before the first answer.
    func dialingInStandings(_ history: HabitHistory, today: Int) -> [Standing?] {
        guard let first = history.startDay, let last = firstDayInOverall(history) else { return [] }
        return (first...last).map { day in
            guard day <= today else { return nil }
            return day == today ? currentStanding(history, today: today) : standing(history, endOf: day)
        }
    }

    /// A habit's trend line: day by day across its first 4 weeks while it is dialing in, so there is
    /// a line from the second day on, then week by week over the last `weeks` weeks.
    public func habitTrend(_ history: HabitHistory, today: Int, weeks: Int = 12) -> HabitTrend {
        let isDaily = currentStanding(history, today: today)?.isBuilding == true
        let standings = isDaily ? dialingInStandings(history, today: today) : weeklyStandings(history, today: today, weeks: weeks)
        return HabitTrend(values: standings.map { $0?.ratio }, stretches: stretches(standings), isDaily: isDaily)
    }

    /// The line through `standings` cut into stretches that each stay in one tier, oldest first.
    /// Between two steps the line is straight, and it changes tier where the ratio that gives the
    /// tier crosses the floor or the target. In a habit's first 4 weeks that is the ratio on the days
    /// so far, so a start on pace is not drawn as below while its percentage still grows.
    private func stretches(_ standings: [Standing?]) -> [TrendStretch] {
        var stretches: [TrendStretch] = []
        for index in standings.indices.dropFirst() {
            guard let from = standings[index - 1], let to = standings[index] else { continue }
            let change = to.ratioSoFar - from.ratioSoFar
            // How far along this step each threshold is crossed, in order.
            let crossings = [rules.floor, 1.0]
                .map { ($0 - from.ratioSoFar) / change }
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
                    tier: tier(from.ratioSoFar + change * middle),
                    fromPace: from.ratioSoFar + change * start,
                    toPace: from.ratioSoFar + change * end
                ))
            }
        }
        return stretches
    }

    /// The overall score at the end of each of the last `weeks` weeks, oldest first, over the
    /// habits past their first 4 weeks by then. Nil where there were none.
    public func overallTrend(_ histories: [HabitHistory], today: Int, weeks: Int = 12) -> [Double?] {
        let standings = histories.map { weeklyStandings($0, today: today, weeks: weeks) }
        return (0..<weeks).map { index in
            overall(standings.compactMap { $0[index] })
        }
    }

    /// While dialing in: the dialing-in score at the end of each day from the first answer to the day
    /// the overall score starts, so 4 weeks in all. Today's value is the current one; later days are
    /// nil. Empty before any answer.
    public func dialingInTrend(_ histories: [HabitHistory], today: Int) -> [Double?] {
        guard let first = histories.compactMap(\.startDay).min(), let start = overallStartDay(histories) else { return [] }
        return (first...start).map { day in
            guard day <= today else { return nil }
            let standings = histories.compactMap { day == today ? currentStanding($0, today: today) : standing($0, endOf: day) }
            return dialingIn(standings)?.score
        }
    }

    public static func percent(_ ratio: Double) -> Int {
        Int((ratio * 100).rounded())
    }
}
