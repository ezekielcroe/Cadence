//
//  StudyCard.swift
//  Cadence
//
//  A running study on Today: where it has got to, the button that logs,
//  and the reply that comes back.
//

import SwiftUI
import SwiftData

/// What you get back after logging, for as long as Undo is offered.
struct StudyReply: Equatable {
    let studyID: UUID
    let entryID: UUID
    let text: String
    let detail: String

    init(entry: StudyEntry, study: Study, now: Date = Date()) {
        let progress = StudyProgress(study, now: now)
        studyID = study.id
        entryID = entry.id
        text    = progress.reply(onDay: StudyCalendar(study).index(of: entry.time))
        detail  = entry.duration.map { "Logged \(StudyText.duration($0))" }
            ?? "Logged at \(entry.time.formatted(date: .omitted, time: .shortened))"
    }
}

struct StudyCard: View {
    let study: Study
    let now: Date
    let hint: FirstStudyHint?
    @Binding var reply: StudyReply?
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        let progress = StudyProgress(study, now: now)
        VStack(alignment: .leading, spacing: 12) {
            NavigationLink(value: StudyRoute(studyID: study.id)) {
                StudyCardHeader(name: study.name, place: progress.placeText,
                                symbol: study.symbol, colorIndex: study.colorIndex)
            }
            .buttonStyle(.plain)

            StudyStrip(progress: progress, colorIndex: study.colorIndex)

            Button(action: log) {
                StudyButtonLabel(text: study.buttonLabel, timerStartedAt: study.timerStartedAt)
            }
            .buttonStyle(StudyButtonStyle(color: StudyPalette.button(study.colorIndex)))

            if let reply, reply.studyID == study.id {
                StudyReplyRow(reply: reply, colorIndex: study.colorIndex, onUndo: undo)
            }
            if let start = study.timerStartedAt {
                quietLine("Started at \(start.formatted(date: .omitted, time: .shortened))")
            } else if hint == .prompts {
                StudyPromptsHint(studyID: study.id)
            } else if let hint {
                quietLine(hint.text)
            } else if reply?.studyID != study.id {
                quietLine(progress.statusLine)
            }
        }
        .card()
    }

    private func quietLine(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(.inkSoft)
    }

    private func log() {
        HapticManager.shared.impact(style: .medium)
        let entry: StudyEntry?
        if study.kind == .tap {
            entry = StudyStore.log(study, in: modelContext)
        } else if study.timerStartedAt != nil {
            entry = StudyStore.stopTimer(study, in: modelContext)
        } else {
            StudyStore.startTimer(study, in: modelContext)
            entry = nil
        }
        let new = entry.map { StudyReply(entry: $0, study: study) }
        withAnimation(.quick) { reply = new }
        if let new { AccessibilityNotification.Announcement("\(new.detail). \(new.text)").post() }
    }

    private func undo() {
        guard let entry = study.entries.first(where: { $0.id == reply?.entryID }) else { return }
        HapticManager.shared.notification(type: .warning)
        withAnimation(.quick) {
            StudyStore.remove(entry, in: modelContext)
            reply = nil
        }
    }
}

/// "Forgetting to log? Add a prompt." The whole line leads to the prompts.
private struct StudyPromptsHint: View {
    let studyID: UUID

    var body: some View {
        NavigationLink(value: StudyRoute(studyID: studyID, opensPrompts: true)) {
            Text("\(FirstStudyHint.prompts.text) \(Text("Add a prompt.").fontWeight(.semibold).foregroundStyle(Color.accent))")
                .font(.subheadline)
                .foregroundStyle(.inkSoft)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                // Easier to hit than one line of text, without moving it.
                .padding(.vertical, 12)
                .contentShape(.rect)
                .padding(.vertical, -12)
        }
        .buttonStyle(.plain)
    }
}

struct StudyCardHeader: View {
    let name: String
    let place: String
    let symbol: String
    let colorIndex: Int

    var body: some View {
        HStack(spacing: 12) {
            StudyEmblem(symbol: symbol, colorIndex: colorIndex)
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.headline)
                    .lineLimit(2)
                Text(place)
                    .font(.subheadline)
                    .foregroundStyle(.inkSoft)
            }
            Spacer(minLength: 0)
            CardChevron()
        }
        .contentShape(.rect)
    }
}

/// Says that a card opens something.
struct CardChevron: View {
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.inkFaint)
            .accessibilityHidden(true)
    }
}

struct StudyButtonLabel: View {
    let text: String
    let timerStartedAt: Date?

    /// "Start reading" stops with "Stop reading".
    private var stopText: String {
        text.hasPrefix("Start ") ? "Stop " + text.dropFirst(6) : "Stop"
    }

    var body: some View {
        if let start = timerStartedAt {
            HStack(spacing: 8) {
                Text(stopText)
                Text(start, style: .timer)
                    .monospacedDigit()
                    .fixedSize()
            }
        } else {
            Text(text)
        }
    }
}

private struct StudyReplyRow: View {
    let reply: StudyReply
    let colorIndex: Int
    let onUndo: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title2)
                .foregroundStyle(StudyPalette.mark(colorIndex, in: scheme))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(reply.text).fontWeight(.semibold)
                Text(reply.detail).foregroundStyle(.inkSoft)
            }
            .font(.subheadline)
            Spacer(minLength: 0)
            Button("Undo", action: onUndo)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.accent)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
        }
    }
}
