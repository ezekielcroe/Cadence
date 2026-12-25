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
    /// Opens the page at its prompts.
    var opensPrompts = false
}

/// A study's picture on a tile of its colour.
struct StudyEmblem: View {
    let symbol: String
    let colorIndex: Int
    @ScaledMetric(relativeTo: .headline) private var scaled = 40.0
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let color = StudyPalette.mark(colorIndex, in: scheme)
        // Grows with the text, but leaves the words most of the row.
        let size = min(scaled, 52)
        Image(systemName: symbol)
            .font(.system(size: size * 0.45, weight: .medium))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.14), in: .rect(cornerRadius: size * 0.3, style: .continuous))
            .accessibilityHidden(true)
    }
}

struct StudyButtonStyle: ButtonStyle {
    /// Leave it out for a quieter button.
    var color: Color?
    /// As wide as its words, for the end of a row.
    var isCompact = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(isCompact ? .subheadline.weight(.semibold) : .body.weight(.semibold))
            .multilineTextAlignment(.center)
            .foregroundStyle(color == nil ? Color.ink : .white)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: isCompact ? nil : .infinity, minHeight: isCompact ? 44 : 50)
            .background(color ?? .well, in: .capsule)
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
        .frame(height: 50)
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
        .background {
            Capsule()
                .fill(fill)
                .strokeBorder(isCurrent ? StudyPalette.mark(colorIndex, in: scheme) : .clear, lineWidth: 1.5)
                .padding(.horizontal, 2)
                .frame(maxWidth: 30)
        }
    }

    /// Days that have been are filled in; a day with entries takes the
    /// study's colour.
    private var fill: Color {
        switch day.state {
        case .logged:           StudyPalette.mark(colorIndex, in: scheme).opacity(0.12)
        case .none, .unchecked: .well
        case .open, .upcoming:  .clear
        }
    }

    @ViewBuilder
    private func mark(for entry: StudyProgress.Entry) -> some View {
        if kind == .timer {
            let color = StudyPalette.mark(colorIndex, in: scheme)
            let height = min(38, max(5, (entry.duration ?? 0) / 60 * 0.6))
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
                .frame(width: 8, height: 8)
        case .quiet:
            Capsule().fill(.inkSoft).frame(width: 8, height: 2)
        case .unchecked:
            Capsule().strokeBorder(.inkSoft, lineWidth: 1).frame(width: 8, height: 5)
        case .upcoming:
            Circle().fill(Color.inkFaint.opacity(0.45)).frame(width: 4, height: 4)
        }
    }
}
