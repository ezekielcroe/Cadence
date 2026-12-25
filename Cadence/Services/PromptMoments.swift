//
//  PromptMoments.swift
//  Cadence
//
//  When each prompt that's known ahead of time will ask. A prompt that
//  asks at one moment has a window with no length.
//

import Foundation

/// An event in the phone's calendar, as far as prompts care.
struct CalendarEvent: Hashable {
    let title:      String
    let calendarID: String
    let start:      Date
    let end:        Date
}

struct PromptMoments {

    let planned: PlannedPrompt
    let studies: [Study]
    let events:  [CalendarEvent]
    let now:     Date
    let calendar: Calendar

    /// How far ahead to look when there can be several a day.
    private static let daysAhead = 7
    /// Two that fall this close together are asked as one.
    private static let closest: TimeInterval = 10 * 60

    private var prompt: StudyPrompt { planned.prompt }
    private var limit: Date {
        min(planned.endsAt, calendar.date(byAdding: .day, value: Self.daysAhead, to: now)!)
    }

    /// Soonest first, all of them after `now`.
    func windows() -> [DateInterval] {
        switch prompt.trigger {
        case .hours(let hours):
            hours.occurrences(from: now, before: planned.endsAt, calendar: calendar)
                .filter { $0.start > now && prompt.limits.allowsDay(of: $0.start, calendar: calendar) }
        case .random(let random):
            moments(in: random.hours) { Self.randomMoments(random.times, in: $0, seed: planned.id) }
        case .every(let every):
            moments(in: every.hours) { open in
                stride(from: 0, to: open.duration, by: Double(every.minutes * 60)).map { open.start + $0 }
            }
        case .nothingLogged(let clock): moments(ifNothingBy: clock)
        case .logged(let followUp):     moments(after: followUp)
        case .event(let event):         moments(around: event)
        default:                        []
        }
    }

    // MARK: - Several in a stretch of hours

    private func moments(in hours: PromptWindow, _ pick: (DateInterval) -> [Date]) -> [DateInterval] {
        hours.occurrences(from: now, before: limit, calendar: calendar)
            .filter { prompt.limits.allowsDay(of: $0.start, calendar: calendar) }
            .flatMap(pick)
            .filter { $0 > now && $0 < planned.endsAt }
            .map { DateInterval(start: $0, duration: 0) }
    }

    /// One at a random minute in each equal share of the hours, so they are
    /// spread through the day. The same hours always give the same moments:
    /// they're worked out again every time Cadence runs.
    static func randomMoments(_ times: Int, in open: DateInterval, seed: UUID) -> [Date] {
        var generator = SeededGenerator(seed: seed, day: open.start)
        let share = Int(open.duration / 60) / times
        // Keeps the end of each share clear, so two can't come back to back.
        let room = max(1, share - min(share / 3, 30))
        return (0..<times).map { index in
            open.start + Double((index * share + Int.random(in: 0..<room, using: &generator)) * 60)
        }
    }

    // MARK: - Depending on what was logged

    private func moments(ifNothingBy clock: Int) -> [DateInterval] {
        guard let study = studies.first(where: { $0.id == planned.studyID }) else { return [] }
        let days = StudyCalendar(study, calendar: calendar)
        var logged = Set(study.entries.map { days.rawIndex(of: $0.time) })
        if study.timerStartedAt != nil { logged.insert(days.rawIndex(of: now)) }

        return (0..<days.length + 1).compactMap { offset in
            let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now))!
            let moment = PromptWindow.moment(clock, on: day, calendar: calendar)
            guard moment > now, moment < planned.endsAt, prompt.limits.allowsDay(of: moment, calendar: calendar),
                  !logged.contains(days.rawIndex(of: moment)) else { return nil }
            return DateInterval(start: moment, duration: 0)
        }
    }

    private func moments(after followUp: PromptFollowUp) -> [DateInterval] {
        let source = followUp.studyID ?? planned.studyID
        let entries = studies.first { $0.id == source }?.entries ?? []
        return single(entries.map { $0.time + ($0.duration ?? 0) + Double(followUp.minutes * 60) })
    }

    // MARK: - Around events

    private func moments(around rule: PromptEvent) -> [DateInterval] {
        let title = rule.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return single(events
            .filter { rule.calendars?.contains($0.calendarID) ?? true }
            .filter { title.isEmpty || $0.title.localizedStandardContains(title) }
            .map { rule.moment(start: $0.start, end: $0.end) })
    }

    /// Puts moments in order, within the prompt's limits, and joins the ones
    /// that fall together.
    private func single(_ moments: [Date]) -> [DateInterval] {
        var kept: [DateInterval] = []
        for moment in moments.sorted() where moment > now && moment < planned.endsAt
            && prompt.period(at: moment, calendar: calendar) != nil {
            if let last = kept.last, moment.timeIntervalSince(last.start) < Self.closest { continue }
            kept.append(DateInterval(start: moment, duration: 0))
        }
        return kept
    }
}

/// Gives the same numbers for the same prompt and day, on every launch.
/// Swift's own `Hasher` starts from something different each time.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UUID, day: Date) {
        state = withUnsafeBytes(of: seed.uuid) { bytes in
            bytes.reduce(UInt64(bitPattern: Int64(day.timeIntervalSince1970))) { ($0 ^ UInt64($1)) &* 0x100000001B3 }
        }
    }

    /// SplitMix64.
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58476D1CE4E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D049BB133111EB
        return mixed ^ (mixed >> 31)
    }
}
