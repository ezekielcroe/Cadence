//
//  StudyStore.swift
//  Cadence
//
//  Every change to a study goes through here.
//

import Foundation
import SwiftData

@MainActor
enum StudyStore {

    /// Few enough to fit on Today together.
    static let maximumRunning = 3

    static func running(_ studies: [Study], now: Date = Date()) -> [Study] {
        studies.filter { !StudyProgress($0, now: now).isFinished }
    }

    static func canStart(among studies: [Study]) -> Bool {
        running(studies).count < maximumRunning
    }

    // MARK: - Starting and ending

    @discardableResult
    static func start(_ draft: StudyDraft, in context: ModelContext, now: Date = Date()) -> Study {
        let all = (try? context.fetch(FetchDescriptor<Study>())) ?? []
        let study = draft.makeStudy(now: now, colorIndex: nextColor(after: all, now: now))
        context.insert(study)
        context.saveOrLog()
        return study
    }

    /// A colour no running study has, moving on from the newest one's so a
    /// repeat looks different from the study before it.
    static func nextColor(after studies: [Study], now: Date = Date()) -> Int {
        let inUse = Set(running(studies, now: now).map(\.colorIndex))
        let free = (0..<StudyPalette.size).filter { !inUse.contains($0) }
        let newest = studies.max { $0.createdAt < $1.createdAt }?.colorIndex ?? -1
        return free.first { $0 > newest } ?? free.first ?? 0
    }

    /// Ends a study today. Its result covers the days it ran.
    static func stop(_ study: Study, in context: ModelContext, now: Date = Date()) {
        stopTimer(study, in: context, now: now)
        study.lengthDays = StudyProgress(study, now: now).place
        study.stoppedAt = now
        context.saveOrLog()
    }

    static func delete(_ study: Study, in context: ModelContext) {
        context.delete(study)
        context.saveOrLog()
    }

    /// The study this one followed on from, if it's still here.
    static func earlier(than study: Study, in studies: [Study]) -> Study? {
        study.comparedStudyID.flatMap { id in studies.first { $0.id == id } }
    }

