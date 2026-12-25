//
//  StudyPrompt.swift
//  Cadence
//
//  A rule for when a study should ask, or log by itself: one trigger, and
//  limits that must also hold when it goes off. For "either of these", a
//  study has more than one prompt.
//
//  This folder is compiled into the app and the Screen Time extension.
//

import Foundation

nonisolated struct StudyPrompt: Codable, Hashable, Identifiable {
    var id = UUID()
    var trigger: PromptTrigger
    var limits = PromptLimits()
    /// Adds an entry without asking.
    var isSilent = false

    /// The most one study can have. iOS watches at most 20 places and 20
    /// phone-use rules for an app, so three studies of five stay within.
    static let mostPerStudy = 5

    /// The hours it can go off in. Nil is the whole day.
    var hours: PromptWindow? { trigger.hours ?? limits.hours }

    /// The place iOS has to watch, whether it's the trigger or a limit.
    var place: PromptPlace? {
        if case .place(let place) = trigger { place } else { limits.place }
    }

    var use: PromptUse? {
        if case .use(let use) = trigger { use } else { nil }
    }

    /// Nothing is left to choose, and it can happen.
    var isReady: Bool {
        guard trigger.isComplete, limits.days?.isEmpty != true, place?.isChosen != false else { return false }
        if let use, let hours { return hours.length >= use.minutes }
        return true
    }

    /// Stays up between two clock times and depends on nothing else, so
    /// iOS can be handed it in advance.
    var isTimeOnly: Bool { trigger.kind == .hours && limits.place == nil }

    /// A clock or a calendar says nothing about whether it happened, so a
    /// silent entry needs something that did. A timed study needs to know
    /// how long it lasted too.
    func canBeSilent(isTimed: Bool) -> Bool {
        switch trigger {
        case .use, .workout, .wakeUp: true
        case .visit(let moment):      !isTimed || moment == .leaving
        case .place, .steps:          !isTimed
        default:                      false
        }
    }

    /// The same rule without anything that no longer applies.
    func settled(isTimed: Bool) -> StudyPrompt {
        var settled = self
        settled.isSilent = isSilent && canBeSilent(isTimed: isTimed)
        if trigger.hasOwnTime { settled.limits.hours = nil }
        if !trigger.canBeLimitedToPlace { settled.limits.place = nil }
        if limits.days?.count == 7 { settled.limits.days = nil }
        return settled
    }

    /// The stretch of time this can go off in once: its own hours, or the
    /// whole day when it has none. Nil outside its hours and days.
    func period(at now: Date, calendar: Calendar = .current) -> DateInterval? {
        let period = if let hours { hours.occurrence(containing: now, calendar: calendar) }
                     else { calendar.dateInterval(of: .day, for: now) }
        guard let period, limits.allowsDay(of: period.start, calendar: calendar) else { return nil }
        return period
    }

    /// The same rule for another study.
    func copy() -> StudyPrompt {
        var copy = self
        copy.id = UUID()
        return copy
    }
}

/// What must also be true when the trigger goes off.
nonisolated struct PromptLimits: Codable, Hashable {
    /// Weekdays as `Calendar` numbers them, where 1 is Sunday. Nil is every
    /// day. Hours past midnight belong to the day they opened on.
    var days:  Set<Int>?
    var hours: PromptWindow?
    /// Being there, or being away.
    var place: PromptPlace?

    func allowsDay(of date: Date, calendar: Calendar = .current) -> Bool {
        days?.contains(calendar.component(.weekday, from: date)) ?? true
    }
}
