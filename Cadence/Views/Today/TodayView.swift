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
            .navigationBarTitleDisplayMode(.inline)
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
        let isNew = running.isEmpty && unread.isEmpty

        // On two pages, the day and what needs an answer are on the first,
        // and the studies and their buttons are on the second.
        Spread(spacing: 12) { hasTwoPages in
            TodayHeader(now: now, marks: marks(from: running), isStudying: !running.isEmpty, hasOwnPage: hasTwoPages)

            if !due.isEmpty {
                TodayCheckCard(checks: due, now: now) { checking = StudyCheckGroup(checks: due) }
            }
            ForEach(unread) { FinishedStudyCard(study: $0) }
            if isNew { TodayWelcomeCard(onNew: onNew) }
            if journalOn && hasTwoPages { DayLogCard(manager: manager) }
        } second: { hasTwoPages in
            ForEach(running) { study in
                StudyCard(study: study, now: now,
                          hint: FirstStudyHint.current(for: study, among: studies, now: now), reply: $reply)
            }

            if isNew {
                TodayExamples(onNew: onNew)
            } else if running.count < StudyStore.maximumRunning {
                Button("New study", systemImage: "plus") { onNew(StudyDraft()) }
                    .buttonStyle(StudyButtonStyle())
            }

            if journalOn && !hasTwoPages { DayLogCard(manager: manager) }
        }
        .foregroundStyle(Color.ink)
        .background { TodayBackdrop(now: now) }
        .animation(.quick, value: due.map(\.id))
        .sheet(item: $checking) { StudyCheckView(checks: $0.checks) }
        .task(id: reply?.entryID) {
            guard reply != nil else { return }
            try? await Task.sleep(for: .seconds(60))
            if !Task.isCancelled { reply = nil }
        }
    }

    private func marks(from running: [Study]) -> [DayDial.Mark] {
        running.flatMap { study in
            study.entries
                .filter { Calendar.current.isDate($0.time, inSameDayAs: now) }
                .map { DayDial.Mark(id: $0.id, fraction: DayLight.fraction(of: $0.time), colorIndex: study.colorIndex) }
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
    @Environment(\.dynamicTypeSize) private var typeSize

    /// "Any you missed last night?", or no day when studies differ.
    private var title: String {
        let days = Set(checks.map { $0.when(now: now) })
        return days.count == 1 ? "Any you missed \(days.first!)?" : "Any you missed?"
    }

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(checks.map(\.study.name).formatted(.list(type: .and)))
                    .font(.subheadline)
                    .foregroundStyle(.inkSoft)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button("Check now", action: onCheck)
                .buttonStyle(StudyButtonStyle(color: .action, isCompact: true))
        }
        .card(fill: .glow)
    }
}

/// A study that has ended since you last looked. The whole card opens it.
private struct FinishedStudyCard: View {
    let study: Study

    var body: some View {
        NavigationLink(value: StudyRoute(studyID: study.id)) {
            HStack(spacing: 12) {
                StudyEmblem(symbol: "party.popper", colorIndex: study.colorIndex)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(study.name) has finished")
                        .font(.headline)
                    Text("See the result")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.accent)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                CardChevron()
            }
            .card()
        }
        .buttonStyle(.plain)
    }
}

/// Before the first study: what Cadence is for.
private struct TodayWelcomeCard: View {
    let onNew: (StudyDraft) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("What do you want to find out about your day?")
                .font(.title2.weight(.semibold))
            Text("Ask a question, log each time it happens, and see the pattern in a week or two.")
                .foregroundStyle(.inkSoft)
            Button("New study") { onNew(StudyDraft()) }
                .buttonStyle(StudyButtonStyle(color: .action))
                .padding(.top, 8)
            NavigationLink("See an example result", value: ExampleRoute())
                .buttonStyle(StudyButtonStyle())
        }
        .card()
    }
}

/// Three ways into a first study.
private struct TodayExamples: View {
    let onNew: (StudyDraft) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Or start from one of these")
                .font(.subheadline)
                .foregroundStyle(.inkSoft)
                .padding(.horizontal, 4)
                .padding(.top, 4)
            VStack(spacing: 0) {
                ForEach(StudyDraft.examples.indices, id: \.self) { index in
                    Button { onNew(StudyDraft.examples[index]) } label: {
                        HStack(spacing: 12) {
                            StudyExampleLabel(example: StudyDraft.examples[index], colorIndex: index)
                            Spacer(minLength: 0)
                            CardChevron()
                        }
                        .padding(.vertical, 12)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    if index < StudyDraft.examples.count - 1 { Divider() }
                }
            }
            .padding(.horizontal, 16)
            .card(padding: 0)
        }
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
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Full-day journal").font(.headline)
                Text(status)
                    .font(.subheadline)
                    .foregroundStyle(.inkSoft)
            }
            NavigationLink(manager.isTimerRunning ? "Open the journal" : "What were you doing?", value: DayLogRoute())
                .buttonStyle(StudyButtonStyle())
        }
        .card()
    }
}
