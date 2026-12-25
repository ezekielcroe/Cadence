//
//  JournalNotificationManager.swift
//  Cadence
//
//  The two daily reminders: to set an intention in the morning, and to
//  reflect in the evening. Everything is read from UserDefaults, so they can
//  be rescheduled from anywhere, on launch and whenever a setting changes.
//  Neither is sent while the full-day journal is switched off.
//

import Foundation
import UserNotifications

class JournalNotificationManager {

    static let shared = JournalNotificationManager()
    private init() {}

    struct Reminder {
        let identifier: String
        /// What its three settings start with.
        let settings: String
        let usualHour: Int
        let title: String
        let body: String

        static let morning = Reminder(
            identifier: "journal.morning.intention", settings: "morningNotification", usualHour: 8,
            title: "Set Today's Intention", body: "What do you want to accomplish today?")
        static let evening = Reminder(
            identifier: "journal.evening.reflection", settings: "eveningNotification", usualHour: 21,
            title: "Evening Reflection", body: "How did today go? Take a moment to reflect.")

        /// The time chosen in Settings, or the usual one before any was.
        func time(in defaults: UserDefaults) -> DateComponents {
            DateComponents(hour: defaults.object(forKey: "\(settings)Hour") as? Int ?? usualHour,
                           minute: defaults.integer(forKey: "\(settings)Minute"))
        }
    }

    func rescheduleAll() {
        rescheduleMorning()
        rescheduleEvening()
    }

    func rescheduleMorning() { reschedule(.morning) }
    func rescheduleEvening() { reschedule(.evening) }

    private func reschedule(_ reminder: Reminder) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [reminder.identifier])

        let defaults = UserDefaults.standard
        guard FullDayJournal.isEnabled(), defaults.bool(forKey: "\(reminder.settings)Enabled") else { return }

        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = reminder.body
        content.sound = .default

        let trigger = UNCalendarNotificationTrigger(dateMatching: reminder.time(in: defaults), repeats: true)
        center.add(UNNotificationRequest(identifier: reminder.identifier, content: content, trigger: trigger))
    }
}
