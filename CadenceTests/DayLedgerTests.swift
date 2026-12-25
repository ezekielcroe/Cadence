//
//  DayLedgerTests.swift
//  CadenceTests
//
//  The day math every screen reads from: clipping, pauses and blank time.
//

import Testing
import Foundation
@testable import Cadence

@MainActor
struct DayLedgerTests {

    private let allDay = TrackingWindow(isEnabled: false, startMinutes: 0, endMinutes: 0, weekdays: [])

    private func block(_ name: String, _ start: Date, _ end: Date?, id: UUID = UUID()) -> TimeBlock {
        let block = TimeBlock(activityID: id, activityName: name, activityColor: "#4CAF50",
                              activitySetID: nil, startTime: start)
        block.endTime = end
        return block
    }

    private func ledger(_ date: Date, _ blocks: [TimeBlock], window: TrackingWindow? = nil) -> DayLedger {
        LedgerBuilder.makeLedger(for: date, blocks: blocks, now: day(2026, 3, 20), window: window ?? allDay)
    }

    @Test func anOvernightEntryIsSharedBetweenItsTwoDays() {
        let sleep = block("Sleep", day(2026, 3, 10, 22), day(2026, 3, 11, 6))
        #expect(ledger(day(2026, 3, 10), [sleep]).trackedDuration == 2 * 3600)
        #expect(ledger(day(2026, 3, 11), [sleep]).trackedDuration == 6 * 3600)
    }

    @Test func pausesAreTakenOffTheDayTheyHappenedOn() {
        let sleep = block("Sleep", day(2026, 3, 10, 22), day(2026, 3, 11, 6))
        sleep.pauseSpans = [PauseSpan(start: day(2026, 3, 11, 2), end: day(2026, 3, 11, 3))]
        #expect(ledger(day(2026, 3, 10), [sleep]).trackedDuration == 2 * 3600)
        #expect(ledger(day(2026, 3, 11), [sleep]).trackedDuration == 5 * 3600)
    }

    @Test func blankTimeIsEverythingInsideTheWindowThatIsNotLogged() {
        let window = TrackingWindow(isEnabled: true, startMinutes: 9 * 60, endMinutes: 17 * 60, weekdays: [])
        let work = block("Work", day(2026, 3, 10, 10), day(2026, 3, 10, 12))
        let gaps = ledger(day(2026, 3, 10), [work], window: window).gaps
        #expect(gaps.map(\.start) == [day(2026, 3, 10, 9), day(2026, 3, 10, 12)])
        #expect(gaps.map(\.end) == [day(2026, 3, 10, 10), day(2026, 3, 10, 17)])
    }

    @Test func renamingAnActivityKeepsItsHistoryTogether() {
        let id = UUID()
        let old = block("Deep Work", day(2026, 3, 10, 9), day(2026, 3, 10, 10), id: id)
        let new = block("Focus", day(2026, 3, 10, 11), day(2026, 3, 10, 13), id: id)
        #expect(ledger(day(2026, 3, 10), [old, new]).activityDurations == ["Focus": 3 * 3600])
    }

    /// Records today's behaviour, which is an open question in
    /// deslopify-report.md: an hour covered by two entries is added twice.
    @Test func overlappingEntriesAreEachAddedInFull() {
        let a = block("Cooking", day(2026, 3, 10, 18), day(2026, 3, 10, 20))
        let b = block("Podcast", day(2026, 3, 10, 19), day(2026, 3, 10, 20))
        #expect(ledger(day(2026, 3, 10), [a, b]).trackedDuration == 3 * 3600)
    }
}
