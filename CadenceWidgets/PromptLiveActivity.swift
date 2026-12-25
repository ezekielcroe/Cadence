//
//  PromptLiveActivity.swift
//  CadenceWidgets
//
//  A study's prompt while its hours last: on the Lock Screen, and in the
//  Dynamic Island small, tiny and opened up.
//

import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct PromptLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PromptAttributes.self) { context in
            PromptLockScreenView(attributes: context.attributes, state: context.state, isOver: context.isStale)
                .fontDesign(.rounded)
        } dynamicIsland: { context in
            let attributes = context.attributes, state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading, priority: 1) {
                    PromptTitle(attributes: attributes, state: state, isOver: context.isStale)
                        .padding(.leading, 6)
                        // Beside the camera there's room for a short name only.
                        .dynamicIsland(verticalPlacement: .belowIfTooWide)
                        .fontDesign(.rounded)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    ClosePromptButton(promptID: attributes.promptID)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    PromptButtons(attributes: attributes, state: state, isOver: context.isStale)
                        .padding(.top, 4)
                        .fontDesign(.rounded)
                }
            } compactLeading: {
                PromptMark(colorIndex: attributes.colorIndex)
            } compactTrailing: {
                PromptTally(state: state)
                    .fontDesign(.rounded)
            } minimal: {
                PromptMark(colorIndex: attributes.colorIndex)
            }
            .keylineTint(StudyPalette.mark(attributes.colorIndex, in: .dark))
        }
    }
}

private struct PromptLockScreenView: View {
    let attributes: PromptAttributes
    let state: PromptAttributes.ContentState
    let isOver: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                PromptTitle(attributes: attributes, state: state, isOver: isOver)
                Spacer(minLength: 8)
                ClosePromptButton(promptID: attributes.promptID)
            }
            PromptButtons(attributes: attributes, state: state, isOver: isOver)
        }
        .padding(16)
    }
}

private struct PromptTitle: View {
    let attributes: PromptAttributes
    let state: PromptAttributes.ContentState
    let isOver: Bool

    private var status: Text {
        if isOver { return Text("Finished for \(attributes.dayWord)") }
        if let last = state.lastEntryAt {
            return Text("Logged at \(last, style: .time), \(state.entryCount) \(attributes.dayWord)")
        }
        return Text("Until \(attributes.closes, style: .time)")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(attributes.studyName)
                .font(.headline)
                .lineLimit(1)
            status
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

private struct PromptButtons: View {
    let attributes: PromptAttributes
    let state: PromptAttributes.ContentState
    let isOver: Bool

    var body: some View {
        // Once its hours are over it has nothing left to ask, unless a
        // timer still needs stopping.
        if !isOver || state.timerStartedAt != nil {
            HStack(spacing: 10) {
                Button(intent: LogFromPromptIntent(studyID: attributes.studyID)) {
                    label
                        .font(.body.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(StudyPalette.button(attributes.colorIndex), in: .capsule)
                }
                if state.lastEntryAt != nil && state.timerStartedAt == nil {
                    Button(intent: UndoFromPromptIntent(promptID: attributes.promptID)) {
                        Text("Undo")
                            .font(.body.weight(.semibold))
                            .frame(minWidth: 72, minHeight: 44)
                            .background(.fill.tertiary, in: .capsule)
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var label: some View {
        if let start = state.timerStartedAt {
            HStack(spacing: 8) {
                Text("Stop")
                Text(start, style: .timer)
                    .monospacedDigit()
                    .frame(maxWidth: 64)
            }
        } else {
            Text(attributes.buttonLabel)
        }
    }
}

private struct ClosePromptButton: View {
    let promptID: UUID

    var body: some View {
        Button(intent: ClosePromptIntent(promptID: promptID)) {
            Image(systemName: "xmark")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 32, height: 32)
                .background(.fill.tertiary, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close until next time")
    }
}

/// The study's colour, as the dot it's shown with everywhere else.
private struct PromptMark: View {
    let colorIndex: Int

    var body: some View {
        Circle()
            .fill(StudyPalette.mark(colorIndex, in: .dark))
            .frame(width: 14, height: 14)
            .padding(.horizontal, 4)
            .accessibilityLabel("Study prompt")
    }
}

private struct PromptTally: View {
    let state: PromptAttributes.ContentState

    var body: some View {
        if let start = state.timerStartedAt {
            Text(start, style: .timer)
                .monospacedDigit()
                .frame(maxWidth: 52)
        } else if state.entryCount > 0 {
            Text("\(state.entryCount)")
                .fontWeight(.semibold)
                .padding(.horizontal, 4)
        } else {
            Text("Log")
                .padding(.trailing, 2)
        }
    }
}
