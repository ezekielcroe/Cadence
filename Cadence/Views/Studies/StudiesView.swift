//
//  StudiesView.swift
//  Cadence
//
//  Every study, running and finished, and the switch for the full-day
//  journal.
//

import SwiftUI
import SwiftData

struct StudiesView: View {
    @ObservedObject var manager: TimeTrackingManager
    let onNew: (StudyDraft) -> Void

    @Query(sort: \Study.createdAt) private var studies: [Study]
    @AppStorage(FullDayJournal.key) private var journalOn = true

    var body: some View {
        NavigationStack {
            let running = StudyStore.running(studies)
            let runningIDs = Set(running.map(\.id))
            let finished = studies.reversed().filter { !runningIDs.contains($0.id) }
            let isFull = running.count >= StudyStore.maximumRunning

            List {
                Section {
                    ForEach(running) { StudyRow(study: $0, earlier: nil) }
                    Button("New study", systemImage: "plus") { onNew(StudyDraft()) }
                        .foregroundStyle(isFull ? Color.inkFaint : .accent)
                        .disabled(isFull)
                } header: {
                    SectionTitle("Running")
                } footer: {
                    Text(isFull ? StudyText.allRunning
                                : "Up to three at once, so Today stays short.")
                        .foregroundStyle(.inkSoft)
                }

                Section {
                    ForEach(finished) { StudyRow(study: $0, earlier: StudyStore.earlier(than: $0, in: studies)) }
                    if finished.isEmpty {
                        NavigationLink("See an example result", value: ExampleRoute())
                    }
                } header: {
                    SectionTitle("Finished")
                }

                Section {
                    Toggle("Full-day journal", isOn: $journalOn)
                        .disabled(journalOn && manager.isTimerRunning)
                } header: {
                    SectionTitle("Always on")
                } footer: {
                    Text(journalOn && manager.isTimerRunning
                         ? "A journal timer is running. Stop it before switching the journal off."
                         : "Label your whole day as well. Adds a card to Today, and the Journal and Insights tabs. Switching it off hides them and stops the journal’s reminders. What you’ve logged is kept.")
                        .foregroundStyle(.inkSoft)
                }
            }
            .paper()
            .navigationTitle("Studies")
            .studyDestinations(onNew: onNew)
        }
    }
}

private struct StudyRow: View {
    let study: Study
    let earlier: Study?

    var body: some View {
        let progress = StudyProgress(study)
        NavigationLink(value: StudyRoute(studyID: study.id)) {
            HStack(spacing: 12) {
                StudyEmblem(symbol: study.symbol, colorIndex: study.colorIndex)
                VStack(alignment: .leading, spacing: 2) {
                    Text(study.name)
                        .foregroundStyle(Color.ink)
                    Text(progress.isFinished ? progress.finding(comparedWith: earlier.map { StudyProgress($0) }) : progress.placeText)
                        .font(.subheadline)
                        .foregroundStyle(.inkSoft)
                }
            }
        }
    }
}

extension View {
    /// Where a study's links lead, on any tab that shows studies.
    func studyDestinations(onNew: @escaping (StudyDraft) -> Void) -> some View {
        self
            .navigationDestination(for: StudyRoute.self) { StudyView(studyID: $0.studyID, onNew: onNew) }
            .navigationDestination(for: StudyEntriesRoute.self) { StudyEntriesView(studyID: $0.studyID) }
            .navigationDestination(for: ExampleRoute.self) { _ in ExampleResultView(onNew: onNew) }
    }
}
