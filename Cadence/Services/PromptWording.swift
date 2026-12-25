//
//  PromptWording.swift
//  Cadence
//
//  A prompt, said as a sentence.
//

import Foundation

extension StudyPrompt {

    /// "After 10 min on your phone, between 10 PM and midnight, while you’re at Home".
    func summary(locale: Locale = .current) -> String {
        let sentence = ([trigger.text(locale: locale)] + limits.texts(besides: trigger, locale: locale))
            .joined(separator: ", ")
        return sentence.prefix(1).uppercased() + sentence.dropFirst()
    }

    var responseText: String { isSilent ? "Logs without asking" : "Asks you" }

    /// What to do before this can be saved, if anything.
    var missing: String? {
        if let missing = trigger.missing { return missing }
        if limits.days?.isEmpty == true { return "Choose at least one day." }
        if place?.isChosen == false { return "Choose a place first." }
        if let use, let hours, hours.length < use.minutes {
            return "Those hours are shorter than \(use.minutes) min, so it could never happen."
        }
        return nil
    }
}

extension PromptTrigger {

    func text(locale: Locale = .current) -> String {
        switch self {
        case .hours(let hours):   return hours.text(locale: locale)
        case .random(let random):
            return "\(random.times == 1 ? "once" : "\(random.times) times") a day at random, \(random.hours.text(locale: locale))"
        case .every(let every):
            return "every \(Self.length(every.minutes)), \(every.hours.text(locale: locale))"
        case .nothingLogged(let clock):
            return "if nothing’s logged by \(PromptWindow.clock(clock, locale: locale))"
        case .logged(let followUp):
            return "\(Self.length(followUp.minutes, isAlone: true)) after you log \(followUp.studyName ?? "this")"
        case .place(let place):
            return place.moment == .arriving ? "when you arrive at \(place.name)" : "when you leave \(place.name)"
        case .visit(let moment):
            return moment == .arriving ? "when you arrive somewhere" : "when you leave somewhere"
        case .use(let use):
            return "after \(use.minutes) min \(use.apps == nil ? "on your phone" : "in the apps you chose")"
        case .workout:            return "after a workout"
        case .wakeUp:             return "when you wake up"
        case .steps(let steps):   return "after \(steps.formatted(.number.locale(locale))) steps in a day"
        case .event(let event):
            let title = event.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let what = title.isEmpty ? "a calendar event" : "a calendar event named “\(title)”"
            guard event.minutes > 0 else { return "when \(what) \(event.edge.rawValue)" }
            return "\(Self.length(event.minutes, isAlone: true)) \(event.edge == .starts ? "before" : "after") \(what)"
        }
    }

    /// "45 min", "hour", "2 hours". Alone it's "an hour".
    private static func length(_ minutes: Int, isAlone: Bool = false) -> String {
        minutes == 60 ? (isAlone ? "an hour" : "hour") : duration(minutes)
    }

    /// "45 min", "1 hour", "1½ hours".
    static func duration(_ minutes: Int) -> String {
        guard minutes >= 60, minutes % 30 == 0 else { return "\(minutes) min" }
        if minutes == 60 { return "1 hour" }
        return minutes % 60 == 0 ? "\(minutes / 60) hours" : "\(minutes / 60)½ hours"
    }

    /// What's still to be chosen or changed, if anything.
    var missing: String? {
        guard !isComplete else { return nil }
        return switch self {
        case .random: "Those hours are too short for that many. Each needs at least \(PromptRandom.shortestShare) min."
        case .every:  "That’s more than \(PromptRepeat.mostPerDay) a day. Leave longer between them, or shorten the hours."
        case .place:  "Choose a place first."
        case .use:    "Choose at least one app first."
        case .event:  "Choose at least one calendar first."
        default:      nil
        }
    }
}

extension PromptLimits {

    func texts(besides trigger: PromptTrigger, calendar: Calendar = .current, locale: Locale = .current) -> [String] {
        var texts: [String] = []
        if let hours, !trigger.hasOwnTime { texts.append(hours.text(locale: locale)) }
        if let days, days.count < 7 { texts.append(Self.text(for: days, calendar: calendar, locale: locale)) }
        if let place, trigger.kind != .place, place.isChosen {
            texts.append(place.moment == .arriving ? "while you’re at \(place.name)" : "while you’re away from \(place.name)")
        }
        return texts
    }

    /// "on weekdays", "on weekends", "on Mon and Wed".
    static func text(for days: Set<Int>, calendar: Calendar = .current, locale: Locale = .current) -> String {
        if days == [2, 3, 4, 5, 6] { return "on weekdays" }
        if days == [1, 7] { return "on weekends" }
        var calendar = calendar
        calendar.locale = locale
        let names = Self.inOrder(calendar).filter(days.contains).map { calendar.shortStandaloneWeekdaySymbols[$0 - 1] }
        return "on \(names.formatted(.list(type: .and).locale(locale)))"
    }

    /// Weekday numbers from the first day of the week where the phone is.
    static func inOrder(_ calendar: Calendar = .current) -> [Int] {
        (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
    }
}

extension PromptWindow {

    func text(locale: Locale = .current) -> String {
        "between \(Self.clock(start, locale: locale)) and \(Self.clock(end, locale: locale))"
    }

    /// "10 PM", "midnight", "10:30 PM".
    static func clock(_ minutes: Int, locale: Locale = .current) -> String {
        let hour = minutes / 60, minute = minutes % 60
        guard minute != 0 else { return StudyText.hour(hour, locale: locale) }
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: hour, minute: minute))!
        return date.formatted(.dateTime.hour().minute().locale(locale))
    }
}
