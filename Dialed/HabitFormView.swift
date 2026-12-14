import SwiftUI
import SwiftData
import DialedCore

/// Adds a habit, or edits one when `habit` is given.
///
/// A habit is always something you do. To avoid something, name it that way
/// ("Don't eat candy"); the app has no separate type for it.
struct HabitFormView: View {
    let habit: Habit?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var habits: [Habit]

    @State private var name: String
    @State private var count: Int
    @State private var period: TargetPeriod
    @State private var successPercent: Int
    @State private var confirmingDelete = false
    @FocusState private var nameFocused: Bool

    init(habit: Habit?) {
        self.habit = habit
        _name = State(initialValue: habit?.name ?? "")
        _count = State(initialValue: habit?.targetCount ?? 5)
        _period = State(initialValue: habit?.period ?? .week)
        _successPercent = State(initialValue: habit?.successPercent ?? Habit.defaultSuccessPercent)
    }

    private var maxCount: Int { period == .week ? 7 : 31 }
    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    nameCard
                    frequencyCard
                    successCard
                    ReminderToggle()
                    if habit != nil {
                        Button("Delete habit", role: .destructive) { confirmingDelete = true }
                            .font(.system(size: 16, weight: .semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .background(Theme.ground)
            .safeAreaInset(edge: .bottom) {
                Button(habit == nil ? "Save habit" : "Save changes", action: save)
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(trimmedName.isEmpty)
                    .opacity(trimmedName.isEmpty ? 0.4 : 1)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
                    .background(Theme.ground)
            }
            .navigationTitle(habit == nil ? "New habit" : "Edit habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .confirmationDialog(
                "Delete \(habit?.name ?? "this habit") and all its answers?",
                isPresented: $confirmingDelete,
                titleVisibility: .visible
            ) {
                Button("Delete habit", role: .destructive, action: delete)
            } message: {
                Text("This cannot be undone.")
            }
        }
        .tint(Theme.blue)
        .onAppear { nameFocused = habit == nil }
    }

    private var nameCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Name")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.muted)
            TextField("Running", text: $name)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Theme.ink)
                .focused($nameFocused)
                .submitLabel(.done)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1))
        }
        .card()
    }

    private var frequencyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("How often")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.muted)

            HStack {
                stepButton("minus", label: "One less") { count = max(count - 1, 1) }
                Spacer()
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(count)")
                        .font(Theme.title(48))
                        .foregroundStyle(Theme.ink)
                        .contentTransition(.numericText())
                    Text(count == 1 ? "time" : "times")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.muted)
                }
                .accessibilityElement(children: .combine)
                Spacer()
                stepButton("plus", label: "One more") { count = min(count + 1, maxCount) }
            }

            Picker("Period", selection: $period) {
                Text("Per week").tag(TargetPeriod.week)
                Text("Per month").tag(TargetPeriod.month)
            }
            .pickerStyle(.segmented)
            .onChange(of: period) { _, _ in count = min(count, maxCount) }

            Text("That's \(Habit.fourWeekText(count: count, period: period)).")
                .font(.system(size: 14))
                .foregroundStyle(Theme.body)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    private var successCard: some View {
        let target = Double(count) / period.days * 28
        // Less a hair, so 18.000000000000004 of 20 still reads as 18.
        let needed = Int((target * Double(successPercent) / 100 - 1e-9).rounded(.up))
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Counts as success")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text("\(needed) of \(Int(target.rounded())) in any 4 weeks")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
            }
            Spacer()
            smallStepButton("minus", label: "5% less") { successPercent = max(successPercent - 5, 50) }
            Text("\(successPercent)%")
                .font(.system(size: 20, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .contentTransition(.numericText())
                .frame(minWidth: 56)
            smallStepButton("plus", label: "5% more") { successPercent = min(successPercent + 5, 100) }
        }
        .card(padding: 14)
    }

    private func smallStepButton(_ systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy) { action() }
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1))
                .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func stepButton(_ systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy) { action() }
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 52, height: 52)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line, lineWidth: 1))
                // The box is only an outline, so without this only the symbol would take a tap.
                .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func save() {
        guard !trimmedName.isEmpty else { return }
        if let habit {
            habit.name = trimmedName
            habit.targetCount = count
            habit.period = period
            habit.successPercent = successPercent
        } else {
            let last = habits.map(\.sortOrder).max() ?? -1
            let new = Habit(name: trimmedName, targetCount: count, period: period, createdDay: Day.today, sortOrder: last + 1)
            new.successPercent = successPercent
            context.insert(new)
        }
        context.saveNow()
        dismiss()
    }

    private func delete() {
        if let habit { context.delete(habit) }
        context.saveNow()
        dismiss()
    }
}
