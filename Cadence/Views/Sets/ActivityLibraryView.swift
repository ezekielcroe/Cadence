//
//  ActivityLibraryView.swift
//  Cadence
//
//  Every activity, independent of sets: list, add and edit.
//

import SwiftUI
import SwiftData

// MARK: - ActivityLibraryView

struct ActivityLibraryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Activity.sortOrder) private var allActivities: [Activity]

    @State private var showingAddActivity = false

    var body: some View {
        List {
            Section {
                ForEach(allActivities) { activity in
                    NavigationLink {
                        ActivityEditView(activity: activity)
                    } label: {
                        ActivityLibraryRow(activity: activity)
                    }
                }
                .onDelete(perform: deleteActivity)

                Button { showingAddActivity = true } label: {
                    Label("New Activity", systemImage: "plus.circle")
                }
            } footer: {
                Text("Activities live here independent of any set. Add them to one or more sets to make them available while tracking.")
                    .foregroundStyle(.inkSoft)
            }
        }
        .paper()
        .listStyle(.insetGrouped)
        .navigationTitle("Activity Library")
        .navigationBarTitleDisplayMode(.large)
        .toolbar { EditButton() }
        .sheet(isPresented: $showingAddActivity) { AddActivityView() }
    }

    private func deleteActivity(at offsets: IndexSet) {
        for index in offsets { modelContext.delete(allActivities[index]) }
        modelContext.saveOrLog()
    }
}

// MARK: - ActivityLibraryRow

struct ActivityLibraryRow: View {
    let activity: Activity

    var body: some View {
        HStack(spacing: 12) {
            ActivityMark(activity: activity)
            VStack(alignment: .leading, spacing: 2) {
                Text(activity.name)
                if !activity.sets.isEmpty {
                    Text(activity.sets.map { $0.name }.sorted().joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(.inkSoft)
                }
            }
            Spacer()
            Image(systemName: activity.goal.icon)
                .font(.caption)
                .foregroundStyle(Color(hex: activity.goal.color))
        }
    }
}

// MARK: - AddActivityView
// Creates a new Activity in the global library.
// If `targetSet` is provided, also adds it to that set on save.

struct AddActivityView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss)      private var dismiss

    var targetSet: ActivitySet? = nil

    @State private var name          = ""
    @State private var emoji         = ""
    @State private var selectedColor = "#4CAF50"
    @State private var selectedGoal: ActivityGoal = .neutral

    var body: some View {
        NavigationStack {
            Form {
                ActivityFields(emoji: $emoji, name: $name, goal: $selectedGoal, color: $selectedColor)

                if let set = targetSet {
                    Section {
                        HStack {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.leaf)
                            Text("Will be added to \"\(set.name)\"")
                                .foregroundStyle(.inkSoft)
                        }
                    }
                }
            }
            .paper()
            .navigationTitle("New Activity")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { addActivity() }
                        .disabled(name.isEmpty)
                }
            }
        }
    }

    private func addActivity() {
        let allDescriptor = FetchDescriptor<Activity>()
        let existingCount = (try? modelContext.fetchCount(allDescriptor)) ?? 0

        let activity = Activity(
            name:      name,
            color:     selectedColor,
            sortOrder: existingCount,
            emoji:     emoji.isEmpty ? nil : emoji,
            goal:      selectedGoal
        )
        modelContext.insert(activity)

        if let set = targetSet {
            set.activities.append(activity)
        }

        modelContext.saveOrLog()
        dismiss()
    }
}

// MARK: - ActivityEditView

struct ActivityEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss)      private var dismiss
    @Bindable var activity: Activity

    private var emoji: Binding<String> {
        Binding(get: { activity.emoji ?? "" }, set: { activity.emoji = $0.isEmpty ? nil : $0 })
    }

    var body: some View {
        Form {
            ActivityFields(emoji: emoji, name: $activity.name, goal: $activity.goal, color: $activity.color)

            Section {
                if activity.sets.isEmpty {
                    Text("Not in any set").foregroundStyle(.inkSoft)
                } else {
                    ForEach(activity.sets.sorted { $0.name < $1.name }) { set in
                        HStack {
                            Text(set.name)
                            Spacer()
                            if set.isActive {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.leaf)
                            }
                        }
                    }
                }
            } header: {
                SectionTitle("Sets")
            }
        }
        .paper()
        .navigationTitle("Edit Activity")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { modelContext.saveOrLog(); dismiss() }
            }
        }
    }
}

// MARK: - ActivityFields

/// The parts of the form that adding and editing an activity share.
private struct ActivityFields: View {
    @Binding var emoji: String
    @Binding var name: String
    @Binding var goal: ActivityGoal
    @Binding var color: String

    private static let colors = [
        "#F44336", "#E91E63", "#9C27B0", "#673AB7",
        "#3F51B5", "#2196F3", "#03A9F4", "#00BCD4",
        "#009688", "#4CAF50", "#8BC34A", "#CDDC39",
        "#FFEB3B", "#FFC107", "#FF9800", "#FF5722",
        "#795548", "#607D8B", "#9E9E9E", "#000000",
    ]

    var body: some View {
        Section {
            TextField("Emoji (optional)", text: $emoji)
                .onChange(of: emoji) { _, new in
                    if new.count > 2 { emoji = String(new.prefix(2)) }
                }
                .font(.system(size: 40))
                .multilineTextAlignment(.center)
            TextField("Activity Name", text: $name)
        } header: {
            SectionTitle("Details")
        } footer: {
            Text("Add an emoji for easier identification").foregroundStyle(.inkSoft)
        }

        Section {
            Picker("Goal", selection: $goal) {
                ForEach(ActivityGoal.allCases, id: \.self) { goal in
                    HStack {
                        Image(systemName: goal.icon)
                        Text(goal.displayName)
                    }
                    .tag(goal)
                }
            }
            .pickerStyle(.menu)
        } header: {
            SectionTitle("Productivity Goal")
        } footer: {
            Text("Helps reports determine if an increase in duration is good or bad.").foregroundStyle(.inkSoft)
        }

        Section {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 12) {
                ForEach(Self.colors, id: \.self) { choice in
                    Circle()
                        .fill(Color(hex: choice))
                        .frame(width: 44, height: 44)
                        .overlay { Circle().stroke(Color.ink, lineWidth: color == choice ? 3 : 0) }
                        .onTapGesture { color = choice }
                }
            }
            .padding(.vertical, 8)
        } header: {
            SectionTitle("Color")
        }
    }
}
