//
//  NewStudyView.swift
//  Cadence
//
//  Setting up a study on one screen. The question is the only thing to
//  write; the card underneath fills in as you type.
//

import SwiftUI
import SwiftData

struct NewStudyView: View {
    @State var draft: StudyDraft
    let onStarted: () -> Void

    @Query(sort: \Study.createdAt) private var studies: [Study]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var showingDetails = false
    @State private var editingPrompt: PromptEdit?
    @State private var access = PromptAccess()

    private var comparedStudy: Study? {
        draft.comparedStudyID.flatMap { id in studies.first { $0.id == id } }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(draft.isChange ? "Does … help?" : "When do I…", text: $draft.question, axis: .vertical)
                        .lineLimit(2...4)
                        .accessibilityLabel("Your question")
                } header: {
                    Text(draft.isChange ? "What will you change?" : "What do you want to find out?")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(Color.ink)
                        .textCase(nil)
                        .padding(.bottom, 4)
                } footer: {
                    if let study = comparedStudy {
                        Text("This will be compared with \(study.name): \(StudyProgress(study).sampleText).")
                            .foregroundStyle(.inkSoft)
                    }
                }

                if draft.isReady {
                    StudyPreviewSection(draft: draft, colorIndex: StudyStore.nextColor(after: studies))
                    Section {
                        DisclosureGroup("Change the details", isExpanded: $showingDetails) {
                            StudyDetailFields(draft: $draft)
                        }
                    }
                    DraftPromptsSection(draft: $draft, editing: $editingPrompt, access: access, studies: studies)
                } else if draft.comparedStudyID == nil {
                    StudyExamplesSection { draft = $0 }
                }
            }
            .paper()
            .scrollDismissesKeyboard(.interactively)
            .task { await access.refresh() }
            .sheet(item: $editingPrompt) { edit in
                PromptEditorView(edit: edit, isTimed: draft.kind == .timer, studyID: nil) {
                    draft.save($0)
                } onDelete: {
                    draft.prompts.removeAll { $0.id == edit.id }
                }
                .onDisappear { Task { await access.refresh() } }
            }
            .navigationTitle(draft.isChange ? "Try a Change" : "New Study")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button("Start study", action: start)
                    .buttonStyle(StudyButtonStyle(color: .action))
                    .disabled(!draft.isReady)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Color.canvas)
            }
        }
    }

    private func start() {
        StudyStore.start(draft, in: modelContext)
        HapticManager.shared.notification(type: .success)
        let context = modelContext
        NotificationPermission.requestIfNeeded { allowed in
            if allowed {
                StudyReminders.refresh(in: context)
                PromptManager.shared.sync()
            }
        }
        dismiss()
        onStarted()
    }
}

private struct StudyExamplesSection: View {
    let onPick: (StudyDraft) -> Void

    var body: some View {
        Section {
            ForEach(StudyDraft.examples.indices, id: \.self) { index in
                Button { onPick(StudyDraft.examples[index]) } label: {
                    StudyExampleLabel(example: StudyDraft.examples[index], colorIndex: index)
                }
                .foregroundStyle(Color.ink)
            }
        } header: {
            SectionTitle("Or start from an example")
        }
    }
}

/// An example question with its picture.
struct StudyExampleLabel: View {
    let example: StudyDraft
    let colorIndex: Int

    var body: some View {
        HStack(spacing: 12) {
            StudyEmblem(symbol: example.symbol, colorIndex: colorIndex)
            Text(example.question)
                .multilineTextAlignment(.leading)
        }
    }
}

/// The card as it will look on Today, and what will happen, in a sentence.
private struct StudyPreviewSection: View {
    let draft: StudyDraft
    let colorIndex: Int

    var body: some View {
        let study = draft.makeStudy(colorIndex: colorIndex)
        let progress = StudyProgress(study)
        Section {
            VStack(alignment: .leading, spacing: 12) {
                StudyCardHeader(name: study.name, place: progress.placeText,
                                symbol: draft.symbol, colorIndex: colorIndex)
                StudyStrip(progress: progress, colorIndex: colorIndex)
                Button {} label: { StudyButtonLabel(text: study.buttonLabel, timerStartedAt: nil) }
                    .buttonStyle(StudyButtonStyle(color: StudyPalette.button(colorIndex)))
            }
            .padding(.vertical, 4)
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Card on Today: \(study.name), button \(study.buttonLabel)")
        } header: {
            SectionTitle("On Today")
        } footer: {
            Text(summary(progress))
                .foregroundStyle(.inkSoft)
        }
    }

    private func summary(_ progress: StudyProgress) -> String {
        let how = draft.kind == .tap ? "One tap each time" : "Tap to start, tap to stop"
        let end = StudyText.longDate(progress.days[progress.length - 1].date)
        let when = draft.checkTime == .evening ? "9 PM each evening" : "8 AM the next morning"
        var text = "\(how), until \(end). A check at \(when) picks up any you missed."
        if draft.aim != .findOut {
            text += " Aiming for at \(draft.aim == .more ? "least" : "most") \(StudyText.quantity(draft.targetDays, progress.unit)) a week."
        }
        return text
    }
}

private struct StudyDetailFields: View {
    @Binding var draft: StudyDraft

    var body: some View {
        LabeledContent("Name") {
            TextField("Name", text: $draft.name).multilineTextAlignment(.trailing)
        }
        LabeledContent("Button") {
            TextField("Log it", text: $draft.buttonLabel).multilineTextAlignment(.trailing)
        }
        Picker("Log it with", selection: $draft.kind) {
            Text("One tap").tag(StudyKind.tap)
            Text("Timer").tag(StudyKind.timer)
        }
        Picker("Run it for", selection: $draft.lengthDays) {
            ForEach([7, 14, 21], id: \.self) { Text("\($0) days").tag($0) }
        }
        Picker("Check for missed ones", selection: $draft.checkTime) {
            Text("9 PM each evening").tag(StudyCheckTime.evening)
            Text("8 AM the next morning").tag(StudyCheckTime.morning)
        }
        Picker("Aim", selection: $draft.aim) {
            Text("Find out").tag(StudyAim.findOut)
            Text("Do more").tag(StudyAim.more)
            Text("Do less").tag(StudyAim.less)
        }
        if draft.aim != .findOut {
            Stepper("At \(draft.aim == .more ? "least" : "most") \(StudyText.quantity(draft.targetDays, draft.checkTime.unit)) a week",
                    value: $draft.targetDays, in: 1...7)
        }
        LabeledContent("When I…") {
            TextField("open a snack", text: $draft.cue).multilineTextAlignment(.trailing)
        }
        .accessibilityHint("Something you'll notice yourself doing, as a reminder to log")
        LabeledContent("My guess") {
            TextField("Mostly mid-afternoon", text: $draft.guess).multilineTextAlignment(.trailing)
        }
        .accessibilityHint("Shown beside the result")
    }
}

#Preview {
    NewStudyView(draft: StudyDraft(), onStarted: {})
        .modelContainer(try! CadenceSchema.makeContainer(inMemory: true))
}
