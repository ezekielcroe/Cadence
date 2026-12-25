//
//  BackupTests.swift
//  CadenceTests
//
//  A backup has to bring back everything it says it does.
//

import Testing
import Foundation
import SwiftData
@testable import Cadence

@MainActor
struct BackupTests {

    let source: ModelContainer
    let target: ModelContainer

    init() throws {
        source = try makeInMemoryContainer()
        target = try makeInMemoryContainer()
    }

    /// Backs up `source` and restores the file into the empty `target`.
    private func roundTrip() throws {
        try source.mainContext.save()
        let url = try DataArchiveManager(modelContext: source.mainContext).createArchive()
        defer { try? FileManager.default.removeItem(at: url) }
        _ = try DataArchiveManager(modelContext: target.mainContext).restoreFromArchive(url: url)
    }

    @Test func entriesNotesSetsAndReflectionsComeBack() throws {
        let set = ActivitySet(name: "Home", isActive: true)
        let reading = Activity(name: "Reading", color: "#2196F3", emoji: "📚", goal: .increase)
        source.mainContext.insert(set)
        source.mainContext.insert(reading)
        set.activities = [reading]
        let block = TimeBlock(activity: reading, startTime: day(2026, 3, 10, 9))
        block.endTime = day(2026, 3, 10, 10)
        source.mainContext.insert(block)
        source.mainContext.insert(Remark(timeBlockID: block.id, text: "Chapter one #book"))
        source.mainContext.insert(DayNote(date: day(2026, 3, 10), intention: "Read", reflection: "Did"))

        try roundTrip()

        let context = target.mainContext
        let restored = try #require(try context.fetch(FetchDescriptor<TimeBlock>()).first)
        #expect(restored.id == block.id)
        #expect(restored.duration == 3600)
        let activity = try #require(try context.fetch(FetchDescriptor<Activity>()).first)
        #expect(activity.goal == .increase)
        #expect(activity.sets.map(\.name) == ["Home"])
        #expect(try context.fetch(FetchDescriptor<Remark>()).first?.tags == ["book"])
        #expect(try context.fetch(FetchDescriptor<DayNote>()).first?.reflection == "Did")
    }

    @Test func pausesComeBack() throws {
        let block = insertBlock(from: day(2026, 3, 10, 9), to: day(2026, 3, 10, 11), in: source.mainContext)
        block.pauseSpans = [PauseSpan(start: day(2026, 3, 10, 9, 30), end: day(2026, 3, 10, 10))]
        block.pauseCount = 1

        try roundTrip()

        let restored = try #require(try target.mainContext.fetch(FetchDescriptor<TimeBlock>()).first)
        #expect(restored.duration == 90 * 60)
    }

    @Test func goalsComeBack() throws {
        let block = insertBlock(from: day(2026, 3, 10, 9), to: day(2026, 3, 10, 10), in: source.mainContext)
        block.targetDuration = 1800

        try roundTrip()

        let restored = try #require(try target.mainContext.fetch(FetchDescriptor<TimeBlock>()).first)
        #expect(restored.targetDuration == 1800)
    }

    @Test func schedulesComeBack() throws {
        source.mainContext.insert(TimeBlockRule(name: "Work Hours", startTime: day(2026, 1, 1, 9),
                                                endTime: day(2026, 1, 1, 17), linkedSetID: UUID(),
                                                daysOfWeek: [2, 3]))
        try roundTrip()
        let restored = try target.mainContext.fetch(FetchDescriptor<TimeBlockRule>())
        #expect(restored.map(\.name) == ["Work Hours"])
        #expect(restored.first?.daysOfWeek == [2, 3])
    }

    @Test func studiesComeBackWithTheirEntries() throws {
        var draft = StudyDraft()
        draft.question = "How long do I read in bed?"
        draft.guess = "Not long"
        draft.prompts = [StudyPrompt(trigger: .hours(PromptWindow(start: 22 * 60, end: 0))),
                         StudyPrompt(trigger: .use(PromptUse(apps: Data([1, 2]), minutes: 20)), isSilent: true),
                         StudyPrompt(trigger: .event(PromptEvent(minutes: 5, calendars: ["home"]))),
                         StudyPrompt(trigger: .steps(8000), limits: PromptLimits(days: [2, 3]))]
        let study = StudyStore.start(draft, in: source.mainContext, now: day(2026, 12, 20, 10))
        StudyStore.startTimer(study, in: source.mainContext, now: day(2026, 12, 20, 22))
        StudyStore.stopTimer(study, in: source.mainContext, now: day(2026, 12, 20, 22, 25))
        StudyStore.settle(study, day: 0, in: source.mainContext)
        StudyStore.startTimer(study, in: source.mainContext, now: day(2026, 12, 21, 22))

        let url = try DataArchiveManager(modelContext: source.mainContext).createArchive()
        defer { try? FileManager.default.removeItem(at: url) }
        let first = try DataArchiveManager(modelContext: target.mainContext).restoreFromArchive(url: url)
        let second = try DataArchiveManager(modelContext: target.mainContext).restoreFromArchive(url: url)
        #expect(first.records == 2)          // the study and its one entry
        #expect(!first.hasJournal)
        #expect(second.records == 0)

        let restored = try target.mainContext.fetch(FetchDescriptor<Study>())
        #expect(restored.count == 1)
        let copy = try #require(restored.first)
        #expect(copy.id == study.id)
        #expect(copy.kind == .timer)
        #expect(copy.checkTime == .morning)
        #expect(copy.guess == "Not long")
        // Chosen apps and calendars mean nothing on another device, so
        // they're asked for again.
        #expect(copy.prompts.map(\.id) == study.prompts.map(\.id))
        #expect(copy.prompts.map(\.isReady) == [true, false, false, true])
        #expect(copy.prompts[3] == study.prompts[3])
        #expect(copy.prompts[1].use?.minutes == 20)
        #expect(copy.checkedDays == [0])
        #expect(copy.timerStartedAt == day(2026, 12, 21, 22))
        #expect(copy.entries.map(\.duration) == [25 * 60])
        #expect(StudyProgress(copy, now: day(2026, 12, 22, 9)) == StudyProgress(study, now: day(2026, 12, 22, 9)))
    }

