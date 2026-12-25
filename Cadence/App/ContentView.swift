import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var timeTrackingManager: TimeTrackingManager?
    @State private var selectedTab = AppTab.today
    @State private var todayPath = NavigationPath()
    @State private var newStudy: StudyDraft?
    @State private var startsStudyNext = false
    @AppStorage(WhatsChanged.key) private var showsWhatsChanged = false
    @AppStorage(FullDayJournal.key) private var journalOn = true

    private enum AppTab {
        case today, studies, journal, insights, settings
    }

    var body: some View {
        tabs.cadenceLook()
    }

    @ViewBuilder
    private var tabs: some View {
        if let manager = timeTrackingManager {
            TabView(selection: $selectedTab) {

                // Today — running studies, the daily check, and the way into the full-day page
                TodayView(manager: manager, path: $todayPath, onNew: { newStudy = $0 })
                    .tabItem { Label("Today", systemImage: "sun.max") }
                    .tag(AppTab.today)

                // Studies — running and finished, and the full-day journal switch
                StudiesView(manager: manager, onNew: { newStudy = $0 })
                    .tabItem { Label("Studies", systemImage: "circle.grid.3x3") }
                    .tag(AppTab.studies)

                if journalOn {
                    // Journal — past days as diary pages, or the Ledger to edit them
                    JournalView()
                        .tabItem { Label("Journal", systemImage: "book") }
                        .tag(AppTab.journal)

                    // Insights — periodic summaries of the full-day journal
                    ReportsView()
                        .tabItem { Label("Insights", systemImage: "chart.xyaxis.line") }
                        .tag(AppTab.insights)
                }

                // Settings — the guide, and the journal's own page of settings
                SettingsView(onNew: { newStudy = $0 })
                    .tabItem { Label("Settings", systemImage: "gear") }
                    .tag(AppTab.settings)
            }
            .background {
                StudyReminderSync()
                PromptSync()
            }
            .onChange(of: journalOn) { _, isOn in
                JournalNotificationManager.shared.rescheduleAll()
                if !isOn { manager.cancelInactivityReminder() }
            }
            .sheet(isPresented: $showsWhatsChanged, onDismiss: {
                // One sheet has to be gone before the next can open.
                if startsStudyNext { newStudy = StudyDraft() }
                startsStudyNext = false
            }) {
                WhatsChangedView { startsStudyNext = true }
            }
            .sheet(item: $newStudy) { draft in
                NewStudyView(draft: draft) {
                    // Show the new card, wherever the study was started from.
                    todayPath = NavigationPath()
                    selectedTab = .today
                }
            }
        } else {
            ProgressView("Loading Cadence...")
                .onAppear {
                    timeTrackingManager = TimeTrackingManager(modelContext: modelContext)
                }
        }
    }
}

/// Keeps the "any you missed?" reminders in step with the studies.
private struct StudyReminderSync: View {
    @Query private var studies: [Study]
    @AppStorage("notificationsEnabled") private var notificationsEnabled = true

    var body: some View {
        let reminders = StudyReminders.upcoming(for: studies)
        Color.clear
            .onChange(of: reminders, initial: true) { StudyReminders.schedule(reminders) }
            // Switched off, this clears the ones already scheduled.
            .onChange(of: notificationsEnabled) { StudyReminders.schedule(reminders) }
    }
}

/// Tells PromptManager when a study changes in a way prompts depend on.
private struct PromptSync: View {
    @Query private var studies: [Study]
    @AppStorage("notificationsEnabled") private var notificationsEnabled = true

    private struct Snapshot: Equatable {
        let plan: PromptPlan
        let entryCounts: [Int]
        let timers: [Date?]
        let allowsAsking: Bool
    }

    var body: some View {
        Color.clear
            .onChange(of: Snapshot(plan: PromptPlanner.plan(for: studies),
                                   entryCounts: studies.map(\.entries.count),
                                   timers: studies.map(\.timerStartedAt),
                                   allowsAsking: notificationsEnabled)) {
                PromptManager.shared.sync()
            }
    }
}

#Preview {
    ContentView()
        .modelContainer(try! CadenceSchema.makeContainer(inMemory: true))
}
