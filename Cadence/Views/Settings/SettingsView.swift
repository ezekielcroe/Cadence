import SwiftUI
import SwiftData
import UserNotifications

// MARK: - App Theme Enum

enum AppTheme: String, CaseIterable, Identifiable {
    case system = "System"
    case light  = "Light"
    case dark   = "Dark"

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light:  return .light
        case .dark:   return .dark
        }
    }
}

// MARK: - Main Settings View

struct SettingsView: View {
    let onNew: (StudyDraft) -> Void

    @AppStorage("appTheme") private var appTheme: AppTheme = .system
    @AppStorage(FullDayJournal.key) private var journalOn = true
    @State private var opened: SettingsPage?

    private enum SettingsPage: Hashable {
        case guide, interface, notifications, journal, data
    }

    var body: some View {
        ListAndPage(opened: $opened, standIn: .guide) { highlighted in
            List(selection: $opened) {
                Section {
                    NavigationLink(value: SettingsPage.guide) {
                        Label("Guide", systemImage: "lightbulb")
                    }
                    .cardRow(isHighlighted: highlighted == .guide)
                } footer: {
                    Text("How studies work, and what each part of Cadence does.")
                        .foregroundStyle(.inkSoft)
                }

                Section {
                    Picker("Appearance", selection: $appTheme) {
                        ForEach(AppTheme.allCases) { theme in
                            Text(theme.rawValue).tag(theme)
                        }
                    }
                    .cardRow()
                    NavigationLink(value: SettingsPage.interface) {
                        Label("Interface & Haptics", systemImage: "hand.tap.fill")
                    }
                    .cardRow(isHighlighted: highlighted == .interface)
                    NavigationLink(value: SettingsPage.notifications) {
                        Label("Notifications", systemImage: "bell.fill")
                    }
                    .cardRow(isHighlighted: highlighted == .notifications)
                } header: {
                    SectionTitle("General")
                }

                if journalOn {
                    Section {
                        NavigationLink(value: SettingsPage.journal) {
                            Label("Full-Day Journal", systemImage: "book")
                        }
                        .cardRow(isHighlighted: highlighted == .journal)
                    } footer: {
                        Text("Activity sets, unlogged time, reminders and the timer.")
                            .foregroundStyle(.inkSoft)
                    }
                }

                Section {
                    NavigationLink(value: SettingsPage.data) {
                        Label("Data Management", systemImage: "externaldrive.fill")
                    }
                    .cardRow(isHighlighted: highlighted == .data)
                } footer: {
                    Text(journalOn
                         ? "Create or restore a backup, export the journal as CSV, or archive old records. Timesheet PDFs are exported from Insights."
                         : "Create a backup, or restore one.")
                        .foregroundStyle(.inkSoft)
                }

                AboutSection()
            }
            .labelStyle(WarmIconLabelStyle())
            .paper()
            .listStyle(.insetGrouped)
            .navigationTitle("Settings")
        } page: { page in
            switch page {
            case .guide:         GuideView(onNew: onNew)
            case .interface:     InterfaceSettingsView()
            case .notifications: NotificationSettingsView()
            case .journal:       FullDayJournalSettingsView()
            case .data:          DataManagementView()
            }
        }
        // Its page goes with it.
        .onChange(of: journalOn) { _, isOn in
            if !isOn && opened == .journal { opened = nil }
        }
    }
}

private struct AboutSection: View {
    /// Has to match the policy address in App Store Connect.
    private static let privacyPolicy = URL(string: "https://github.com/ezekielcroe/Cadence/blob/main/Privacy_policy.md")!

    var body: some View {
        Section {
            LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–")
                .cardRow()
            Link(destination: Self.privacyPolicy) {
                LabeledContent {
                    Image(systemName: "arrow.up.right")
                        .accessibilityHidden(true)
                } label: {
                    Label("Privacy Policy", systemImage: "hand.raised")
                }
            }
            .accessibilityHint("Opens in your browser")
            .cardRow()
        } header: {
            SectionTitle("About")
        }
    }
}

// MARK: - Timer & Display Settings View

struct TimerDisplaySettingsView: View {
    @AppStorage("keepScreenOnWhileTracking") private var keepScreenOn = false

    var body: some View {
        Form {
            Section {
                Toggle("Keep Screen On While Tracking", isOn: $keepScreenOn)
            } header: {
                SectionTitle("Display")
            } footer: {
                Text("Prevents auto-lock while an activity is being tracked. Automatically re-enables when you stop tracking.")
                    .foregroundStyle(.inkSoft)
            }

            if keepScreenOn {
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: "battery.50")
                            .foregroundStyle(Color.amber)
                            .font(.title3)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Battery Impact")
                                .font(.subheadline).fontWeight(.medium)
                            Text("Keeping the screen on uses more battery. Consider plugging in during long sessions.")
                                .font(.caption).foregroundStyle(.inkSoft)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Label("When To Use This", systemImage: "info.circle")
                        .font(.headline)

                    Text("Enable this when you want to glance at the countdown without unlocking your phone, or to ensure the timer-completion sound plays reliably (it fires through the speaker when the app is in the foreground).")
                    Text("If you're using a session timer (set via the bell icon on the tracking screen), keeping the screen on guarantees you'll hear the completion alert even with the phone sitting nearby.")
                    Text("The screen turns off automatically when you stop tracking or when no activity is active.")
                }
                .font(.caption)
                .foregroundStyle(.inkSoft)
            } header: {
                SectionTitle("About")
            }
        }
        .paper()
        .navigationTitle("Timer & Display")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Notification Settings View

