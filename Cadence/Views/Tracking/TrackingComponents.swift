//
//  TrackingComponents.swift
//  Cadence
//
//  The components Today is built from:
//  the "since…" counter card, the live timer card, the long-span confirm
//  sheet, intention banner, activity buttons and the set picker.
//

import SwiftUI
import SwiftData
import Combine

// MARK: - Retrospective Card

/// "23m since Meetings": the time you haven't logged yet, counting from
/// the end of your last entry (or from a Leave blank).
struct RetrospectiveCard: View {
    let anchor: Date
    let unlabeledDuration: TimeInterval
    /// The activity the counter runs from, when it runs from an entry.
    let sinceActivityName: String?
    /// Shown as "Last: …" when the post-tap banner isn't on screen.
    let lastLogged: LoggedBlockSnapshot?
    let onLeaveBlank: () -> Void
    let onAddNote: (LoggedBlockSnapshot) -> Void
    let onChange: (LoggedBlockSnapshot) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var isConfirmingBlank = false

    private var anchorLabel: String {
        let cal = Calendar.current
        let time = anchor.formatted(date: .omitted, time: .shortened)
        if cal.isDateInToday(anchor)     { return "since \(time)" }
        if cal.isDateInYesterday(anchor) { return "since yesterday \(time)" }
        return "since \(anchor.formatted(date: .abbreviated, time: .shortened))"
    }

    private var anchorText: some View {
        Text(anchorLabel)
            .font(.caption)
            .foregroundStyle(.inkSoft)
            .monospacedDigit()
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "clock")
                    .foregroundStyle(.inkSoft)
                Text(sinceActivityName.map { "Since \($0)" } ?? "Not logged yet")
                    .font(.subheadline)
                    .foregroundStyle(.inkSoft)
                    .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                Spacer()
                if !typeSize.isAccessibilitySize { anchorText }
            }
            if typeSize.isAccessibilitySize {
                anchorText.frame(maxWidth: .infinity, alignment: .leading)
            }

            Text(unlabeledDuration.formattedDuration)
                .font(.system(size: 48, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(Color.ink)
                .contentTransition(.numericText())

            Text("Tap an activity to log this time · hold one to start a timer")
                .font(.caption)
                .foregroundStyle(.inkSoft)
                .multilineTextAlignment(.center)

            if let last = lastLogged {
                LastLoggedRow(
                    snapshot: last,
                    onAddNote: { onAddNote(last) },
                    onChange:  { onChange(last) }
                )
                .padding(.top, 4)
            }

            Button { isConfirmingBlank = true } label: {
                Label("Leave Blank", systemImage: "circle.dashed")
            }
            .buttonStyle(StudyButtonStyle())
            .confirmationDialog(
                "Leave \(unlabeledDuration.formattedDuration) blank?",
                isPresented: $isConfirmingBlank,
                titleVisibility: .visible
            ) {
                Button("Leave Blank", action: onLeaveBlank)
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("It stays in your journal as blank time, and you can fill it in later. The counter starts again from now.")
            }
            .padding(.top, 4)
        }
        .card()
        .padding(.horizontal)
    }
}

// MARK: - Label Confirm Sheet (long spans)

struct LabelConfirmSheet: View {
    let pending: PendingLabel
    @ObservedObject var manager: TimeTrackingManager

    @State private var start: Date

    init(pending: PendingLabel, manager: TimeTrackingManager) {
        self.pending = pending
        self.manager = manager
        _start = State(initialValue: pending.suggestedStart)
    }

