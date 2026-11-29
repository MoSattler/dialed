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
/// A habit counts from its first answer. Days before it don't count at all, so a habit without
/// answers has no score yet.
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

/// What one day looks like in a week strip or month grid.
public struct DayState: Sendable, Equatable {
    public var answered: Bool
    public var done: Bool
    /// Where the average stood at the end of that day. Nil while the day is unanswered.
    public var tier: Tier?
}

public struct Scoring: Sendable {
    public let rules: ScoringRules

    public init(rules: ScoringRules = .standard) {
        self.rules = rules
    }

    // Tolerance for comparing ratios that are exactly on a threshold, like 18 of 20 against 0.9.
    private let epsilon = 1e-9

    /// Times done divided by what the target asks for, over the `length` days ending on `lastDay`,
    /// leaving out any before the habit's first answer. Nil when that leaves no days.
    func ratio(_ history: HabitHistory, lastDay: Int, length: Int) -> Double? {
        guard let startDay = history.startDay, history.ratePerDay > 0 else { return nil }
        let firstDay = max(lastDay - length + 1, startDay)
        guard firstDay <= lastDay else { return nil }
        let done = (firstDay...lastDay).filter { history.doneDays.contains($0) }.count
        return Double(done) / (history.ratePerDay * Double(lastDay - firstDay + 1))
    }

    /// The ratio over the window ending on `day`. An unanswered day counts as not done.
    public func ratio(_ history: HabitHistory, endOf day: Int) -> Double? {
        ratio(history, lastDay: day, length: rules.windowDays)
    }

    /// The ratio to show today, nil until the habit has an answer. Until today is answered it is
    /// left out, so the window is one day shorter.
    public func currentRatio(_ history: HabitHistory, today: Int) -> Double? {
        if history.answeredDays.contains(today) {
            return ratio(history, endOf: today)
        }
        return ratio(history, lastDay: today - 1, length: rules.windowDays - 1)
    }

    /// The ratio today would end on, if it were answered Yes or No.
    public func ratio(_ history: HabitHistory, today: Int, ifDone done: Bool) -> Double {
        // Once today is answered the habit has at least today to count.
        ratio(history.answering(today, done: done), endOf: today)!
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
        return DayState(
            answered: answered,
            done: history.doneDays.contains(day),
            tier: answered ? ratio(history, endOf: day).map { tier($0) } : nil
        )
    }

    /// A day keeps the chain if the habit was done, or if the average stayed at or above the
    /// floor without it.
    public func keepsChain(_ history: HabitHistory, day: Int) -> Bool {
        if history.doneDays.contains(day) { return true }
        guard let ratio = ratio(history, endOf: day) else { return false }
        return tier(ratio) != .below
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

    /// The average of all habits, each counting for at most 100%. Nil without habits.
    public func overall(_ ratios: [Double]) -> Double? {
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

    /// The ratio at the end of each of the last `weeks` weeks, oldest first, nil before the first
    /// answer. The last value is today's.
    public func trend(_ history: HabitHistory, today: Int, weeks: Int = 12) -> [Double?] {
        (0..<weeks).map { index in
            let weeksBack = weeks - 1 - index
            if weeksBack == 0 { return currentRatio(history, today: today) }
            return ratio(history, endOf: today - 7 * weeksBack)
        }
    }

    /// The overall score at the end of each of the last `weeks` weeks, oldest first, over the
    /// habits answered by then. Nil where none was.
    public func overallTrend(_ histories: [HabitHistory], today: Int, weeks: Int = 12) -> [Double?] {
        let trends = histories.map { trend($0, today: today, weeks: weeks) }
        return (0..<weeks).map { index in
            overall(trends.compactMap { $0[index] })
        }
    }

    public static func percent(_ ratio: Double) -> Int {
        Int((ratio * 100).rounded())
    }
}