    /// Blank text leaves the name or button as it was.
    static func edit(_ study: Study, name: String, buttonLabel: String, cue: String, in context: ModelContext) {
        func trimmed(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
        if !trimmed(name).isEmpty {
            study.name = trimmed(name)
            renameInPrompts(study, in: context)
        }
        if !trimmed(buttonLabel).isEmpty { study.buttonLabel = trimmed(buttonLabel) }
        study.cue = trimmed(cue)
        context.saveOrLog()
    }

    /// Prompts that follow this study's entries show its name.
    private static func renameInPrompts(_ study: Study, in context: ModelContext) {
        for other in (try? context.fetch(FetchDescriptor<Study>())) ?? [] {
            let renamed = other.prompts.map { prompt in
                guard case .logged(var followUp) = prompt.trigger, followUp.studyID == study.id else { return prompt }
                var prompt = prompt
                followUp.studyName = study.name
                prompt.trigger = .logged(followUp)
                return prompt
            }
            if renamed != other.prompts { other.prompts = renamed }
        }
    }

    /// Adds a prompt, or replaces the one with the same id.
    static func save(_ prompt: StudyPrompt, to study: Study, in context: ModelContext) {
        let prompt = prompt.settled(isTimed: study.kind == .timer)
        var prompts = study.prompts
        if let index = prompts.firstIndex(where: { $0.id == prompt.id }) {
            prompts[index] = prompt
        } else {
            guard prompts.count < StudyPrompt.mostPerStudy else { return }
            prompts.append(prompt)
        }
        study.prompts = prompts
        context.saveOrLog()
    }

    static func removePrompt(_ id: UUID, from study: Study, in context: ModelContext) {
        study.prompts.removeAll { $0.id == id }
        context.saveOrLog()
    }

    static func markResultSeen(_ study: Study, in context: ModelContext, now: Date = Date()) {
        guard study.resultSeenAt == nil else { return }
        study.resultSeenAt = now
        context.saveOrLog()
    }

    // MARK: - Logging

    @discardableResult
    static func log(_ study: Study, in context: ModelContext, now: Date = Date()) -> StudyEntry {
        add(StudyEntry(time: now), to: study, in: context)
    }

    static func startTimer(_ study: Study, in context: ModelContext, now: Date = Date()) {
        guard study.timerStartedAt == nil else { return }
        study.timerStartedAt = now
        context.saveOrLog()
    }

    /// Nil when no timer was running, or it was stopped within a second.
    @discardableResult
    static func stopTimer(_ study: Study, in context: ModelContext, now: Date = Date()) -> StudyEntry? {
        guard let start = study.timerStartedAt else { return nil }
        study.timerStartedAt = nil
        let duration = now.timeIntervalSince(start)
        guard duration >= 1 else {
            context.saveOrLog()
            return nil
        }
        return add(StudyEntry(time: start, duration: duration), to: study, in: context)
    }

    /// Stores an entry a silent prompt left. Returns whether it's dealt with:
    /// added, already there, or for a study that's gone.
    static func store(_ silent: SilentEntry, in context: ModelContext) -> Bool {
        guard let studies = try? context.fetch(FetchDescriptor<Study>()) else { return false }
        guard let study = studies.first(where: { $0.id == silent.studyID }),
              !study.entries.contains(where: { $0.id == silent.id }) else { return true }
        let entry = StudyEntry(time: silent.time, duration: silent.duration, isAutomatic: true)
        entry.id = silent.id
        context.insert(entry)
        entry.study = study
        return context.saveOrLog()
    }

    static func remove(_ entry: StudyEntry, in context: ModelContext) {
        entry.study?.entries.removeAll { $0.id == entry.id }
        context.delete(entry)
        context.saveOrLog()
    }

    private static func add(_ entry: StudyEntry, to study: Study, in context: ModelContext) -> StudyEntry {
        context.insert(entry)
        entry.study = study
        context.saveOrLog()
        return entry
    }

    // MARK: - The daily check

    /// Adds one that was missed. Returns nil for a time that hasn't come yet.
    @discardableResult
    static func addMissed(to study: Study, onDay day: Int, atClockTimeOf time: Date,
                          duration: TimeInterval? = nil, in context: ModelContext,
                          now: Date = Date()) -> StudyEntry? {
        let moment = StudyCalendar(study).moment(onDay: day, clockTimeOf: time)
        guard moment <= now else { return nil }
        return add(StudyEntry(time: moment, duration: duration, addedLater: true), to: study, in: context)
    }

    /// Records that a day is complete, whether or not anything was logged.
    static func settle(_ study: Study, day: Int, in context: ModelContext) {
        guard !study.checkedDays.contains(day) else { return }
        study.checkedDays = (study.checkedDays + [day]).sorted()
        context.saveOrLog()
    }

    /// The studies waiting for "any you missed?", with the day each asks about.
    static func due(_ studies: [Study], now: Date = Date()) -> [StudyCheck] {
        studies.compactMap { study in
            guard study.stoppedAt == nil,
                  let day = StudyCalendar(study).dayToCheck(at: now, checked: study.checkedDays,
                                                            createdAt: study.createdAt)
            else { return nil }
            return StudyCheck(study: study, day: day)
        }
    }
}

/// One study's question about one of its days.
struct StudyCheck: Identifiable {
    let study: Study
    let day: Int
    var id: String { "\(study.id)-\(day)" }

    /// "last night", "today" or "yesterday".
    func when(now: Date = Date(), calendar: Calendar = .current) -> String {
        if study.checkTime == .morning { return "last night" }
        let date = StudyCalendar(study, calendar: calendar).date(ofDay: day)
        return calendar.isDate(date, inSameDayAs: now) ? "today" : "yesterday"
    }
}
