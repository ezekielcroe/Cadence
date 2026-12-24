//
//  ScheduleTests.swift
//  CadenceTests
//
//  When a schedule applies.
//

import Testing
import Foundation
@testable import Cadence

@MainActor
struct ScheduleTests {

    // 13 March 2026 is a Friday (weekday 6).
    private func schedule(_ start: Int, _ end: Int, days: [Int] = []) -> TimeBlockRule {
        TimeBlockRule(name: "Test", startTime: day(2026, 1, 1, start), endTime: day(2026, 1, 1, end),
                      linkedSetID: nil, daysOfWeek: days)
    }

    @Test func appliesFromItsStartUpToItsEnd() {
        let work = schedule(9, 17)
        #expect(!work.isActive(at: day(2026, 3, 13, 8, 59)))
        #expect(work.isActive(at: day(2026, 3, 13, 9)))
        #expect(work.isActive(at: day(2026, 3, 13, 16, 59)))
        #expect(!work.isActive(at: day(2026, 3, 13, 17)))
    }

    @Test func appliesOnlyOnItsDays() {
        let friday = schedule(9, 17, days: [6])
        #expect(friday.isActive(at: day(2026, 3, 13, 10)))
        #expect(!friday.isActive(at: day(2026, 3, 14, 10)))
    }

    @Test func anOvernightScheduleRunsIntoTheNextMorning() {
        let fridayNight = schedule(22, 6, days: [6])
        #expect(fridayNight.isActive(at: day(2026, 3, 13, 23)))
        #expect(fridayNight.isActive(at: day(2026, 3, 14, 2)))
        #expect(!fridayNight.isActive(at: day(2026, 3, 13, 2)))
        #expect(!fridayNight.isActive(at: day(2026, 3, 14, 23)))
    }

    @Test func aScheduleThatIsOffNeverApplies() {
        let work = schedule(9, 17)
        work.isEnabled = false
        #expect(!work.isActive(at: day(2026, 3, 13, 10)))
    }
}
