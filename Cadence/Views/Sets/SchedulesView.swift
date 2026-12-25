//
//  SchedulesView.swift
//  Cadence
//
//  Schedules that switch the active activity set by time of day.
//  The model behind a schedule is TimeBlockRule.
//

import SwiftUI
import SwiftData

// MARK: - SchedulesView

struct SchedulesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var activitySets: [ActivitySet]
    @Query(sort: \TimeBlockRule.startTime) private var schedules: [TimeBlockRule]

    @State private var showingAddSchedule = false

    var body: some View {
        List {
            Section {
                if schedules.isEmpty {
                    Text("No schedules yet")
                        .foregroundStyle(.inkSoft)
                }
                ForEach(schedules) { rule in
                    NavigationLink {
                        ScheduleEditView(rule: rule)
                    } label: {
                        ScheduleRuleRow(rule: rule, sets: activitySets)
                    }
                }
                .onDelete(perform: deleteSchedule)

                Button { showingAddSchedule = true } label: {
                    Label("Add Schedule", systemImage: "clock.badge.plus")
                }
            } footer: {
                Text("Schedules switch the active activity set automatically at the times you choose, so the full-day journal shows the right activities.")
                    .foregroundStyle(.inkSoft)
            }
        }
        .paper()
        .listStyle(.insetGrouped)
        .navigationTitle("Schedules")
        .navigationBarTitleDisplayMode(.large)
        .toolbar { EditButton() }
        .sheet(isPresented: $showingAddSchedule) {
            AddScheduleView(sets: activitySets)
        }
    }

    private func deleteSchedule(at offsets: IndexSet) {
        for index in offsets { modelContext.delete(schedules[index]) }
        modelContext.saveOrLog()
    }
}

// MARK: - ScheduleRuleRow

struct ScheduleRuleRow: View {
    let rule: TimeBlockRule
    let sets: [ActivitySet]
    @Environment(\.modelContext) private var modelContext

    var linkedSetName: String {
        guard let id = rule.linkedSetID,
              let set = sets.first(where: { $0.id == id }) else { return "No set" }
        return set.name
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(rule.name).font(.headline)
                }
                Text(rule.timeRangeDisplay)
                    .font(.subheadline).foregroundStyle(.inkSoft)
                HStack {
                    Text(rule.daysOfWeekDisplay)
                        .font(.caption).foregroundStyle(.inkSoft)
                        
                    if rule.linkedSetID != nil {
                        Text("→ \(linkedSetName)")
                            .font(.caption).foregroundStyle(Color.accent)
                    }
                }
            }
            Spacer()
            Toggle("", isOn: Binding(
                get: { rule.isEnabled },
                set: { rule.isEnabled = $0; modelContext.saveOrLog() }
            ))
            .labelsHidden()
        }
    }
}

// MARK: - AddScheduleView

struct AddScheduleView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let sets: [ActivitySet]

    @State private var name          = ""
    @State private var startTime     = Date()
    @State private var endTime       = Date()
    @State private var linkedSetID: UUID? = nil
    @State private var selectedDays: Set<Int> = []

    let daysOfWeek = [
        (1, "Sun"), (2, "Mon"), (3, "Tue"), (4, "Wed"),
        (5, "Thu"), (6, "Fri"), (7, "Sat")
    ]

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name (e.g., 'Work Hours')", text: $name)

                Section {
                    DatePicker("Start Time", selection: $startTime, displayedComponents: .hourAndMinute)
                    DatePicker("End Time",   selection: $endTime,   displayedComponents: .hourAndMinute)
                } header: {
                    SectionTitle("Time Range")
                }

                Section {
                    Picker("Link to Activity Set", selection: $linkedSetID) {
                        Text("None").tag(nil as UUID?)
                        ForEach(sets) { set in
                            Text(set.name).tag(set.id as UUID?)
                        }
                    }
                }

                Section {
                    if selectedDays.isEmpty {
                        Text("Every day").foregroundStyle(.inkSoft)
                    }
                    ForEach(daysOfWeek, id: \.0) { day in
                        Toggle(day.1, isOn: Binding(
                            get: { selectedDays.contains(day.0) },
                            set: { newValue in
                                if newValue { selectedDays.insert(day.0) }
                                else        { selectedDays.remove(day.0) }
                            }
                        ))
                    }
                } header: {
                    SectionTitle("Days of Week")
                } footer: {
                    Text("Leave all unchecked for every day, or select specific days.")
                        .foregroundStyle(.inkSoft)
                }
            }
            .paper()
            .navigationTitle("New Schedule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { addSchedule() }
                        .disabled(name.isEmpty)
                }
            }
        }
    }

    private func addSchedule() {
        let rule = TimeBlockRule(
            name:         name,
            startTime:    startTime,
            endTime:      endTime,
            linkedSetID:  linkedSetID,
            daysOfWeek:   Array(selectedDays)
        )
        modelContext.insert(rule)
        modelContext.saveOrLog()
        dismiss()
    }
}