struct NotificationSettingsView: View {
    @AppStorage("notificationsEnabled") private var notificationsEnabled = true
    @AppStorage(FullDayJournal.key) private var journalOn = true
    @AppStorage("inactivityReminderEnabled") private var inactivityEnabled = false
    @AppStorage("inactivityReminderInterval") private var inactivityInterval: Double = 1800

    @State private var showingPermissionAlert = false

    let inactivityOptions: [(label: String, value: TimeInterval)] = [
        ("15 minutes",  900),
        ("30 minutes", 1800),
        ("1 hour",     3600),
        ("2 hours",    7200),
        ("4 hours",   14400),
    ]

    var body: some View {
        Form {
            Section {
                Toggle("Enable Notifications", isOn: $notificationsEnabled)
                    .onChange(of: notificationsEnabled) { _, newValue in
                        if newValue { checkAndRequestNotificationPermission() }
                    }
            } footer: {
                Text("With these off, studies can’t prompt you. The daily check still waits on Today, and prompts that log without asking carry on.")
                    .foregroundStyle(.inkSoft)
            }

            if notificationsEnabled {
                Section {
                    Label("Prompts you’ve added to your studies", systemImage: "bell")
                    Label("The daily check for any you missed", systemImage: "checklist")
                    if journalOn {
                        Label("The end of a session timer, with a sound, even while Cadence is closed", systemImage: "timer")
                        Label("Your activity set changing on a schedule", systemImage: "arrow.triangle.swap")
                    }
                } header: {
                    SectionTitle("What You'll Receive")
                }
            }

            if notificationsEnabled && journalOn {
                // MARK: Inactivity Reminder
                Section {
                    Toggle("Inactivity Reminder", isOn: $inactivityEnabled)
                        .onChange(of: inactivityEnabled) { _, isOn in
                            guard isOn else { return }
                            NotificationPermission.requestIfNeeded { granted in
                                if !granted {
                                    inactivityEnabled = false
                                    showingPermissionAlert = true
                                }
                            }
                        }

                    if inactivityEnabled {
                        Picker("Remind after", selection: $inactivityInterval) {
                            ForEach(inactivityOptions, id: \.value) { option in
                                Text(option.label).tag(option.value)
                            }
                        }
                    }
                } header: {
                    SectionTitle("Inactivity Reminder")
                } footer: {
                    if inactivityEnabled {
                        Text("If nothing is logged for \(inactivityInterval.formattedDuration) after your last entry, and no timer is running, you'll get a nudge to log what you've been doing.")
                            .foregroundStyle(.inkSoft)
                    } else {
                        Text("Get a reminder when you haven't logged any activity for a while. Helpful if you tend to forget to track.")
                            .foregroundStyle(.inkSoft)
                    }
                }
            }
        }
        .paper()
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { checkNotificationPermission() }
        .alert("Notifications Disabled", isPresented: $showingPermissionAlert) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button("Cancel", role: .cancel) { notificationsEnabled = false }
        } message: {
            Text("Turn on notifications for Cadence in Settings to get prompts and reminders.")
        }
    }

    // MARK: - Permission Handling

    private func checkAndRequestNotificationPermission() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                switch settings.authorizationStatus {
                case .authorized, .provisional, .ephemeral:
                    notificationsEnabled = true
                case .notDetermined:
                    requestNotificationPermission()
                case .denied:
                    notificationsEnabled = false
                    showingPermissionAlert = true
                @unknown default:
                    notificationsEnabled = false
                }
            }
        }
    }

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async {
                notificationsEnabled = granted
                if !granted { showingPermissionAlert = true }
            }
        }
    }

    private func checkNotificationPermission() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                if settings.authorizationStatus == .denied { notificationsEnabled = false }
            }
        }
    }
}

// MARK: - Interface Settings View

struct InterfaceSettingsView: View {
    @AppStorage("hapticsEnabled")  private var hapticsEnabled  = true
    @AppStorage("hapticIntensity") private var hapticIntensity = 1.0

    var body: some View {
        Form {
            Section {
                Text("Customize how the app feels when you interact with it.")
                    .font(.subheadline)
                    .foregroundStyle(.inkSoft)
            }

            Section {
                Toggle("Haptic Feedback", isOn: $hapticsEnabled)

                if hapticsEnabled {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Intensity").font(.subheadline)

                        Slider(value: $hapticIntensity, in: 0.5...1.5, step: 0.25) {
                            Text("Intensity")
                        } minimumValueLabel: {
                            Text("Soft").font(.caption)
                        } maximumValueLabel: {
                            Text("Strong").font(.caption)
                        }
                        .onChange(of: hapticIntensity) { _, _ in
                            HapticManager.shared.impact(style: .medium, intensity: hapticIntensity)
                        }
                    }
                }
            } header: {
                SectionTitle("Haptic Feedback")
            } footer: {
                Text("Haptics fire when you tap activity buttons, start/stop tracking, and when a timer completes.")
                    .foregroundStyle(.inkSoft)
            }
        }
        .paper()
        .navigationTitle("Interface")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Preview

#Preview {
    SettingsView(onNew: { _ in }).modelContainer(try! CadenceSchema.makeContainer(inMemory: true))
}
