//
//  StudiesView.swift
//  Cadence
//
//  Every study, running and finished, and the switch for the full-day
//  journal. A study's page opens beside the list when there's room.
//

import SwiftUI
import SwiftData

struct StudiesView: View {
    @ObservedObject var manager: TimeTrackingManager
    let onNew: (StudyDraft) -> Void

    @Query(sort: \Study.createdAt) private var studies: [Study]
    @AppStorage(FullDayJournal.key) private var journalOn = true
    @State private var opened: StudiesPage?

    private enum StudiesPage: Hashable {
        case study(UUID), example
    }

    var body: some View {
        let running = StudyStore.running(studies)
        let runningIDs = Set(running.map(\.id))
        let finished = studies.reversed().filter { !runningIDs.contains($0.id) }
        let isFull = running.count >= StudyStore.maximumRunning
        let firstListed = running.first ?? finished.first

        ListAndPage(opened: $opened, standIn: firstListed.map { .study($0.id) } ?? .example) { highlighted in
            List(selection: $opened) {
                Section {
                    ForEach(running) { study in
                        NavigationLink(value: StudiesPage.study(study.id)) { StudyRow(study: study, earlier: nil) }
                            .cardRow(isHighlighted: highlighted == .study(study.id))
                    }
                    Button("New study", systemImage: "plus") { onNew(StudyDraft()) }
                        .foregroundStyle(isFull ? Color.inkFaint : .accent)
                        .disabled(isFull)
                        .cardRow()
                } header: {
                    SectionTitle("Running")
                } footer: {
                    Text(isFull ? StudyText.allRunning
                                : "Up to three at once, so Today stays short.")
                        .foregroundStyle(.inkSoft)
                }

                Section {
                    ForEach(finished) { study in
                        NavigationLink(value: StudiesPage.study(study.id)) {
                            StudyRow(study: study, earlier: StudyStore.earlier(than: study, in: studies))
                        }
                        .cardRow(isHighlighted: highlighted == .study(study.id))
                    }
                    if finished.isEmpty {
                        NavigationLink("See an example result", value: StudiesPage.example)
                            .foregroundStyle(Color.ink)
                            .cardRow(isHighlighted: highlighted == .example)
                    }
                } header: {
                    SectionTitle("Finished")
                }

                Section {
                    Toggle("Full-day journal", isOn: $journalOn)
                        .disabled(journalOn && manager.isTimerRunning)
                        .cardRow()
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
            .listStyle(.insetGrouped)
            .navigationTitle("Studies")
        } page: { page in
            Group {
                switch page {
                case .study(let id): StudyView(route: StudyRoute(studyID: id), onNew: onNew)
                case .example:       ExampleResultView(onNew: onNew)
                }
            }
            .studyDestinations(onNew: onNew)
        }
        .onChange(of: studies.map(\.id)) { _, ids in
            if case .study(let id) = opened, !ids.contains(id) { opened = nil }
        }
    }
}

private struct StudyRow: View {
    let study: Study
    let earlier: Study?

    var body: some View {
        let progress = StudyProgress(study)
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

extension View {
    /// Where a study's links lead, on any tab that shows studies.
    func studyDestinations(onNew: @escaping (StudyDraft) -> Void) -> some View {
        self
            .navigationDestination(for: StudyRoute.self) { StudyView(route: $0, onNew: onNew) }
            .navigationDestination(for: StudyEntriesRoute.self) { StudyEntriesView(studyID: $0.studyID) }
            .navigationDestination(for: ExampleRoute.self) { _ in ExampleResultView(onNew: onNew) }
    }
}
