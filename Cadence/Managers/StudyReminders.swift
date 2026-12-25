//
//  StudyReminders.swift
//  Cadence
//
//  The "any you missed?" reminders. One notification covers every study
//  checked at that time, and none is sent for a day already answered.
//  Study names are left out, because they'd show on the Lock Screen.
//

import Foundation
import SwiftData
import UserNotifications

struct StudyReminder: Hashable {
    let date: Date
    let checkTime: StudyCheckTime

    /// The same for every study checked at this moment.
    func identifier(calendar: Calendar = .current) -> String {
        "study.check.\(StudyCalendar.key(for: date, calendar: calendar)).\(checkTime.rawValue)"
    }
}

enum StudyReminders {

    /// The longest study is 21 days, and its last check is the day after.
    private static let horizonDays = 23

    static func upcoming(for studies: [Study], now: Date = Date(), calendar: Calendar = .current) -> [StudyReminder] {
        var reminders = Set<StudyReminder>()
        for study in studies where !StudyProgress(study, now: now, calendar: calendar).isFinished {
            let days = StudyCalendar(study, calendar: calendar)
            for day in 0..<days.length where !study.checkedDays.contains(day) {
                let moment = days.checkMoment(forDay: day)
                if moment > now { reminders.insert(StudyReminder(date: moment, checkTime: study.checkTime)) }
            }
        }
        return reminders.sorted { $0.date < $1.date }
    }

    /// Schedules again from what's stored, once permission has been given.
    @MainActor
    static func refresh(in context: ModelContext) {
        let studies = (try? context.fetch(FetchDescriptor<Study>())) ?? []
        schedule(upcoming(for: studies))
    }

    /// Replaces whatever was scheduled before.
    static func schedule(_ reminders: [StudyReminder], now: Date = Date(), calendar: Calendar = .current,
                         defaults: UserDefaults = .standard,
                         notifications: NotificationScheduling = UNUserNotificationCenter.current()) {
        let possible = (-1...horizonDays).flatMap { offset -> [String] in
            let date = calendar.date(byAdding: .day, value: offset, to: now)!
            return StudyCheckTime.allCases.map {
                StudyReminder(date: date, checkTime: $0).identifier(calendar: calendar)
            }
        }
        notifications.removePendingNotificationRequests(withIdentifiers: possible)
        guard defaults.object(forKey: "notificationsEnabled") as? Bool ?? true else { return }

        for reminder in reminders {
            let content = UNMutableNotificationContent()
            content.title = reminder.checkTime == .evening ? "Any you missed today?" : "Any you missed last night?"
            content.body  = "A short check keeps your study complete."
            content.sound = .default
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.date)
            notifications.add(UNNotificationRequest(
                identifier: reminder.identifier(calendar: calendar), content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
        }
    }
}
