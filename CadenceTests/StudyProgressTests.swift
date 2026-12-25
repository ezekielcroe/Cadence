//
//  StudyProgressTests.swift
//  CadenceTests
//
//  Days, patterns and results. The first study is the worked example from
//  the mockup, so its figures are known.
//

import Testing
import Foundation
@testable import Cadence

@MainActor
struct StudyProgressTests {

    private let us = Locale(identifier: "en_US")

    /// `hour` may pass 24, so (0, 24, 15) is 12:15 AM after the first night.
    private func moment(_ index: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        day(2026, 12, 20 + index + hour / 24, hour % 24, minute)
    }

    private func study(_ checkTime: StudyCheckTime, kind: StudyKind = .tap, aim: StudyAim = .findOut,
                       target: Int = 4, length: Int = 14, at times: [Date] = []) -> Study {
        let study = Study(question: "Q?", name: "N", buttonLabel: "B", kind: kind, aim: aim,
                          targetDays: target, lengthDays: length, checkTime: checkTime,
                          firstDayKey: 20261220, createdAt: day(2026, 12, 20, 9))
        study.entries = times.map { StudyEntry(time: $0) }
        return study
    }

    private func phoneInBed() -> Study {
        let study = study(.morning, at: [
            moment(0, 22, 50), moment(0, 23, 35), moment(1, 23, 10), moment(1, 23, 40),
            moment(3, 22, 55), moment(3, 23, 20), moment(3, 24, 15), moment(4, 23, 5), moment(4, 23, 45),
            moment(5, 22, 30), moment(5, 23, 20), moment(6, 24, 5), moment(6, 24, 50), moment(6, 25, 10),
            moment(7, 23, 0), moment(9, 23, 15), moment(9, 23, 50), moment(11, 24, 20), moment(11, 24, 45),
            moment(12, 23, 30), moment(12, 24, 10), moment(12, 24, 40), moment(13, 22, 45), moment(13, 23, 25),
        ])
        study.checkedDays = [2, 10]
        return study
    }

    // MARK: - The worked example

