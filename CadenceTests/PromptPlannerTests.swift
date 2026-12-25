//
//  PromptPlannerTests.swift
//  CadenceTests
//
//  What iOS is asked to watch or send for the studies that are running,
//  and what happens to entries logged without asking.
//

import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import Cadence

@MainActor
struct PromptPlannerTests {

    private let context: ModelContext
    private let container: ModelContainer
    private let calendar = Calendar.current
    /// 9 AM on the study's first day.
    private let start: Date

    init() throws {
        container = try CadenceSchema.makeContainer(inMemory: true)
        context = container.mainContext
        start = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 9))!
    }

    private let evening = PromptWindow(start: 22 * 60, end: 0)
    private let home = PromptPlace(name: "Home", latitude: 1.3, longitude: 103.8)

    private func makeStudy(_ prompts: [StudyPrompt], kind: StudyKind = .tap, length: Int = 7) -> Study {
        var draft = StudyDraft()
        draft.question = "When do I use my phone in bed?"
        draft.kind = kind
        draft.checkTime = .evening
        draft.lengthDays = length
        draft.prompts = prompts
        return StudyStore.start(draft, in: context, now: start)
    }

    private func openings(_ studies: [Study], events: [CalendarEvent] = [], inside: Bool? = nil, now: Date? = nil) -> [PromptOpening] {
        let now = now ?? start
        return PromptPlanner.openings(in: PromptPlanner.plan(for: studies, now: now), studies: studies, events: events,
                                      isInside: { _ in inside }, now: now)
    }

    /// Day 1 is the study's first.
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    // MARK: - The plan

    @Test func onlyRunningStudiesAreWatched() {
        let study = makeStudy([StudyPrompt(trigger: .hours(evening))])
        #expect(PromptPlanner.plan(for: [study], now: start).prompts.count == 1)
        StudyStore.stop(study, in: context, now: start)
        #expect(PromptPlanner.plan(for: [study], now: start).prompts.isEmpty)
    }

    @Test func aPromptStillWaitingForAppsIsLeftOut() {
        let study = makeStudy([StudyPrompt(trigger: .use(PromptUse(apps: Data())))])
        #expect(PromptPlanner.plan(for: [study], now: start).prompts.isEmpty)
    }

    @Test func aSetTimeOpensEveryDayOfTheStudy() {
        let found = openings([makeStudy([StudyPrompt(trigger: .hours(evening))])])
        #expect(found.count == 7)
        #expect(calendar.component(.hour, from: found[0].window.start) == 22)
    }

    @Test func aPlaceHoldsBackASetTimeUntilYouAreThere() {
        let study = makeStudy([StudyPrompt(trigger: .hours(evening), limits: PromptLimits(place: home))])
        #expect(openings([study], inside: nil).isEmpty)
        #expect(openings([study], inside: false).isEmpty)
        #expect(openings([study], inside: true).count == 7)
    }

    @Test func phoneUseAndSilentPromptsAreNotSentInAdvance() {
        let study = makeStudy([StudyPrompt(trigger: .use(PromptUse()), limits: PromptLimits(hours: evening)),
                               StudyPrompt(trigger: .place(home), limits: PromptLimits(hours: evening), isSilent: true)])
        #expect(openings([study], inside: true).isEmpty)
    }

    @Test func threeFullStudiesStayWithinWhatIOSKeeps() {
        let prompts = [8, 12, 18].map { StudyPrompt(trigger: .hours(PromptWindow(start: $0 * 60, end: $0 * 60 + 60))) }
        let studies = (0..<3).map { _ in makeStudy(prompts.map { $0.copy() }, length: 21) }
        let found = openings(studies)
        #expect(found.count == PromptPlanner.mostOpenings)
        #expect(found == found.sorted { $0.window.start < $1.window.start })
    }

    // MARK: - Several a day

    private let day = PromptWindow(start: 9 * 60, end: 21 * 60)

    @Test func randomTimesStayPutAndAreSpreadOut() {
        let prompt = StudyPrompt(trigger: .random(PromptRandom(times: 4, hours: day)))
        let study = makeStudy([prompt]), first = openings([study])
        // Worked out again later, nothing still to come has moved.
        let later = openings([study], now: at(2, 12))
        #expect(later == first.filter { $0.window.start > at(2, 12) } + later.filter { $0.window.start > at(8, 9) })
        for date in (2...6) {
            let moments = first.map(\.window.start).filter { calendar.component(.day, from: $0) == date }
            #expect(moments.count == 4)
            #expect(moments.allSatisfy { $0 >= at(date, 9) && $0 < at(date, 21) })
            #expect(zip(moments, moments.dropFirst()).allSatisfy { $1.timeIntervalSince($0) >= 30 * 60 })
        }
        let clocks = (2...6).map { date in first.first { calendar.component(.day, from: $0.window.start) == date }!.window.start.timeIntervalSince(at(date, 0)) }
        #expect(Set(clocks).count > 1)
    }

    @Test func randomTimesFitEvenWhenTheyAreTight() {
        let tight = DateInterval(start: at(2, 9), duration: 2 * 3600)
        let moments = PromptMoments.randomMoments(8, in: tight, seed: UUID())
        #expect(moments == moments.sorted() && Set(moments).count == 8)
        #expect(moments.allSatisfy { tight.start <= $0 && $0 < tight.end })
    }

    @Test func everySoOftenStartsAsTheHoursOpen() {
        let study = makeStudy([StudyPrompt(trigger: .every(PromptRepeat(minutes: 240, hours: day)),
                                           limits: PromptLimits(days: [4]))])
        // 2 December 2026 is a Wednesday, the 4th day of the week.
        #expect(openings([study]).map(\.window.start) == [at(2, 9), at(2, 13), at(2, 17)])
    }

    @Test func chosenDaysApplyToSetTimesToo() {
        let weekend = StudyPrompt(trigger: .hours(evening), limits: PromptLimits(days: [1, 7]))
        #expect(openings([makeStudy([weekend])]).map(\.window.start) == [at(5, 22), at(6, 22)])
    }

    // MARK: - After entries, or without any

    @Test func nothingLoggedSkipsDaysWithAnEntry() {
        let study = makeStudy([StudyPrompt(trigger: .nothingLogged(by: 21 * 60))])
        #expect(openings([study]).first?.window.start == at(1, 21))
        StudyStore.log(study, in: context, now: at(1, 10))
        #expect(openings([study], now: at(1, 11)).first?.window.start == at(2, 21))
        #expect(openings([study]).count == 6)
    }

    @Test func aRunningTimerIsSomethingLogged() {
        let study = makeStudy([StudyPrompt(trigger: .nothingLogged(by: 21 * 60))], kind: .timer)
        StudyStore.startTimer(study, in: context, now: at(1, 20))
        // Nothing asks at all until it stops.
        #expect(openings([study], now: at(1, 20, 5)).isEmpty)
        StudyStore.stopTimer(study, in: context, now: at(1, 20, 30))
        #expect(openings([study], now: at(1, 20, 31)).first?.window.start == at(2, 21))
    }

    @Test func aFollowUpComesAfterAnEntryInAnotherStudy() {
        let coffee = makeStudy([], kind: .timer)
        let mood = makeStudy([StudyPrompt(trigger: .logged(PromptFollowUp(minutes: 60, studyID: coffee.id)))])
        #expect(openings([coffee, mood]).isEmpty)
        StudyStore.startTimer(coffee, in: context, now: at(1, 10))
        StudyStore.stopTimer(coffee, in: context, now: at(1, 10, 20))
        #expect(openings([coffee, mood], now: at(1, 10, 21)).map(\.window.start) == [at(1, 11, 20)])
        // Entries in its own study don't set it off.
        StudyStore.log(mood, in: context, now: at(1, 10, 30))
        #expect(openings([coffee, mood], now: at(1, 10, 31)).count == 1)
        #expect(openings([coffee, mood], now: at(1, 11, 21)).isEmpty)
    }

    @Test func entriesCloseTogetherAreFollowedUpOnce() {
        let study = makeStudy([StudyPrompt(trigger: .logged(PromptFollowUp(minutes: 30)))])
        for minute in [0, 4, 8, 25] { StudyStore.log(study, in: context, now: at(1, 10, minute)) }
        #expect(openings([study], now: at(1, 10, 26)).map(\.window.start) == [at(1, 10, 30), at(1, 10, 55)])
    }

    @Test func renamingAStudyRenamesItWhereItIsFollowed() {
        let coffee = makeStudy([])
        let mood = makeStudy([StudyPrompt(trigger: .logged(PromptFollowUp(studyID: coffee.id, studyName: coffee.name)))])
        StudyStore.edit(coffee, name: "Coffee", buttonLabel: "", cue: "", in: context)
        #expect(mood.prompts[0].trigger.text() == "an hour after you log Coffee")
    }

    // MARK: - Around events

    @Test func eventsAreMatchedByNameAndCalendar() {
        func event(_ title: String, _ calendarID: String, _ hour: Int) -> CalendarEvent {
            CalendarEvent(title: title, calendarID: calendarID, start: at(2, hour), end: at(2, hour, 30))
        }
        let events = [event("Team stand-up", "work", 10), event("Stand-up comedy", "home", 20), event("Lunch", "work", 12)]
        func moments(_ rule: PromptEvent, _ limits: PromptLimits = PromptLimits()) -> [Date] {
            openings([makeStudy([StudyPrompt(trigger: .event(rule), limits: limits)])], events: events).map(\.window.start)
        }
        #expect(moments(PromptEvent(minutes: 5)) == [at(2, 10, 35), at(2, 12, 35), at(2, 20, 35)])
        #expect(moments(PromptEvent(edge: .starts, minutes: 10, title: "stand-up ")) == [at(2, 9, 50), at(2, 19, 50)])
        #expect(moments(PromptEvent(calendars: ["work"], title: "stand-up")) == [at(2, 10, 30)])
        #expect(moments(PromptEvent(), PromptLimits(hours: PromptWindow(start: 720, end: 1080))) == [at(2, 12, 30)])
    }

    // MARK: - Last night's sleep

    @Test func aNightIsPiecedTogetherAndNapsAreLeftOut() {
        func asleep(_ start: Date, _ end: Date) -> DateInterval { DateInterval(start: start, end: end) }
        let night = [asleep(at(1, 23), at(2, 2)), asleep(at(2, 2, 20), at(2, 6)), asleep(at(1, 23, 10), at(2, 3))]
        #expect(SleepNight.latest(in: night) == asleep(at(1, 23), at(2, 6)))
        #expect(SleepNight.latest(in: night + [asleep(at(2, 14), at(2, 15))]) == asleep(at(1, 23), at(2, 6)))
        #expect(SleepNight.latest(in: []) == nil)
    }

    // MARK: - Notifications

    private final class Spy: NotificationScheduling {
        var pending: [String: UNNotificationRequest] = [:]
        func add(_ request: UNNotificationRequest) { pending[request.identifier] = request }
        func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
            identifiers.forEach { pending[$0] = nil }
        }
    }

    @Test func aRemovedPromptTakesItsNotificationsWithIt() {
        let spy = Spy(), study = makeStudy([StudyPrompt(trigger: .hours(evening))])
        let ids = PromptPlanner.schedule(openings([study]), replacing: [], notifications: spy)
        #expect(Set(ids) == Set(spy.pending.keys) && ids.count == 7)
        StudyStore.removePrompt(study.prompts[0].id, from: study, in: context)
        #expect(PromptPlanner.schedule(openings([study]), replacing: ids, notifications: spy).isEmpty)
        #expect(spy.pending.isEmpty)
    }

    @Test func aNotificationKnowsItsStudy() throws {
        let study = makeStudy([StudyPrompt(trigger: .hours(evening))])
        let content = PromptNotification.content(for: PromptPlanner.plan(for: [study], now: start).prompts[0])
        #expect(PromptNotification.studyID(in: content) == study.id)
        #expect(content.categoryIdentifier == PromptNotification.category(for: study.id))
    }

    // MARK: - Editing

    @Test func aStudyTakesFivePromptsAtMost() {
        let study = makeStudy([])
        for _ in 0..<7 { StudyStore.save(StudyPrompt(trigger: .hours(evening)), to: study, in: context) }
        #expect(study.prompts.count == StudyPrompt.mostPerStudy)
    }

    @Test func savingAgainReplacesThePrompt() {
        var prompt = StudyPrompt(trigger: .hours(evening))
        let study = makeStudy([prompt])
        prompt.limits.place = home
        StudyStore.save(prompt, to: study, in: context)
        #expect(study.prompts == [prompt])
    }

    @Test func runningAStudyAgainKeepsItsPromptsUnderNewNames() {
        let study = makeStudy([StudyPrompt(trigger: .hours(evening), limits: PromptLimits(place: home))])
        let again = StudyDraft.repeating(study).prompts
        #expect(again.count == 1 && again[0].place == home && again[0].id != study.prompts[0].id)
    }

    // MARK: - Entries logged without asking

    @Test func aSilentEntryIsStoredOnce() {
        let study = makeStudy([])
        let silent = SilentEntry(id: UUID(), studyID: study.id, time: start, duration: nil)
        #expect(StudyStore.store(silent, in: context))
        #expect(StudyStore.store(silent, in: context))
        #expect(study.entries.count == 1)
        #expect(study.entries.first?.isAutomatic == true && study.entries.first?.time == start)
    }

    @Test func aSilentEntryForADeletedStudyIsDropped() {
        #expect(StudyStore.store(SilentEntry(id: UUID(), studyID: UUID(), time: start, duration: nil), in: context))
        #expect((try? context.fetchCount(FetchDescriptor<StudyEntry>())) == 0)
    }

    // MARK: - Wording

    @Test func aPromptReadsAsASentence() {
        let locale = Locale(identifier: "en_US")
        #expect(StudyPrompt(trigger: .hours(evening)).summary(locale: locale) == "Between 10 PM and midnight")
        func says(_ trigger: PromptTrigger, _ limits: PromptLimits = PromptLimits()) -> String {
            StudyPrompt(trigger: trigger, limits: limits).summary(locale: locale)
        }
        let day = PromptWindow(start: 9 * 60, end: 21 * 60)
        #expect(says(.place(home)) == "When you arrive at Home")
        #expect(says(.use(PromptUse(minutes: 10)), PromptLimits(hours: evening, place: home))
                == "After 10 min on your phone, between 10 PM and midnight, while you’re at Home")
        #expect(says(.use(PromptUse(apps: Data([1]), minutes: 5))) == "After 5 min in the apps you chose")
        #expect(says(.random(PromptRandom(times: 4, hours: day))) == "4 times a day at random, between 9 AM and 9 PM")
        #expect(says(.every(PromptRepeat(minutes: 90, hours: day)), PromptLimits(days: [2, 3, 4, 5, 6]))
                == "Every 1½ hours, between 9 AM and 9 PM, on weekdays")
        #expect(says(.nothingLogged(by: 21 * 60)) == "If nothing’s logged by 9 PM")
        #expect(says(.logged(PromptFollowUp(minutes: 60, studyID: UUID(), studyName: "Coffee"))) == "An hour after you log Coffee")
        #expect(says(.logged(PromptFollowUp(minutes: 20))) == "20 min after you log this")
        #expect(says(.visit(.leaving)) == "When you leave somewhere")
        #expect(says(.steps(8000), PromptLimits(days: [1, 7])) == "After 8,000 steps in a day, on weekends")
        #expect(says(.event(PromptEvent(edge: .starts, minutes: 10, title: "Stand-up")), PromptLimits(days: [2, 4]))
                == "10 min before a calendar event named “Stand-up”, on Mon and Wed")
        #expect(says(.event(PromptEvent())) == "When a calendar event ends")
    }

    // MARK: - Undo in the Dynamic Island

    @Test func undoOnlyReachesEntriesSinceThePromptOpened() {
        let study = makeStudy([StudyPrompt(trigger: .hours(evening))])
        StudyStore.log(study, in: context, now: start)
        let opened = calendar.date(bySettingHour: 22, minute: 0, second: 0, of: start)!
        #expect(PromptIslandManager.newestEntry(in: study, since: opened) == nil)
        let late = StudyStore.log(study, in: context, now: opened.addingTimeInterval(600))
        #expect(PromptIslandManager.newestEntry(in: study, since: opened)?.id == late.id)
    }
}
