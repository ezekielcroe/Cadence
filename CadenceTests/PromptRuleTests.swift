//
//  PromptRuleTests.swift
//  CadenceTests
//
//  When a prompt goes off, alone and with its conditions combined.
//

import Foundation
import Testing
@testable import Cadence

@MainActor
struct PromptRuleTests {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Singapore")!
        return calendar
    }()

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private let evening = PromptWindow(start: 22 * 60, end: 0)
    private let home = PromptPlace(name: "Home", latitude: 1.3, longitude: 103.8)

    // MARK: - Hours

    @Test func aWindowPastMidnightBelongsToTheEveningItOpened() {
        let late = PromptWindow(start: 22 * 60, end: 60)
        let night = DateInterval(start: at(10, 22), end: at(11, 1))
        #expect(late.length == 180)
        #expect(late.occurrence(containing: at(10, 23), calendar: calendar) == night)
        #expect(late.occurrence(containing: at(11, 0, 30), calendar: calendar) == night)
        #expect(late.occurrence(containing: at(11, 1), calendar: calendar) == nil)
        #expect(late.occurrence(containing: at(10, 21, 59), calendar: calendar) == nil)
    }

    @Test func openingsStopWithTheStudy() {
        let openings = evening.occurrences(from: at(10, 22, 5), before: at(13, 0), calendar: calendar)
        #expect(openings.map(\.start) == [at(10, 22), at(11, 22), at(12, 22)])
    }

    // MARK: - What a prompt can do

    private func canBeSilent(_ trigger: PromptTrigger, isTimed: Bool = false) -> Bool {
        StudyPrompt(trigger: trigger).canBeSilent(isTimed: isTimed)
    }

    @Test func aClockACalendarOrAnotherEntryCannotLogSilently() {
        let day = PromptWindow(start: 540, end: 1260)
        for trigger in [.hours(evening), .random(PromptRandom(hours: day)), .every(PromptRepeat(hours: day)),
                        .nothingLogged(by: 1260), .logged(PromptFollowUp()), .event(PromptEvent())] as [PromptTrigger] {
            #expect(!canBeSilent(trigger))
        }
        for trigger in [.place(home), .visit(.arriving), .use(PromptUse()), .workout, .wakeUp, .steps(8000)] as [PromptTrigger] {
            #expect(canBeSilent(trigger))
        }
    }

    @Test func aTimedStudyNeedsALengthToLogSilently() {
        for trigger in [.use(PromptUse()), .visit(.leaving), .workout, .wakeUp] as [PromptTrigger] {
            #expect(canBeSilent(trigger, isTimed: true))
        }
        for trigger in [.place(home), .visit(.arriving), .steps(8000)] as [PromptTrigger] {
            #expect(!canBeSilent(trigger, isTimed: true))
        }
        #expect(!StudyPrompt(trigger: .place(home), isSilent: true).settled(isTimed: true).isSilent)
    }

    @Test func aPromptWaitsUntilEverythingIsChosen() {
        #expect(!StudyPrompt(trigger: .use(PromptUse(apps: Data()))).isReady)
        #expect(StudyPrompt(trigger: .use(PromptUse(apps: nil))).isReady)
        #expect(!StudyPrompt(trigger: .place(.unset)).isReady)
        #expect(!StudyPrompt(trigger: .event(PromptEvent(calendars: []))).isReady)
        #expect(!StudyPrompt(trigger: .workout, limits: PromptLimits(days: [])).isReady)
        #expect(!StudyPrompt(trigger: .workout, limits: PromptLimits(place: .unset)).isReady)
    }

    @Test func aPromptThatCouldNeverHappenIsNotReady() {
        let short = PromptWindow(start: 600, end: 630)
        #expect(!StudyPrompt(trigger: .use(PromptUse(minutes: 45)), limits: PromptLimits(hours: short)).isReady)
        #expect(!StudyPrompt(trigger: .random(PromptRandom(times: 3, hours: short))).isReady)
        #expect(StudyPrompt(trigger: .random(PromptRandom(times: 2, hours: short))).isReady)
        // Every half hour from 9 to 9 is 24 a day.
        let day = PromptWindow(start: 540, end: 1260)
        #expect(!StudyPrompt(trigger: .every(PromptRepeat(minutes: 30, hours: day))).isReady)
        #expect(StudyPrompt(trigger: .every(PromptRepeat(minutes: 60, hours: day))).isReady)
    }

    @Test func everythingThatIsNotReadySaysWhy() {
        let day = PromptWindow(start: 540, end: 1260)
        let prompts: [StudyPrompt] = [
            StudyPrompt(trigger: .use(PromptUse(apps: Data()))), StudyPrompt(trigger: .place(.unset)),
            StudyPrompt(trigger: .event(PromptEvent(calendars: []))),
            StudyPrompt(trigger: .every(PromptRepeat(minutes: 30, hours: day))),
            StudyPrompt(trigger: .workout, limits: PromptLimits(days: [])),
            StudyPrompt(trigger: .workout, limits: PromptLimits(place: .unset)),
            StudyPrompt(trigger: .use(PromptUse(minutes: 45)), limits: PromptLimits(hours: PromptWindow(start: 600, end: 630))),
        ]
        for prompt in prompts { #expect(!prompt.isReady && prompt.missing != nil) }
        for kind in PromptTrigger.Kind.allCases where kind != .place {
            let prompt = StudyPrompt(trigger: kind.starting(hours: evening))
            #expect(prompt.isReady && prompt.missing == nil)
        }
    }

    @Test func limitsThatNoLongerApplyAreDropped() {
        let limits = PromptLimits(days: Set(1...7), hours: evening, place: home)
        #expect(StudyPrompt(trigger: .hours(evening), limits: limits).settled(isTimed: false).limits == PromptLimits(place: home))
        #expect(StudyPrompt(trigger: .visit(.leaving), limits: limits).settled(isTimed: false).limits == PromptLimits(hours: evening))
        #expect(StudyPrompt(trigger: .workout, limits: limits).settled(isTimed: false).limits
                == PromptLimits(hours: evening, place: home))
    }

    @Test func aNightBelongsToTheDayItOpened() {
        // 10 December 2026 is a Thursday, the 5th day of the week.
        let late = StudyPrompt(trigger: .use(PromptUse()), limits: PromptLimits(days: [5], hours: PromptWindow(start: 1320, end: 60)))
        #expect(late.period(at: at(10, 23), calendar: calendar) != nil)
        #expect(late.period(at: at(11, 0, 30), calendar: calendar) != nil)
        #expect(late.period(at: at(11, 23), calendar: calendar) == nil)
    }

    // MARK: - One condition

    private func fires(_ prompt: StudyPrompt, _ signal: PromptSignal, _ state: PromptState, _ now: Date) -> Bool {
        PromptDecision.shouldFire(prompt, on: signal, state: state, now: now, calendar: calendar)
    }

    @Test func arrivingAndLeavingAreDifferent() {
        var leaving = home
        leaving.moment = .leaving
        #expect(fires(StudyPrompt(trigger: .place(home)), .placeChanged, PromptState(isInside: true), at(10, 9)))
        #expect(!fires(StudyPrompt(trigger: .place(home)), .placeChanged, PromptState(isInside: false), at(10, 9)))
        #expect(fires(StudyPrompt(trigger: .place(leaving)), .placeChanged, PromptState(isInside: false), at(10, 9)))
        #expect(!fires(StudyPrompt(trigger: .place(leaving)), .placeChanged, PromptState(isInside: true), at(10, 9)))
    }

    @Test func aPlaceWaitsAnHourBeforeAskingAgain() {
        let prompt = StudyPrompt(trigger: .place(home))
        let state = PromptState(isInside: true, lastFired: at(10, 9))
        #expect(!fires(prompt, .placeChanged, state, at(10, 9, 59)))
        #expect(fires(prompt, .placeChanged, state, at(10, 10)))
    }

    @Test func phoneUseGoesOffOncePerDay() {
        let prompt = StudyPrompt(trigger: .use(PromptUse(minutes: 10)))
        #expect(fires(prompt, .useReached, PromptState(useReached: at(10, 0)), at(10, 9)))
        #expect(!fires(prompt, .useReached, PromptState(useReached: at(10, 0), lastFired: at(10, 8)), at(10, 9)))
        #expect(fires(prompt, .useReached, PromptState(useReached: at(11, 0), lastFired: at(10, 8)), at(11, 9)))
    }

    // MARK: - Combined

    @Test func allThreeMustHoldInAnyOrder() {
        let prompt = StudyPrompt(trigger: .use(PromptUse(minutes: 10)), limits: PromptLimits(hours: evening, place: home))
        let opened = at(10, 22)
        // Use reached at home, in hours.
        #expect(fires(prompt, .useReached, PromptState(isInside: true, useReached: opened), at(10, 22, 30)))
        // Use reached while out, then arriving home.
        #expect(!fires(prompt, .useReached, PromptState(isInside: false, useReached: opened), at(10, 22, 30)))
        #expect(fires(prompt, .placeChanged, PromptState(isInside: true, useReached: opened), at(10, 22, 50)))
        // Home, but the use belongs to last night.
        #expect(!fires(prompt, .placeChanged, PromptState(isInside: true, useReached: at(9, 22)), at(10, 22, 50)))
        // Everything else, outside its hours.
        #expect(!fires(prompt, .useReached, PromptState(isInside: true, useReached: opened), at(10, 21)))
        // Once a night.
        #expect(!fires(prompt, .placeChanged,
                       PromptState(isInside: true, useReached: opened, lastFired: at(10, 22, 30)), at(10, 23)))
    }

    @Test func anUnknownPlaceIsNotAssumed() {
        let prompt = StudyPrompt(trigger: .use(PromptUse(minutes: 10)), limits: PromptLimits(place: home))
        #expect(!fires(prompt, .useReached, PromptState(isInside: nil, useReached: at(10, 0)), at(10, 9)))
    }

    @Test func useReportedTooSoonIsIgnored() {
        let use = PromptUse(minutes: 10)
        let opened = at(10, 22)
        #expect(!PromptDecision.isPlausible(use, periodStart: opened, watchedSince: nil, now: at(10, 22, 2)))
        #expect(PromptDecision.isPlausible(use, periodStart: opened, watchedSince: nil, now: at(10, 22, 10)))
        // Set up part way through its hours.
        #expect(!PromptDecision.isPlausible(use, periodStart: opened, watchedSince: at(10, 22, 30), now: at(10, 22, 35)))
        #expect(PromptDecision.isPlausible(use, periodStart: opened, watchedSince: at(9, 8), now: at(10, 22, 12)))
    }
}

