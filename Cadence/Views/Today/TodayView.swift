//
//  TodayView.swift
//  Cadence
//
//  The home tab: anything that needs an answer, then a card for each
//  running study, then the full-day journal if it's switched on.
//

import SwiftUI
import SwiftData

struct DayLogRoute: Hashable {}

struct TodayView: View {
    let manager: TimeTrackingManager
    @Binding var path: NavigationPath
    let onNew: (StudyDraft) -> Void

    var body: some View {
        NavigationStack(path: $path) {
            // Once a minute is enough to move on to a new day or a due check.
            TimelineView(.everyMinute) { timeline in
                TodayContent(manager: manager, now: timeline.date, onNew: onNew)
            }
            .navigationTitle("Today")
            .studyDestinations(onNew: onNew)
            .navigationDestination(for: DayLogRoute.self) { _ in
                DayLogView(manager: manager, path: $path)
            }
            .navigationDestination(for: EntryRoute.self) { route in
                EntryDetailView(blockID: route.blockID)
            }
        }
    }
}

private struct TodayContent: View {
    let manager: TimeTrackingManager
    let now: Date
    let onNew: (StudyDraft) -> Void

    @Query(sort: \Study.createdAt) private var studies: [Study]
    @AppStorage(FullDayJournal.key) private var journalOn = true
    @State private var reply: StudyReply?
    @State private var checking: StudyCheckGroup?

    var body: some View {
        let running = StudyStore.running(studies, now: now)
        let runningIDs = Set(running.map(\.id))
        let unread = studies.filter { !runningIDs.contains($0.id) && $0.resultSeenAt == nil }
        let due = StudyStore.due(studies, now: now)

        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(now, format: .dateTime.weekday(.wide).day().month(.wide))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)

                if !due.isEmpty {
                    TodayCheckCard(checks: due, now: now) { checking = StudyCheckGroup(checks: due) }
                }
                ForEach(unread) { FinishedStudyCard(name: $0.name, studyID: $0.id) }
                ForEach(running) { StudyCard(study: $0, now: now, reply: $reply) }

                if running.isEmpty && unread.isEmpty {
                    TodayEmptyCard { onNew(StudyDraft()) }
                } else if running.count < StudyStore.maximumRunning {
                    Button("New study", systemImage: "plus") { onNew(StudyDraft()) }
                        .buttonStyle(StudyButtonStyle())
                }

                if journalOn { DayLogCard(manager: manager) }
            }
            .frame(maxWidth: 640)
            .padding()
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .animation(.snappy, value: due.map(\.id))
        .sheet(item: $checking) { StudyCheckView(checks: $0.checks) }
        .task(id: reply?.entryID) {
            guard reply != nil else { return }
            try? await Task.sleep(for: .seconds(60))
            if !Task.isCancelled { reply = nil }
        }
    }
}

private struct StudyCheckGroup: Identifiable {
    let id = UUID()
    let checks: [StudyCheck]
}

private struct TodayCheckCard: View {
    let checks: [StudyCheck]
    let now: Date
    let onCheck: () -> Void

    /// "Any you missed last night?", or no day when studies differ.
    private var title: String {
        let days = Set(checks.map { $0.when(now: now) })
        return days.count == 1 ? "Any you missed \(days.first!)?" : "Any you missed?"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            Text(checks.map(\.study.name).formatted(.list(type: .and)))
                .foregroundStyle(.secondary)
            Button("Check now", action: onCheck)
                .buttonStyle(StudyButtonStyle(color: .blue))
        }
        .studyPanel()
    }
}

private struct FinishedStudyCard: View {
    let name: String
    let studyID: UUID

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(name) has finished").font(.headline)
            NavigationLink("See the result", value: StudyRoute(studyID: studyID))
                .buttonStyle(StudyButtonStyle(color: .blue))
        }
        .studyPanel()
    }
}

private struct TodayEmptyCard: View {
    let onNew: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("What do you want to find out about your day?")
                .font(.title3.bold())
            Text("Ask a question, log each time it happens, and see the pattern in a week or two.")
                .foregroundStyle(.secondary)
            Button("New study", action: onNew)
                .buttonStyle(StudyButtonStyle(color: .blue))
                .padding(.top, 4)
            NavigationLink("See an example result", value: ExampleRoute())
                .buttonStyle(StudyButtonStyle())
        }
        .studyPanel()
    }
}

/// The way into the full-day page. It watches the manager itself, so the
/// page's per-second tick doesn't redraw the studies.
private struct DayLogCard: View {
    @ObservedObject var manager: TimeTrackingManager

    private var status: String {
        if manager.isTimerRunning, let block = manager.currentTimeBlock {
            return "\(block.activityName), started at \(block.startTime.formatted(date: .omitted, time: .shortened))"
        }
        let anchor = manager.retrospectiveAnchor
        let time = Calendar.current.isDateInToday(anchor)
            ? anchor.formatted(date: .omitted, time: .shortened)
            : anchor.formatted(date: .abbreviated, time: .shortened)
        return "\(StudyText.duration(manager.unlabeledDuration)) since \(time)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Full-day journal").font(.headline)
            Text(status).foregroundStyle(.secondary)
            NavigationLink(manager.isTimerRunning ? "Open the journal" : "What were you doing?", value: DayLogRoute())
                .buttonStyle(StudyButtonStyle())
        }
        .studyPanel()
    }
}
