//
//  JournalSettingsView.swift
//  Cadence
//
//  Turning the daily reminders on and choosing their times.
//

import SwiftUI

// MARK: - JournalSettingsView

struct JournalSettingsView: View {

    // Notification toggles
    @AppStorage("morningNotificationEnabled") private var morningEnabled  = false
    @AppStorage("eveningNotificationEnabled") private var eveningEnabled  = false

    // Times stored as hour/minute integers to survive @AppStorage serialisation
    @AppStorage("morningNotificationHour")    private var morningHour:   Int = 8
    @AppStorage("morningNotificationMinute")  private var morningMinute: Int = 0
    @AppStorage("eveningNotificationHour")    private var eveningHour:   Int = 21
    @AppStorage("eveningNotificationMinute")  private var eveningMinute: Int = 0

    // MARK: - Time bindings
    //
    // DatePicker needs a Date, but we persist hour/minute integers to avoid
    // the reference-day drift that comes with storing a full Date in AppStorage.

    private var morningTime: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(
                    from: DateComponents(hour: morningHour, minute: morningMinute)
                ) ?? Date()
            },
            set: { newDate in
                let comps  = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                morningHour   = comps.hour   ?? 8
                morningMinute = comps.minute ?? 0
                JournalNotificationManager.shared.rescheduleMorning()
            }
        )
    }

    private var eveningTime: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(
                    from: DateComponents(hour: eveningHour, minute: eveningMinute)
                ) ?? Date()
            },
            set: { newDate in
                let comps  = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                eveningHour   = comps.hour   ?? 21
                eveningMinute = comps.minute ?? 0
                JournalNotificationManager.shared.rescheduleEvening()
            }
        )
    }

    // MARK: - Body

    var body: some View {
        Form {

            // Description
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Intentions and reflections open and close each day in the full-day journal.")
                        .font(.subheadline)
                        .foregroundStyle(.inkSoft)
                    Text("Enable notifications to get a gentle daily prompt for each.")
                        .font(.subheadline)
                        .foregroundStyle(.inkSoft)
                }
                .padding(.vertical, 4)
            }

            // MARK: Morning
            Section {
                Toggle("Morning Reminder", isOn: $morningEnabled)
                    .onChange(of: morningEnabled) { _, isOn in
                        if isOn {
                            NotificationPermission.requestIfNeeded { granted in
                                if !granted { morningEnabled = false }
                            }
                        }
                        JournalNotificationManager.shared.rescheduleMorning()
                    }

                if morningEnabled {
                    DatePicker(
                        "Reminder Time",
                        selection: morningTime,
                        displayedComponents: .hourAndMinute
                    )
                }
            } header: {
                Label("Morning Intention", systemImage: "sun.horizon.fill")
                    .sectionTitleStyle()
            } footer: {
                Text("A daily reminder to write what you want to accomplish today.")
                    .foregroundStyle(.inkSoft)
            }

            // MARK: Evening
            Section {
                Toggle("Evening Reminder", isOn: $eveningEnabled)
                    .onChange(of: eveningEnabled) { _, isOn in
                        if isOn {
                            NotificationPermission.requestIfNeeded { granted in
                                if !granted { eveningEnabled = false }
                            }
                        }
                        JournalNotificationManager.shared.rescheduleEvening()
                    }

                if eveningEnabled {
                    DatePicker(
                        "Reminder Time",
                        selection: eveningTime,
                        displayedComponents: .hourAndMinute
                    )
                }
            } header: {
                Label("Evening Reflection", systemImage: "moon.stars.fill")
                    .sectionTitleStyle()
            } footer: {
                Text("A daily reminder to reflect on how the day went.")
                    .foregroundStyle(.inkSoft)
            }
        }
        .paper()
        .navigationTitle("Intention & Reflection")
        .navigationBarTitleDisplayMode(.inline)
    }
}
