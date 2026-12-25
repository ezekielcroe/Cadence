//
//  TimesheetExportTests.swift
//  CadenceTests
//

import Testing
import Foundation
@testable import Cadence

@MainActor
struct TimesheetExportTests {

    @Test func theEndDateRunsFromTheStartUntilNow() {
        let dates = TimesheetExportView.endDates(from: day(2026, 12, 18), now: day(2026, 12, 24, 23))
        #expect(dates == day(2026, 12, 18)...day(2026, 12, 24, 23))
    }

    /// A start after now used to crash the app.
    @Test func aStartInTheFutureStillGivesAnEndDate() {
        let now = day(2026, 12, 24, 23)
        #expect(TimesheetExportView.endDates(from: day(2026, 12, 31), now: now) == now...now)
    }
}
