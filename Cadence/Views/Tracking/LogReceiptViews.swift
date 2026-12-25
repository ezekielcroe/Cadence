//
//  LogReceiptViews.swift
//  Cadence
//
//  What you see right after a tap:
//    • LogReceiptBanner: bottom card for 10s — Undo · Change · Add note
//    • LastLoggedRow:    afterwards, inside the unlabeled-time card —
//                        "Last: Meetings · 47m" with Add note / Change
//    • RelabelActivitySheet: "Change" — relabel without touching times
//    • TimerReceiptBanner: after starting/switching a live timer — Undo
//

import SwiftUI
import SwiftData

// MARK: - Shared label

/// "● Meetings  10:13–11:00 · 47m"
struct LoggedBlockLabel: View {
    let snapshot: LoggedBlockSnapshot
    var prominent = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private var timeRange: String {
        let f = Date.FormatStyle(date: .omitted, time: .shortened)
        return "\(snapshot.start.formatted(f))–\(snapshot.end.formatted(f))"
    }

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(Color(hex: snapshot.activityColor))
                .frame(width: prominent ? 12 : 9, height: prominent ? 12 : 9)
            VStack(alignment: .leading, spacing: 1) {
                Text(snapshot.activityName)
                    .font(prominent ? Font.subheadline.weight(.semibold) : Font.subheadline)
                    .foregroundStyle(Color.ink)
                    .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                // The duration comes last, so it's what would be cut off.
                ViewThatFits(in: .horizontal) {
                    Text("\(timeRange) · \(snapshot.duration.briefDuration)")
                        .lineLimit(1)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(timeRange)
                        Text(snapshot.duration.briefDuration)
                    }
                }
                .font(.caption)
                .foregroundStyle(.inkSoft)
                .monospacedDigit()
            }
        }
    }
}

// MARK: - Post-tap banner

struct LogReceiptBanner: View {
    let receipt: LogReceipt
    let onUndo: () -> Void
    let onChange: () -> Void
    let onAddNote: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                Label("Logged", systemImage: "checkmark.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.leaf)
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.inkSoft)
                        .padding(4)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss")
            }

            LoggedBlockLabel(snapshot: receipt.block, prominent: true)

            // Half a screen, or large text, has less room for the words.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { actions }.labelStyle(.titleAndIcon)
                HStack(spacing: 8) { actions }.labelStyle(.titleOnly)
                VStack(spacing: 8) { actions }.labelStyle(.titleAndIcon)
            }
            .font(.subheadline.weight(.medium))

            UndoCountdownBar(deadline: receipt.undoDeadline, window: LogReceipt.undoWindow)
        }
        .card()
    }

    @ViewBuilder
    private var actions: some View {
        Button(action: onUndo) { label("Undo", "arrow.uturn.backward") }
            .buttonStyle(.bordered)
        Button(action: onChange) { label("Change", "arrow.left.arrow.right") }
            .buttonStyle(.bordered)
        Button(action: onAddNote) { label("Note", "square.and.pencil") }
            .buttonStyle(.borderedProminent)
            .tint(.action)
    }

    /// As wide as its share of the row, and never on two lines.
    private func label(_ title: LocalizedStringKey, _ symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .fixedSize()
            .frame(maxWidth: .infinity)
    }
}

// MARK: - Post-start banner (live timer)

/// "▶ Timer started · ● Focused Work" or "⇄ Switched from Meetings" with Undo.
struct TimerReceiptBanner: View {
    let receipt: TimerReceipt
    let onUndo: () -> Void
    let onDismiss: () -> Void

    private var title: String {
        if let replaced = receipt.replaced { return "Switched from \(replaced.activityName)" }
        return "Timer started"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: receipt.replaced == nil ? "play.circle.fill" : "arrow.left.arrow.right.circle.fill")
                    .foregroundStyle(Color(hex: receipt.activityColor))
                    .font(.title3)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.caption)
                        .foregroundStyle(.inkSoft)
                    Text(receipt.activityName)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                }
                Spacer()
                Button(action: onUndo) {
                    Label("Undo", systemImage: "arrow.uturn.backward")
                        .font(.subheadline.weight(.medium))
                }
                .buttonStyle(.bordered)
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.inkSoft)
                        .padding(4)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss")
            }

            if receipt.unlabeledBefore >= 60 {
                Text("The \(receipt.unlabeledBefore.formattedDuration) before it stays blank")
                    .font(.caption)
                    .foregroundStyle(.inkSoft)
            }

            UndoCountdownBar(deadline: receipt.undoDeadline, window: LogReceipt.undoWindow)
        }
        .card()
    }
}

/// A thin bar that empties as the Undo window runs out.
private struct UndoCountdownBar: View {
    let deadline: Date
    let window: TimeInterval

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.1)) { context in
            let remaining = max(0, deadline.timeIntervalSince(context.date))
            GeometryReader { geo in
                Capsule()
                    .fill(Color.well)
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(Color.inkSoft.opacity(0.45))
                            .frame(width: geo.size.width * remaining / window)
                    }
            }
        }
        .frame(height: 3)
        .accessibilityHidden(true)
    }
}

// MARK: - "Last: …" row (after the banner is gone)

struct LastLoggedRow: View {
    let snapshot: LoggedBlockSnapshot
    let onAddNote: () -> Void
    let onChange: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At the largest text sizes the buttons go below, so the name fits.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
        layout {
            HStack(spacing: 8) {
                Text("Last")
                    .font(.caption)
                    .foregroundStyle(.inkSoft)
                LoggedBlockLabel(snapshot: snapshot)
                Spacer(minLength: 4)
            }
            HStack(spacing: 8) { buttons }
        }
        .padding(.leading, 12)
        .padding(.trailing, 4)
        .padding(.vertical, 8)
        .background(Color.well, in: .rect(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private var buttons: some View {
        Button(action: onChange) {
            Image(systemName: "arrow.left.arrow.right")
        }
        .buttonStyle(RoundIconButtonStyle())
        .accessibilityLabel("Change activity of \(snapshot.activityName)")

        Button(action: onAddNote) {
            Image(systemName: "square.and.pencil")
        }
        .buttonStyle(RoundIconButtonStyle())
        .accessibilityLabel("Add note to \(snapshot.activityName)")
    }
}

/// A small button on a tinted row, 44 points to touch.
private struct RoundIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .foregroundStyle(Color.accent)
            .frame(width: 36, height: 36)
            .background(Color.card, in: .circle)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .frame(width: 44, height: 44)
            .contentShape(.rect)
    }
}

// MARK: - Change activity

/// "Change": relabel an entry without touching its times. Uses the same
/// picker as Edit Block (grouped by set, searchable), without "None".
struct RelabelActivitySheet: View {
    @Query private var activities: [Activity]
    @Query private var activitySets: [ActivitySet]

    let currentActivityID: UUID?
    let onPick: (Activity) -> Void

    var body: some View {
        ActivityPickerSheet(
            activities: activities,
            activitySets: activitySets,
            selectedActivityID: Binding(
                get: { currentActivityID },
                set: { id in
                    if let id, id != currentActivityID,
                       let activity = activities.first(where: { $0.id == id }) {
                        onPick(activity)
                    }
                }
            )
        )
    }
}
