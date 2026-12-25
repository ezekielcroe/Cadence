//
//  PromptWindow.swift
//  Cadence
//
//  A stretch of the day, from one clock time to another.
//

import Foundation

/// Ending at or before the start means the next day, so 10 PM to midnight
/// is 1320 to 0.
nonisolated struct PromptWindow: Codable, Hashable {
    /// Minutes after midnight.
    var start: Int
    var end:   Int

    /// iOS won't watch phone use over anything shorter.
    static let shortest = 15

    var length: Int { end > start ? end - start : end + 24 * 60 - start }

    func occurrence(startingOn day: Date, calendar: Calendar = .current) -> DateInterval {
        let opens = Self.moment(start, on: day, calendar: calendar)
        let lastDay = end > start ? day : calendar.date(byAdding: .day, value: 1, to: day)!
        return DateInterval(start: opens, end: max(Self.moment(end, on: lastDay, calendar: calendar), opens))
    }

    func occurrence(containing now: Date, calendar: Calendar = .current) -> DateInterval? {
        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        return [today, yesterday]
            .map { occurrence(startingOn: $0, calendar: calendar) }
            .first { $0.start <= now && now < $0.end }
    }

    /// The one that's open at `now`, if any, and every later one that opens
    /// before `limit`.
    func occurrences(from now: Date, before limit: Date, calendar: Calendar = .current) -> [DateInterval] {
        var day = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: now))!
        var found: [DateInterval] = []
        while day < limit {
            let next = occurrence(startingOn: day, calendar: calendar)
            if next.end > now && next.start < limit { found.append(next) }
            day = calendar.date(byAdding: .day, value: 1, to: day)!
        }
        return found
    }

    /// A clock time, in minutes after midnight, on a given day.
    static func moment(_ minutes: Int, on day: Date, calendar: Calendar = .current) -> Date {
        calendar.date(bySettingHour: minutes / 60 % 24, minute: minutes % 60, second: 0, of: day) ?? day
    }
}
