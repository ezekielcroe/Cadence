//
//  EntryEditingTests.swift
//  CadenceTests
//
//  Merging, splitting, and the checks made before an entry is saved.
//

import Testing
import Foundation
import SwiftData
@testable import Cadence

@MainActor
struct EntryEditingTests {

    let container: ModelContainer
    let writing: Activity
    var context: ModelContext { container.mainContext }

    init() throws {
        container = try makeInMemoryContainer()
        writing = Activity(name: "Writing", color: "#2196F3")
        container.mainContext.insert(writing)
        try container.mainContext.save()
    }

    @discardableResult
    private func entry(_ start: Date, _ end: Date) throws -> TimeBlock {
        let block = TimeBlock(activity: writing, startTime: start)
        block.endTime = end
        block.stopState = "stopped"
        context.insert(block)
        try context.save()
        return block
    }

    private func allBlocks() throws -> [TimeBlock] {
        try context.fetch(FetchDescriptor<TimeBlock>(sortBy: [SortDescriptor(\.startTime)]))
    }

    // MARK: - Merge

    @Test func mergeJoinsTimesPausesAndNotes() throws {
        let first = try entry(day(2026, 3, 10, 9), day(2026, 3, 10, 10))
        let second = try entry(day(2026, 3, 10, 10), day(2026, 3, 10, 12))
        second.pauseSpans = [PauseSpan(start: day(2026, 3, 10, 11), end: day(2026, 3, 10, 11, 15))]
        RemarkStore.addNote("one", toBlock: first.id, in: context)
        RemarkStore.addNote("two", toBlock: second.id, in: context)

        try TimeBlockEditor(modelContext: context).mergeBlocks([second, first], intoActivity: writing)

        let merged = try #require(try allBlocks().first)
        #expect(try allBlocks().count == 1)
        #expect(merged.startTime == day(2026, 3, 10, 9))
        #expect(merged.endTime == day(2026, 3, 10, 12))
        #expect(merged.duration == 165 * 60)
        #expect(RemarkStore.notes(forBlock: merged.id, in: context).count == 2)
    }

    @Test func entriesWithBlankTimeBetweenCannotBeMerged() throws {
        let first = try entry(day(2026, 3, 10, 9), day(2026, 3, 10, 10))
        let second = try entry(day(2026, 3, 10, 10, 5), day(2026, 3, 10, 12))
        #expect(!TimeBlockEditor(modelContext: context).canMerge([first, second]))
    }

    // MARK: - Split

    @Test func splitCutsAPauseThatCrossesTheSplitPoint() throws {
        let block = try entry(day(2026, 3, 10, 9), day(2026, 3, 10, 12))
        block.pauseSpans = [PauseSpan(start: day(2026, 3, 10, 9, 50), end: day(2026, 3, 10, 10, 20))]

        try TimeBlockEditor(modelContext: context).splitBlock(block, at: day(2026, 3, 10, 10))

        let parts = try allBlocks()
        #expect(parts.map(\.duration) == [50 * 60, 100 * 60])
    }

    @Test func notesFollowTheHalfTheyWereWrittenIn() throws {
        let block = try entry(day(2026, 3, 10, 9), day(2026, 3, 10, 12))
        RemarkStore.addNote("early", toBlock: block.id, in: context, now: day(2026, 3, 10, 9, 30))
        RemarkStore.addNote("late", toBlock: block.id, in: context, now: day(2026, 3, 10, 11))

        try TimeBlockEditor(modelContext: context).splitBlock(block, at: day(2026, 3, 10, 10))

        let parts = try allBlocks()
        #expect(RemarkStore.notes(forBlock: parts[0].id, in: context).map(\.text) == ["early"])
        #expect(RemarkStore.notes(forBlock: parts[1].id, in: context).map(\.text) == ["late"])
    }

    // MARK: - Checks before saving

    private func check(_ start: Date, _ end: Date) -> ValidationResult {
        let proposed = TimeBlock(activityID: UUID(), activityName: "New", activityColor: "#000000",
                                 activitySetID: nil, startTime: start)
        return ConflictDetector(modelContext: context).validateEdit(block: proposed, newStart: start, newEnd: end)
    }

    @Test func aFreeStretchHasNoConflicts() throws {
        try entry(day(2026, 3, 10, 9), day(2026, 3, 10, 10))
        #expect(check(day(2026, 3, 10, 10), day(2026, 3, 10, 11)).isValid)
    }

    @Test func endBeforeStartIsRefused() {
        let result = check(day(2026, 3, 10, 11), day(2026, 3, 10, 10))
        #expect(result.conflicts == [.endBeforeStart])
        #expect(!result.canProceedWithConfirmation)
    }

    @Test func anEntryOfNoLengthIsRefusedForOneReason() {
        #expect(check(day(2026, 3, 10, 10), day(2026, 3, 10, 10)).conflicts == [.endBeforeStart])
    }

    @Test func anEndInTheFutureIsRefused() {
        let result = check(Date().addingTimeInterval(-3600), Date().addingTimeInterval(600))
        #expect(result.conflicts == [.endsInFuture])
        #expect(!result.canProceedWithConfirmation)
    }

    @Test func addingByHandStartsWithTheHourUpToNow() {
        let now = day(2026, 3, 10, 22, 48).addingTimeInterval(20)
        let times = AddBlockSheet.defaultTimes(for: now, now: now)
        #expect(times.start == day(2026, 3, 10, 21, 48))
        #expect(times.end == day(2026, 3, 10, 22, 48))
    }

    @Test func addingToAPastDayKeepsTheChosenHour() {
        let times = AddBlockSheet.defaultTimes(for: day(2026, 2, 1, 9), now: day(2026, 3, 10, 12))
        #expect(times.start == day(2026, 2, 1, 9))
        #expect(times.end == day(2026, 2, 1, 10))
    }

    @Test func aPartialOverlapIsAWarning() throws {
        let other = try entry(day(2026, 3, 10, 9), day(2026, 3, 10, 10))
        let result = check(day(2026, 3, 10, 9, 30), day(2026, 3, 10, 11))
        #expect(result.conflicts == [.overlap(with: other, overlapMinutes: 30)])
        #expect(result.canProceedWithConfirmation)
    }

    @Test func coveringAWholeEntryNamesItAsReplaced() throws {
        let other = try entry(day(2026, 3, 10, 9), day(2026, 3, 10, 10))
        let result = check(day(2026, 3, 10, 8), day(2026, 3, 10, 11))
        #expect(result.conflicts == [.completeOverwrite(victims: [other])])
    }

    @Test func aPartialOverlapIsStillReportedBesideAReplacedEntry() throws {
        let covered = try entry(day(2026, 3, 10, 9), day(2026, 3, 10, 10))
        let partial = try entry(day(2026, 3, 10, 10), day(2026, 3, 10, 12))
        let result = check(day(2026, 3, 10, 8), day(2026, 3, 10, 11))
        #expect(result.conflicts == [.completeOverwrite(victims: [covered]),
                                     .overlap(with: partial, overlapMinutes: 60)])
        #expect(result.replacedBlocks == [covered])
    }

    @Test func aRunningTimerIsNeverReplaced() throws {
        let running = TimeBlock(activity: writing, startTime: Date().addingTimeInterval(-1800))
        context.insert(running)
        try context.save()
        let result = check(Date().addingTimeInterval(-3600), Date())
        #expect(result.replacedBlocks.isEmpty)
        #expect(result.conflicts == [.overlap(with: running, overlapMinutes: 30)])
    }
}
