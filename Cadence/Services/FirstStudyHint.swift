//
//  FirstStudyHint.swift
//  Cadence
//
//  What the first study says under its button: how to log, then when the
//  check comes, then where to get help remembering. Each line is worked out
//  from the study itself, so it goes once it has been acted on.
//

import Foundation

enum FirstStudyHint: Equatable {
    case logging(StudyKind)
    /// "Tonight at 9 PM", or whenever the first check is.
    case check(when: String)
    case prompts

    /// Nil for any study after the first, and once there's nothing left to say.
    static func current(for study: Study, among studies: [Study], now: Date = Date(),
                        calendar: Calendar = .current, locale: Locale = .current) -> FirstStudyHint? {
        guard studies.min(by: { $0.createdAt < $1.createdAt })?.id == study.id else { return nil }
        if study.entries.isEmpty { return .logging(study.kind) }

        let days = StudyCalendar(study, calendar: calendar)
        // A check that's waiting has its own card at the top of Today.
        guard days.dayToCheck(at: now, checked: study.checkedDays, createdAt: study.createdAt) == nil else { return nil }

        switch study.checkedDays.count {
        case 0:
            guard let moment = (0..<days.length).map(days.checkMoment).first(where: { $0 > now }) else { return nil }
            let isToday = calendar.isDate(moment, inSameDayAs: now)
            let day = !isToday ? "Tomorrow" : study.checkTime == .evening ? "Tonight" : "This morning"
            return .check(when: "\(day) at \(StudyText.hour(study.checkTime.hour, locale: locale))")
        case 1:
            return study.prompts.isEmpty ? .prompts : nil
        default:
            return nil
        }
    }

    var text: String {
        switch self {
        case .logging(.tap):   "Tap this each time it happens."
        case .logging(.timer): "Tap this when you start, and again when you stop."
        case .check(let when): "\(when), Cadence will ask about any you missed."
        case .prompts:         "Forgetting to log?"
        }
    }
}