// MARK: - ScheduleEditView

struct ScheduleEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var activitySets: [ActivitySet]
    
    @Bindable var rule: TimeBlockRule
    @State private var selectedDays: Set<Int> = []
    @State private var isConfirmingDelete = false

    let daysOfWeek = [
        (1, "Sunday"), (2, "Monday"), (3, "Tuesday"),
        (4, "Wednesday"), (5, "Thursday"), (6, "Friday"), (7, "Saturday")
    ]

    var body: some View {
        Form {
            Section {
                TextField("Schedule Name", text: $rule.name)
            } header: {
                SectionTitle("Name")
            }

            Section {
                DatePicker("Start Time", selection: $rule.startTime, displayedComponents: .hourAndMinute)
                DatePicker("End Time", selection: $rule.endTime, displayedComponents: .hourAndMinute)
            } header: {
                SectionTitle("Time Range")
            }

            // MARK: - Set to switch to
            Section {
                Picker("Activity Set", selection: $rule.linkedSetID) {
                    Text("None").tag(UUID?.none)
                    ForEach(activitySets) { set in
                        Text(set.name).tag(UUID?.some(set.id))
                    }
                }
            } header: {
                SectionTitle("Associated Set")
            } footer: {
                Text("While this schedule is active, the full-day journal shows this set's activities.")
                    .foregroundStyle(.inkSoft)
            }

            // MARK: - Schedules & Enabling Toggles
            Section {
                HStack {
                    Text("Selected Days:")
                    Spacer()
                    Text(selectedDays.isEmpty ? "Every day" : "\(selectedDays.count) days")
                        .foregroundStyle(.inkSoft)
                }
                ForEach(daysOfWeek, id: \.0) { day in
                    Toggle(day.1, isOn: Binding(
                        get: { selectedDays.contains(day.0) },
                        set: { newValue in
                            if newValue { selectedDays.insert(day.0) }
                            else { selectedDays.remove(day.0) }
                            rule.daysOfWeek = Array(selectedDays).sorted()
                        }
                    ))
                }
            } header: {
                SectionTitle("Days of Week")
            } footer: {
                Text("Leave all unchecked for every day, or select specific days.")
                    .foregroundStyle(.inkSoft)
            }

            Section {
                Toggle("Enabled", isOn: $rule.isEnabled)
            } footer: {
                Text("Disable to temporarily stop this schedule from activating.")
                    .foregroundStyle(.inkSoft)
            }

            Section {
                Button("Delete Schedule", role: .destructive) { isConfirmingDelete = true }
                    .confirmationDialog("Delete this schedule?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                        Button("Delete Schedule", role: .destructive) {
                            modelContext.delete(rule)
                            modelContext.saveOrLog()
                            dismiss()
                        }
                    } message: {
                        Text("The activity set and what you’ve logged are kept.")
                    }
            }
        }
        .paper()
        .navigationTitle("Edit Schedule")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    modelContext.saveOrLog()
                    dismiss()
                }
            }
        }
        .onAppear { selectedDays = Set(rule.daysOfWeek) }
    }
}
