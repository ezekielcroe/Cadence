//
//  StudyCheckView.swift
//  Cadence
//
//  "Any you missed?" One sheet for every study that's due. It's what tells
//  a day when nothing happened from a day you forgot to log.
//

import SwiftUI
import SwiftData

struct StudyCheckView: View {
    /// Fixed while the sheet is open, so an answered study stays in place.
    let checks: [StudyCheck]
    @Environment(\.dismiss) private var dismiss

    private var isComplete: Bool {
        checks.allSatisfy { $0.study.checkedDays.contains($0.day) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Rough times are fine.")
                        .foregroundStyle(.inkSoft)
                        .padding(.horizontal, 4)
                    ForEach(checks) { StudyCheckCard(check: $0) }
                }
                .foregroundStyle(Color.ink)
                .padding()
            }
            .paper()
            .navigationTitle("Any You Missed?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Later") { dismiss() }
                }
            }
        }
        .presentationDetents(checks.count > 1 ? [.large] : [.medium, .large])
        .onChange(of: isComplete) { _, complete in
            if complete { dismiss() }
        }
    }
}

private struct StudyCheckCard: View {
    let check: StudyCheck
    @Environment(\.modelContext) private var modelContext
    @State private var isAdding = false

    var body: some View {
        let study = check.study
        let when = check.when()
        let entries = StudyProgress(study).days[check.day].entries

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                StudyEmblem(symbol: study.symbol, colorIndex: study.colorIndex)
                Text(study.name).font(.headline)
            }

            if study.checkedDays.contains(check.day) {
                Label(entries.isEmpty ? "Checked, none \(when)" : "Checked", systemImage: "checkmark")
                    .foregroundStyle(.inkSoft)
            } else {
                Text(logged(entries, when: when))
                    .foregroundStyle(.inkSoft)

                if isAdding {
                    StudyMissedForm(check: check) { isAdding = false }
                } else {
                    HStack(spacing: 8) {
                        Button(entries.isEmpty ? "None \(when)" : "That’s all") {
                            HapticManager.shared.impact(style: .light)
                            withAnimation(.quick) { StudyStore.settle(study, day: check.day, in: modelContext) }
                        }
                        .buttonStyle(StudyButtonStyle(color: StudyPalette.button(study.colorIndex)))
                        Button("Add one") { withAnimation(.quick) { isAdding = true } }
                            .buttonStyle(StudyButtonStyle())
                    }
                }
            }
        }
        .card()
    }

    private func logged(_ entries: [StudyProgress.Entry], when: String) -> String {
        guard !entries.isEmpty else { return "Nothing logged \(when)" }
        let list = entries.map { entry in
            entry.duration.map { StudyText.duration($0) } ?? entry.time.formatted(date: .omitted, time: .shortened)
        }
        return "Logged \(when): \(list.formatted(.list(type: .and)))"
    }
}

private struct StudyMissedForm: View {
    let check: StudyCheck
    let onClose: () -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var time: Date
    @State private var minutes = 30

    init(check: StudyCheck, onClose: @escaping () -> Void) {
        self.check = check
        self.onClose = onClose
        // Starts at the hour it usually happens.
        let usual = StudyProgress(check.study).peak?.hour ?? (check.study.checkTime == .morning ? 23 : 15)
        _time = State(initialValue: Calendar.current.date(bySettingHour: usual % 24, minute: 0, second: 0, of: Date()) ?? Date())
    }

    private var isInFuture: Bool {
        StudyCalendar(check.study).moment(onDay: check.day, clockTimeOf: time) > Date()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            DatePicker("About when?", selection: $time, displayedComponents: .hourAndMinute)
            if check.study.kind == .timer {
                HStack {
                    Text("About how long?")
                    Spacer()
                    Picker("About how long?", selection: $minutes) {
                        ForEach([5, 15, 30, 45, 60, 90, 120], id: \.self) {
                            Text(StudyText.duration(Double($0) * 60)).tag($0)
                        }
                    }
                    .labelsHidden()
                }
            }
            if isInFuture {
                Text("That time hasn’t come yet.")
                    .font(.subheadline)
                    .foregroundStyle(.inkSoft)
            }
            HStack(spacing: 8) {
                Button("Add") {
                    StudyStore.addMissed(to: check.study, onDay: check.day, atClockTimeOf: time,
                                         duration: check.study.kind == .timer ? Double(minutes) * 60 : nil,
                                         in: modelContext)
                    HapticManager.shared.impact(style: .light)
                    withAnimation(.quick) { onClose() }
                }
                .buttonStyle(StudyButtonStyle(color: StudyPalette.button(check.study.colorIndex)))
                .disabled(isInFuture)
                Button("Cancel") { withAnimation(.quick) { onClose() } }
                    .buttonStyle(StudyButtonStyle())
            }
        }
    }
}
