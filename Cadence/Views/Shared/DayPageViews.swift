//
//  DayPageViews.swift
//  Cadence
//
//  The pieces a day page is made of, shared by Today and the Journal:
//
//    DiaryEntryRow   an entry with its notes in full (Diary)
//    LedgerEntryRow  a compact entry row (Ledger), selectable
//    BlankTimeRow    the time between entries: quiet in Diary,
//                    "unlogged · Fill" with accountability or in Ledger
//    BookendRow      the day's intention / reflection
//    DayHeaderView   "Yesterday" + one-line summary
//    UndoToast       "Deleted Meetings · Undo"
//
//  Gestures are deliberately few: tap opens, swipe deletes (in lists),
//  and a long-press menu holds everything else.
//

import SwiftUI
import SwiftData

// MARK: - Navigation

/// Pushes an entry page: `.navigationDestination(for: EntryRoute.self)`.
struct EntryRoute: Hashable {
    let blockID: UUID
}

// MARK: - Actions

/// What a day page can ask its screen to do. Today and the Journal each
/// supply their own (e.g. Today also refreshes the timer's anchor).
struct DayPageActions {
    var open: (TimeBlock) -> Void
    var addNote: (TimeBlock) -> Void
    var editNote: (Remark) -> Void
    var editTimes: (TimeBlock) -> Void
    var delete: (TimeBlock) -> Void
    var fill: (ComputedGap) -> Void
    var editIntention: (Date) -> Void
    var editReflection: (Date) -> Void
}

// MARK: - Labels

enum DayLabel {
    static func text(for day: Date, calendar: Calendar = .current) -> String {
        if calendar.isDateInToday(day) { return "Today" }
        if calendar.isDateInYesterday(day) { return "Yesterday" }
        return day.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }

    static let time = Date.FormatStyle(date: .omitted, time: .shortened)
}

// MARK: - Shared bits

private struct TimeGutter: View {
    let date: Date
    var muted = false
    @ScaledMetric(relativeTo: .caption) private var width = 64.0

    var body: some View {
        Text(date.formatted(DayLabel.time))
            .font(.caption)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(muted ? Color.inkFaint : .inkSoft)
            .frame(width: width, alignment: .trailing)
            .padding(.top, 2)
    }
}

/// The time, the rail and the row's own content side by side. At the
/// largest text sizes the time goes above, so names keep their width.
private struct TimedRow<Rail: View, Content: View>: View {
    let time: Date
    var muted = false
    @ViewBuilder let rail: Rail
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            HStack(alignment: .top, spacing: 0) {
                rail
                VStack(alignment: .leading, spacing: 4) {
                    Text(time.formatted(DayLabel.time))
                        .font(.caption)
                        .foregroundStyle(muted ? Color.inkFaint : .inkSoft)
                    content
                }
            }
            .padding(.leading, 8)
        } else {
            HStack(alignment: .top, spacing: 0) {
                TimeGutter(date: time, muted: muted)
                rail
                content
            }
        }
    }
}

private struct ColorRail: View {
    let hex: String

    var body: some View {
        Capsule()
            .fill(Color(hex: hex))
            .frame(width: 4)
            .padding(.horizontal, 8)
    }
}

private struct DashedRail: View {
    var body: some View {
        Rectangle()
            .stroke(style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            .foregroundStyle(Color.inkSoft.opacity(0.35))
            .frame(width: 1)
            // As wide as ColorRail in all, so the text lines up.
            .padding(.horizontal, 9.5)
    }
}

// MARK: - Diary entry

struct DiaryEntryRow: View {
    let entry: DayPage.Entry
    let onOpen: () -> Void
    let onAddNote: () -> Void
    let onEditNote: (Remark) -> Void
    /// nil hides the action (e.g. for a running timer).
    var onEditTimes: (() -> Void)? = nil
    var onDelete: (() -> Void)? = nil