    @Test func aPausedTimerComesBackPaused() throws {
        let block = TimeBlock(activityID: UUID(), activityName: "Live", activityColor: "#000000",
                              activitySetID: nil, startTime: Date().addingTimeInterval(-3600))
        block.beginPause(at: Date().addingTimeInterval(-600))
        source.mainContext.insert(block)

        try roundTrip()

        let restored = try #require(try target.mainContext.fetch(FetchDescriptor<TimeBlock>()).first)
        #expect(restored.isPaused)
        #expect(restored.pauseStartTime != nil)
    }

    @Test func backupsMadeBeforePausesWereIncludedStillRestore() throws {
        insertBlock(from: day(2026, 3, 10, 9), to: day(2026, 3, 10, 11), in: source.mainContext)
        let url = try DataArchiveManager(modelContext: source.mainContext).createArchive()
        defer { try? FileManager.default.removeItem(at: url) }

        // Strip the keys a 4.0 file doesn't have.
        var json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        json["schedules"] = nil
        var blocks = try #require(json["timeBlocks"] as? [[String: Any]])
        for i in blocks.indices { blocks[i]["pauseSpans"] = nil; blocks[i]["targetDuration"] = nil }
        json["timeBlocks"] = blocks
        try JSONSerialization.data(withJSONObject: json).write(to: url)

        let restored = try DataArchiveManager(modelContext: target.mainContext).restoreFromArchive(url: url)
        #expect(restored.records == 1)
        #expect(restored.hasJournal)
    }

    // MARK: - Deleting old records

    @Test func anArchiveOfOldRecordsHoldsOnlyThose() throws {
        let context = source.mainContext
        let old = insertBlock(from: day(2026, 1, 10, 9), to: day(2026, 1, 10, 10), in: context)
        insertBlock(from: day(2026, 3, 10, 9), to: day(2026, 3, 10, 10), in: context)

        let url = try DataArchiveManager(modelContext: context).createArchive(olderThan: day(2026, 2, 1))
        defer { try? FileManager.default.removeItem(at: url) }
        _ = try DataArchiveManager(modelContext: target.mainContext).restoreFromArchive(url: url)

        #expect(try target.mainContext.fetch(FetchDescriptor<TimeBlock>()).map(\.id) == [old.id])
    }

    @Test func pruneRemovesOldEntriesWithTheirNotesAndKeepsNewerOnes() throws {
        let context = source.mainContext
        let old = insertBlock(from: day(2026, 1, 10, 9), to: day(2026, 1, 10, 10), in: context)
        let new = insertBlock(from: day(2026, 3, 10, 9), to: day(2026, 3, 10, 10), in: context)
        RemarkStore.addNote("old", toBlock: old.id, in: context)
        RemarkStore.addNote("new", toBlock: new.id, in: context)

        let deleted = try DataArchiveManager(modelContext: context).deleteRecords(olderThan: day(2026, 2, 1))

        #expect(deleted == 1)
        #expect(try context.fetch(FetchDescriptor<TimeBlock>()).map(\.id) == [new.id])
        #expect(try context.fetch(FetchDescriptor<Remark>()).map(\.text) == ["new"])
    }

    @Test func pruneNeverRemovesARunningTimer() throws {
        let context = source.mainContext
        context.insert(TimeBlock(activityID: UUID(), activityName: "Live", activityColor: "#000000",
                                 activitySetID: nil, startTime: day(2026, 1, 10, 9)))
        try context.save()

        _ = try DataArchiveManager(modelContext: context).deleteRecords(olderThan: day(2026, 2, 1))

        let remaining = try context.fetchCount(FetchDescriptor<TimeBlock>())
        #expect(remaining == 1)
    }

    // MARK: - CSV

    @Test func csvQuotesTextThatWouldBreakTheTable() throws {
        let block = insertBlock(named: "Calls, client", from: day(2026, 3, 10, 9), to: day(2026, 3, 10, 10),
                                in: source.mainContext)
        let note = Remark(timeBlockID: block.id, text: "Said \"yes\" #win", timestamp: day(2026, 3, 10, 9, 30))
        let lines = CSVExporter().exportRemarks([note], blocks: [block]).split(separator: "\n")
        #expect(lines[1] == "2026-03-10 09:30:00,\"Calls, client\",\"Said \"\"yes\"\" #win\",#win")
    }
}
