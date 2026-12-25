//
//  PromptPieces.swift
//  Cadence
//
//  A study's prompts, as listed on its page and while setting it up.
//

import SwiftUI
import SwiftData

/// One prompt as a sentence, with anything that's stopping it.
struct PromptRow: View {
    let prompt: StudyPrompt
    let problem: PromptAccess.Problem?

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(prompt.summary())
                    .foregroundStyle(Color.ink)
                Text(prompt.responseText)
                    .font(.subheadline)
                    .foregroundStyle(.inkSoft)
                if let problem {
                    Label(problem.text, systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline)
                        .foregroundStyle(Color.amber)
                }
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.inkFaint)
                .accessibilityHidden(true)
        }
        .multilineTextAlignment(.leading)
        .contentShape(.rect)
    }
}

/// What the editor was opened for.
struct PromptEdit: Identifiable {
    let prompt: StudyPrompt
    let isNew: Bool
    var id: UUID { prompt.id }
}

/// On a running study's page.
struct StudyPromptsPanel: View {
    let study: Study
    @Query private var studies: [Study]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @State private var access = PromptAccess()
    @State private var editing: PromptEdit?

    var body: some View {
        let prompts = study.prompts
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Prompts")
                    .font(.headline)
                    .foregroundStyle(Color.ink)
                if prompts.isEmpty {
                    Text(StudyPrompt.introduction)
                        .foregroundStyle(.inkSoft)
                }
            }
            .padding(.vertical, 12)
            ForEach(prompts) { prompt in
                Divider()
                Button { editing = PromptEdit(prompt: prompt, isNew: false) } label: {
                    PromptRow(prompt: prompt, problem: access.problem(with: prompt, among: studies))
                }
                .buttonStyle(.plain)
                .padding(.vertical, 12)
            }
            if prompts.count < StudyPrompt.mostPerStudy {
                Divider()
                Button("Add a prompt", systemImage: "plus") {
                    editing = PromptEdit(prompt: .suggested(for: study), isNew: true)
                }
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            }
        }
        .padding(.horizontal, 16)
        .card(padding: 0)
        .task(id: scenePhase) { await access.refresh() }
        .sheet(item: $editing) { edit in
            PromptEditorView(edit: edit, isTimed: study.kind == .timer, studyID: study.id) {
                StudyStore.save($0, to: study, in: modelContext)
            } onDelete: {
                StudyStore.removePrompt(edit.id, from: study, in: modelContext)
            }
            // A sheet closing is when permissions were last changed.
            .onDisappear { Task { await access.refresh() } }
        }
    }
}

/// While a study is being set up. The form it sits in shows the editor,
/// because a sheet attached to a section doesn't always open.
struct DraftPromptsSection: View {
    @Binding var draft: StudyDraft
    @Binding var editing: PromptEdit?
    let access: PromptAccess
    let studies: [Study]

    var body: some View {
        Section {
            ForEach(draft.prompts) { prompt in
                Button { editing = PromptEdit(prompt: prompt, isNew: false) } label: {
                    PromptRow(prompt: prompt.settled(isTimed: draft.kind == .timer),
                              problem: access.problem(with: prompt, among: studies))
                }
                .foregroundStyle(Color.ink)
            }
            .onDelete { draft.prompts.remove(atOffsets: $0) }
            if draft.prompts.count < StudyPrompt.mostPerStudy {
                Button("Add a prompt", systemImage: "plus") {
                    editing = PromptEdit(prompt: .suggested(peakHour: nil, checkTime: draft.checkTime), isNew: true)
                }
            }
        } footer: {
            if draft.prompts.isEmpty {
                Text("Optional. \(StudyPrompt.introduction)")
                    .foregroundStyle(.inkSoft)
            }
        }
    }
}

extension StudyPrompt {
    static let introduction = "Cadence can ask you at certain times and places, after a workout, when something else is logged, and more."

    /// Hours to start from: around when it has mostly happened so far, or
    /// the end of the day for a study about nights.
    static func suggested(peakHour: Int?, checkTime: StudyCheckTime) -> StudyPrompt {
        let start = peakHour ?? (checkTime == .morning ? 22 : 12)
        return StudyPrompt(trigger: .hours(PromptWindow(start: start % 24 * 60, end: (start + 2) % 24 * 60)))
    }

    static func suggested(for study: Study) -> StudyPrompt {
        let progress = StudyProgress(study)
        let hour = progress.entryCount >= StudyProgress.fewestForPattern ? progress.peak?.hour : nil
        return suggested(peakHour: hour, checkTime: study.checkTime)
    }
}
