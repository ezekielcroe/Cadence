//
//  PromptIslandManager.swift
//  Cadence
//
//  Puts prompts with set hours, and ones from Shortcuts, in the Dynamic
//  Island and on the Lock Screen. iOS starts the first kind on time by
//  itself, but only takes each one from the app while it's open, so the
//  next one is handed over whenever Cadence runs.
//

import ActivityKit
import Foundation
import OSLog

@MainActor
struct PromptIslandManager {

    let memory: PromptMemory

    /// Spelled out, because Cadence has its own `Activity`.
    private typealias Prompt = ActivityKit.Activity<PromptAttributes>

    /// Brings what's shown in line with the studies. Returns the openings
    /// iOS will show by itself, so they aren't sent as notifications too.
    func update(plan: PromptPlan, openings: [PromptOpening], studies: [Study], now: Date = Date()) async -> Set<String> {
        guard #available(iOS 26.0, *) else { return [] }
        let isAllowed = ActivityAuthorizationInfo().areActivitiesEnabled

        var wanted: [PromptAttributes] = []
        if isAllowed {
            for planned in plan.prompts where planned.prompt.isTimeOnly && !planned.prompt.isSilent {
                guard let study = studies.first(where: { $0.id == planned.studyID }) else { continue }
                if let current = planned.prompt.period(at: now) {
                    wanted.append(Self.attributes(for: planned, study: study, window: current))
                }
                if let next = openings.first(where: { $0.planned.id == planned.id }) {
                    wanted.append(Self.attributes(for: planned, study: study, window: next.window))
                }
            }
            for study in StudyStore.running(studies, now: now) {
                guard let ask = memory.asks[study.id.uuidString], ask.end > now else { continue }
                wanted.append(Self.attributes(forShortcut: study, window: ask))
            }
        }

        var kept: Set<PromptAttributes> = []
        var replaced: Set<Date> = []
        for activity in Prompt.activities where [.pending, .active, .stale].contains(activity.activityState) {
            let attributes = activity.attributes
            guard wanted.contains(attributes), kept.insert(attributes).inserted else {
                replaced.insert(attributes.opens)
                await activity.end(nil, dismissalPolicy: .immediate)
                continue
            }
            let state = Self.state(of: attributes, studies: studies, now: now)
            if activity.content.state != state { await activity.update(Self.content(state, attributes)) }
        }

        var covered: Set<String> = []
        for attributes in wanted {
            let isUpcoming = attributes.opens > now
            if !kept.contains(attributes) {
                // Shown once already and no longer here means it was closed.
                let wasClosed = memory.shown(attributes.promptID).contains(attributes.opens)
                    && !replaced.contains(attributes.opens)
                if wasClosed && !isUpcoming { continue }
                guard start(attributes, studies: studies, now: now) else { continue }
                memory.addShown(attributes.opens, for: attributes.promptID)
            }
            if isUpcoming, let opening = openings.first(where: {
                $0.planned.id == attributes.promptID && $0.window.start == attributes.opens
            }) {
                covered.insert(opening.id)
            }
        }
        return covered
    }

    /// Takes away what's showing for a prompt, but not the next one.
    func close(_ promptID: UUID, now: Date = Date()) async {
        for activity in Prompt.activities where activity.attributes.promptID == promptID && activity.attributes.opens <= now {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    /// Draws attention to what's up for a study. The Dynamic Island opens for
    /// a moment, and other iPhones show a banner. False when nothing is up.
    func alert(_ studyID: UUID, now: Date = Date()) async -> Bool {
        guard let activity = Prompt.activities.first(where: {
            $0.activityState == .active && $0.attributes.studyID == studyID
                && $0.attributes.opens <= now && now < $0.attributes.closes
        }) else { return false }
        await activity.update(activity.content, alertConfiguration: Self.alert(for: activity.attributes))
        return true
    }

    private static func alert(for attributes: PromptAttributes) -> AlertConfiguration {
        AlertConfiguration(title: "\(attributes.studyName)",
                           body: attributes.isTimed ? "Start the timer when it happens." : "Log it when it happens.",
                           sound: .default)
    }

    @available(iOS 26.0, *)
    private func start(_ attributes: PromptAttributes, studies: [Study], now: Date) -> Bool {
        let content = Self.content(Self.state(of: attributes, studies: studies, now: now), attributes)
        do {
            if attributes.opens > now {
                _ = try Prompt.request(attributes: attributes, content: content, style: .standard,
                                       alertConfiguration: Self.alert(for: attributes), start: attributes.opens)
            } else {
                _ = try Prompt.request(attributes: attributes, content: content)
            }
            return true
        } catch {
            // Usually because Cadence isn't open. A notification goes instead.
            Logger.prompts.notice("Not put in the Dynamic Island: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    // MARK: - What it says

    static func attributes(for planned: PlannedPrompt, study: Study, window: DateInterval) -> PromptAttributes {
        PromptAttributes(promptID: planned.id, studyID: planned.studyID, studyName: planned.studyName,
                         buttonLabel: planned.buttonLabel, isTimed: planned.isTimed, colorIndex: study.colorIndex,
                         dayWord: study.checkTime == .morning ? "tonight" : "today",
                         opens: window.start, closes: window.end)
    }

    /// A prompt from Shortcuts goes by its study's id, so there's one at most.
    static func attributes(forShortcut study: Study, window: DateInterval) -> PromptAttributes {
        PromptAttributes(promptID: study.id, studyID: study.id, studyName: study.name, buttonLabel: study.buttonLabel,
                         isTimed: study.kind == .timer, colorIndex: study.colorIndex,
                         dayWord: study.checkTime == .morning ? "tonight" : "today",
                         opens: window.start, closes: window.end)
    }

    static func state(of attributes: PromptAttributes, studies: [Study], now: Date = Date()) -> PromptAttributes.ContentState {
        guard let study = studies.first(where: { $0.id == attributes.studyID }) else { return .init() }
        let progress = StudyProgress(study, now: now)
        return .init(entryCount: progress.days[progress.place - 1].entries.count,
                     lastEntryAt: newestEntry(in: study, since: attributes.opens)?.time,
                     timerStartedAt: study.timerStartedAt)
    }

    /// The entry Undo removes.
    static func newestEntry(in study: Study, since opened: Date) -> StudyEntry? {
        study.entries.filter { $0.time >= opened && !$0.addedLater }.max { $0.time < $1.time }
    }

    private static func content(_ state: PromptAttributes.ContentState,
                                _ attributes: PromptAttributes) -> ActivityContent<PromptAttributes.ContentState> {
        ActivityContent(state: state, staleDate: attributes.closes)
    }
}
