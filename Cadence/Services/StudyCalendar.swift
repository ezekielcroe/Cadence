//
//  StudyCalendar.swift
//  Cadence
//
//  Which day of a study a moment belongs to, and when each day is checked.
//

import Foundation

struct StudyCalendar {

    let checkTime: StudyCheckTime
    let firstDay: Date
    let length: Int
    let calendar: Calendar

    init(checkTime: StudyCheckTime, firstDayKey: Int, length: Int, calendar: Calendar = .current) {
        self.checkTime = checkTime
        self.firstDay  = Self.date(fromKey: firstDayKey, calendar: calendar)
        self.length    = max(1, length)
        self.calendar  = calendar
    }

    init(_ study: Study, calendar: Calendar = .current) {
        self.init(checkTime: study.checkTime, firstDayKey: study.firstDayKey,
                  length: study.lengthDays, calendar: calendar)
    }

    // MARK: - Day keys

    /// Keys are always Gregorian, whichever calendar the phone is set to.
    private static func gregorian(like calendar: Calendar) -> Calendar {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian
    }

    static func key(for date: Date, calendar: Calendar = .current) -> Int {
        let parts = gregorian(like: calendar).dateComponents([.year, .month, .day], from: date)
        return parts.year! * 10_000 + parts.month! * 100 + parts.day!
    }

    static func date(fromKey key: Int, calendar: Calendar = .current) -> Date {
        let gregorian = gregorian(like: calendar)
        let parts = DateComponents(year: key / 10_000, month: key / 100 % 100, day: key % 100)
        return gregorian.startOfDay(for: gregorian.date(from: parts) ?? Date())
    }

    /// The day a study starts on when it's created at `now`. Set up in the
    /// small hours, a study about nights starts with the night you're in.
    static func firstDayKey(for checkTime: StudyCheckTime, now: Date, calendar: Calendar = .current) -> Int {
        let isSmallHours = calendar.component(.hour, from: now) < 5
        let start = checkTime == .morning && isSmallHours
            ? calendar.date(byAdding: .day, value: -1, to: now)! : now
        return key(for: start, calendar: calendar)
    }

    // MARK: - Days

    /// The calendar day `time` belongs to. Before noon, a study about
    /// nights is still on the evening before.
    private func owningDay(of time: Date) -> Date {
        let day = calendar.startOfDay(for: time)
        guard checkTime == .morning, calendar.component(.hour, from: time) < 12 else { return day }
        return calendar.date(byAdding: .day, value: -1, to: day)!
    }

    /// The day of the study `time` falls on. Below 0 or past the last day
    /// when it falls outside.
    func rawIndex(of time: Date) -> Int {
        calendar.dateComponents([.day], from: firstDay, to: owningDay(of: time)).day!
    }

    /// The same, kept within the study, so nothing logged is left out.
    func index(of time: Date) -> Int {
        min(max(rawIndex(of: time), 0), length - 1)
    }

    func date(ofDay index: Int) -> Date {
        calendar.date(byAdding: .day, value: index, to: firstDay)!
    }

    /// When the last day is over. For a study about nights, that's noon.
    var end: Date {
        let midnight = date(ofDay: length)
        guard checkTime == .morning else { return midnight }
        return calendar.date(bySettingHour: 12, minute: 0, second: 0, of: midnight) ?? midnight
    }

    /// Minutes from the start of the day `time` is shown on, so 12:15 AM on
    /// a night study is 24h 15m and sorts after 11 PM.
    func minutes(of time: Date) -> Int {
        let clock = calendar.component(.hour, from: time) * 60 + calendar.component(.minute, from: time)
        return checkTime == .morning && clock < 12 * 60 ? clock + 24 * 60 : clock
    }

    /// The moment a clock time stands for on a day of the study.
    func moment(onDay index: Int, clockTimeOf time: Date) -> Date {
        let hour = calendar.component(.hour, from: time), minute = calendar.component(.minute, from: time)
        let isNextMorning = checkTime == .morning && hour < 12
        let day = date(ofDay: index + (isNextMorning ? 1 : 0))
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    // MARK: - Checks

    /// When "any you missed?" is asked about a day.
    func checkMoment(forDay index: Int) -> Date {
        let day = date(ofDay: checkTime == .evening ? index : index + 1)
        return calendar.date(bySettingHour: checkTime.hour, minute: 0, second: 0, of: day) ?? day
    }

    /// The day waiting to be checked at `now`, if any. Each day can be
    /// answered until the next one is due.
    func dayToCheck(at now: Date, checked: [Int], createdAt: Date) -> Int? {
        let today = calendar.dateComponents([.day], from: firstDay, to: calendar.startOfDay(for: now)).day!
        let hour = calendar.component(.hour, from: now)
        let day: Int
        switch checkTime {
        case .evening:
            day = hour >= checkTime.hour ? today : today - 1
        case .morning:
            guard hour >= 5 else { return nil }     // still the night in question
            day = today - 1
        }
        guard (0..<length).contains(day), !checked.contains(day) else { return nil }
        // Set up after 9 PM, a study doesn't ask about its first day at once.
        if calendar.isDate(now, inSameDayAs: createdAt), checkMoment(forDay: day) < createdAt { return nil }
        return day
    }
}
