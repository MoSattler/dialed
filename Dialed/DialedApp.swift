import SwiftUI
import SwiftData

@main
struct DialedApp: App {
    private let container: ModelContainer

    init() {
        do {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-sampleData") {
                container = try SampleData.container()
                return
            }
            #endif
            // The same store as before sync, so answers already on the phone are kept and uploaded.
            // Without an iCloud account it stays on the phone until one is signed in.
            container = try ModelContainer(
                for: Habit.self, Entry.self,
                configurations: ModelConfiguration(cloudKitDatabase: .private("iCloud.com.mosattler.Daymark"))
            )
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
            MainView(startWithNewHabit: $startWithNewHabit)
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

/// The tab bar: Today, Score and Settings. Holds the current day for both, so they move on together.
struct MainView: View {
    @Binding var startWithNewHabit: Bool

    @Environment(\.scenePhase) private var scenePhase
    @State private var today = Day.today
    @State private var tab = AppTab.today

    enum AppTab: Hashable {
        case today, score, settings
    }

    var body: some View {
        TabView(selection: $tab) {
            Tab("Today", systemImage: "checklist", value: AppTab.today) {
                TodayView(today: today, startWithNewHabit: $startWithNewHabit) { tab = .score }
            }
            Tab("Score", systemImage: "gauge.with.needle", value: AppTab.score) {
                NavigationStack {
                    ScoreView(today: today)
                        .habitDestination(today: today)
                }
            }
            Tab("Settings", systemImage: "gearshape", value: AppTab.settings) {
                NavigationStack {
                    SettingsView()
                }
            }
        }
        .tint(Theme.blue)
        .onAppear(perform: refreshToday)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refreshToday() }
        }
    }

    /// Moves the day on when the date has changed since the app was last looked at.
    private func refreshToday() {
        let now = Day.today
        if now != today { today = now }
    }
}