    var body: some View {
        TimedRow(time: entry.clip.start) {
            ColorRail(hex: entry.block.activityColor)
        } content: {
            VStack(alignment: .leading, spacing: 6) {
                Button(action: onOpen) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(entry.block.activityName)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Color.ink)
                        if entry.isRunning {
                            Text("running")
                                .font(.caption)
                                .foregroundStyle(Color.leaf)
                        }
                        Spacer(minLength: 8)
                        Text(entry.duration.briefDuration)
                            .font(.caption)
                            .foregroundStyle(.inkSoft)
                            .monospacedDigit()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(.inkFaint)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if entry.startsBeforeDay {
                    Text("Continues from the day before")
                        .font(.caption)
                        .foregroundStyle(.inkFaint)
                }

                ForEach(entry.notes) { note in
                    Button { onEditNote(note) } label: {
                        Text(note.text)
                            .font(.subheadline)
                            .foregroundStyle(Color.ink)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Edit note")
                }

                Button(action: onAddNote) {
                    // A Label would leave the wide gap that lists give icons.
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                        Text(entry.notes.isEmpty ? "Add a note" : "Add another")
                    }
                        .font(.caption)
                        .foregroundStyle(.inkSoft)
                }
                .buttonStyle(.plain)
            }
            .padding(.trailing, 4)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .contextMenu {
            Button(action: onOpen) { Label("Open Entry", systemImage: "doc.text") }
            Button(action: onAddNote) { Label("Add Note", systemImage: "square.and.pencil") }
            if let onEditTimes {
                Button(action: onEditTimes) { Label("Edit Times & Activity", systemImage: "slider.horizontal.3") }
            }
            if let onDelete {
                Button(role: .destructive, action: onDelete) { Label("Delete Entry", systemImage: "trash") }
            }
        }
    }
}

// MARK: - Ledger entry

struct LedgerEntryRow: View {
    let entry: DayPage.Entry
    var isSelecting = false
    var isSelected = false

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            if isSelecting {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? Color.accent : Color.inkSoft)
                    .opacity(entry.isRunning ? 0.3 : 1)
                    .padding(.leading, 8)
                    .padding(.top, 1)
            }
            TimedRow(time: entry.clip.start) {
                ColorRail(hex: entry.block.activityColor)
            } content: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(entry.block.activityName)
                            .font(.subheadline.weight(.medium))
                        if !entry.notes.isEmpty {
                            Label("\(entry.notes.count)", systemImage: "text.bubble")
                                .font(.caption)
                                .foregroundStyle(.inkSoft)
                                .labelStyle(.titleAndIcon)
                        }
                        if entry.isRunning {
                            Text("running").font(.caption).foregroundStyle(Color.leaf)
                        }
                        Spacer()
                        Text(entry.duration.briefDuration)
                            .font(.caption)
                            .foregroundStyle(.inkSoft)
                            .monospacedDigit()
                    }
                    let tags = entry.tags
                    if !tags.isEmpty {
                        HStack(spacing: 4) {
                            ForEach(tags.prefix(4), id: \.self) { tag in
                                Text("#\(tag)").font(.caption).foregroundStyle(.inkSoft)
                            }
                            if tags.count > 4 {
                                Text("+\(tags.count - 4)").font(.caption).foregroundStyle(.inkFaint)
                            }
                        }
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

// MARK: - Blank time

struct BlankTimeRow: View {
    let gap: ComputedGap
    /// true: "47m unlogged · Fill" (accountability on, or the Ledger).
    /// false: just a quiet "47m".
    let emphasised: Bool
    let onFill: () -> Void

    var body: some View {
        TimedRow(time: gap.start, muted: true) {
            DashedRail()
        } content: {
            HStack(spacing: 6) {
                if emphasised {
                    Text("\(gap.duration.briefDuration) unlogged")
                        .font(.caption)
                        .foregroundStyle(Color.amber)
                    Spacer()
                    Text("Fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.amber)
                } else {
                    Text(gap.duration.briefDuration)
                        .font(.caption)
                        .foregroundStyle(.inkFaint)
                    Spacer()
                }
            }
            .monospacedDigit()
        }
        .padding(.vertical, emphasised ? 6 : 3)
        .contentShape(Rectangle())
        .onTapGesture(perform: onFill)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Log what you did in this time")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Intention / reflection

enum BookendKind {
    case intention, reflection

    var icon: String { self == .intention ? "sun.horizon.fill" : "moon.stars.fill" }
    var emptyIcon: String { self == .intention ? "sun.horizon" : "moon.stars" }
    var tint: Color { self == .intention ? .amber : .dusk }
    var label: String { self == .intention ? "Intention" : "Reflection" }
}

struct BookendRow: View {
    let kind: BookendKind
    /// nil or empty shows the placeholder.
    let text: String?
    var placeholder: String? = nil
    var compact = false
    let onTap: () -> Void
    /// As wide as the times on the rows it sits among.
    @ScaledMetric(relativeTo: .caption) private var gutter = 64.0
    @Environment(\.dynamicTypeSize) private var typeSize

    private var hasText: Bool { !(text ?? "").isEmpty }

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .top, spacing: 20) {
                Image(systemName: hasText ? kind.icon : kind.emptyIcon)
                    .foregroundStyle(kind.tint.opacity(hasText ? 1 : 0.6))
                    .font(.subheadline)
                    .frame(width: typeSize.isAccessibilitySize ? nil : gutter, alignment: .trailing)
                    .padding(.leading, typeSize.isAccessibilitySize ? 12 : 0)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 2) {
                    if hasText {
                        Text(kind.label)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(kind.tint)
                        Text(text ?? "")
                            .font(.subheadline)
                            .foregroundStyle(Color.ink)
                            .lineLimit(compact ? 2 : nil)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: !compact)
                    } else if let placeholder {
                        Text(placeholder)
                            .font(.subheadline)
                            .foregroundStyle(.inkFaint)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Day header

struct DayHeaderView: View {
    let day: Date
    let summary: String?
    /// Shown only when accountability is on.
    var gapCount: Int? = nil
    /// Overrides "Today" / "Yesterday" / the date.
    var title: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title ?? DayLabel.text(for: day))
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.ink)
            HStack(spacing: 6) {
                if let summary {
                    Text(summary)
                }
                if let gapCount, gapCount > 0 {
                    Text("· \(gapCount) unlogged")
                        .foregroundStyle(Color.amber)
                }
            }
            .font(.subheadline)
            .foregroundStyle(.inkSoft)
        }
        .textCase(nil)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Undo toast

struct UndoToast: View {
    let label: String
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "trash")
                .foregroundStyle(.inkSoft)
            Text(label)
                .font(.subheadline)
                .lineLimit(1)
            Spacer()
            Button("Undo", action: onUndo)
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.bordered)
        }
        .card(padding: 12)
        .padding(.horizontal)
        .padding(.bottom, 8)
    }
}
