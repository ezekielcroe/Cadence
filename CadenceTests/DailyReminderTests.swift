//
//  DailyReminderTests.swift
//  CadenceTests
//
//  When the morning and evening reminders are sent.
//

import Foundation
import Testing
@testable import Cadence

@MainActor
struct DailyReminderTests {

    let defaults = UserDefaults(suiteName: "CadenceTests.\(UUID().uuidString)")!

    @Test func beforeATimeIsChosenEachHasItsUsualOne() {
        #expect(JournalNotificationManager.Reminder.morning.time(in: defaults) == DateComponents(hour: 8, minute: 0))
        #expect(JournalNotificationManager.Reminder.evening.time(in: defaults) == DateComponents(hour: 21, minute: 0))
    }

    @Test func eachIsSentAtItsOwnChosenTime() {
        defaults.set(6, forKey: "morningNotificationHour")
        defaults.set(45, forKey: "morningNotificationMinute")
        #expect(JournalNotificationManager.Reminder.morning.time(in: defaults) == DateComponents(hour: 6, minute: 45))
        #expect(JournalNotificationManager.Reminder.evening.time(in: defaults) == DateComponents(hour: 21, minute: 0))
    }

    @Test func aTimeJustAfterMidnightIsKept() {
        defaults.set(0, forKey: "eveningNotificationHour")
        defaults.set(15, forKey: "eveningNotificationMinute")
        #expect(JournalNotificationManager.Reminder.evening.time(in: defaults) == DateComponents(hour: 0, minute: 15))
    }
}
