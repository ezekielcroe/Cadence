//
//  StudyView.swift
//  Cadence
//
//  A study's own page. While it runs it shows how things stand; once it
//  has finished it's the result, with what to do next.
//

import SwiftUI
import SwiftData

struct StudyView: View {
    let route: StudyRoute
    let onNew: (StudyDraft) -> Void

    @Query(sort: \Study.createdAt) private var studies: [Study]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var hasOpenedPrompts = false
    @State private var isEditing = false
    @State private var isConfirmingStop = false
    @State private var isConfirmingDelete = false

    private static let promptsID = "prompts"

    var body: some View {
        if let study = studies.first(where: { $0.id == route.studyID }) {
            page(for: study)
        } else {
            ContentUnavailableView("This study was deleted", systemImage: "questionmark.circle")
        }
    }

    private func page(for study: Study) -> some View {
        let progress = StudyProgress(study)
        let earlier = StudyStore.earlier(than: study, in: studies)
            .map { (name: $0.name, progress: StudyProgress($0)) }

        return ScrollViewReader { scroller in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    StudyReport(question: study.question, finding: progress.finding(comparedWith: earlier?.progress),
                                progress: progress, symbol: study.symbol, colorIndex: study.colorIndex,
                                facts: progress.facts(cue: study.cue, guess: study.guess,
                                                      buttonLabel: study.buttonLabel, earlier: earlier),
                                entriesRoute: progress.entryCount > 0 ? StudyEntriesRoute(studyID: study.id) : nil)
                    if !progress.isFinished { StudyPromptsPanel(study: study).id(Self.promptsID) }
                    if progress.isFinished {
                        StudyNextSteps(
                            canStart: StudyStore.running(studies).count < StudyStore.maximumRunning,
                            onChange: { onNew(.changing(study)) },
                            onRepeat: { onNew(.repeating(study)) }
                        )
                    }
                }
                .frame(maxWidth: 640)
                .padding()
                .frame(maxWidth: .infinity)
            }
            .onAppear {
                guard route.opensPrompts, !hasOpenedPrompts else { return }
                hasOpenedPrompts = true
                scroller.scrollTo(Self.promptsID, anchor: .top)
            }
        }
        .paper()
        .navigationTitle(progress.isFinished ? dateRange(progress) : progress.placeText)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("More", systemImage: "ellipsis.circle") {
                    Button("Edit name and button", systemImage: "pencil") { isEditing = true }
                    if !progress.isFinished {
                        Button("Stop early", systemImage: "stop.circle") { isConfirmingStop = true }
                    }
                    Button("Delete study", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
                }
                .confirmationDialog("Stop this study today?", isPresented: $isConfirmingStop, titleVisibility: .visible) {
                    Button("Stop study") { StudyStore.stop(study, in: modelContext) }
                } message: {
                    Text("You’ll see a result for the \(StudyText.quantity(progress.place, progress.unit)) so far.")
                }
                .confirmationDialog("Delete “\(study.name)”?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                    Button("Delete study", role: .destructive) {
                        dismiss()
                        StudyStore.delete(study, in: modelContext)
                    }
                } message: {
                    Text(progress.entryCount == 0 ? "This can’t be undone."
                         : "\(StudyText.entries(progress.entryCount)) will be deleted with it. This can’t be undone.")
                }
            }
        }
        .sheet(isPresented: $isEditing) { StudyEditView(study: study) }
        .onChange(of: progress.isFinished, initial: true) { _, isFinished in
            if isFinished { StudyStore.markResultSeen(study, in: modelContext) }
        }
    }

    private func dateRange(_ progress: StudyProgress) -> String {
        let format = Date.FormatStyle.dateTime.day().month(.abbreviated)
        return "\(progress.days[0].date.formatted(format)) to \(progress.days[progress.length - 1].date.formatted(format))"
    }
}

private struct StudyNextSteps: View {
    let canStart: Bool
    let onChange: () -> Void
    let onRepeat: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("What next?")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            Group {
                Button("Try a change", action: onChange)
                    .buttonStyle(StudyButtonStyle(color: .action))
                Button("Run it again", action: onRepeat)
                    .buttonStyle(StudyButtonStyle())
            }
            .disabled(!canStart)
            if !canStart {
                Text(StudyText.allRunning)
                    .font(.footnote)
                    .foregroundStyle(.inkSoft)
            }
        }
        .padding(.top, 8)
        .padding(.horizontal, 4)
    }
}

// MARK: - Editing

/// Name, button and cue can change at any time. How a study is logged and
/// checked can't, because the days before and after wouldn't compare.
private struct StudyEditView: View {
    let study: Study
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var button: String
    @State private var cue: String

    init(study: Study) {
        self.study = study
        _name = State(initialValue: study.name)
        _button = State(initialValue: study.buttonLabel)
        _cue = State(initialValue: study.cue)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section { TextField("Name", text: $name) } header: { SectionTitle("Name on Today") }
                Section { TextField("Log it", text: $button) } header: { SectionTitle("Words on the button") }
                Section {
                    LabeledContent("When I…") {
                        TextField("open a snack", text: $cue).multilineTextAlignment(.trailing)
                    }
                } header: {
                    SectionTitle("Your cue")
                } footer: {
                    Text("Something you’ll notice yourself doing, as a reminder to log.")
                        .foregroundStyle(.inkSoft)
                }
            }
            .paper()
            .navigationTitle("Edit Study")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        StudyStore.edit(study, name: name, buttonLabel: button, cue: cue, in: modelContext)
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Entries

struct StudyEntriesRoute: Hashable {
    let studyID: UUID
}

struct StudyEntriesView: View {
    let studyID: UUID
    @Query private var studies: [Study]
    @Environment(\.modelContext) private var modelContext

    private var study: Study? { studies.first { $0.id == studyID } }

    var body: some View {
        let days = study.map { StudyProgress($0).days.filter { $0.state == .logged }.reversed() } ?? []
        List {
            ForEach(days) { day in
                Section(StudyText.longDate(day.date)) {
                    ForEach(day.entries) { StudyEntryRow(entry: $0) }
                        .onDelete { delete($0, from: day) }
                }
            }
        }
        .paper()
        .overlay {
            if days.isEmpty { ContentUnavailableView("No entries", systemImage: "circle.dotted") }
        }
        .navigationTitle("All Entries")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton() }
    }

    private func delete(_ offsets: IndexSet, from day: StudyProgress.Day) {
        let ids = offsets.map { day.entries[$0].id }
        for entry in (study?.entries ?? []).filter({ ids.contains($0.id) }) {
            StudyStore.remove(entry, in: modelContext)
        }
    }
}

private struct StudyEntryRow: View {
    let entry: StudyProgress.Entry

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(entry.time, format: .dateTime.hour().minute())
                if entry.addedLater || entry.isAutomatic {
                    Text(entry.addedLater ? "Added at the check" : "Logged by a prompt")
                        .font(.caption)
                        .foregroundStyle(.inkSoft)
                }
            }
            Spacer()
            if let duration = entry.duration {
                Text(StudyText.duration(duration)).foregroundStyle(.inkSoft)
            }
        }
    }
}
