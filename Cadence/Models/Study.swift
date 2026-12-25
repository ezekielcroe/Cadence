//
//  Study.swift
//  Cadence
//
//  A study is a question about your day with an end date. Each time the
//  thing happens you add a StudyEntry, by one tap or with a timer. The
//  rules that read these (days, patterns, results) are in StudyProgress.
//

import Foundation
import SwiftData

enum StudyKind: String, CaseIterable {
    case tap, timer
}

enum StudyAim: String, CaseIterable {
    case findOut = "find", more, less
}

/// When a study asks "any you missed?". A study checked the next morning
/// is about nights, and its days run from noon to noon.
enum StudyCheckTime: String, CaseIterable {
    case evening, morning

    var hour: Int { self == .evening ? 21 : 8 }
    /// What one day of the study is called.
    var unit: String { self == .evening ? "day" : "night" }
}

@Model
final class Study {
    var id:          UUID
    var question:    String
    var name:        String
    var buttonLabel: String
    var cue:         String
    var guess:       String

    var kindRaw:      String
    var aimRaw:       String
    var checkTimeRaw: String

    /// Days a week to reach, or to stay within. Used when there is an aim.
    var targetDays: Int
    var lengthDays: Int
    /// The first day as a number, e.g. 20261225. A stored `Date` would land
    /// on a different day after a move to another time zone.
    var firstDayKey: Int
    /// Days (0 is the first) whose "any you missed?" has been answered.
    var checkedDays: [Int] = []

    var createdAt:      Date
    var colorIndex:     Int
    var timerStartedAt: Date?
    /// Set when the study was stopped before its last day.
    var stoppedAt:      Date?
    var resultSeenAt:   Date?
    /// The earlier study this one is a change to, or a repeat of.
    var comparedStudyID: UUID?
    /// Its prompts, stored as one piece.
    private var promptsData: Data?

    @Relationship(deleteRule: .cascade, inverse: \StudyEntry.study)
    var entries: [StudyEntry] = []

    var kind: StudyKind { StudyKind(rawValue: kindRaw) ?? .tap }
    var aim: StudyAim { StudyAim(rawValue: aimRaw) ?? .findOut }
    var checkTime: StudyCheckTime { StudyCheckTime(rawValue: checkTimeRaw) ?? .evening }

    /// When it asks, or logs by itself. Empty for most studies.
    var prompts: [StudyPrompt] {
        get { promptsData.flatMap { try? JSONDecoder().decode([StudyPrompt].self, from: $0) } ?? [] }
        set { promptsData = newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue) }
    }

    init(question: String, name: String, buttonLabel: String, kind: StudyKind = .tap,
         aim: StudyAim = .findOut, targetDays: Int = 4, lengthDays: Int = 14,
         checkTime: StudyCheckTime = .evening, cue: String = "", guess: String = "",
         firstDayKey: Int, createdAt: Date = Date(), colorIndex: Int = 0) {
        self.id           = UUID()
        self.question     = question
        self.name         = name
        self.buttonLabel  = buttonLabel
        self.cue          = cue
        self.guess        = guess
        self.kindRaw      = kind.rawValue
        self.aimRaw       = aim.rawValue
        self.checkTimeRaw = checkTime.rawValue
        self.targetDays   = targetDays
        self.lengthDays   = lengthDays
        self.firstDayKey  = firstDayKey
        self.createdAt    = createdAt
        self.colorIndex   = colorIndex
    }
}

@Model
final class StudyEntry {
    var id:   UUID
    var time: Date
    /// How long it lasted. Nil for a single tap.
    var duration: TimeInterval?
    /// True when it was added at the daily check, from memory.
    var addedLater: Bool
    /// True when a silent prompt added it.
    var isAutomatic: Bool = false
    var study: Study?

    init(time: Date, duration: TimeInterval? = nil, addedLater: Bool = false, isAutomatic: Bool = false) {
        self.id         = UUID()
        self.time       = time
        self.duration   = duration
        self.addedLater = addedLater
        self.isAutomatic = isAutomatic
    }
}
