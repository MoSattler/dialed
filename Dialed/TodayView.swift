import SwiftUI
import SwiftData
import UniformTypeIdentifiers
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

/// The home screen: overall score, then one card per habit with the last seven days. Holding a
/// card and dragging it changes the order.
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
    /// The habit being dragged to another place.
    @State private var dragging: PersistentIdentifier?
    /// Whether the list is scrolled to its top. A downward swipe only closes the open habit there,
    /// so scrolling back up a long list does not close it by accident.
    @State private var isAtTop = true
    /// A short message at the bottom of the screen, shown for two seconds.
    @State private var toast: String?
    /// Counts new Yes answers. Each one clicks, like a dial settling into place, and chimes (`YesSound`).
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
            // A plain stack, not a List: a List row that grows draws its new content before the row
            // has grown, so opening a habit overlapped the cards around it.
            ScrollView {
                VStack(spacing: 12) {
                    header
                    if habits.isEmpty {
                        emptyState
                    } else {
                        scoreCard
                        VStack(spacing: 6) {
                            weekHeader
                            VStack(spacing: 8) {
                                ForEach(habits) { habit in
                                    reorderable(card(for: habit), habit: habit)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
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

    /// The overall score, from the first answer on.
    @ViewBuilder
    private var scoreCard: some View {
        // Habits without answers are left out of the score.
        let standings = habits.compactMap { scoring.currentStanding($0.history, today: today) }
        if let overall = scoring.overall(standings) {
            scoreLink(score: overall)
        }
    }

    /// The dark card that opens the Score tab: the gauge, the percentage, its verdict and the change
    /// in points from 7 days ago.
    private func scoreLink(score: Double) -> some View {
        let word = scoring.verdict(score).title
        // The score at the end of the day 7 days ago, nil if no habit had an answer by then.
        let weekAgo = scoring.overallTrend(habits.map(\.history), today: today, days: 8).first ?? nil
        let change = weekAgo.map { Scoring.percent(score) - Scoring.percent($0) } ?? 0
        return Button(action: openScore) {
            HStack(spacing: 14) {
                ScoreGauge(overall: score)
                // The word sits on the percentage's baseline, the change above the word.
                HStack(alignment: .lastTextBaseline, spacing: 8) {
                    Text("\(Scoring.percent(score))%")
                        .font(Theme.title(36))
                    VStack(alignment: .leading, spacing: 1) {
                        if change != 0 {
                            HStack(spacing: 2) {
                                Image(systemName: change > 0 ? "arrow.up" : "arrow.down")
                                    .font(.system(size: 11, weight: .bold))
                                Text("\(abs(change))")
                                    .font(.system(size: 13, weight: .semibold))
                                    .monospacedDigit()
                            }
                            .foregroundStyle(change > 0 ? Theme.greenOnDark : Theme.redOnDark)
                        }
                        // Stays on one line on a narrow phone.
                        Text(word)
                            .font(.system(size: 15, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
                .foregroundStyle(PaceScale.onDark(score))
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
        .accessibilityLabel(
            "Overall score \(Scoring.percent(score)) percent, \(word)"
                + (change == 0 ? "" : ", \(change > 0 ? "up" : "down") \(abs(change)) from 7 days ago")
                + ". All habits, last 4 weeks"
        )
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

    /// A collapsed habit opens on today, and closes again after the answer. Tapping the open habit
    /// again closes it. With another habit open, this one opens instead and keeps the selected day
    /// and what an answer does.
    private func tapHabit(_ habit: Habit) {
        let id = habit.persistentModelID
        guard let current = selection else {
            select(Selection(habitID: id, day: today, afterAnswer: .close))
            return
        }
        guard current.habitID != id else {
            withAnimation(.snappy) { selection = nil }
            return
        }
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
        // Only a new Yes celebrates: answering Yes again on a day already Yes changes nothing.
        if done == true, habit.entry(on: current.day)?.done != true {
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

    /// The next habit in list order without an answer for that day, wrapping round.
    private func nextUnanswered(on day: Int, after id: PersistentIdentifier?) -> Habit? {
        guard !habits.isEmpty else { return nil }
        let start = id.flatMap { id in habits.firstIndex { $0.persistentModelID == id } } ?? -1
        for step in 1...habits.count {
            let habit = habits[(start + step) % habits.count]
            if habit.entry(on: day) == nil { return habit }
        }
        return nil
    }

    // MARK: Reordering

    /// Holding a card lifts it; dragging it over another card moves it to that place, as in Cabs'
    /// Queue. VoiceOver gets Move up and Move down instead.
    private func reorderable(_ card: some View, habit: Habit) -> some View {
        let id = habit.persistentModelID
        return card
            .onDrag {
                dragging = id
                return NSItemProvider(object: habit.name as NSString)
            }
            .onDrop(of: [.text], delegate: ReorderDrop(target: id, dragging: $dragging) { moving, target in
                move(moving, to: target)
            } finish: {
                context.saveNow()
            })
            .accessibilityAction(named: "Move up") { step(habit, by: -1) }
            .accessibilityAction(named: "Move down") { step(habit, by: 1) }
    }

    /// Moves a habit to the place of another, renumbering them all, so the order also holds on the
    /// Score page and on the user's other devices.
    private func move(_ moving: PersistentIdentifier, to target: PersistentIdentifier) {
        guard let from = habits.firstIndex(where: { $0.persistentModelID == moving }),
              let to = habits.firstIndex(where: { $0.persistentModelID == target }), from != to else { return }
        var ordered = habits
        ordered.move(fromOffsets: [from], toOffset: to > from ? to + 1 : to)
        withAnimation(.snappy) {
            for (index, habit) in ordered.enumerated() where habit.sortOrder != index {
                habit.sortOrder = index
            }
        }
    }

    private func step(_ habit: Habit, by offset: Int) {
        guard let index = habits.firstIndex(where: { $0.persistentModelID == habit.persistentModelID }),
              habits.indices.contains(index + offset) else { return }
        move(habit.persistentModelID, to: habits[index + offset].persistentModelID)
        context.saveNow()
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

/// One habit on Today: name and numbers, the week strip, and the answer buttons when open.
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
                    Text(habit.name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        // Not shown, to keep the card quiet; VoiceOver still reads it.
                        .accessibilityValue(summary.statLine)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button(action: onOpen) {
                    HStack(spacing: 10) {
                        if summary.streak > 0 {
                            StreakPill(days: summary.streak, weekRatio: summary.weekRatio ?? 0)
                        }
                        HStack(spacing: 2) {
                            Text(summary.percentText)
                                .font(Theme.title(20))
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundStyle(summary.percentColor)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(habit.name), \(summary.percentText)\(streakLabel), open the 4-week view")
            }

            HStack(spacing: 3) {
                ForEach(Array(days.enumerated()), id: \.element) { index, day in
                    Button {
                        onTapDay(day)
                    } label: {
                        DayCell(
                            state: states[index],
                            corners: corners(at: index),
                            isSelected: day == selectedDay,
                            restKeepsStreak: restKeepsStreak(at: index)
                        )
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

            // Always there, folded to no height while closed, so opening grows the card and reveals
            // the buttons from the top instead of fading them in at their final place while the card
            // is still moving.
            let isOpen = selectedDay != nil
            HStack(spacing: 8) {
                answerButton("Erase", systemImage: "delete.left", tint: Theme.muted) { onAnswer(nil) }
                answerButton("Yes", systemImage: "checkmark", tint: Theme.blue) { onAnswer(true) }
                answerButton("No", systemImage: "xmark", tint: Theme.muted) { onAnswer(false) }
            }
            .padding(.top, 2)
            .padding(.bottom, 8)
            .frame(height: isOpen ? nil : 0, alignment: .top)
            .clipped()
            .opacity(isOpen ? 1 : 0)
            .allowsHitTesting(isOpen)
            .accessibilityHidden(!isOpen)
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 6)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
    }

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

    /// ", 12-day streak", or nothing without a streak.
    private var streakLabel: String {
        summary.streak > 0 ? ", \(summary.streak)-day streak" : ""
    }

    /// Today is the last day of the strip. While it is open, a No that keeps the streak shows there.
    private func restKeepsStreak(at index: Int) -> Bool {
        index == days.count - 1 && !states[index].answered && summary.streakIfNo > 0
    }

    /// The strip reads as one bar: only its outer corners are fully rounded.
    private func corners(at index: Int) -> RectangleCornerRadii {
        let left: CGFloat = index == 0 ? 8 : 2
        let right: CGFloat = index == days.count - 1 ? 8 : 2
        return RectangleCornerRadii(topLeading: left, bottomLeading: left, bottomTrailing: right, topTrailing: right)
    }

    private func label(for state: DayState, day: Int) -> String {
        let date = Day.longDate(day)
        guard state.answered, let tier = state.tier else {
            let rest = day == days.last && summary.streakIfNo > 0 ? ", a rest day keeps the streak" : ""
            return "\(habit.name), \(date): not answered\(rest)"
        }
        return "\(habit.name), \(date): \(state.done ? "done" : "rest day"), \(tier.title.lowercased())\(state.inStreak ? ", in a streak" : "")"
    }
}

/// Where a dragged habit can go: over another card, it takes that card's place straight away, so the
/// list makes room while the finger moves. Letting go saves the order.
private struct ReorderDrop: DropDelegate {
    let target: PersistentIdentifier
    @Binding var dragging: PersistentIdentifier?
    let move: (PersistentIdentifier, PersistentIdentifier) -> Void
    let finish: () -> Void

    func dropEntered(info: DropInfo) {
        guard let dragging, dragging != target else { return }
        move(dragging, target)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        dragging = nil
        finish()
        return true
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
