//
//  ExampleStudyTests.swift
//  CadenceTests
//
//  The made-up study has to read well on whichever day it's opened.
//

import Testing
import Foundation
@testable import Cadence

@MainActor
struct ExampleStudyTests {

    private let us = Locale(identifier: "en_US")

    /// Opened on each day of one week, so it begins on every weekday.
    @Test(arguments: 0..<7) func theResultIsTheSameWheneverItsOpened(offset: Int) {
        let now = day(2026, 12, 20 + offset, 10)
        let study = ExampleStudy.make(now: now)
        let progress = StudyProgress(study, now: now)

        #expect(progress.isFinished)
        #expect(progress.finding(locale: us) == "Mostly between 3 PM and 4 PM")
        #expect(progress.days.filter { $0.state == .unchecked }.count == 1)
        let addedLater = progress.entries.filter(\.addedLater)
        #expect(addedLater.count == 1)
        #expect(progress.facts(cue: study.cue, guess: study.guess, buttonLabel: study.buttonLabel).map(\.text) == [
            "Mostly mid-morning",
            "None, against 1.8 a day on other days.",
            "You logged or checked 13 of 14 days. With 16 entries, treat this as a hint.",
        ])
    }

    /// The guide's strip explains each of these marks, so each has to show.
    @Test(arguments: 0..<7) func partWayThroughEveryMarkIsThere(offset: Int) {
        let now = day(2026, 12, 20 + offset, 10)
        let progress = StudyProgress(ExampleStudy.make(daysIn: 10, now: now), now: now)

        #expect(progress.placeText == "Day 11 of 14")
        let states = Set(progress.days.map { "\($0.state)" })
        #expect(states == ["logged", "none", "unchecked", "open", "upcoming"])
        let addedLater = progress.entries.filter(\.addedLater)
        #expect(addedLater.count == 1)
        let inTheFuture = progress.entries.filter { $0.time > now }
        #expect(inTheFuture.isEmpty)
    }

    /// "Start one like this" opens the same question.
    @Test func startingOneAsksTheSameQuestion() {
        #expect(ExampleStudy.draft.isReady)
        #expect(ExampleStudy.draft.question == ExampleStudy.make().question)
    }
}

@MainActor
struct GuideTests {

    @Test func everyTopicIsListedOnce() {
        let listed = GuideTopic.studies + GuideTopic.journal + [.data]
        #expect(listed.count == GuideTopic.allCases.count)
        #expect(Set(listed) == Set(GuideTopic.allCases))
        let empty = GuideTopic.allCases.filter { $0.points.isEmpty }
        #expect(empty.isEmpty)
    }
}
