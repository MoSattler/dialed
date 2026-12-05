import SwiftUI
import SwiftData
import DialedCore

/// One habit in full: its percentage and chain, what today changes, the last four weeks
/// day by day, and how the percentage has moved over twelve weeks.
struct HabitDetailView: View {
    let habit: Habit
    let today: Int

    @State private var showingEdit = false

    private let scoring = Scoring()

    var body: some View {
        let summary = HabitSummary(habit: habit, today: today, scoring: scoring)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("\(habit.targetText) · \(habit.fourWeekText)")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.muted)
                    .padding(.horizontal, 4)

                statCard(summary)
                gridCard(summary)
                trendCard(summary)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(Theme.ground)
        .navigationTitle(habit.name)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { showingEdit = true }
            }
        }
        .sheet(isPresented: $showingEdit) {
            HabitFormView(habit: habit)
        }
    }

    private func statCard(_ summary: HabitSummary) -> some View {
        VStack(spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(summary.percentText)
                        .font(Theme.title(40))
                        .foregroundStyle(summary.percentColor)
                    Text(summary.progressText)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(summary.chain)")
                        .font(Theme.title(40))
                        .foregroundStyle(Theme.ink)
                    Text("day chain")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                }
            }

            PaceBar(
                ratio: summary.answeredToday ? summary.ratio ?? 0 : summary.ifNo,
                colourRatio: summary.colourRatio,
                floor: scoring.rules.floor,
                preview: summary.answeredToday ? 0 : summary.ifYes - summary.ifNo
            )

            if !summary.answeredToday {
                HStack(spacing: 10) {
                    outcome("Do it today", ratio: summary.ifYes, chain: summary.chainIfYes, chainNow: summary.chain)
                    outcome("Leave it", ratio: summary.ifNo, chain: summary.chainIfNo, chainNow: summary.chain)
                }
            }

            if let note = summary.buildingNote {
                Text(note)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card()
    }

    private func outcome(_ title: String, ratio: Double, chain: Int, chainNow: Int) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(chain > 0 ? "chain \(chain)" : (chainNow > 0 ? "chain breaks" : "no chain"))
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
            }
            Spacer()
            Text("\(Scoring.percent(ratio))%")
                .font(Theme.title(22))
                .foregroundStyle(Theme.ink)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private func gridCard(_ summary: HabitSummary) -> some View {
        let days = Array((today - 27)...today)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Last 4 weeks")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.ink)

            // The grid is the last 28 days, so its columns start on the weekday of the first of them.
            HStack(spacing: 6) {
                ForEach(days.prefix(7), id: \.self) { day in
                    Text(Day.weekdayLetter(day))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(days, id: \.self) { day in
                    gridCell(day: day, state: scoring.dayState(summary.history, day: day))
                }
            }

            Legend(doneLabel: "border = done")

            Text("The chain holds on done days and at \(summary.floorPercent)% or more.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    private func gridCell(day: Int, state: DayState) -> some View {
        let shape = RoundedRectangle(cornerRadius: 9)
        let isOpenToday = day == today && !state.answered
        return Text(Day.dayOfMonth(day))
            .font(.system(size: 12, weight: isOpenToday ? .bold : .semibold))
            .foregroundStyle(state.pace.map(PaceScale.textOnFill) ?? (isOpenToday ? Theme.ink : Theme.muted))
            .frame(maxWidth: .infinity, minHeight: 28)
            .background(state.pace.map(PaceScale.fill) ?? (isOpenToday ? Color.clear : Theme.track), in: shape)
            .overlay {
                if state.done {
                    RoundedRectangle(cornerRadius: 6.5).stroke(Color.white.opacity(0.9), lineWidth: 1.5).padding(2.75)
                }
            }
            .overlay {
                if isOpenToday {
                    shape.stroke(Theme.ink, style: StrokeStyle(lineWidth: 2, dash: [4, 3])).padding(1)
                }
            }
            .accessibilityLabel(gridLabel(day: day, state: state))
    }

    private func gridLabel(day: Int, state: DayState) -> String {
        let date = Day.longDate(day)
        guard state.answered, let tier = state.tier else { return "\(date): not answered" }
        return "\(date): \(state.done ? "done" : "rest day"), \(tier.title.lowercased())"
    }

    /// The last 12 weeks, or while the habit is dialing in, its first 4 weeks day by day, so the line
    /// fills in as they pass.
    private func trendCard(_ summary: HabitSummary) -> some View {
        let joins = summary.trend.isDaily ? summary.building?.joinsOverall : nil
        return VStack(alignment: .leading, spacing: 8) {
            Text(joins == nil ? "Last 12 weeks" : "First 4 weeks")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.ink)
            TrendChart(
                values: summary.trend.values,
                stretches: summary.trend.stretches,
                unit: joins == nil ? "weeks" : "days",
                dot: summary.colourRatio.map(PaceScale.fill) ?? Theme.neutralSwatch
            )
            HStack {
                Text(joins.map { Day.dayAndMonth($0 - scoring.rules.windowDays + 1) } ?? "12 weeks ago")
                Spacer()
                Text(joins.map(Day.dayAndMonth) ?? "today")
            }
            .font(.system(size: 11))
            .foregroundStyle(Theme.muted)
        }
        .card()
    }
}
