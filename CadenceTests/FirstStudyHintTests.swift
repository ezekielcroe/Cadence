//
//  FirstStudyHintTests.swift
//  CadenceTests
//
//  The lines under a first study's button, and who sees the page about
//  what's changed.
//

import Testing
import Foundation
import SwiftData
@testable import Cadence

@MainActor
struct FirstStudyHintTests {

    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    private let twelveHour = Locale(identifier: "en_US")

    init() throws { container = try makeInMemoryContainer() }

    private func start(_ question: String = "When do I snack?", kind: StudyKind = .tap,
                       now: Date = day(2026, 12, 20, 10)) -> Study {
        var draft = StudyDraft()
        draft.question = question
        draft.kind = kind
        return StudyStore.start(draft, in: context, now: now)
    }

    private func hint(for study: Study, among studies: [Study]? = nil, at now: Date) -> FirstStudyHint? {
        FirstStudyHint.current(for: study, among: studies ?? [study], now: now, locale: twelveHour)
    }

    @Test func eachLineGoesOnceItHasBeenActedOn() {
        let study = start()
        #expect(hint(for: study, at: day(2026, 12, 20, 11)) == .logging(.tap))

        StudyStore.log(study, in: context, now: day(2026, 12, 20, 15))
        #expect(hint(for: study, at: day(2026, 12, 20, 15)) == .check(when: "Tonight at 9 PM"))
        // The check is waiting on its own card.
        #expect(hint(for: study, at: day(2026, 12, 20, 21, 5)) == nil)

        StudyStore.settle(study, day: 0, in: context)
        #expect(hint(for: study, at: day(2026, 12, 20, 21, 10)) == .prompts)
        #expect(hint(for: study, at: day(2026, 12, 21, 12)) == .prompts)

        StudyStore.settle(study, day: 1, in: context)
        #expect(hint(for: study, at: day(2026, 12, 21, 22)) == nil)
    }

    @Test func aPromptEndsTheHintAboutPrompts() {
        let study = start()
        StudyStore.log(study, in: context, now: day(2026, 12, 20, 15))
        StudyStore.settle(study, day: 0, in: context)
        StudyStore.save(.suggested(for: study), to: study, in: context)
        #expect(hint(for: study, at: day(2026, 12, 21, 12)) == nil)
    }

    @Test func undoingTheOnlyEntryBringsBackHowToLog() {
        let study = start()
        let entry = StudyStore.log(study, in: context, now: day(2026, 12, 20, 15))
        StudyStore.remove(entry, in: context)
        #expect(hint(for: study, at: day(2026, 12, 20, 15, 1)) == .logging(.tap))
    }

    @Test func aTimedStudySaysToTapTwice() throws {
        let study = start("How long do I read?", kind: .timer)
        let hint = try #require(hint(for: study, at: day(2026, 12, 20, 11)))
        #expect(hint.text == "Tap this when you start, and again when you stop.")
    }

    @Test func theCheckIsNamedByWhenItComes() {
        let late = start(now: day(2026, 12, 20, 22))
        StudyStore.log(late, in: context, now: day(2026, 12, 20, 22, 5))
        #expect(hint(for: late, at: day(2026, 12, 20, 22, 6)) == .check(when: "Tomorrow at 9 PM"))

        let nights = start("When do I reach for my phone in bed?", now: day(2026, 12, 20, 22))
        #expect(nights.checkTime == .morning)
        StudyStore.log(nights, in: context, now: day(2026, 12, 20, 23))
        #expect(hint(for: nights, at: day(2026, 12, 20, 23)) == .check(when: "Tomorrow at 8 AM"))
        #expect(hint(for: nights, at: day(2026, 12, 21, 1)) == .check(when: "This morning at 8 AM"))
    }

    @Test func onlyTheFirstStudyHasHints() {
        let first = start(now: day(2026, 12, 1, 10))
        let second = start("When do I read?", now: day(2026, 12, 20, 10))
        #expect(hint(for: second, among: [first, second], at: day(2026, 12, 20, 11)) == nil)
        #expect(hint(for: first, among: [first, second], at: day(2026, 12, 1, 11)) == .logging(.tap))
    }
}

struct WhatsChangedTests {

    private func isWaiting(hasEntries: Bool, journalAlreadySet: Bool) throws -> Bool {
        let name = "WhatsChanged-\(hasEntries)-\(journalAlreadySet)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        if journalAlreadySet { defaults.set(true, forKey: FullDayJournal.key) }
        FullDayJournal.migrateDefaultIfNeeded(hasEntries: hasEntries, in: defaults)
        return defaults.bool(forKey: WhatsChanged.key)
    }

    @Test func isShownOnlyAfterAnUpdateFromBeforeStudies() throws {
        #expect(try isWaiting(hasEntries: true, journalAlreadySet: false))
        #expect(try !isWaiting(hasEntries: false, journalAlreadySet: false))
        #expect(try !isWaiting(hasEntries: true, journalAlreadySet: true))
    }

    @Test func staysAwayOnceClosed() throws {
        let defaults = try #require(UserDefaults(suiteName: "WhatsChangedClosed"))
        defer { defaults.removePersistentDomain(forName: "WhatsChangedClosed") }
        FullDayJournal.migrateDefaultIfNeeded(hasEntries: true, in: defaults)
        defaults.set(false, forKey: WhatsChanged.key)
        FullDayJournal.migrateDefaultIfNeeded(hasEntries: true, in: defaults)
        #expect(!defaults.bool(forKey: WhatsChanged.key))
    }
}
