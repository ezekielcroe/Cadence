//
//  ExampleStudy.swift
//  Cadence
//
//  A made-up study, so a result can be seen before there is one. It's
//  never stored: nothing here is given to the database.
//

import Foundation

enum ExampleStudy {

    /// What "Start one like this" fills in.
    static var draft: StudyDraft { StudyDraft.examples[0] }

    private struct Snack {
        let hour: Int
        let minute: Int
        var addedLater = false
    }

    /// Two working weeks, by weekday (Monday is 2). Mostly between 3 and
    /// 4 PM. Weekends have none, because the question is about work.
    private static let weeks: [[Int: [Snack]]] = [
        [2: [Snack(hour: 15, minute: 15), Snack(hour: 16, minute: 35, addedLater: true)],
         3: [Snack(hour: 10, minute: 30), Snack(hour: 15, minute: 45)],
         4: [Snack(hour: 15, minute: 20)],
         6: [Snack(hour: 15, minute: 30), Snack(hour: 17, minute: 10)]],
        [2: [Snack(hour: 10, minute: 40), Snack(hour: 15, minute: 10)],
         3: [Snack(hour: 15, minute: 25)],
         4: [Snack(hour: 11, minute: 5), Snack(hour: 15, minute: 40), Snack(hour: 16, minute: 20)],
         5: [Snack(hour: 15, minute: 5)],
         6: [Snack(hour: 14, minute: 45), Snack(hour: 15, minute: 50)]],
    ]

    /// The first Thursday. One day left unanswered shows what that looks like.
    private static func wasForgotten(week: Int, weekday: Int) -> Bool { week == 0 && weekday == 5 }

    /// The study `daysIn` days after it began. All 14 gives the result.
    static func make(daysIn: Int = 14, now: Date = Date(), calendar: Calendar = .current) -> Study {
        var draft = draft
        draft.guess = "Mostly mid-morning"
        let start = calendar.date(byAdding: .day, value: -daysIn, to: now)!
        let study = draft.makeStudy(now: start, colorIndex: 0, calendar: calendar)

        for day in 0..<min(daysIn, draft.lengthDays) {
            let date = calendar.date(byAdding: .day, value: day, to: start)!
            let weekday = calendar.component(.weekday, from: date)
            study.entries += (weeks[day / 7][weekday] ?? []).map {
                StudyEntry(time: calendar.date(bySettingHour: $0.hour, minute: $0.minute, second: 0, of: date)!,
                           addedLater: $0.addedLater)
            }
            if !wasForgotten(week: day / 7, weekday: weekday) { study.checkedDays.append(day) }
        }
        return study
    }
}
