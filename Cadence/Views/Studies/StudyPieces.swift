//
//  StudyPieces.swift
//  Cadence
//
//  The parts every study screen shares: the card shape, the filled button
//  and the strip of days.
//

import SwiftUI

struct StudyRoute: Hashable {
    let studyID: UUID
}

extension View {
    /// The white (or dark grey) panel everything on a study screen sits in.
    func studyPanel(padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 22, style: .continuous))
    }
}

struct StudyButtonStyle: ButtonStyle {
    var color: Color?
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .multilineTextAlignment(.center)
            .foregroundStyle(color == nil ? AnyShapeStyle(.primary) : AnyShapeStyle(.white))
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(color ?? Color(.tertiarySystemFill), in: .capsule)
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
            .contentShape(.capsule)
    }
}

/// One column per day of the study. A dot is one tap and a bar is one timed
/// entry; hollow ones were added at the check.
struct StudyStrip: View {
    let progress: StudyProgress
    let colorIndex: Int

    var body: some View {
        HStack(spacing: 0) {
            ForEach(progress.days) { day in
                StudyStripDay(day: day, kind: progress.kind, colorIndex: colorIndex,
                              isCurrent: !progress.isFinished && day.index == progress.place - 1)
            }
        }
        .frame(height: 42)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(StudyText.entries(progress.entryCount)) in \(StudyText.quantity(progress.place, progress.unit))")
    }
}

private struct StudyStripDay: View {
    let day: StudyProgress.Day
    let kind: StudyKind
    let colorIndex: Int
    let isCurrent: Bool
    @Environment(\.colorScheme) private var scheme

    private static let mostShown = 4

    var body: some View {
        VStack(spacing: 3) {
            Spacer(minLength: 0)
            switch day.state {
            case .logged:
                ForEach(day.entries.prefix(Self.mostShown)) { entry in
                    mark(for: entry)
                }
            case .none:      StudyStripMark(meaning: .quiet, colorIndex: colorIndex)
            case .unchecked: StudyStripMark(meaning: .unchecked, colorIndex: colorIndex)
            case .upcoming:  StudyStripMark(meaning: .upcoming, colorIndex: colorIndex)
            case .open:
                EmptyView()
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(isCurrent ? Color(.tertiarySystemFill) : .clear, in: .rect(cornerRadius: 7))
    }

    @ViewBuilder
    private func mark(for entry: StudyProgress.Entry) -> some View {
        if kind == .timer {
            let color = StudyPalette.mark(colorIndex, in: scheme)
            let height = min(34, max(5, (entry.duration ?? 0) / 60 * 0.6))
            RoundedRectangle(cornerRadius: 3)
                .fill(color.opacity(entry.addedLater ? 0.2 : 1))
                .strokeBorder(color, lineWidth: 1.5)
                .frame(width: 9, height: day.entries.count > 1 ? height / Double(min(day.entries.count, Self.mostShown)) : height)
        } else {
            StudyStripMark(meaning: entry.addedLater ? .addedLater : .logged, colorIndex: colorIndex)
        }
    }
}

/// One mark in the strip. The guide's key draws the same ones.
struct StudyStripMark: View {
    enum Meaning { case logged, addedLater, quiet, unchecked, upcoming }

    let meaning: Meaning
    let colorIndex: Int
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        switch meaning {
        case .logged, .addedLater:
            let color = StudyPalette.mark(colorIndex, in: scheme)
            Circle()
                .fill(meaning == .addedLater ? .clear : color)
                .strokeBorder(color, lineWidth: 1.8)
                .frame(width: 7, height: 7)
        case .quiet:
            Capsule().fill(.secondary).frame(width: 9, height: 2)
        case .unchecked:
            Capsule().strokeBorder(.tertiary, lineWidth: 1).frame(width: 9, height: 4)
        case .upcoming:
            Circle().fill(.quaternary).frame(width: 4, height: 4)
        }
    }
}
