//
//  AddBlockSheet.swift
//  Cadence
//
//  Adding an entry by hand, or filling a blank stretch.
//

import SwiftUI
import SwiftData

struct AddBlockSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss)      private var dismiss

    let date:              Date
    let conflictDetector:  ConflictDetector
    let onSave:            () -> Void

    @Query private var activities:   [Activity]
    @Query private var activitySets: [ActivitySet]

    @State private var selectedActivity: Activity?
    @State private var selectedSet:      ActivitySet?
    @State private var startTime:        Date
    @State private var endTime:          Date
    @State private var remarkText        = ""
    @State private var validationResult: ValidationResult?
    @State private var showingConflictConfirmation = false

    /// `prefilledGap` sets the times when filling a blank stretch.
    init(date: Date, prefilledGap: ComputedGap? = nil, conflictDetector: ConflictDetector, onSave: @escaping () -> Void) {
        self.date             = date
        self.conflictDetector = conflictDetector
        self.onSave           = onSave

        if let gap = prefilledGap {
            _startTime = State(initialValue: gap.start)
            _endTime   = State(initialValue: gap.end)
        } else {
            let times  = Self.defaultTimes(for: date)
            _startTime = State(initialValue: times.start)
            _endTime   = State(initialValue: times.end)
        }
    }

    /// The hour containing `date`, or the hour up to now if that one isn't over yet.
    static func defaultTimes(for date: Date, now: Date = Date(),
                             calendar: Calendar = .current) -> (start: Date, end: Date) {
        let start = calendar.dateInterval(of: .hour, for: date)?.start ?? date
        let end   = start.addingTimeInterval(3600)
        guard end > now else { return (start, end) }
        let minute = calendar.dateInterval(of: .minute, for: now)?.start ?? now
        return (minute.addingTimeInterval(-3600), minute)
    }

    // MARK: - Computed

    private var duration: TimeInterval {
        endTime.timeIntervalSince(startTime)
    }

    private var canSave: Bool {
        selectedActivity != nil &&
        duration > 0 &&
        (validationResult?.canProceedWithConfirmation ?? false)
    }

    /// Activities belonging to the currently selected set, sorted by name.
    private var activitiesForSelectedSet: [Activity] {
        guard let set = selectedSet else { return [] }
        return activities
            .filter { $0.sets.contains(where: { $0.id == set.id }) }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            Form {

                // MARK: Activity — two-step: pick set, then pick activity
                Section {
                    if let activity = selectedActivity {
                        // Show selected activity with Change button
                        HStack {
                            if let emoji = activity.emoji { Text(emoji) }
                            Circle()
                                .fill(Color(hex: activity.color))
                                .frame(width: 20, height: 20)
                            Text(activity.name)
                            Spacer()
                            Button("Change") {
                                selectedActivity = nil
                                selectedSet = nil
                            }
                            .font(.caption)
                        }
                    } else if let set = selectedSet {
                        // Step 2: Show activities in the chosen set
                        HStack {
                            Text(set.name)
                                .font(.subheadline)
                                .foregroundStyle(.inkSoft)
                            Spacer()
                            Button("Back") { selectedSet = nil }
                                .font(.caption)
                        }

                        if activitiesForSelectedSet.isEmpty {
                            Text("No activities in this set")
                                .font(.subheadline)
                                .foregroundStyle(.inkFaint)
                        } else {
                            ForEach(activitiesForSelectedSet) { activity in
                                Button {
                                    selectedActivity = activity
                                    validate()
                                } label: {
                                    HStack {
                                        if let emoji = activity.emoji { Text(emoji) }
                                        Circle()
                                            .fill(Color(hex: activity.color))
                                            .frame(width: 16, height: 16)
                                        Text(activity.name)
                                            .foregroundStyle(Color.ink)
                                    }
                                }
                            }
                        }
                    } else {
                        // Step 1: Show activity sets
                        ForEach(activitySets.sorted(by: { $0.name < $1.name })) { set in
                            Button {
                                selectedSet = set
                            } label: {
                                HStack {
                                    Text(set.name)
                                        .foregroundStyle(Color.ink)
                                    Spacer()
                                    if set.isActive {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.caption)
                                            .foregroundStyle(Color.leaf)
                                    }
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(.inkFaint)
                                }
                            }
                        }

                        if activitySets.isEmpty {
                            Text("No activity sets configured")
                                .font(.subheadline)
                                .foregroundStyle(.inkFaint)
                        }
                    }
                } header: {
                    SectionTitle("Activity")
                }

                // MARK: Time — full date + time pickers
                Section {
                    DatePicker("Start", selection: $startTime, displayedComponents: [.date, .hourAndMinute])
                        .onChange(of: startTime) { _, _ in validate() }

                    DatePicker("End", selection: $endTime, displayedComponents: [.date, .hourAndMinute])
                        .onChange(of: endTime) { _, _ in validate() }

                    HStack {
                        Text("Duration")
                        Spacer()
                        Text(duration > 0 ? duration.formattedDuration : "—")
                            .foregroundStyle(duration > 0 ? Color.ink : Color.red)
                            .monospacedDigit()
                    }
                } header: {
                    SectionTitle("Time")
                }

                // MARK: Conflicts
                if let validation = validationResult, !validation.isValid {
                    Section {
                        ForEach(validation.conflicts) { conflict in
                            HStack {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(conflict.severity == .blocking ? .red : Color.amber)
                                Text(conflict.description)
                                    .font(.subheadline)
                            }
                        }
                    }
                }

                // MARK: Remark
                Section {
                    TextField("Optional remark… (#tags supported)", text: $remarkText, axis: .vertical)
                        .lineLimit(2...5)
                } header: {
                    SectionTitle("Remark")
                } footer: {
                    Text("Saved as a remark attached to this block.")
                        .foregroundStyle(.inkSoft)
                }
            }
            .paper()
            .navigationTitle("Add Block")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        if validationResult?.isValid == false { showingConflictConfirmation = true }
                        else { save() }
                    }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
            }
            .onAppear { validate() }
            .alert("Conflicts Detected", isPresented: $showingConflictConfirmation) {
                Button("Cancel", role: .cancel) { }
                Button("Save Anyway", role: .destructive) { save() }
            } message: {
                if let validation = validationResult {
                    Text(validation.conflicts.map(\.description).joined(separator: "\n"))
                }
            }
        }
        .presentationDetents([.large])
    }

    // MARK: - Actions

    private func validate() {
        guard let activity = selectedActivity else {
            validationResult = nil
            return
        }
        _ = activity  // suppress unused warning; activity selection gates canSave
        validationResult = conflictDetector.validateEdit(
            block: TimeBlock(
                activityID: selectedActivity?.id,
                activityName: selectedActivity?.name ?? "",
                activityColor: selectedActivity?.color ?? "#000000",
                activitySetID: nil,
                startTime: startTime
            ),
            newStart: startTime,
            newEnd: endTime
        )
    }

    private func save() {
        guard let activity = selectedActivity else { return }

        BlockDeletion.delete(validationResult?.replacedBlocks ?? [], in: modelContext)

        let block = TimeBlock(
            activityID: activity.id,
            activityName: activity.name,
            activityColor: activity.color,
            activitySetID: activity.sets.first(where: { $0.isActive })?.id,
            startTime: startTime
        )
        block.endTime   = endTime
        block.stopState = "stopped"
        modelContext.insert(block)

        let trimmed = remarkText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            let remark = Remark(timeBlockID: block.id, text: trimmed)
            modelContext.insert(remark)
        }

        modelContext.saveOrLog()
        onSave()
        dismiss()
    }
}