    private var duration: TimeInterval { pending.end.timeIntervalSince(start) }
    private var skipped: TimeInterval { start.timeIntervalSince(pending.suggestedStart) }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 10) {
                    Circle()
                        .fill(Color(hex: pending.activity.color))
                        .frame(width: 14, height: 14)
                    Text(pending.activity.name)
                        .font(.title3).fontWeight(.semibold)
                    Spacer()
                    Text(duration.formattedDuration)
                        .font(.title3).fontWeight(.medium)
                        .monospacedDigit()
                }

                Text("This is over \(manager.confirmThreshold.formattedDuration) long. Check where it starts. Anything before the start stays blank in your journal.")
                    .font(.subheadline)
                    .foregroundStyle(.inkSoft)

                DatePicker(
                    "Starts",
                    selection: $start,
                    in: pending.suggestedStart...pending.end,
                    displayedComponents: [.date, .hourAndMinute]
                )

                LabeledContent("Ends") {
                    Text(pending.end.formatted(date: .abbreviated, time: .shortened))
                        .foregroundStyle(.inkSoft)
                }
                .font(.subheadline)

                if skipped >= 60 {
                    Label("\(skipped.formattedDuration) before this start will stay blank",
                          systemImage: "circle.dashed")
                        .font(.caption)
                        .foregroundStyle(.inkSoft)
                }

                Spacer()
            }
            .foregroundStyle(Color.ink)
            .padding()
            .paper()
            .navigationTitle("Confirm Label")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { manager.cancelPendingLabel() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { manager.commitPendingLabel(start: start) }
                        .fontWeight(.semibold)
                        .disabled(duration < 60)
                }
            }
        }
    }
}

// MARK: - Intention Banner

struct IntentionBanner: View {
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Image(systemName: "sun.horizon")
                    .foregroundStyle(Color.amber)
                    .font(.title3)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Set today's intention")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundStyle(Color.ink)
                    Text("What do you want to accomplish today?")
                        .font(.caption)
                        .foregroundStyle(.inkSoft)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.inkSoft)
            }
            .card(fill: .glow)
        }
        .buttonStyle(.plain)
    }
}

// Intention, reflection and note writing: Views/Journal/JournalEditor.swift

// MARK: - Current Activity Card

struct CurrentActivityCard: View {
    let block: TimeBlock?
    let isPaused: Bool
    let onPause: () -> Void
    let onStop: () -> Void
    let onResume: () -> Void
    let onQuickRemark: () -> Void
    let onSetTarget: (TimeInterval?) -> Void

    @State private var showingTimerInput = false
    @State private var targetMinutes: Double = 25

    var body: some View {
        VStack(spacing: 16) {
            if let block = block {
                activeBlockContent(block)
            } else {
                idleContent
            }
        }
        .frame(maxWidth: .infinity)
        .card()
        .padding(.horizontal)
    }

