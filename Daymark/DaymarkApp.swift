import SwiftUI
import SwiftData

@main
struct DaymarkApp: App {
    private let container: ModelContainer

    init() {
        do {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-sampleData") {
                container = try SampleData.container()
                return
            }
            #endif
            container = try ModelContainer(for: Habit.self, Entry.self)
        } catch {
            fatalError("Could not open the habit store: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                // The design has no dark variant yet.
                .preferredColorScheme(.light)
        }
        .modelContainer(container)
    }
}

/// Shows the welcome screen until it has been dismissed once or a habit exists.
struct RootView: View {
    @AppStorage("hasSeenWelcome") private var hasSeenWelcome = false
    @Query private var habits: [Habit]
    @State private var startWithNewHabit = false

    var body: some View {
        if hasSeenWelcome || !habits.isEmpty {
            TodayView(startWithNewHabit: $startWithNewHabit)
        } else {
            WelcomeView(
                onStart: {
                    startWithNewHabit = true
                    hasSeenWelcome = true
                },
                onLookAround: { hasSeenWelcome = true }
            )
        }
    }
}
