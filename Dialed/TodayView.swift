import SwiftUI
import SwiftData
import DialedCore

/// Where the user can go from Today and Score.
enum Route: Hashable {
    case habit(PersistentIdentifier)
}

extension View {
    /// Opens a habit's screen from a `Route.habit` link.
    func habitDestination(today: Int) -> some View {
        navigationDestination(for: Route.self) { route in
            switch route {
            case .habit(let id):
                HabitDestination(id: id, today: today)
            }
        }
    }
}

/// A habit's screen, which goes back by itself once the habit is deleted instead of staying empty.
private struct HabitDestination: View {
    let id: PersistentIdentifier
    let today: Int

    @Query private var habits: [Habit]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let habit = habits.first(where: { $0.persistentModelID == id }) {
            HabitDetailView(habit: habit, today: today)
        } else {
            Color.clear.onAppear { dismiss() }
        }
    }
}

/// The home screen: overall score, then one card per habit with the last seven days: first the
/// habits still to answer today, then the ones done for today. Holding a card and dragging it
/// changes the order within its part.
///
/// The check-in behaves like Way of Life's (see design/README.md):
/// one habit is open at a time. A habit opened with a tap closes after the answer, unless another
/// day was picked first. A day opened from the week header moves through its empty habits.
struct TodayView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Habit.sortOrder) private var habits: [Habit]

    /// The current day, moved on by the tab bar when the date changes.
    let today: Int
    /// Set by the welcome screen to open the new-habit form straight away.
    @Binding var startWithNewHabit: Bool
    /// Switches to the Score tab.
    let openScore: () -> Void

    /// The open habit and the day being answered. Nil when nothing is open.
    @State private var selection: Selection?
    @State private var showingNewHabit = false
    /// The habit screens opened from here. A card opens its screen with a button, because a
    /// navigation link in a list row would take over the whole row.
    @State private var path: [Route] = []
    /// Whether the list is scrolled to its top. A downward swipe only closes the open habit there,
    /// so scrolling back up a long list does not close it by accident.
    @State private var isAtTop = true
    /// A short message at the bottom of the screen, shown for two seconds.
    @State private var toast: String?
    /// Counts Yes answers. Each one clicks, like a dial settling into place, and chimes (`YesSound`).
    @State private var yesCount = 0

    private let scoring = Scoring()

    struct Selection: Equatable {
        var habitID: PersistentIdentifier
        var day: Int
        var afterAnswer: AfterAnswer
    }

    /// What happens after an answer. Way of Life decides this by how the habit was opened: a tap on
    /// a habit switches its auto-advance off, a date in the week header switches it on.
    enum AfterAnswer: Equatable {
        /// Opened by tapping a habit, day not changed since: the answer closes it.
        case close
        /// Opened from the week header while collapsed: Yes and No move on to the next habit still
        /// empty for that day and close after the last one. Erase stays.
        case nextUnanswered
        /// Opened by tapping a habit, then another day picked: answers leave it where it is, so
        /// several days can be filled in a row.
        case stay

        /// After another day is picked while open. Moving through a day's empty habits carries on.
        var afterPickingAnotherDay: AfterAnswer { self == .close ? .stay : self }
    }

    /// The last seven days, today last.
    private var days: [Int] { Array((today - 6)...today) }

    var body: some View {
        NavigationStack(path: $path) {
            // A list, so that a habit can be held and dragged to another place, as in Cabs' Queue.
            List {
                header.todayRow(top: 0, bottom: 6)
                if habits.isEmpty {
                    emptyState.todayRow(top: 6, bottom: 0)
                } else {
                    scoreCard.todayRow(top: 6, bottom: 6)
                    weekHeader.todayRow(top: 6, bottom: 2)
                    // Habits still to answer today come first. Once answered, a habit moves down
                    // to the ones done for the day. Each part keeps the user's order.
                    let (open, done) = sections
                    ForEach(open) { habit in
                        card(for: habit).todayRow(top: 4, bottom: 4)
                    }
                    .onMove { move(open, from: $0, to: $1) }
                    if !done.isEmpty {
                        doneHeader(count: done.count, all: open.isEmpty).todayRow(top: open.isEmpty ? 4 : 14, bottom: 2)
                        ForEach(done) { habit in
                            card(for: habit).todayRow(top: 4, bottom: 4)
                        }
                        .onMove { move(done, from: $0, to: $1) }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight, 0)
            .contentMargins(.bottom, 24, for: .scrollContent)
            .background(Theme.ground)
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top <= 1
            } action: { _, atTop in
                isAtTop = atTop
            }
            .simultaneousGesture(closeOnSwipeDown)
            .overlay(alignment: .bottom) { toastView }
            .task(id: toast) {
                guard toast != nil else { return }
                try? await Task.sleep(for: .seconds(2))
                withAnimation { toast = nil }
            }
            .toolbar(.hidden, for: .navigationBar)
            .habitDestination(today: today)
        }
        .sensoryFeedback(.impact(weight: .heavy, intensity: 1), trigger: yesCount)
        .sheet(isPresented: $showingNewHabit) {
            HabitFormView(habit: nil)
        }
        .onAppear {
            if startWithNewHabit {
                startWithNewHabit = false
                showingNewHabit = true
            }
        }
        // On a new day the week moves on and the open habit closes. Nothing opens by itself, on
        // launch or on a new day, as in Way of Life.
        .onChange(of: today) { _, _ in
            selection = nil
        }
        .onChange(of: habits.count) { _, _ in
            leaveDeletedHabits()
        }
    }

    // MARK: Sections

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Day.longDate(today))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.muted)
                Text("Today")
                    .font(Theme.title(32))
                    .foregroundStyle(Theme.ink)
            }
            Spacer()
            Button {
                showingNewHabit = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Theme.card, in: Circle())
            }
            .accessibilityLabel("Add a habit")
        }
        .padding(.top, 8)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("No habits yet")
                .font(.system(size: 17, weight: .semibold))
            Button("Add a habit") { showingNewHabit = true }
                .buttonStyle(PrimaryButtonStyle())
        }
        .foregroundStyle(Theme.ink)
        .card()
    }

    /// The overall score, from the first answer on. Until a habit has finished dialing in, the card
    /// shows the habits dialing in, how they are doing so far, and until when.
    @ViewBuilder
    private var scoreCard: some View {
        // Habits without answers are left out of the score.
        let standings = habits.compactMap { scoring.currentStanding($0.history, today: today) }
        if let overall = scoring.overall(standings) {
            scoreLink(caption: "All habits, last 4 weeks", score: overall, verdictOn: overall)
        } else if let dialingIn = scoring.dialingIn(standings), let start = scoring.overallStartDay(habits.map(\.history)) {
            scoreLink(caption: "Dialing in until \(Day.dayAndMonth(start))", score: dialingIn.score, verdictOn: dialingIn.soFar, soFar: true)
        }
    }

    /// The dark card that opens the Score tab: the gauge, a caption, the percentage and its verdict.
    /// While dialing in, the verdict and the gauge go by how the habits are doing so far.
    private func scoreLink(caption: String, score: Double, verdictOn value: Double, soFar: Bool = false) -> some View {
        let verdict = scoring.verdict(value)
        let word = soFar ? verdict.soFarTitle : verdict.title
        return Button(action: openScore) {
            HStack(spacing: 14) {
                ScoreGauge(overall: value)
                VStack(alignment: .leading, spacing: 0) {
                    Text(caption)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.mutedOnDark)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(Scoring.percent(score))%")
                            .font(Theme.title(36))
                        // Stays on one line on a narrow phone.
                        Text(word)
                            .font(.system(size: 15, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .foregroundStyle(verdict.colorOnDark)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.mutedOnDark)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .background(Theme.ink, in: RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Overall score \(Scoring.percent(score)) percent, \(word). \(caption)")
    }

    private var weekHeader: some View {
        HStack(spacing: 3) {
            ForEach(days, id: \.self) { day in
                let isSelected = selection?.day == day
                Button {
                    tapHeader(day)
                } label: {
                    VStack(spacing: 2) {
                        Text(Day.weekdayLetter(day))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                        Text(Day.dayOfMonth(day))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(isSelected ? .white : (day == today ? Theme.blue : Theme.ink))
                            .frame(width: 28, height: 28)
                            .background(isSelected ? Theme.ink : .clear, in: Circle())
                    }
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Answer for \(Day.longDate(day))")
            }
        }
        .padding(.horizontal, 16)
    }

    private func card(for habit: Habit) -> some View {
        let summary = HabitSummary(habit: habit, today: today, scoring: scoring)
        let selectedDay = selection?.habitID == habit.persistentModelID ? selection?.day : nil
        return HabitCard(
            habit: habit,
            summary: summary,
            days: days,
            states: days.map { scoring.dayState(summary.history, day: $0) },
            selectedDay: selectedDay,
            onTapName: { tapHabit(habit) },
            onOpen: { path.append(.habit(habit.persistentModelID)) },
            onTapDay: { tapCell(habit, day: $0) },
            onAnswer: { answer($0) }
        )
    }

    /// Above the habits answered today: "Done for today", or once every habit is answered,
    /// "All done for today".
    private func doneHeader(count: Int, all: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 15, weight: .semibold))
            Text(all ? "All done for today" : "Done for today")
                .font(.system(size: 15, weight: .semibold))
            Spacer()
            Text("\(count)")
                .font(.system(size: 13, weight: .semibold))
                .monospacedDigit()
                .accessibilityHidden(true)
        }
        .foregroundStyle(Theme.muted)
        .padding(.horizontal, 4)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private var toastView: some View {
        if let toast {
            Text(toast)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Theme.ink.opacity(0.92), in: Capsule())
                .padding(.bottom, 24)
                .transition(.opacity)
        }
    }

    // MARK: Check-in behaviour

    /// Swiping down closes the open habit, as in Way of Life.
    private var closeOnSwipeDown: some Gesture {
        DragGesture(minimumDistance: 24).onEnded { value in
            let down = value.translation.height
            guard selection != nil, isAtTop, down > 60, down > 2 * abs(value.translation.width) else { return }
            withAnimation(.snappy) { selection = nil }
        }
    }

    /// A collapsed habit opens on today, and closes again after the answer. With another habit
    /// open, this one opens instead and keeps the selected day and what an answer does.
    private func tapHabit(_ habit: Habit) {
        let id = habit.persistentModelID
        guard let current = selection else {
            select(Selection(habitID: id, day: today, afterAnswer: .close))
            return
        }
        guard current.habitID != id else { return }
        select(Selection(habitID: id, day: current.day, afterAnswer: current.afterAnswer))
    }

    /// A cell of the open habit selects that day. Tapping the day that is already selected changes
    /// nothing. A cell of any other habit only opens it.
    private func tapCell(_ habit: Habit, day: Int) {
        guard let current = selection, current.habitID == habit.persistentModelID else {
            tapHabit(habit)
            return
        }
        guard day != current.day else { return }
        select(Selection(habitID: current.habitID, day: day, afterAnswer: current.afterAnswer.afterPickingAnotherDay))
    }

    /// Collapsed: opens the first habit unanswered for that day, or says the day is complete.
    /// Open: jumps to that day. The selected day again: moves to the next habit unanswered for it.
    private func tapHeader(_ day: Int) {
        guard let current = selection else {
            if let habit = nextUnanswered(on: day, after: nil) {
                select(Selection(habitID: habit.persistentModelID, day: day, afterAnswer: .nextUnanswered))
            } else {
                // Nothing left to answer for that day: stay closed and say so.
                let message = "\(Day.weekday(day)) is fully answered"
                withAnimation { toast = message }
                AccessibilityNotification.Announcement(message).post()
            }
            return
        }
        if current.day != day {
            select(Selection(habitID: current.habitID, day: day, afterAnswer: current.afterAnswer.afterPickingAnotherDay))
        } else if let next = nextUnanswered(on: day, after: current.habitID) {
            select(Selection(habitID: next.persistentModelID, day: day, afterAnswer: current.afterAnswer))
        }
    }

    /// Applies Yes, No or Erase (nil), then closes, stays or moves on, depending on how the
    /// habit was opened.
    private func answer(_ done: Bool?) {
        guard let current = selection,
              let habit = habits.first(where: { $0.persistentModelID == current.habitID }) else { return }
        if done == true {
            yesCount += 1
            YesSound.play()
        }
        withAnimation(.snappy) {
            habit.setAnswer(done, on: current.day, in: context)
            switch current.afterAnswer {
            case .close:
                selection = nil
            case .stay:
                break
            case .nextUnanswered:
                // Erase stays put; Yes and No move on, and close after the last habit.
                guard done != nil else { return }
                if let next = nextUnanswered(on: current.day, after: current.habitID) {
                    selection = Selection(habitID: next.persistentModelID, day: current.day, afterAnswer: .nextUnanswered)
                } else {
                    selection = nil
                }
            }
        }
    }

    /// The next habit in the order on screen without an answer for that day, wrapping round.
    private func nextUnanswered(on day: Int, after id: PersistentIdentifier?) -> Habit? {
        let (open, done) = sections
        let shown = open + done
        guard !shown.isEmpty else { return nil }
        let start = id.flatMap { id in shown.firstIndex { $0.persistentModelID == id } } ?? -1
        for step in 1...shown.count {
            let habit = shown[(start + step) % shown.count]
            if habit.entry(on: day) == nil { return habit }
        }
        return nil
    }

    /// The habits still unanswered today, then the ones answered today, each in the user's order.
    private var sections: (open: [Habit], done: [Habit]) {
        let open = habits.filter { $0.entry(on: today) == nil }
        let done = habits.filter { $0.entry(on: today) != nil }
        return (open, done)
    }

    /// Dragging a habit within its part of the list renumbers them all, so the order also holds on
    /// the Score page and on the user's other devices. The habits of the other part keep their places.
    private func move(_ part: [Habit], from source: IndexSet, to destination: Int) {
        var reordered = part
        reordered.move(fromOffsets: source, toOffset: destination)
        let ids = Set(part.map(\.persistentModelID))
        var next = reordered.makeIterator()
        let ordered = habits.map { ids.contains($0.persistentModelID) ? next.next() ?? $0 : $0 }
        for (index, habit) in ordered.enumerated() where habit.sortOrder != index {
            habit.sortOrder = index
        }
    }

    private func select(_ new: Selection) {
        withAnimation(.snappy) { selection = new }
    }

    /// After a habit is deleted, drop a selection that pointed at it.
    private func leaveDeletedHabits() {
        if let current = selection, !habits.contains(where: { $0.persistentModelID == current.habitID }) {
            selection = nil
        }
    }
}

/// One habit on Today: name and numbers, the week strip, its trend, and the answer buttons when open.
struct HabitCard: View {
    let habit: Habit
    let summary: HabitSummary
    let days: [Int]
    let states: [DayState]
    /// The day being answered, or nil when this habit is not open.
    let selectedDay: Int?
    let onTapName: () -> Void
    /// Opens the habit's own screen.
    let onOpen: () -> Void
    let onTapDay: (Int) -> Void
    let onAnswer: (Bool?) -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button(action: onTapName) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(habit.name)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        Text(summary.statLine)
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.muted)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button(action: onOpen) {
                    HStack(spacing: 2) {
                        VStack(alignment: .trailing, spacing: 0) {
                            Text(summary.percentText)
                                .font(Theme.title(20))
                            if let projected = summary.projectedText {
                                Text(projected)
                                    .font(.system(size: 11))
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(summary.percentColor)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(habit.name), \([summary.percentText, summary.projectedText].compactMap { $0 }.joined(separator: ", ")), open the 4-week view")
            }

            HStack(spacing: 3) {
                ForEach(Array(days.enumerated()), id: \.element) { index, day in
                    Button {
                        onTapDay(day)
                    } label: {
                        DayCell(state: states[index], corners: corners(at: index), isSelected: day == selectedDay)
                            .frame(height: 26)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(label(for: states[index], day: day))
                    // The selection ring reaches past the 3-point gap, so the selected day is drawn above
                    // both neighbours; otherwise the next day would cover the ring's right edge.
                    .zIndex(day == selectedDay ? 1 : 0)
                }
            }

            // The trend, from the first answer on: 12 weeks, or the first 4 weeks day by day while
            // dialing in. The buttons open below it, so nothing in the card moves.
            if hasTrend {
                HStack(spacing: 6) {
                    Text(summary.trend.isDaily ? "4 wk" : "12 wk")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.muted)
                        .frame(width: 34, alignment: .leading)
                        .accessibilityHidden(true)
                    TrendChart(
                        values: summary.trend.values,
                        stretches: summary.trend.stretches,
                        compact: true,
                        unit: summary.trend.isDaily ? "days" : "weeks",
                        target: Theme.tick,
                        dot: summary.tier?.fill ?? Theme.neutralSwatch
                    )
                }
                .padding(.bottom, 2)
            }

            if selectedDay != nil {
                HStack(spacing: 8) {
                    answerButton("Erase", systemImage: "delete.left", tint: Theme.muted) { onAnswer(nil) }
                    answerButton("Yes", systemImage: "checkmark", tint: Theme.blue) { onAnswer(true) }
                    answerButton("No", systemImage: "xmark", tint: Theme.muted) { onAnswer(false) }
                }
                .padding(.top, hasTrend ? 8 : 2)
                .padding(.bottom, 8)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 6)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
    }

    /// A new habit has no trend until its first answer.
    private var hasTrend: Bool { !summary.isNew }

    private func answerButton(_ title: String, systemImage: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: systemImage)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.ink)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Theme.ground, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }

    /// The strip reads as one bar: only its outer corners are fully rounded.
    private func corners(at index: Int) -> RectangleCornerRadii {
        let left: CGFloat = index == 0 ? 8 : 2
        let right: CGFloat = index == days.count - 1 ? 8 : 2
        return RectangleCornerRadii(topLeading: left, bottomLeading: left, bottomTrailing: right, topTrailing: right)
    }

    private func label(for state: DayState, day: Int) -> String {
        let date = Day.longDate(day)
        guard state.answered, let tier = state.tier else { return "\(habit.name), \(date): not answered" }
        return "\(habit.name), \(date): \(state.done ? "done" : "rest day"), \(tier.title.lowercased())"
    }
}

private extension View {
    /// A row of Today's list that looks like plain content on the ground: no separator, no row
    /// background of its own, and its own space above and below.
    func todayRow(top: CGFloat, bottom: CGFloat) -> some View {
        listRowInsets(EdgeInsets(top: top, leading: 20, bottom: bottom, trailing: 20))
            .listRowSeparator(.hidden)
            .listRowBackground(Theme.ground)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Theme.ink.opacity(configuration.isPressed ? 0.85 : 1), in: RoundedRectangle(cornerRadius: 14))
    }
}