    @ViewBuilder
    private func activeBlockContent(_ block: TimeBlock) -> some View {
        VStack(spacing: 12) {
            HStack {
                Circle().fill(Color(hex: block.activityColor)).frame(width: 16, height: 16)
                Text(block.activityName).font(.title2).fontWeight(.semibold)

                Spacer()

                Button {
                    withAnimation(.quick) { showingTimerInput.toggle() }
                } label: {
                    Image(systemName: block.targetDuration != nil ? "bell.badge.fill" : "bell")
                        .foregroundStyle(block.targetDuration != nil ? Color.amber : .inkSoft)
                }
            }

            if let target = block.targetDuration {
                let remaining = max(0, target - block.duration)
                VStack(spacing: 4) {
                    Text(remaining.detailedFormattedDuration)
                        .font(.system(size: 48, weight: .semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(remaining == 0 ? .red : .primary)

                    Text("remaining of \(target.formattedDuration)")
                        .font(.caption)
                        .foregroundStyle(.inkSoft)
                }
            } else {
                Text(block.duration.detailedFormattedDuration)
                    .font(.system(size: 48, weight: .semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }

            if showingTimerInput {
                VStack(spacing: 12) {
                    Divider()
                    HStack {
                        Stepper("\(Int(targetMinutes)) min", value: $targetMinutes, in: 1...120, step: 5)
                            .labelsHidden()

                        Text("\(Int(targetMinutes)) min")
                            .font(.headline)
                            .monospacedDigit()

                        Spacer()

                        if block.targetDuration != nil {
                            Button("Clear") {
                                onSetTarget(nil)
                                withAnimation(.quick) { showingTimerInput = false }
                            }
                            .buttonStyle(.bordered)
                            .tint(.red)
                        }

                        Button("Set Goal") {
                            onSetTarget(targetMinutes * 60)
                            withAnimation(.quick) { showingTimerInput = false }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.action)
                    }
                    Divider()
                }
            }

            if isPaused {
                HStack(spacing: 6) {
                    Image(systemName: "pause.circle.fill").foregroundStyle(Color.amber)
                    Text("Paused").font(.subheadline).foregroundStyle(.inkSoft)
                    if let pauseStart = block.pauseStartTime {
                        Text("· \(Date().timeIntervalSince(pauseStart).formattedDuration)")
                            .font(.subheadline).foregroundStyle(.inkSoft).monospacedDigit()
                    }
                }
                .padding(.horizontal).padding(.vertical, 8)
                .background(Color.amber.opacity(0.1)).cornerRadius(8)
            }

            if !isPaused && block.pauseCount > 0 {
                Text("\(block.pauseCount) pause\(block.pauseCount == 1 ? "" : "s") this session · \(block.pauseDuration.formattedDuration) total")
                    .font(.caption).foregroundStyle(.inkSoft)
            }

            Text("Since \(block.startTime, style: .time)").font(.caption).foregroundStyle(.inkSoft)
            Text("Tap another activity to switch · Stop to go back to logging")
                .font(.caption)
                .foregroundStyle(.inkFaint)
                .multilineTextAlignment(.center)
        }

        VStack(spacing: 12) {
            HStack(spacing: 20) {
                if isPaused {
                    Button(action: onResume) {
                        Label("Resume", systemImage: "play.fill").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(.action)
                } else {
                    Button(action: onPause) {
                        Label("Pause", systemImage: "pause.fill").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    Button(action: onStop) {
                        Label("Stop", systemImage: "stop.fill").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered).tint(.red)
                }
            }

            if !isPaused {
                Button(action: onQuickRemark) {
                    Label("Quick Remark", systemImage: "note.text.badge.plus").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private var idleContent: some View {
        VStack(spacing: 12) {
            Image(systemName: "timer").font(.system(size: 48)).foregroundStyle(.inkSoft)
            Text("No Active Activity").font(.title3).fontWeight(.medium)
            Text("Hold an activity below to start a timer")
                .font(.subheadline).foregroundStyle(.inkSoft)
        }
        .padding(.vertical, 20)
    }
}

// MARK: - Activity Button

struct ActivityButton: View {
    let activity: Activity
    let isActive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: {
            let intensity = UserDefaults.standard.double(forKey: "hapticIntensity")
            HapticManager.shared.impact(style: .medium, intensity: intensity > 0 ? intensity : 1.0)
            action()
        }) {
            // Every tile is as tall as one with a two-line name, so rows
            // line up, and shorter names sit in the middle.
            content(name: Text(verbatim: activity.name).lineLimit(2, reservesSpace: true))
                .hidden()
                .overlay { content(name: Text(verbatim: activity.name).lineLimit(2)) }
            .frame(maxWidth: .infinity)
            .card(padding: 12)
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(isActive ? Color(hex: activity.color) : .clear, lineWidth: 2)
            }
        }
        .buttonStyle(.plain)
    }

    private func content(name: some View) -> some View {
        VStack(spacing: 8) {
            // Softer behind an emoji, which has colours of its own.
            Circle()
                .fill(Color(hex: activity.color).opacity(activity.emoji == nil ? 1 : 0.22))
                .frame(width: 44, height: 44)
                .overlay {
                    if let emoji = activity.emoji {
                        Text(emoji).font(.system(size: 22))
                    }
                }
            name
                .font(.subheadline)
                .fontWeight(isActive ? .semibold : .regular)
                .multilineTextAlignment(.center)
                .foregroundStyle(isActive ? Color.ink : .inkSoft)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Activity Set Picker

struct ActivitySetPicker: View {
    let sets: [ActivitySet]
    let manager: TimeTrackingManager

    var activeSet: ActivitySet? { sets.first(where: { $0.isActive }) }

    var body: some View {
        Menu {
            ForEach(sets) { set in
                Button { manager.manualSwitchToSet(set) } label: {
                    HStack {
                        Text(set.name)
                        if set.isActive { Image(systemName: "checkmark") }
                    }
                }
            }
        } label: {
            HStack {
                Text(activeSet?.name ?? "Select Set")
                    .font(.subheadline).foregroundStyle(Color.ink)
                Image(systemName: "chevron.down")
                    .font(.caption).foregroundStyle(.inkSoft)
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(Color.well, in: .capsule)
        }
    }
}
