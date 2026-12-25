//
//  EntryDetailView.swift
//  Cadence
//
//  The page for one entry, opened from Today, the Journal or search:
//  what it was, when, its notes in full (tap to edit, swipe to delete),
//  and what can be done with it.
//

import SwiftUI
import SwiftData

struct EntryDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query private var blocks: [TimeBlock]
    @Query private var notes: [Remark]

    @State private var editorTarget: JournalEditorTarget?
    @State private var editingBlock: TimeBlock?
    @State private var showingDeleteConfirm = false
    @State private var noteToDelete: Remark?

    let blockID: UUID
    /// The entry was deleted or merged, on this page or in the list beside it.
    let onGone: () -> Void

    init(blockID: UUID, onGone: @escaping () -> Void = {}) {
        self.blockID = blockID
        self.onGone = onGone
        _blocks = Query(filter: #Predicate<TimeBlock> { $0.id == blockID })
        _notes = Query(filter: #Predicate<Remark> { $0.timeBlockID == blockID },
                       sort: \.timestamp)
    }

    var body: some View {
        Group {
            if let block = blocks.first {
                content(block)
            } else {
                ContentUnavailableView("Entry Deleted", systemImage: "trash",
                                       description: Text("This entry no longer exists."))
            }
        }
        .navigationTitle(blocks.first?.activityName ?? "Entry")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: blocks.isEmpty) { _, isGone in
            guard isGone else { return }
            dismiss()
            onGone()
        }
        .fullScreenCover(item: $editorTarget) { target in
            JournalEditorView(target: target)
        }
        .sheet(item: $editingBlock) { block in
            QuickEditSheet(block: block,
                           conflictDetector: ConflictDetector(modelContext: modelContext),
                           onSave: { modelContext.saveOrLog() })
        }
    }

    private func isConfirmingDelete(of note: Remark) -> Binding<Bool> {
        Binding(get: { noteToDelete?.id == note.id }, set: { if !$0 { noteToDelete = nil } })
    }

    // MARK: - Content

    private func content(_ block: TimeBlock) -> some View {
        List {
            Section {
                header(block)
            }

            Section {
                ForEach(notes) { note in
                    Button {
                        editorTarget = .editNote(remarkID: note.id)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(note.text)
                                .foregroundStyle(Color.ink)
                                .multilineTextAlignment(.leading)
                            Text("Written \(note.timestamp.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption)
                                .foregroundStyle(.inkFaint)
                        }
                        .padding(.vertical, 2)
                    }
                    .swipeActions(edge: .trailing) {
                        Button { noteToDelete = note } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        .tint(.red)
                    }
                    .confirmationDialog("Delete this note?", isPresented: isConfirmingDelete(of: note),
                                        titleVisibility: .visible) {
                        Button("Delete Note", role: .destructive) {
                            RemarkStore.deleteNote(note, in: modelContext)
                        }
                    } message: {
                        Text("The entry stays.")
                    }
                }

                Button {
                    editorTarget = .newNote(blockID: block.id)
                } label: {
                    Label(notes.isEmpty ? "Add a note" : "Add another note", systemImage: "square.and.pencil")
                }
            } header: {
                SectionTitle("Notes")
            }

            Section {
                if BlockDeletion.canDelete(block) {
                    Button {
                        editingBlock = block
                    } label: {
                        Label("Edit Times & Activity", systemImage: "slider.horizontal.3")
                    }
                    Button(role: .destructive) {
                        showingDeleteConfirm = true
                    } label: {
                        // A list would give the icon the app's blue.
                        Label("Delete Entry", systemImage: "trash").foregroundStyle(.red)
                    }
                    .confirmationDialog("Delete this entry?", isPresented: $showingDeleteConfirm,
                                        titleVisibility: .visible) {
                        Button("Delete Entry", role: .destructive) {
                            BlockDeletion.delete(block, in: modelContext)
                        }
                        Button("Cancel", role: .cancel) { }
                    } message: {
                        Text(notes.isEmpty
                             ? "The time becomes blank again."
                             : "Its \(notes.count) note\(notes.count == 1 ? "" : "s") will be deleted too. The time becomes blank again.")
                    }
                } else {
                    Label("This timer is still running. Stop it in the full-day journal to edit it.",
                          systemImage: "timer")
                        .font(.subheadline)
                        .foregroundStyle(.inkSoft)
                }
            } footer: {
                if BlockDeletion.canDelete(block) {
                    Text("Edit Times & Activity also lets you split this entry in two.")
                        .foregroundStyle(.inkSoft)
                }
            }
        }
        .paper()
    }

    private func header(_ block: TimeBlock) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(Color(hex: block.activityColor))
                .frame(width: 14, height: 14)
                .padding(.top, 4)
            VStack(alignment: .leading, spacing: 4) {
                Text(block.activityName)
                    .font(.title3.weight(.semibold))
                Text(block.startTime.formatted(date: .complete, time: .omitted))
                    .font(.subheadline)
                    .foregroundStyle(.inkSoft)
                Text(timeRange(block))
                    .font(.subheadline)
                    .foregroundStyle(.inkSoft)
                    .monospacedDigit()
                if block.pauseCount > 0 {
                    Text("Paused \(block.pauseCount)× · \(block.pauseDuration.briefDuration) in total")
                        .font(.caption)
                        .foregroundStyle(.inkFaint)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func timeRange(_ block: TimeBlock) -> String {
        let start = block.startTime.formatted(DayLabel.time)
        guard let end = block.endTime else {
            return "Since \(start) · running · \(block.duration.briefDuration)"
        }
        let crossesDay = !Calendar.current.isDate(block.startTime, inSameDayAs: end)
        let endText = crossesDay ? end.formatted(date: .abbreviated, time: .shortened) : end.formatted(DayLabel.time)
        return "\(start)–\(endText) · \(block.duration.briefDuration)"
    }
}