    @Test func theFinishedExampleMatchesTheMockup() {
        let progress = StudyProgress(phoneInBed(), now: moment(14, 13))
        #expect(progress.isFinished)
        #expect(progress.entryCount == 24)
        #expect(progress.peak == .init(hour: 23, entryCount: 12))
        #expect(progress.finding(locale: us) == "Most often between 11 PM and midnight")
        #expect(progress.days[2].state == .none)
        #expect(progress.days[8].state == .unchecked)

        let facts = progress.facts(cue: "", guess: "Mostly after midnight", buttonLabel: "")
        #expect(facts.map(\.text) == [
            "Mostly after midnight",
            "2.5 a night, against 1.6 on other nights.",
            "You logged or checked 13 of 14 nights. With 24 entries, treat this as a hint.",
        ])
    }

    @Test func theExamplePartWayThrough() {
        let study = phoneInBed()
        study.entries.removeAll { $0.time > moment(5, 22, 40) }
        let progress = StudyProgress(study, now: moment(5, 22, 41))
        #expect(!progress.isFinished)
        #expect(progress.placeText == "Night 6 of 14")
        #expect(progress.statusLine == "10 times so far")

        study.entries.append(StudyEntry(time: moment(5, 22, 41)))
        let after = StudyProgress(study, now: moment(5, 22, 41))
        #expect(after.reply(onDay: 5, locale: us) == "2nd tonight. 6 of 11 so far were between 11 PM and midnight.")
    }

    // MARK: - Days

    @Test func aNightRunsFromNoonToNoon() {
        let nights = StudyCalendar(study(.morning))
        #expect(nights.index(of: moment(1, 23)) == 1)
        #expect(nights.index(of: moment(1, 24, 15)) == 1)
        #expect(nights.index(of: moment(1, 35, 59)) == 1)
        #expect(nights.index(of: moment(2, 12)) == 2)
        #expect(nights.minutes(of: moment(1, 24, 15)) == 24 * 60 + 15)

        let days = StudyCalendar(study(.evening))
        #expect(days.index(of: moment(1, 24, 15)) == 2)
        #expect(days.minutes(of: moment(1, 24, 15)) == 15)
    }

    @Test func clockChangesDoNotMoveADay() {
        var london = Calendar(identifier: .gregorian)
        london.timeZone = TimeZone(identifier: "Europe/London")!
        func at(_ month: Int, _ date: Int, _ hour: Int) -> Date {
            london.date(from: DateComponents(year: 2026, month: month, day: date, hour: hour))!
        }
        // The clocks go forward on 29 March and back on 25 October.
        let spring = StudyCalendar(checkTime: .morning, firstDayKey: 20260328, length: 14, calendar: london)
        #expect(spring.index(of: at(3, 29, 11)) == 0)
        #expect(spring.index(of: at(3, 29, 12)) == 1)
        #expect(spring.checkMoment(forDay: 0) == at(3, 29, 8))
        let autumn = StudyCalendar(checkTime: .evening, firstDayKey: 20261024, length: 14, calendar: london)
        #expect(autumn.index(of: at(10, 25, 23)) == 1)
        #expect(autumn.index(of: at(10, 26, 0)) == 2)
    }

    @Test func theFirstDaySurvivesAMoveToAnotherTimeZone() {
        var singapore = Calendar(identifier: .gregorian), newYork = singapore
        singapore.timeZone = TimeZone(identifier: "Asia/Singapore")!
        newYork.timeZone = TimeZone(identifier: "America/New_York")!
        let key = StudyCalendar.key(for: singapore.date(from: DateComponents(year: 2026, month: 12, day: 20))!,
                                    calendar: singapore)
        #expect(key == 20261220)
        let parts = newYork.dateComponents([.year, .month, .day, .hour],
                                           from: StudyCalendar.date(fromKey: key, calendar: newYork))
        #expect([parts.year, parts.month, parts.day, parts.hour] == [2026, 12, 20, 0])
    }

    @Test func aNightStudySetUpInTheSmallHoursStartsWithThatNight() {
        #expect(StudyCalendar.firstDayKey(for: .morning, now: day(2026, 12, 21, 0, 30)) == 20261220)
        #expect(StudyCalendar.firstDayKey(for: .morning, now: day(2026, 12, 21, 9)) == 20261221)
        #expect(StudyCalendar.firstDayKey(for: .evening, now: day(2026, 12, 21, 0, 30)) == 20261221)
    }

    @Test func nothingLoggedOutsideTheStudyIsLost() {
        let study = study(.morning, length: 7, at: [moment(0, 10), moment(9, 23)])
        let progress = StudyProgress(study, now: moment(10, 13))
        #expect(progress.entryCount == 2)
        #expect(progress.days[0].entries.count == 1)
        #expect(progress.days[6].entries.count == 1)
    }

    // MARK: - Finishing

    @Test func aStudyEndsAfterItsLastDayOrItsLastCheck() {
        let study = study(.evening, length: 7)
        #expect(!StudyProgress(study, now: moment(6, 23)).isFinished)
        #expect(StudyProgress(study, now: moment(7, 0)).isFinished)
        study.checkedDays = [6]
        #expect(StudyProgress(study, now: moment(6, 21, 5)).isFinished)
    }

    @Test func aRunningTimerKeepsAStudyOpen() {
        let study = study(.evening, kind: .timer, length: 7)
        study.timerStartedAt = moment(6, 23, 30)
        #expect(!StudyProgress(study, now: moment(7, 0, 30)).isFinished)
    }

    // MARK: - Checks

    @Test func daytimeStudiesAreCheckedFromNineUntilTheNextNine() {
        let days = StudyCalendar(study(.evening))
        let created = day(2026, 12, 20, 9)
        func due(_ now: Date, checked: [Int] = []) -> Int? { days.dayToCheck(at: now, checked: checked, createdAt: created) }
        #expect(due(moment(0, 20, 59)) == nil)
        #expect(due(moment(0, 21)) == 0)
        #expect(due(moment(1, 8)) == 0)
        #expect(due(moment(1, 21)) == 1)
        #expect(due(moment(1, 21), checked: [1]) == nil)
        #expect(due(moment(14, 8)) == 13)
        #expect(due(moment(14, 21)) == nil)
    }

    @Test func nightStudiesAreCheckedTheNextMorning() {
        let nights = StudyCalendar(study(.morning))
        let created = day(2026, 12, 20, 9)
        func due(_ now: Date) -> Int? { nights.dayToCheck(at: now, checked: [], createdAt: created) }
        #expect(due(moment(0, 23)) == nil)
        #expect(due(moment(0, 25)) == nil)
        #expect(due(moment(0, 31)) == 0)
        #expect(due(moment(1, 23)) == 0)
    }

    @Test func aStudySetUpAfterNineDoesNotAskStraightAway() {
        let days = StudyCalendar(study(.evening))
        let created = day(2026, 12, 20, 22, 40)
        #expect(days.dayToCheck(at: day(2026, 12, 20, 22, 41), checked: [], createdAt: created) == nil)
        #expect(days.dayToCheck(at: day(2026, 12, 21, 8), checked: [], createdAt: created) == 0)
    }

    // MARK: - Wording

    @Test func nothingIsClaimedFromFewerThanFiveEntries() {
        let study = study(.evening, at: (0..<4).map { moment($0, 15) })
        #expect(StudyProgress(study, now: moment(5, 10)).finding() == "Too early for a pattern")
        #expect(StudyProgress(study, now: moment(14, 10)).finding() == "Too little to show a pattern")
        #expect(StudyProgress(self.study(.evening), now: moment(0, 10)).finding() == "Nothing logged yet")
    }

    @Test func aWeeklyAimIsAnsweredByTheWeek() {
        let times = [0, 1, 2, 3, 7, 8].map { moment($0, 19) }
        let more = study(.evening, aim: .more, target: 4, at: times)
        #expect(StudyProgress(more, now: moment(2, 20)).reply(onDay: 2) == "4th day this week, aiming for 4.")
        #expect(StudyProgress(more, now: moment(8, 20)).statusLine == "2 of 4 days this week")
        #expect(StudyProgress(more, now: moment(14, 10)).finding() == "1 of 2 weeks reached 4 days")

        let less = study(.evening, aim: .less, target: 2, at: times)
        #expect(StudyProgress(less, now: moment(14, 10)).finding() == "1 of 2 weeks stayed within 2 days")
    }

    @Test func aTimedStudyReportsHowOftenAndHowLong() {
        let study = study(.evening, kind: .timer)
        study.entries = [20, 30, 40, 50, 95].enumerated().map {
            StudyEntry(time: moment($0.offset, 9), duration: Double($0.element) * 60)
        }
        let progress = StudyProgress(study, now: moment(14, 10))
        #expect(progress.finding() == "On 5 of 14 days, usually 40 min")
        #expect(StudyText.duration(95 * 60) == "1h 35m")
    }

    /// The study starts on a Sunday, so day 6 is its only Saturday in the week.
    @Test func weekendsNeedTwoKnownDaysToCompare() {
        let week = study(.evening, length: 7, at: (1..<7).map { moment($0, 15) })
        #expect(StudyProgress(week, now: moment(8, 10)).weekendRates() == nil)

        week.checkedDays = [0]
        let rates = StudyProgress(week, now: moment(8, 10)).weekendRates()
        #expect(rates?.weekend == 0.5)
        #expect(rates?.other == 1)
    }

    @Test func aWeekendOrWeekWithNoneSaysSo() {
        func weekendFact(at days: [Int]) -> String? {
            let study = study(.evening, at: days.map { moment($0, 15) })
            study.checkedDays = Array(0..<14)
            return StudyProgress(study, now: moment(14, 10))
                .facts(cue: "", guess: "", buttonLabel: "").first { $0.title == "Weekends" }?.text
        }
        #expect(weekendFact(at: [1, 2, 3, 4, 5]) == "None, against 0.5 a day on other days.")
        #expect(weekendFact(at: [0, 0, 6, 7, 13]) == "1.2 a day, against none on other days.")
    }

    @Test func aChangeIsComparedWithTheStudyBefore() {
        let before = StudyProgress(phoneInBed(), now: moment(14, 13))
        let after = study(.morning, at: (0..<7).map { moment($0, 23) })
        after.checkedDays = Array(7..<14)
        let progress = StudyProgress(after, now: moment(14, 13))
        #expect(progress.finding(comparedWith: before) == "0.5 a night, down from 1.8")
        #expect(before.finding(comparedWith: progress) == "1.8 a night, up from 0.5")
        #expect(before.finding(comparedWith: before) == "1.8 a night, the same as before")

        let facts = progress.facts(cue: "", guess: "", buttonLabel: "", earlier: ("Phone in bed", before))
        #expect(facts.first?.title == "Compared with Phone in bed")
        #expect(facts.first?.text == "7 entries in 14 nights now, 24 entries in 13 nights before.")
    }

    @Test func aComparisonNeedsEnoughKnownDaysOnBothSides() {
        let before = StudyProgress(phoneInBed(), now: moment(14, 13))
        let short = StudyProgress(study(.morning, at: (0..<3).map { moment($0, 23) }), now: moment(14, 13))
        #expect(short.finding(comparedWith: before) == "Too little to show a pattern")
        #expect(!short.facts(cue: "", guess: "", buttonLabel: "", earlier: ("Phone in bed", before))
            .contains { $0.title.hasPrefix("Compared") })
    }

    @Test func hoursReadNaturallyInBothClocks() {
        #expect(StudyText.between(23, locale: us) == "between 11 PM and midnight")
        #expect(StudyText.between(24, locale: us) == "between midnight and 1 AM")
        #expect(StudyText.between(11, locale: us) == "between 11 AM and noon")
        #expect(StudyText.hour(15, locale: Locale(identifier: "de_DE")) == "15:00")
        #expect([1, 2, 3, 4, 11, 12, 13, 21, 22].map(StudyText.ordinal)
                == ["1st", "2nd", "3rd", "4th", "11th", "12th", "13th", "21st", "22nd"])
    }
}
