//
//  PromptRunner.swift
//  Cadence
//
//  Takes in what happened, decides, and either asks or leaves an entry.
//  The app calls it for places and Health, the extension for phone use.
//

import Foundation
import UserNotifications

nonisolated enum PromptOutcome: Equatable {
    case ask(PlannedPrompt)
    case logged(SilentEntry)
}

/// Something Health or iOS reported, and the time it took if it has any.
nonisolated struct PromptHappening: Equatable {
    let at:   Date
    var span: DateInterval?
}

nonisolated struct PromptRunner {
    let plan: PromptPlan
    let memory: PromptMemory
    var calendar = Calendar.current

    /// The phone or the chosen apps have been used for long enough.
    func useReached(_ id: UUID, now: Date = Date()) -> PromptOutcome? {
        guard let planned = plan[id], let use = planned.prompt.use, now < planned.endsAt,
              let period = planned.prompt.period(at: now, calendar: calendar),
              PromptDecision.isPlausible(use, periodStart: period.start, watchedSince: memory.watchedSince(id), now: now)
        else { return nil }
        memory.setUseReached(period.start, for: id)
        return fire(planned, on: .useReached, now: now)
    }

    /// The phone went in or out of a place.
    func placeCrossed(_ id: UUID, isInside: Bool, now: Date = Date()) -> PromptOutcome? {
        guard let planned = plan[id], planned.prompt.place != nil, now < planned.endsAt,
              memory.state(of: id).isInside != isInside else { return nil }
        memory.setInside(isInside, for: id)
        return fire(planned, on: .placeChanged, now: now)
    }

    /// Where the phone already was when Cadence asked. That sets nothing off.
    func placeFound(_ id: UUID, isInside: Bool) {
        guard plan[id]?.prompt.place != nil else { return }
        memory.setInside(isInside, for: id)
    }

    /// A visit, a workout, waking up or a number of steps. An entry logged
    /// without asking is judged by when it happened. Asking also depends on
    /// now, so news that arrives at night can wait or be dropped.
    func happened(_ id: UUID, _ event: PromptHappening, now: Date = Date()) -> PromptOutcome? {
        guard let planned = plan[id], planned.prompt.trigger.isReported,
              event.at > max(memory.watchedSince(id) ?? .distantPast, memory.lastEvent(id) ?? .distantPast)
        else { return nil }
        let prompt = planned.prompt, moment = prompt.isSilent ? event.at : now
        // Each visit and workout is judged once.
        if !prompt.trigger.isOncePerPeriod { memory.setLastEvent(event.at, for: id) }
        guard moment < planned.endsAt, prompt.period(at: event.at, calendar: calendar) != nil,
              prompt.isSilent || now.timeIntervalSince(event.at) <= PromptDecision.tooOldToAsk else { return nil }
        return fire(planned, on: .happened, now: moment, event: event)
    }

    /// Today's steps so far. A goal already passed when the prompt was set
    /// up waits for tomorrow.
    func stepsRead(_ id: UUID, total: Int, goal: Int, now: Date = Date()) -> PromptOutcome? {
        let isFirstReading = memory.lastEvent(id) == nil
        if isFirstReading { memory.setLastEvent(now, for: id) }
        guard total >= goal else { return nil }
        if isFirstReading {
            memory.setFired(now, for: id)
            return nil
        }
        return happened(id, PromptHappening(at: now), now: now)
    }

    private func fire(_ planned: PlannedPrompt, on signal: PromptSignal, now: Date,
                      event: PromptHappening? = nil) -> PromptOutcome? {
        guard PromptDecision.shouldFire(planned.prompt, on: signal, state: memory.state(of: planned.id),
                                        now: now, calendar: calendar) else { return nil }
        guard planned.prompt.isSilent else {
            memory.setFired(now, for: planned.id)
            return .ask(planned)
        }
        let span = event?.span ?? planned.prompt.use.map {
            DateInterval(start: now.addingTimeInterval(Double(-$0.minutes * 60)), end: now)
        }
        // iOS can miss when a visit began, and then its length is unknown.
        // Anything under a minute isn't worth timing.
        if planned.isTimed && (span?.duration ?? 0) < 60 { return nil }
        // A workout is remembered by when it began, tapped or timed.
        let time = planned.isTimed || planned.prompt.trigger.kind == .workout ? span?.start ?? now : now
        let entry = SilentEntry(id: UUID(), studyID: planned.studyID, time: time,
                                duration: planned.isTimed ? span?.duration : nil)
        do { try memory.leave(entry) } catch { return nil }
        memory.setFired(now, for: planned.id)
        return .logged(entry)
    }
}

/// The notification a prompt sends. Its Log button comes from a category
/// the app registers for each study.
nonisolated enum PromptNotification {
    static let prefix = "study.prompt."
    static let logAction = "study.prompt.log"
    private static let studyKey = "studyID"

    static func category(for studyID: UUID) -> String { "\(prefix)\(studyID.uuidString)" }

    static func studyID(in content: UNNotificationContent) -> UUID? {
        (content.userInfo[studyKey] as? String).flatMap(UUID.init(uuidString:))
    }

    static func content(for planned: PlannedPrompt) -> UNMutableNotificationContent {
        content(studyID: planned.studyID, name: planned.studyName, isTimed: planned.isTimed,
                isReminder: planned.prompt.trigger.kind == .nothingLogged)
    }

    static func content(studyID: UUID, name: String, isTimed: Bool,
                        isReminder: Bool = false) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = name
        content.body  = isReminder ? "Nothing’s logged yet."
                                   : isTimed ? "Is it happening now? Start the timer." : "Did it happen? Log it now."
        content.sound = .default
        content.categoryIdentifier = category(for: studyID)
        content.threadIdentifier   = category(for: studyID)
        content.userInfo = [studyKey: studyID.uuidString]
        return content
    }

    /// One to deliver straight away.
    static func request(for planned: PlannedPrompt) -> UNNotificationRequest {
        request(planned.id, content(for: planned))
    }

    static func request(_ id: UUID, _ content: UNNotificationContent) -> UNNotificationRequest {
        UNNotificationRequest(identifier: "\(prefix)now.\(id.uuidString)", content: content, trigger: nil)
    }
}