// MARK: - Running them

@MainActor
struct PromptRunnerTests {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Singapore")!
        return calendar
    }()

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func makeMemory() -> PromptMemory {
        let name = UUID().uuidString
        return PromptMemory(defaults: UserDefaults(suiteName: name)!,
                            directory: URL.temporaryDirectory.appending(path: name))
    }

    private func planned(_ prompt: StudyPrompt, isTimed: Bool = false) -> PlannedPrompt {
        PlannedPrompt(prompt: prompt, studyID: UUID(), studyName: "Phone in bed", buttonLabel: "Used my phone",
                      isTimed: isTimed, endsAt: at(20, 0))
    }

    private func runner(_ planned: PlannedPrompt, _ memory: PromptMemory) -> PromptRunner {
        PromptRunner(plan: PromptPlan(prompts: [planned]), memory: memory, calendar: calendar)
    }

    private let home = PromptPlace(name: "Home", latitude: 1.3, longitude: 103.8)

    @Test func beingThereAlreadyIsNotArriving() {
        let memory = makeMemory(), planned = planned(StudyPrompt(trigger: .place(home)))
        let runner = runner(planned, memory)
        runner.placeFound(planned.id, isInside: true)
        #expect(runner.placeCrossed(planned.id, isInside: true, now: at(10, 10)) == nil)
        #expect(runner.placeCrossed(planned.id, isInside: false, now: at(10, 11)) == nil)
        #expect(runner.placeCrossed(planned.id, isInside: true, now: at(10, 12)) == .ask(planned))
    }

    @Test func arrivingIsNoticedEvenWhenTheStartingSideWasNeverKnown() {
        let memory = makeMemory(), planned = planned(StudyPrompt(trigger: .place(home)))
        #expect(runner(planned, memory).placeCrossed(planned.id, isInside: true, now: at(10, 9)) == .ask(planned))
    }

    @Test func aSilentPromptLeavesAnEntry() throws {
        let memory = makeMemory()
        let planned = planned(StudyPrompt(trigger: .use(PromptUse(minutes: 10)), isSilent: true))
        let outcome = runner(planned, memory).useReached(planned.id, now: at(10, 9))
        let entry = try #require(memory.waitingEntries().first)
        #expect(outcome == .logged(entry))
        #expect(entry.studyID == planned.studyID && entry.time == at(10, 9) && entry.duration == nil)
        memory.clear(entry)
        #expect(memory.waitingEntries().isEmpty)
        // Once that day.
        #expect(runner(planned, memory).useReached(planned.id, now: at(10, 10)) == nil)
    }

    @Test func aSilentTimedEntryCoversTheUse() throws {
        let memory = makeMemory()
        let planned = planned(StudyPrompt(trigger: .use(PromptUse(minutes: 20)), isSilent: true), isTimed: true)
        _ = runner(planned, memory).useReached(planned.id, now: at(10, 9))
        let entry = try #require(memory.waitingEntries().first)
        #expect(entry.time == at(10, 8, 40) && entry.duration == 1200)
    }

    // MARK: - Told afterwards

    private func workout(_ start: Date, _ end: Date) -> PromptHappening {
        PromptHappening(at: end, span: DateInterval(start: start, end: end))
    }

    @Test func aWorkoutAsksOnceAndTheNextOneAsksAgain() {
        let memory = makeMemory(), planned = planned(StudyPrompt(trigger: .workout)), runner = runner(planned, memory)
        memory.setWatchedSince(at(10, 6), for: planned.id)
        let morning = workout(at(10, 7), at(10, 8)), evening = workout(at(10, 18), at(10, 19))
        // One from before the prompt was set up.
        #expect(runner.happened(planned.id, workout(at(10, 4), at(10, 5)), now: at(10, 6, 5)) == nil)
        #expect(runner.happened(planned.id, morning, now: at(10, 8, 5)) == .ask(planned))
        #expect(runner.happened(planned.id, morning, now: at(10, 8, 30)) == nil)
        #expect(runner.happened(planned.id, evening, now: at(10, 19, 5)) == .ask(planned))
    }

    @Test func newsThatIsHoursOldIsNotAskedAboutButIsStillLogged() throws {
        let old = workout(at(10, 7), at(10, 8))
        let asking = planned(StudyPrompt(trigger: .workout))
        #expect(runner(asking, makeMemory()).happened(asking.id, old, now: at(10, 14)) == nil)

        let memory = makeMemory(), silent = planned(StudyPrompt(trigger: .workout, isSilent: true), isTimed: true)
        _ = runner(silent, memory).happened(silent.id, old, now: at(10, 14))
        let entry = try #require(memory.waitingEntries().first)
        #expect(entry.time == at(10, 7) && entry.duration == 3600)
    }

    @Test func aWorkoutUnderAMinuteIsNotTimed() {
        let memory = makeMemory(), silent = planned(StudyPrompt(trigger: .workout, isSilent: true), isTimed: true)
        #expect(runner(silent, memory).happened(silent.id, workout(at(10, 7), at(10, 7)), now: at(10, 8)) == nil)
        #expect(memory.waitingEntries().isEmpty)
    }

    @Test func limitsAreJudgedByWhenItHappened() {
        let mornings = PromptLimits(hours: PromptWindow(start: 6 * 60, end: 9 * 60))
        let silent = planned(StudyPrompt(trigger: .workout, limits: mornings, isSilent: true)), memory = makeMemory()
        #expect(runner(silent, memory).happened(silent.id, workout(at(10, 18), at(10, 19)), now: at(10, 19)) == nil)
        #expect(runner(silent, memory).happened(silent.id, workout(at(11, 7), at(11, 8)), now: at(11, 13)) != nil)
        // Asking at one in the afternoon would be outside those hours.
        let asking = planned(StudyPrompt(trigger: .workout, limits: mornings))
        #expect(runner(asking, makeMemory()).happened(asking.id, workout(at(11, 7), at(11, 8)), now: at(11, 9, 30)) == nil)
    }

    @Test func wakingUpGoesOffOnceADay() {
        let memory = makeMemory(), planned = planned(StudyPrompt(trigger: .wakeUp)), runner = runner(planned, memory)
        #expect(runner.happened(planned.id, workout(at(9, 23), at(10, 6)), now: at(10, 6, 10)) == .ask(planned))
        // The last few minutes of sleep arrive later.
        #expect(runner.happened(planned.id, workout(at(9, 23), at(10, 6, 20)), now: at(10, 6, 30)) == nil)
        #expect(runner.happened(planned.id, workout(at(10, 23), at(11, 6)), now: at(11, 6, 10)) == .ask(planned))
    }

    @Test func stepsGoOffWhenTheyReachTheNumber() {
        let memory = makeMemory(), planned = planned(StudyPrompt(trigger: .steps(8000))), runner = runner(planned, memory)
        func read(_ total: Int, _ now: Date) -> PromptOutcome? { runner.stepsRead(planned.id, total: total, goal: 8000, now: now) }
        #expect(read(3000, at(10, 9)) == nil)
        #expect(read(8200, at(10, 15)) == .ask(planned))
        #expect(read(9500, at(10, 18)) == nil)
        #expect(read(100, at(11, 7)) == nil)
        #expect(read(8000, at(11, 20)) == .ask(planned))
    }

    @Test func stepsAlreadyWalkedWhenSettingUpWaitForTomorrow() {
        let memory = makeMemory(), planned = planned(StudyPrompt(trigger: .steps(8000))), runner = runner(planned, memory)
        #expect(runner.stepsRead(planned.id, total: 9000, goal: 8000, now: at(10, 15)) == nil)
        #expect(runner.stepsRead(planned.id, total: 9900, goal: 8000, now: at(10, 16)) == nil)
        #expect(runner.stepsRead(planned.id, total: 8100, goal: 8000, now: at(11, 16)) == .ask(planned))
    }

    @Test func aVisitWithNoKnownStartCannotBeTimed() throws {
        let (moment, unknown) = try #require(PlaceMonitor.reading(arrival: .distantPast, departure: at(10, 12)))
        #expect(moment == .leaving && unknown.span == nil)
        let memory = makeMemory(), silent = planned(StudyPrompt(trigger: .visit(.leaving), isSilent: true), isTimed: true)
        #expect(runner(silent, memory).happened(silent.id, unknown, now: at(10, 12, 5)) == nil)

        let known = try #require(PlaceMonitor.reading(arrival: at(10, 13), departure: at(10, 15)))
        _ = runner(silent, memory).happened(silent.id, known.1, now: at(10, 15, 5))
        #expect(memory.waitingEntries().first?.duration == 7200)
    }

    @Test func aVisitStillGoingOnIsAnArrival() throws {
        let (moment, event) = try #require(PlaceMonitor.reading(arrival: at(10, 9), departure: .distantFuture))
        #expect(moment == .arriving && event.at == at(10, 9))
        #expect(PlaceMonitor.reading(arrival: .distantPast, departure: .distantFuture) == nil)
    }

    // MARK: - The plan

    @Test func nothingGoesOffAfterTheStudyEnds() {
        let memory = makeMemory(), planned = planned(StudyPrompt(trigger: .use(PromptUse())))
        #expect(runner(planned, memory).useReached(planned.id, now: at(20, 9)) == nil)
        #expect(runner(planned, memory).useReached(UUID(), now: at(10, 9)) == nil)
    }

    @Test func thePlanSurvivesBeingWrittenAndRead() throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let limits = PromptLimits(days: [2, 4], hours: PromptWindow(start: 1320, end: 0), place: home)
        let day = PromptWindow(start: 540, end: 1260)
        let triggers: [PromptTrigger] = [
            .hours(day), .random(PromptRandom(hours: day)), .every(PromptRepeat(hours: day)), .nothingLogged(by: 1260),
            .logged(PromptFollowUp(studyID: UUID(), studyName: "Coffee")), .place(home), .visit(.leaving),
            .use(PromptUse(apps: Data([1, 2]), minutes: 5)), .workout, .wakeUp, .steps(9000),
            .event(PromptEvent(edge: .starts, minutes: 10, calendars: ["a"], title: "Stand-up")),
        ]
        #expect(Set(triggers.map(\.kind)) == Set(PromptTrigger.Kind.allCases))
        let plan = PromptPlan(prompts: triggers.map { planned(StudyPrompt(trigger: $0, limits: limits)) })
        #expect(PromptPlan.load(from: directory) == PromptPlan())
        try plan.save(to: directory)
        #expect(PromptPlan.load(from: directory) == plan)
    }
}
