//
//  StudyProgress.swift
//  Cadence
//
//  Where a study has got to: one row per day, and what can be read from
//  them. Worked out fresh from the stored entries each time. The sentences
//  built from it are in StudyWording.
//

import Foundation

struct StudyProgress: Equatable {

    enum DayState: Equatable {
        case logged
        case none        // checked, and nothing happened
        case unchecked   // over, with nothing logged and no answer
        case open        // still going, nothing logged yet
        case upcoming
    }

    struct Entry: Identifiable, Equatable {
        let id: UUID
        let time: Date
        /// Minutes from the start of its day. Past 24h on a night study.
        let minutes: Int
        let duration: TimeInterval?
        let addedLater: Bool
        let isAutomatic: Bool
    }

    struct Day: Identifiable, Equatable {
        let index: Int
        let date: Date
        let state: DayState
        let entries: [Entry]

        var id: Int { index }
        /// True when we know what happened that day.
        var isKnown: Bool { state == .logged || state == .none }
        var duration: TimeInterval { entries.reduce(0) { $0 + ($1.duration ?? 0) } }
    }

    /// The clock hour with the most entries.
    struct Peak: Equatable {
        let hour: Int
        let entryCount: Int
    }

    /// Below this, no pattern is claimed.
    static let fewestForPattern = 5

    let kind: StudyKind
    let aim: StudyAim
    let targetDays: Int
    let checkTime: StudyCheckTime
    let isFinished: Bool
    /// Which day the study is on, from 1.
    let place: Int
    let days: [Day]

    init(_ study: Study, now: Date = Date(), calendar: Calendar = .current) {
        let days = StudyCalendar(study, calendar: calendar)
        let raw = days.rawIndex(of: now)
        let checked = Set(study.checkedDays)
        let last = days.length - 1

        let isFinished = study.stoppedAt != nil || checked.contains(last)
            || (raw > last && study.timerStartedAt == nil)
        let current = min(max(raw, 0), last)

        let byDay = Dictionary(grouping: study.entries.sorted { $0.time < $1.time }) { days.index(of: $0.time) }

        self.kind       = study.kind
        self.aim        = study.aim
        self.targetDays = study.targetDays
        self.checkTime  = study.checkTime
        self.isFinished = isFinished
        self.place      = current + 1
        self.days = (0...last).map { index in
            let entries = (byDay[index] ?? []).map {
                Entry(id: $0.id, time: $0.time, minutes: days.minutes(of: $0.time),
                      duration: $0.duration, addedLater: $0.addedLater, isAutomatic: $0.isAutomatic)
            }
            let state: DayState
            if !entries.isEmpty                        { state = .logged }
            else if checked.contains(index)            { state = .none }
            else if index > current                    { state = .upcoming }
            else if index == current && !isFinished    { state = .open }
            else                                       { state = .unchecked }
            return Day(index: index, date: days.date(ofDay: index), state: state, entries: entries)
        }
    }

    // MARK: - Reading it

    var unit: String { checkTime.unit }
    var length: Int { days.count }
    /// The days so far, today included.
    var daysSoFar: ArraySlice<Day> { days.prefix(place) }
    var knownDays: [Day] { days.filter(\.isKnown) }
    var entries: [Entry] { days.flatMap(\.entries) }
    var entryCount: Int { days.reduce(0) { $0 + $1.entries.count } }
    var totalDuration: TimeInterval { days.reduce(0) { $0 + $1.duration } }

    var peak: Peak? {
        let byHour = Dictionary(grouping: entries) { $0.minutes / 60 }.mapValues(\.count)
        // On a tie, the earlier hour, so the answer doesn't flicker.
        return byHour.min { ($1.value, $0.key) < ($0.value, $1.key) }
            .map { Peak(hour: $0.key, entryCount: $0.value) }
    }

    /// The middle length of a timed entry.
    var typicalDuration: TimeInterval {
        let sorted = entries.compactMap(\.duration).sorted()
        return sorted.isEmpty ? 0 : sorted[(sorted.count - 1) / 2]
    }

    /// Weeks run from the study's first day.
    private var weeks: [ArraySlice<Day>] {
        stride(from: 0, to: days.count, by: 7).map { days[$0..<min($0 + 7, days.count)] }
    }

    var daysLoggedThisWeek: Int {
        weeks[(place - 1) / 7].filter { $0.state == .logged }.count
    }

    /// How many full weeks reached the aim, out of how many there were.
    var weeksOnTarget: (met: Int, total: Int) {
        let full = weeks.filter { $0.count == 7 }
        let met = full.filter { week in
            let logged = week.filter { $0.state == .logged }.count
            return aim == .less ? logged <= targetDays : logged >= targetDays
        }
        return (met.count, full.count)
    }

    /// Per known day: entries for a tap study, minutes for a timed one.
    static func rate(of days: [Day], kind: StudyKind) -> Double {
        guard !days.isEmpty else { return 0 }
        let total = days.reduce(0.0) { $0 + (kind == .tap ? Double($1.entries.count) : $1.duration / 60) }
        return total / Double(days.count)
    }

    /// The end of the week against the rest. For nights that's Friday and
    /// Saturday. Nil unless both sides have at least two known days.
    func weekendRates(calendar: Calendar = .current) -> (weekend: Double, other: Double)? {
        let weekdays: Set<Int> = checkTime == .morning ? [6, 7] : [7, 1]
        let weekend = knownDays.filter { weekdays.contains(calendar.component(.weekday, from: $0.date)) }
        let other = knownDays.filter { !weekdays.contains(calendar.component(.weekday, from: $0.date)) }
        guard min(weekend.count, other.count) >= 2 else { return nil }
        return (Self.rate(of: weekend, kind: kind), Self.rate(of: other, kind: kind))
    }
}
