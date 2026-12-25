//
//  FullDayJournalSettingsView.swift
//  Cadence
//
//  Everything that only affects the full-day journal, so Settings stays
//  short for people who only run studies.
//

import SwiftUI
import SwiftData

struct FullDayJournalSettingsView: View {
    var body: some View {
        Form {
            Section {
                NavigationLink {
                    SetsView()
                } label: {
                    Label("Activity Sets", systemImage: "square.grid.2x2")
                }
            } header: {
                SectionTitle("Activities")
            } footer: {
                Text("Create activity sets (e.g. Work, Personal) and assign activities to each. Activities can belong to multiple sets and carry a goal direction (Keep High, Keep Low, Neutral).")
                    .foregroundStyle(.inkSoft)
            }

            AccountabilitySection()
            LongSpansSection()

            Section {
                NavigationLink {
                    JournalSettingsView()
                } label: {
                    Label("Intention & Reflection", systemImage: "sun.horizon")
                }
                NavigationLink {
                    TimerDisplaySettingsView()
                } label: {
                    Label("Timer & Display", systemImage: "timer")
                }
            } header: {
                SectionTitle("Reminders and timer")
            } footer: {
                Text("Timers keep running while Cadence is in the background or closed. One with a goal stops when it gets there.")
                    .foregroundStyle(.inkSoft)
            }
        }
        .labelStyle(WarmIconLabelStyle())
        .paper()
        .navigationTitle("Full-Day Journal")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct AccountabilitySection: View {
    @AppStorage(Accountability.key) private var accountable = false

    var body: some View {
        Section {
            Toggle(isOn: $accountable) {
                Label("Call Out Unlogged Time", systemImage: "exclamationmark.circle")
            }
            NavigationLink {
                TrackingWindowSettingsView()
            } label: {
                Label("Accountable Hours", systemImage: "clock.badge.checkmark")
            }
        } header: {
            SectionTitle("Accountability")
        } footer: {
            if accountable {
                Text("Unlogged time within your accountable hours (\(TrackingWindow.current.displayString)) is marked in the full-day journal and counted in each day's header. Insights adds unaccounted time, a focus score and good/bad colours for your goals.")
                    .foregroundStyle(.inkSoft)
            } else {
                Text("Blank time stays quiet: no counts, no unaccounted totals, no red or green. The Journal's Ledger view always shows blank time so you can fill it in. Turn this on for work-style accountability.")
                    .foregroundStyle(.inkSoft)
            }
        }
    }
}

private struct LongSpansSection: View {
    /// Retrospective spans at or above this length open the confirm sheet.
    @AppStorage("retroConfirmThreshold") private var threshold: Double = 4 * 3600

    private static let options: [(label: String, value: Double)] = [
        ("2 hours",   2 * 3600),
        ("4 hours",   4 * 3600),
        ("8 hours",   8 * 3600),
        ("12 hours", 12 * 3600),
    ]

    var body: some View {
        Section {
            Picker("Confirm long spans over", selection: $threshold) {
                ForEach(Self.options, id: \.value) { option in
                    Text(option.label).tag(option.value)
                }
            }
        } header: {
            SectionTitle("Logging")
        } footer: {
            Text("Logging a stretch longer than this asks you to check where it starts first, so a forgotten morning doesn't become one huge entry.")
                .foregroundStyle(.inkSoft)
        }
    }
}

#Preview {
    NavigationStack { FullDayJournalSettingsView() }
        .modelContainer(try! CadenceSchema.makeContainer(inMemory: true))
}
