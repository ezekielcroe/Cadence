//
//  StudyDraft.swift
//  Cadence
//
//  A study being set up. Name, button, timer, aim and check follow the
//  question until you change one, and that one then stays as you set it.
//

import Foundation

struct StudyDraft: Identifiable, Equatable {

    let id = UUID()
    var question = ""
    var lengthDays = 14
    var cue = ""
    var guess = ""
    var prompts: [StudyPrompt] = []
    /// The study this one is a change to, or a repeat of.
    var comparedStudyID: UUID?
    /// Started from "Try a change", so the question is about what's different.
    private(set) var isChange = false

    private var ownName:       String?
    private var ownButton:     String?
    private var ownKind:       StudyKind?
    private var ownAim:        StudyAim?
    private var ownTargetDays: Int?
    private var ownCheckTime:  StudyCheckTime?

    init() {}

    private var suggestion: StudySuggestion { StudySuggestion(question: question) }

    var name: String {
        get { ownName ?? suggestion.name }
        set { ownName = newValue }
    }
    var kind: StudyKind {
        get { ownKind ?? suggestion.kind }
        set { ownKind = newValue }
    }
    var buttonLabel: String {
        get { ownButton ?? StudySuggestion.buttonLabel(for: kind) }
        set { ownButton = newValue }
    }
    var aim: StudyAim {
        get { ownAim ?? suggestion.aim }
        set { ownAim = newValue }
    }
    var targetDays: Int {
        get { ownTargetDays ?? suggestion.targetDays }
        set { ownTargetDays = min(7, max(1, newValue)) }
    }
    var checkTime: StudyCheckTime {
        get { ownCheckTime ?? suggestion.checkTime }
        set { ownCheckTime = newValue }
    }

    /// Adds a prompt, or replaces the one with the same id.
    mutating func save(_ prompt: StudyPrompt) {
        if let index = prompts.firstIndex(where: { $0.id == prompt.id }) {
            prompts[index] = prompt
        } else {
            prompts.append(prompt)
        }
    }

    /// Long enough to be a question. Nothing else is required.
    var isReady: Bool { question.trimmingCharacters(in: .whitespacesAndNewlines).count >= 3 }

    /// The study this would make if it started at `now`.
    func makeStudy(now: Date = Date(), colorIndex: Int = 0, calendar: Calendar = .current) -> Study {
        func text(_ value: String, or fallback: String = "") -> String {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? fallback : trimmed
        }
        let study = Study(
            question: text(question),
            name: text(name, or: suggestion.name),
            buttonLabel: text(buttonLabel, or: StudySuggestion.buttonLabel(for: kind)),
            kind: kind, aim: aim, targetDays: targetDays, lengthDays: lengthDays,
            checkTime: checkTime, cue: text(cue), guess: text(guess),
            firstDayKey: StudyCalendar.firstDayKey(for: checkTime, now: now, calendar: calendar),
            createdAt: now, colorIndex: colorIndex
        )
        study.comparedStudyID = comparedStudyID
        study.prompts = prompts.map { $0.settled(isTimed: kind == .timer) }
        return study
    }

    // MARK: - Starting points

    /// The same study again.
    static func repeating(_ study: Study) -> StudyDraft {
        var draft = changing(study)
        draft.isChange   = false
        draft.question   = study.question
        draft.name       = study.name
        draft.aim        = study.aim
        draft.targetDays = study.targetDays
        return draft
    }

    /// A new question about the same thing, logged the same way.
    static func changing(_ study: Study) -> StudyDraft {
        var draft = StudyDraft()
        draft.kind            = study.kind
        draft.buttonLabel     = study.buttonLabel
        draft.checkTime       = study.checkTime
        draft.lengthDays      = study.stoppedAt == nil ? study.lengthDays : 14
        draft.cue             = study.cue
        draft.prompts         = study.prompts.map { $0.copy() }
        draft.comparedStudyID = study.id
        draft.isChange        = true
        return draft
    }

    static let examples: [StudyDraft] = [
        example("When do I snack at work?", name: "Snacking", button: "Had a snack", cue: "open a snack at my desk"),
        example("Can I cook four evenings a week?", name: "Cooking at home", button: "Cooked", cue: "turn the hob on"),
        example("How long do I spend on email?", name: "Email", button: "Start email", cue: "open my inbox"),
    ]

    private static func example(_ question: String, name: String, button: String, cue: String) -> StudyDraft {
        var draft = StudyDraft()
        draft.question    = question
        draft.name        = name
        draft.buttonLabel = button
        draft.cue         = cue
        return draft
    }
}
