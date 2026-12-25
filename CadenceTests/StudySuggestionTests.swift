//
//  StudySuggestionTests.swift
//  CadenceTests
//
//  What a new study works out from its question.
//

import Testing
import Foundation
@testable import Cadence

@MainActor
struct StudySuggestionTests {

    @Test(arguments: [
        ("When do I snack at work?", "Snack at work"),
        ("How often do I check the news?", "Check the news"),
        ("How long do I spend on email?", "Email"),
        ("Can I cook four evenings a week?", "Cook"),
        ("Does my back hurt after sitting?", "Back hurt after sitting"),
        ("How long does it take me to fall asleep?", "Fall asleep"),
        ("When do I feel tired in the afternoon?", "Feel tired"),
        ("How much time do I spend in meetings with other people at work?", "Meetings with other people"),
        ("Does reading a book first help?", "Reading a book first"),
        ("Will walking to work make a difference?", "Walking to work"),
        ("When do I work?", "Work"),
        ("sugar", "Sugar"),
        ("???", "New study"),
        ("", "New study"),
    ])
    func nameComesFromTheQuestion(question: String, name: String) {
        #expect(StudySuggestion(question: question).name == name)
    }

    @Test func howLongQuestionsUseATimer() {
        #expect(StudySuggestion(question: "How long do I spend on email?").kind == .timer)
        #expect(StudySuggestion(question: "How often do I check email?").kind == .tap)
    }

    @Test func questionsAboutNightsAreCheckedInTheMorning() {
        #expect(StudySuggestion(question: "When do I reach for my phone in bed?").checkTime == .morning)
        #expect(StudySuggestion(question: "When do I snack at work?").checkTime == .evening)
        #expect(StudySuggestion(question: "Do I drink from the bedside glass?").checkTime == .evening)
    }

    @Test func anAimIsOnlySetWhenTheQuestionGivesOne() {
        let cook = StudySuggestion(question: "Can I cook four evenings a week?")
        #expect(cook.aim == .more)
        #expect(cook.targetDays == 4)

        let eatOut = StudySuggestion(question: "Can I eat out only 2 times a week?")
        #expect(eatOut.aim == .less)
        #expect(eatOut.targetDays == 2)

        #expect(StudySuggestion(question: "Can I drink less coffee?").aim == .findOut)
    }

    // MARK: - Draft

    @Test func theDraftFollowsTheQuestionUntilYouChangeSomething() {
        var draft = StudyDraft()
        #expect(!draft.isReady)
        draft.question = "How long do I scroll in bed?"
        #expect(draft.isReady)
        #expect(draft.name == "Scroll in bed")
        #expect(draft.buttonLabel == "Start")

        draft.name = "Scrolling"
        draft.question = "When do I scroll?"
        #expect(draft.name == "Scrolling")
        #expect(draft.kind == .tap)
        #expect(draft.buttonLabel == "Log it")
        #expect(draft.checkTime == .evening)
    }

    @Test func clearedFieldsFallBackWhenTheStudyIsMade() {
        var draft = StudyDraft()
        draft.question = "  When do I snack at work? "
        draft.name = "   "
        draft.buttonLabel = ""
        let study = draft.makeStudy(now: day(2026, 12, 20, 10))
        #expect(study.question == "When do I snack at work?")
        #expect(study.name == "Snack at work")
        #expect(study.buttonLabel == "Log it")
    }

    @Test func aChangeKeepsHowYouLogAndAsksForANewQuestion() {
        let first = StudyDraft.examples[2].makeStudy(now: day(2026, 12, 20, 10))
        var change = StudyDraft.changing(first)
        #expect(change.question.isEmpty)
        #expect(change.kind == .timer)
        #expect(change.buttonLabel == "Start email")
        #expect(change.comparedStudyID == first.id)
        change.question = "Does checking twice a day help?"
        #expect(change.name != first.name)

        let again = StudyDraft.repeating(first)
        #expect(again.question == first.question)
        #expect(again.name == first.name)
    }
}
