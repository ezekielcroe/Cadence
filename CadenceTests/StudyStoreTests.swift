//
//  StudyStoreTests.swift
//  CadenceTests
//
//  Starting, logging, checking and ending studies, and their reminders.
//

import Testing
import Foundation
import SwiftData
import UserNotifications
@testable import Cadence

@MainActor
struct StudyStoreTests {

    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws { container = try makeInMemoryContainer() }

    private func start(_ question: String, now: Date = day(2026, 12, 20, 10)) -> Study {
        var draft = StudyDraft()
        draft.question = question
        return StudyStore.start(draft, in: context, now: now)
    }

    // MARK: - Logging

    @Test func aTapIsSavedAndCanBeUndone() throws {
        let study = start("When do I snack?")
        let entry = StudyStore.log(study, in: context, now: day(2026, 12, 20, 15))
        #expect(study.entries.map(\.id) == [entry.id])

        StudyStore.remove(entry, in: context)
        #expect(study.entries.isEmpty)
        #expect(try context.fetchCount(FetchDescriptor<StudyEntry>()) == 0)
    }

    @Test func aTimerSavesItsStartAndLength() throws {
        let study = start("How long do I read?")
        StudyStore.startTimer(study, in: context, now: day(2026, 12, 20, 20))
        StudyStore.startTimer(study, in: context, now: day(2026, 12, 20, 20, 10))   // ignored: already running
        let entry = try #require(StudyStore.stopTimer(study, in: context, now: day(2026, 12, 20, 20, 35)))
        #expect(entry.time == day(2026, 12, 20, 20))
        #expect(entry.duration == 2100.0)
        #expect(study.timerStartedAt == nil)
        #expect(StudyStore.stopTimer(study, in: context) == nil)
    }

    @Test func aTimerStoppedAtOnceLeavesNothing() {
        let study = start("How long do I read?")
        let now = day(2026, 12, 20, 20)
        StudyStore.startTimer(study, in: context, now: now)
        #expect(StudyStore.stopTimer(study, in: context, now: now.addingTimeInterval(0.4)) == nil)
        #expect(study.entries.isEmpty)
        #expect(study.timerStartedAt == nil)
    }

    // MARK: - The check

    @Test func aMissedOneLandsOnTheNightItHappened() {
        let study = start("When do I reach for my phone in bed?")
        let morning = day(2026, 12, 21, 8)
        let entry = StudyStore.addMissed(to: study, onDay: 0, atClockTimeOf: day(2026, 1, 1, 0, 30),
                                         in: context, now: morning)
        #expect(entry?.time == day(2026, 12, 21, 0, 30))
        #expect(entry?.addedLater == true)
        #expect(StudyProgress(study, now: morning).days[0].entries.count == 1)
    }

