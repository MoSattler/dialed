import SwiftUI
import SwiftData
import OSLog

@main
struct DialedApp: App {
    @AppStorage(Store.syncKey) private var sync = false
    @State private var container: ModelContainer
    /// Launched with `-sampleData`: the examples, which the sync switch leaves alone.
    private let showsSampleData: Bool

    init() {
        YesSound.prepare()
        #if DEBUG
        showsSampleData = ProcessInfo.processInfo.arguments.contains("-sampleData")
        #else
        showsSampleData = false
        #endif
        do {
            #if DEBUG
            if showsSampleData {
                _container = State(initialValue: try SampleData.container())
                return
            }
            #endif
            _container = State(initialValue: try Store.container(sync: UserDefaults.standard.bool(forKey: Store.syncKey)))
        } catch {
            fatalError("Could not open the habit store: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                // Built again on the new container when sync is switched, so no screen keeps habits
                // from the old one.
                .id(ObjectIdentifier(container))
                .modelContainer(container)
                // The design has no dark variant yet.
                .preferredColorScheme(.light)
                .onChange(of: sync) { _, on in switchSync(on) }
        }
    }

    /// Reopens the store with or without iCloud. If that fails, the switch goes back.
    private func switchSync(_ on: Bool) {
        guard !showsSampleData else { return }
        do {
            container = try Store.container(sync: on)
        } catch {
            Logger(subsystem: "com.mosattler.Daymark", category: "store").error("Could not switch iCloud sync: \(error)")
            sync = !on
        }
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
    @Query private var habits: [Habit]
    @State private var today = Day.today
    /// Kept for the scene, so the tab stays when the screens are built again after switching sync.
    @SceneStorage("tab") private var tab = AppTab.today

    enum AppTab: String {
        case today, score, settings
    }

    var body: some View {
        let histories = habits.map(\.history)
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
        .appBadge(habits: habits, today: today)
        // The widget is told whenever an answer, target or habit changes.
        .task(id: histories) { WidgetData.save(histories) }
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
