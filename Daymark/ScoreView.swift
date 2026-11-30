import SwiftUI
import SwiftData
import DaymarkCore

/// The overall score: every habit averaged, each counting for at most 100%.
struct ScoreView: View {
    let today: Int

    @Query(sort: \Habit.sortOrder) private var habits: [Habit]

    private let scoring = Scoring()

    var body: some View {
        let summaries = habits.map { ($0, HabitSummary(habit: $0, today: today, scoring: scoring)) }
        // Habits without answers or in their first 4 weeks are left out of the score.
        let standings = summaries.compactMap(\.1.standing)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("All habits, last 4 weeks")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.muted)
                    .padding(.horizontal, 4)

                if let overall = scoring.overall(standings) {
                    hero(overall: overall, histories: summaries.map(\.1.history))
                } else {
                    Text(startText(summaries.map(\.1.history)))
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.muted)
                        .card()
                }
                // From the first answer on, also while every habit is still dialing in.
                if !standings.isEmpty {
                    breakdown(summaries)
                    Text("Each habit counts up to 100%, so a strong one can't hide a weak one. A chain holds at \(Scoring.percent(scoring.rules.floor))% or more.")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(Theme.ground)
        .navigationTitle("Score")
        .navigationBarTitleDisplayMode(.large)
    }

    private func hero(overall: Double, histories: [HabitHistory]) -> some View {
        let verdict = scoring.verdict(overall)
        let trend = scoring.overallTrend(histories, today: today)
        // "Twelve weeks ago" only means something if a habit is at least that old.
        let hasTwelveWeeks = histories.contains { ($0.startDay ?? today) <= today - 77 }
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .bottom) {
                Text("\(Scoring.percent(overall))%")
                    .font(Theme.title(56))
                    .foregroundStyle(verdict.colorOnDark)
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    HStack(spacing: 6) {
                        Circle().fill(verdict.colorOnDark).frame(width: 8, height: 8)
                        Text(verdict.title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(verdict.colorOnDark)
                    }
                    if hasTwelveWeeks, let first = trend.first ?? nil {
                        Text(change(from: first, to: overall))
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.mutedOnDark)
                            .multilineTextAlignment(.trailing)
                    }
                }
                .padding(.bottom, 6)
            }
            TrendChart(values: trend, line: .white, target: Theme.mutedOnDark, dot: verdict.colorOnDark, dotBorder: Theme.ink)
            HStack {
                Text("12 weeks ago")
                Spacer()
                Text("today")
            }
            .font(.system(size: 11))
            .foregroundStyle(Theme.mutedOnDark)
        }
        .padding(20)
        .background(Theme.ink, in: RoundedRectangle(cornerRadius: 20))
    }

    /// Until a habit has finished its first 4 weeks there is no score: when it starts.
    private func startText(_ histories: [HabitHistory]) -> String {
        if habits.isEmpty { return "Add a habit to see your score." }
        guard let start = scoring.overallStartDay(histories) else { return "Your score starts once a habit has 4 weeks of answers." }
        return "Your score starts on \(Day.longDate(start)), once a habit has 4 weeks of answers."
    }

    private func change(from first: Double, to now: Double) -> String {
        let before = Scoring.percent(first)
        let after = Scoring.percent(now)
        if after > before { return "Up from \(before)%\ntwelve weeks ago" }
        if after < before { return "Down from \(before)%\ntwelve weeks ago" }
        return "Same as\ntwelve weeks ago"
    }

    private func breakdown(_ summaries: [(Habit, HabitSummary)]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("By habit")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Spacer()
                HStack(spacing: 12) {
                    tickKey(Theme.tick, height: 12, "\(Scoring.percent(scoring.rules.floor))% floor")
                    tickKey(Theme.ink, height: 14, "target")
                }
            }

            ForEach(summaries, id: \.0.persistentModelID) { habit, summary in
                NavigationLink(value: Route.habit(habit.persistentModelID)) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(habit.name)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                            Spacer()
                            Text(summary.percentText)
                                .font(Theme.title(17))
                                .foregroundStyle(summary.percentColor)
                        }
                        PaceBar(ratio: summary.ratio ?? 0, tier: summary.tier, floor: scoring.rules.floor)
                        Text(detail(habit, summary))
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.muted)
                            .multilineTextAlignment(.leading)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .card()
    }

    private func tickKey(_ color: Color, height: CGFloat, _ label: String) -> some View {
        HStack(spacing: 6) {
            Capsule().fill(color).frame(width: 2, height: height)
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(Theme.muted)
        }
    }

    /// "5 a week. Over target, counts as 100%. 24-day chain."
    private func detail(_ habit: Habit, _ summary: HabitSummary) -> String {
        guard let ratio = summary.ratio else { return "\(habit.shortTargetText). No answers yet." }
        if let building = summary.building, let tier = summary.tier {
            return "\(habit.shortTargetText). Dialing in, week \(building.week) of 4: \(tier.title.lowercased()) so far. Joins the overall score on \(Day.dayAndMonth(building.joinsOverall)). \(summary.chainText)."
        }
        let status: String
        if Scoring.percent(ratio) > 100 {
            status = "Over target, counts as 100%."
        } else if summary.tier == .onPace {
            status = "On target."
        } else {
            let short = HabitSummary.tidy(max(summary.pace - Double(summary.done), 0))
            status = "\(summary.done) done, \(short) short\(summary.tier == .okay ? ", still dialed in" : "")."
        }
        return "\(habit.shortTargetText). \(status) \(summary.chainText)."
    }
}