    @Test func aTimeThatHasNotComeYetIsRefused() {
        let study = start("When do I snack?")
        #expect(StudyStore.addMissed(to: study, onDay: 0, atClockTimeOf: day(2026, 1, 1, 23),
                                     in: context, now: day(2026, 12, 20, 21, 5)) == nil)
        #expect(study.entries.isEmpty)
    }

    @Test func oneCheckCoversEveryStudyThatIsDue() {
        let snack = start("When do I snack?"), phone = start("When do I use my phone in bed?")
        let morning = day(2026, 12, 21, 8)
        let due = StudyStore.due([snack, phone], now: morning)
        #expect(due.map { $0.when(now: morning) } == ["yesterday", "last night"])

        StudyStore.settle(snack, day: 0, in: context)
        StudyStore.settle(snack, day: 0, in: context)
        #expect(snack.checkedDays == [0])
        #expect(StudyStore.due([snack, phone], now: morning).map(\.study.id) == [phone.id])
        #expect(StudyProgress(snack, now: morning).days[0].state == .none)
    }

    // MARK: - Starting and ending

    @Test func runningStudiesGetDifferentColours() {
        let studies = (0..<3).map { start("Question \($0)?", now: day(2026, 12, 20, 10 + $0)) }
        #expect(Set(studies.map(\.colorIndex)).count == 3)
    }

    @Test func stoppingEarlyGivesAResultForTheDaysItRan() {
        let study = start("When do I snack?")
        StudyStore.log(study, in: context, now: day(2026, 12, 21, 15))
        let now = day(2026, 12, 23, 12)
        StudyStore.stop(study, in: context, now: now)
        let progress = StudyProgress(study, now: now)
        #expect(progress.isFinished)
        #expect(progress.length == 4)
        #expect(StudyStore.due([study], now: day(2026, 12, 23, 22)).isEmpty)
        #expect(StudyProgress(study, now: day(2027, 3, 1)).length == 4)
    }

    @Test func deletingAStudyRemovesItsEntriesOnly() throws {
        let snack = start("When do I snack?"), coffee = start("When do I want coffee?")
        StudyStore.log(snack, in: context)
        StudyStore.log(coffee, in: context)
        insertBlock(from: day(2026, 12, 20, 9), to: day(2026, 12, 20, 10), in: context)

        StudyStore.delete(snack, in: context)
        #expect(try context.fetch(FetchDescriptor<StudyEntry>()).map { $0.study?.id } == [coffee.id])
        #expect(try context.fetchCount(FetchDescriptor<TimeBlock>()) == 1)
    }

    @Test func aRepeatGetsAColourNoRunningStudyHas() {
        let studies = [start("When do I snack?"), start("When do I want coffee?")]
        let next = StudyStore.nextColor(after: studies, now: day(2026, 12, 20, 10))
        #expect(!studies.map(\.colorIndex).contains(next))
    }

    @Test func blankNamesAreIgnoredWhenEditing() {
        let study = start("When do I snack?")
        let name = study.name
        StudyStore.edit(study, name: "  ", buttonLabel: " Snack ", cue: "open the fridge ", in: context)
        #expect(study.name == name)
        #expect(study.buttonLabel == "Snack")
        #expect(study.cue == "open the fridge")
    }

    // MARK: - Reminders

    private final class Spy: NotificationScheduling {
        var pending: [String: UNNotificationRequest] = [:]
        func add(_ request: UNNotificationRequest) { pending[request.identifier] = request }
        func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
            identifiers.forEach { pending[$0] = nil }
        }
    }

    @Test func studiesCheckedTogetherShareOneReminder() {
        let now = day(2026, 12, 20, 10)
        let studies = [start("When do I snack?"), start("When do I want coffee?")]
        let reminders = StudyReminders.upcoming(for: studies, now: now)
        #expect(reminders.count == 14)
        #expect(reminders.first?.date == day(2026, 12, 20, 21))

        StudyStore.settle(studies[0], day: 0, in: context)
        #expect(StudyReminders.upcoming(for: studies, now: now).count == 14)
        StudyStore.settle(studies[1], day: 0, in: context)
        #expect(StudyReminders.upcoming(for: studies, now: now).first?.date == day(2026, 12, 21, 21))
    }

    @Test func schedulingReplacesOldRemindersAndLeavesOthersAlone() throws {
        let defaults = try #require(UserDefaults(suiteName: "StudyReminders"))
        defer { defaults.removePersistentDomain(forName: "StudyReminders") }
        let spy = Spy(), now = day(2026, 12, 20, 10)
        spy.add(UNNotificationRequest(identifier: "journal.evening.reflection", content: .init(), trigger: nil))

        let study = start("When do I use my phone in bed?")
        study.lengthDays = 21
        StudyReminders.schedule(StudyReminders.upcoming(for: [study], now: now), now: now, defaults: defaults, notifications: spy)
        #expect(spy.pending.count == 22)
        #expect(spy.pending.values.allSatisfy { !$0.content.body.contains(study.name) })

        // Nine days on, everything left over is still found and cleared.
        StudyReminders.schedule([], now: day(2026, 12, 29, 10), defaults: defaults, notifications: spy)
        #expect(spy.pending.keys.filter { $0.hasPrefix("study.") }.allSatisfy { !$0.contains("202701") })
        #expect(spy.pending["journal.evening.reflection"] != nil)

        defaults.set(false, forKey: "notificationsEnabled")
        StudyReminders.schedule(StudyReminders.upcoming(for: [study], now: now), now: now, defaults: defaults, notifications: spy)
        #expect(spy.pending.keys.allSatisfy { !$0.contains("202612") || !$0.hasPrefix("study.") })
    }

    // MARK: - The journal switch

    @Test func theJournalStaysOnForAnyoneWithEntries() throws {
        let defaults = try #require(UserDefaults(suiteName: "FullDayJournal"))
        defer { defaults.removePersistentDomain(forName: "FullDayJournal") }
        FullDayJournal.migrateDefaultIfNeeded(hasEntries: true, in: defaults)
        #expect(FullDayJournal.isEnabled(in: defaults))
        FullDayJournal.migrateDefaultIfNeeded(hasEntries: false, in: defaults)
        #expect(FullDayJournal.isEnabled(in: defaults))

        defaults.removeObject(forKey: FullDayJournal.key)
        FullDayJournal.migrateDefaultIfNeeded(hasEntries: false, in: defaults)
        #expect(!FullDayJournal.isEnabled(in: defaults))
    }
}
