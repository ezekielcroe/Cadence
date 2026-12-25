//
//  PromptEditorView.swift
//  Cadence
//
//  Setting up one prompt. A new one starts from the list of triggers, and
//  one that exists opens on its own form.
//

import SwiftData
import SwiftUI

struct PromptEditorView: View {
    let edit: PromptEdit
    let isTimed: Bool
    /// Nil while the study is still being set up.
    let studyID: UUID?
    let onSave: (StudyPrompt) -> Void
    let onDelete: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var prompt: StudyPrompt
    @State private var path: [PromptTrigger.Kind] = []
    @State private var access = PromptAccess()

    init(edit: PromptEdit, isTimed: Bool, studyID: UUID?,
         onSave: @escaping (StudyPrompt) -> Void, onDelete: @escaping () -> Void) {
        self.edit = edit
        self.isTimed = isTimed
        self.studyID = studyID
        self.onSave = onSave
        self.onDelete = onDelete
        _prompt = State(initialValue: edit.prompt)
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if edit.isNew { TriggerList(onChoose: choose) } else { form }
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .navigationDestination(for: PromptTrigger.Kind.self) { _ in form }
        }
        .task(id: scenePhase) { await access.refresh() }
    }

    private var form: some View {
        PromptForm(prompt: $prompt, isTimed: isTimed, studyID: studyID, access: access, onDelete: edit.isNew ? nil : {
            onDelete()
            dismiss()
        })
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", action: save).disabled(prompt.missing != nil)
            }
        }
    }

    /// Going back and choosing the same kind again keeps what was set.
    private func choose(_ kind: PromptTrigger.Kind) {
        if prompt.trigger.kind != kind {
            prompt.trigger = kind.starting(hours: edit.prompt.hours ?? PromptWindow(start: 12 * 60, end: 14 * 60))
        }
        path = [kind]
    }

    private func save() {
        onSave(prompt.settled(isTimed: isTimed))
        if !prompt.isSilent { NotificationPermission.requestIfNeeded { _ in PromptManager.shared.sync() } }
        dismiss()
    }
}

private struct PromptForm: View {
    @Binding var prompt: StudyPrompt
    let isTimed: Bool
    let studyID: UUID?
    let access: PromptAccess
    let onDelete: (() -> Void)?

    @Query private var studies: [Study]
    @State private var isConfirmingDelete = false

    var body: some View {
        Form {
            Section {
                TriggerFields(trigger: $prompt.trigger, studyID: studyID, access: access)
                // Saying notifications are off can wait for the list.
                if let problem = access.problem(with: prompt, among: studies), problem != .notifications,
                   !(problem == .locationNotAlways && access.location == .notDetermined) {
                    PromptProblemRow(problem: problem, trigger: prompt.trigger, access: access)
                }
            } footer: {
                if let note = prompt.trigger.kind.note { Text(note).foregroundStyle(.inkSoft) }
            }
            PromptLimitsSection(prompt: $prompt, access: access)
            PromptResponseSection(prompt: $prompt, isTimed: isTimed)
            if let onDelete {
                Section {
                    Button("Delete prompt", role: .destructive) { isConfirmingDelete = true }
                        .confirmationDialog("Delete this prompt?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                            Button("Delete prompt", role: .destructive, action: onDelete)
                        } message: {
                            Text("Entries it has already logged are kept.")
                        }
                }
            }
        }
        .paper()
        .navigationTitle(prompt.trigger.kind.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await access.request(for: prompt.trigger) }
    }
}

// MARK: - What happens

private struct PromptResponseSection: View {
    @Binding var prompt: StudyPrompt
    let isTimed: Bool

    private var canBeSilent: Bool { prompt.canBeSilent(isTimed: isTimed) }

    private var explanation: String {
        if let missing = prompt.missing { return missing }
        let settled = prompt.settled(isTimed: isTimed)
        let what = if settled.isSilent {
            "Cadence adds an entry\(isTimed ? " for that long" : ""), and you can delete it from All entries."
        } else if settled.isTimeOnly {
            "You’ll see it in the Dynamic Island and on the Lock Screen for that time, or as a notification."
        } else {
            "You’ll get a notification with a button to log."
        }
        return "\(settled.summary()). \(what)"
    }

    /// Why "Log without asking" isn't offered.
    private var limit: String? {
        if canBeSilent { return nil }
        return prompt.canBeSilent(isTimed: false)
            ? "Cadence can’t log this without asking, because it wouldn’t know how long it lasted."
            : "Cadence can’t log this without asking, because it wouldn’t know whether it happened."
    }

    var body: some View {
        Section {
            if canBeSilent {
                Picker("Then", selection: $prompt.isSilent) {
                    Text("Ask me").tag(false)
                    Text("Log without asking").tag(true)
                }
            } else {
                LabeledContent("Then", value: "Ask me")
            }
        } footer: {
            VStack(alignment: .leading, spacing: 8) {
                Text(explanation)
                    .foregroundStyle(.inkSoft)
                if let limit { Text(limit).foregroundStyle(.inkSoft) }
            }
        }
    }
}

// MARK: - Problems

private struct PromptProblemRow: View {
    let problem: PromptAccess.Problem
    let trigger: PromptTrigger
    let access: PromptAccess
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(problem.text, systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline)
                .foregroundStyle(Color.amber)
            switch problem.remedy {
            case .ask:      Button("Allow access") { Task { await access.request(for: trigger) } }
            case .settings: Button("Open Settings") { openURL(URL(string: UIApplication.openSettingsURLString)!) }
            case nil:       EmptyView()
            }
        }
        .buttonStyle(.borderless)
    }
}

#Preview {
    PromptEditorView(edit: PromptEdit(prompt: .suggested(peakHour: nil, checkTime: .morning), isNew: true),
                     isTimed: false, studyID: nil, onSave: { _ in }, onDelete: {})
        .modelContainer(for: Study.self, inMemory: true)
}
