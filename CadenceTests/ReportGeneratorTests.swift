//
//  ReportGeneratorTests.swift
//  CadenceTests
//
//  The numbers on Insights.
//

import Testing
import Foundation
@testable import Cadence

@MainActor
struct ReportGeneratorTests {

    private let calendar = Calendar.current
    private var today: Date { calendar.startOfDay(for: Date()) }

    /// `daysAgo` at `hour`, lasting `hours`.
    private func block(_ name: String, daysAgo: Int, hour: Int, hours: Double, id: UUID = UUID()) -> TimeBlock {
        let base = calendar.date(byAdding: .day, value: -daysAgo, to: today)!
        let start = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: base)!
        let block = TimeBlock(activityID: id, activityName: name, activityColor: "#4CAF50",
                              activitySetID: nil, startTime: start)
        block.endTime = start.addingTimeInterval(hours * 3600)
        return block
    }

    private func yesterday(_ blocks: [TimeBlock], activities: [Activity] = []) -> ReportGenerator.Report {
        ReportGenerator().generateReport(for: .day, blocks: blocks, activities: activities)
    }

    @Test func yesterdayTotalsOnlyYesterday() {
        let report = yesterday([
            block("Work", daysAgo: 1, hour: 9, hours: 3),
            block("Walk", daysAgo: 1, hour: 13, hours: 1),
            block("Work", daysAgo: 2, hour: 9, hours: 7),
        ])
        #expect(report.totalDuration == 4 * 3600)
        #expect(report.activityBreakdown.map(\.name) == ["Work", "Walk"])
        #expect(report.activityBreakdown.map(\.percentage) == [0.75, 0.25])
    }

    @Test func yesterdayIsComparedWithTheAverageOfTheSevenDaysBefore() {
        let report = yesterday([
            block("Work", daysAgo: 1, hour: 9, hours: 2),
            block("Work", daysAgo: 3, hour: 9, hours: 7),
        ])
        #expect(report.comparisonToPrevious?.previousDuration == 3600)
    }

    // MARK: - Periods

    @Test func lastWeekIsTheCalendarWeekBeforeThisOne() {
        let now = day(2026, 12, 24, 22, 48)
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now)!.start
        let range = ReportGenerator.currentRange(for: .week, now: now)
        #expect(range.end == thisWeek)
        #expect(calendar.dateComponents([.day], from: range.start, to: range.end).day == 7)
    }

    @Test func monthRunsFromTheFirstUntilNow() {
        let now = day(2026, 12, 24, 22, 48)
        let range = ReportGenerator.currentRange(for: .month, now: now)
        #expect(range.start == day(2026, 12, 1))
        #expect(range.end == now)
    }

    @Test(arguments: ReportGenerator.ReportPeriod.allCases)
    func notesAndTotalsAreMadeFromTheSameEntries(period: ReportGenerator.ReportPeriod) {
        let blocks = (0..<45).map { block("Work", daysAgo: $0, hour: 0, hours: 0.001) }
        let report = ReportGenerator().generateReport(for: period, blocks: blocks, activities: [])
        #expect(ReportGenerator.blocks(blocks, in: period).count == report.totalBlocks)
    }

    // MARK: - Renaming

    @Test func renamingAnActivityKeepsItsHistoryTogether() {
        let id = UUID()
        let report = yesterday([
            block("Deep Work", daysAgo: 1, hour: 9, hours: 1, id: id),
            block("Focus", daysAgo: 1, hour: 11, hours: 2, id: id),
        ])
        #expect(report.activityBreakdown.map(\.name) == ["Focus"])
        #expect(report.activityBreakdown.map(\.duration) == [10_800])
    }

    @Test func aRenamedActivityUsesItsCurrentNameAndGoal() {
        let activity = Activity(name: "Focus", color: "#4CAF50", goal: .increase)
        let report = yesterday([block("Deep Work", daysAgo: 1, hour: 9, hours: 1, id: activity.id)],
                               activities: [activity])
        #expect(report.activityBreakdown.map(\.name) == ["Focus"])
        #expect(report.comparisonToPrevious?.activityChanges.first?.goal == .increase)
    }

    /// Deleting an activity and adding it again gives it a new identity.
    @Test func twoActivitiesWithTheSameNameStayOneRow() {
        let report = yesterday([
            block("Email", daysAgo: 1, hour: 9, hours: 1),
            block("Email", daysAgo: 1, hour: 11, hours: 1),
        ])
        #expect(report.activityBreakdown.map(\.duration) == [2 * 3600])
    }
}
