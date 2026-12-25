//
//  PromptPlanner.swift
//  Cadence
//
//  Works out, from the studies that are running, what each prompt needs
//  watched and which set times are coming up.
//

import Foundation
import UserNotifications

/// One time at which a prompt will ask, known in advance.
struct PromptOpening: Hashable, Identifiable {
    let planned: PlannedPrompt
    let window:  DateInterval

    var id: String {
        "\(PromptNotification.prefix)\(planned.id.uuidString).\(Int(window.start.timeIntervalSince1970))"
    }
}

enum PromptPlanner {

    /// iOS keeps the 64 soonest notifications for an app, and the daily
    /// checks need some of them. More are added each time Cadence runs.
    static let mostOpenings = 40

    static func plan(for studies: [Study], now: Date = Date(), calendar: Calendar = .current) -> PromptPlan {
        PromptPlan(prompts: studies
            .filter { !StudyProgress($0, now: now, calendar: calendar).isFinished }
            .flatMap { study in
                let isTimed = study.kind == .timer
                let endsAt = StudyCalendar(study, calendar: calendar).end
                return study.prompts.filter(\.isReady).map {
                    PlannedPrompt(prompt: $0.settled(isTimed: isTimed), studyID: study.id, studyName: study.name,
                                  buttonLabel: study.buttonLabel, isTimed: isTimed, endsAt: endsAt)
                }
            })
    }

    /// The times iOS can be told about in advance, soonest first. A prompt
    /// limited to a place only has any while that holds, and nothing asks
    /// while the study's timer runs. When either changes, this is worked out
    /// again.
    static func openings(in plan: PromptPlan, studies: [Study], events: [CalendarEvent] = [],
                         isInside: (UUID) -> Bool?, now: Date = Date(),
                         calendar: Calendar = .current) -> [PromptOpening] {
        let timing = Set(studies.filter { $0.timerStartedAt != nil }.map(\.id))
        return plan.prompts
            .filter { planned in
                guard !planned.prompt.isSilent, !timing.contains(planned.studyID) else { return false }
                guard let place = planned.prompt.limits.place else { return true }
                return isInside(planned.id) == (place.moment == .arriving)
            }
            .flatMap { planned in
                PromptMoments(planned: planned, studies: studies, events: events, now: now, calendar: calendar)
                    .windows().map { PromptOpening(planned: planned, window: $0) }
            }
            .sorted { ($0.window.start, $0.id) < ($1.window.start, $1.id) }
            .prefix(mostOpenings)
            .map { $0 }
    }

    /// Schedules a notification for each opening in place of the ones from
    /// last time. Returns what to pass as `replacing` next time.
    static func schedule(_ openings: [PromptOpening], replacing previous: [String], calendar: Calendar = .current,
                         notifications: NotificationScheduling = UNUserNotificationCenter.current()) -> [String] {
        if !previous.isEmpty { notifications.removePendingNotificationRequests(withIdentifiers: previous) }
        return openings.map { opening in
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: opening.window.start)
            notifications.add(UNNotificationRequest(
                identifier: opening.id, content: PromptNotification.content(for: opening.planned),
                trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
            return opening.id
        }
    }
}
