import SwiftUI
import SwiftData
import DialedCore

/// The overall score: every habit averaged, each counting for at most 100%.
struct ScoreView: View {
    let today: Int

    @Query(sort: \Habit.sortOrder) private var habits: [Habit]

    private let scoring = Scoring()

    var body: some View {
        let summaries = habits.map { ($0, HabitSummary(habit: $0, today: today, scoring: scoring)) }
        let histories = summaries.map(\.1.history)
        // Habits without answers are left out of the score.
        let standings = summaries.compactMap(\.1.standing)
        let overall = scoring.overall(standings)
        let dialingInUntil = overall == nil ? scoring.overallStartDay(histories) : nil
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(dialingInUntil.map { "Dialing in until \(Day.dayAndMonth($0))" } ?? "All habits, last 4 weeks")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.muted)
                    .padding(.horizontal, 4)

                if let overall {
                    hero(overall: overall, histories: histories)
                } else if let dialingIn = scoring.dialingIn(standings), let start = dialingInUntil {
                    dialingInHero(dialingIn, until: start, histories: histories)
                } else {
                    Text(habits.isEmpty ? "No habits yet." : "No answers yet.")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.muted)
                        .card()
                }
                // From the first answer on, also while every habit is still dialing in.
                if !standings.isEmpty {
                    breakdown(summaries)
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
        let twelveWeeksAgo: Double? = hasTwelveWeeks ? trend.first ?? nil : nil
        return VStack(alignment: .leading, spacing: 12) {
            headline(score: overall, colour: PaceScale.onDark(overall), word: verdict.title, note: twelveWeeksAgo.map { change(from: $0, to: overall) })
            TrendChart(values: trend, line: .white, target: Theme.mutedOnDark, dot: PaceScale.onDark(overall), dotBorder: Theme.ink)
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

    /// Until a habit has finished its first 4 weeks: the habits dialing in, how they are doing so far,
    /// and until when.
    private func dialingInHero(_ dialingIn: (score: Double, soFar: Double), until start: Int, histories: [HabitHistory]) -> some View {
        let verdict = scoring.verdict(dialingIn.soFar)
        return VStack(alignment: .leading, spacing: 12) {
            headline(score: dialingIn.score, colour: PaceScale.onDark(dialingIn.soFar), word: verdict.soFarTitle, note: nil)
            // Day by day across the 4 weeks, so the line fills in as they pass.
            TrendChart(values: scoring.dialingInTrend(histories, today: today), unit: "days", line: .white, target: Theme.mutedOnDark, dot: PaceScale.onDark(dialingIn.soFar), dotBorder: Theme.ink)
            HStack {
                Text(Day.dayAndMonth(start - scoring.rules.windowDays + 1))
                Spacer()
                Text(Day.dayAndMonth(start))
            }
            .font(.system(size: 11))
            .foregroundStyle(Theme.mutedOnDark)
        }
        .padding(20)
        .background(Theme.ink, in: RoundedRectangle(cornerRadius: 20))
    }

    /// The big percentage, and on the right its verdict in words, with a note under it, in the colour
    /// of the number that decides the verdict.
    private func headline(score: Double, colour: Color, word: String, note: String?) -> some View {
        HStack(alignment: .bottom) {
            Text("\(Scoring.percent(score))%")
                .font(Theme.title(56))
                .foregroundStyle(colour)
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                HStack(spacing: 6) {
                    Circle().fill(colour).frame(width: 8, height: 8)
                    Text(word)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(colour)
                }
                if let note {
                    Text(note)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.mutedOnDark)
                        .multilineTextAlignment(.trailing)
                }
            }
            .padding(.bottom, 6)
        }
    }

    private func change(from first: Double, to now: Double) -> String {
        let before = Scoring.percent(first)
        let after = Scoring.percent(now)
        if after > before { return "Up from \(before)%" }
        if after < before { return "Down from \(before)%" }
        return "No change"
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
                        PaceBar(ratio: summary.ratio ?? 0, colourRatio: summary.colourRatio, floor: scoring.rules.floor)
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

    /// "5 a week · counts as 100% · 24-day chain"
    private func detail(_ habit: Habit, _ summary: HabitSummary) -> String {
        guard let ratio = summary.ratio else { return "\(habit.shortTargetText) · no answers yet" }
        let status: String
        if let building = summary.building, let tier = summary.tier {
            status = "\(tier.soFarTitle.lowercased()) · joins \(Day.dayAndMonth(building.joinsOverall))"
        } else if Scoring.percent(ratio) > 100 {
            status = "counts as 100%"
        } else if summary.tier == .onPace {
            status = "on target"
        } else {
            status = "\(HabitSummary.tidy(max(summary.pace - Double(summary.done), 0))) short"
        }
        return "\(habit.shortTargetText) · \(status) · \(summary.chainText.lowercased())"
    }
}
