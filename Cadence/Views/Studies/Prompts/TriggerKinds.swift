//
//  TriggerKinds.swift
//  Cadence
//
//  Every kind of trigger: how it's grouped and described, and what it
//  starts out as when it's chosen.
//

import Foundation

enum TriggerGroup: String, CaseIterable, Identifiable {
    case time, entries, places, phone, health, calendar

    var id: String { rawValue }

    var title: String {
        switch self {
        case .time:     "Time"
        case .entries:  "What you log"
        case .places:   "Places"
        case .phone:    "Your phone"
        case .health:   "Health"
        case .calendar: "Calendar"
        }
    }

    var kinds: [PromptTrigger.Kind] {
        switch self {
        case .time:     [.hours, .random, .every]
        case .entries:  [.logged, .nothingLogged]
        case .places:   [.place, .visit]
        case .phone:    [.use]
        case .health:   [.workout, .wakeUp, .steps]
        case .calendar: [.event]
        }
    }
}

extension PromptTrigger.Kind {

    var title: String {
        switch self {
        case .hours:         "At a set time"
        case .random:        "At random times"
        case .every:         "Every so often"
        case .logged:        "After an entry"
        case .nothingLogged: "If nothing’s logged"
        case .place:         "At a place"
        case .visit:         "Anywhere I stop"
        case .use:           "After using my phone"
        case .workout:       "After a workout"
        case .wakeUp:        "When I wake up"
        case .steps:         "After enough steps"
        case .event:         "Around calendar events"
        }
    }

    var detail: String {
        switch self {
        case .hours:         "Stays up between two times"
        case .random:        "Several a day, when you don’t expect it"
        case .every:         "Such as every two hours"
        case .logged:        "Such as an hour after a coffee"
        case .nothingLogged: "A reminder on days without an entry"
        case .place:         "When you arrive or leave"
        case .visit:         "Every place you arrive at or leave"
        case .use:           "In any app, or ones you choose"
        case .workout:       "When one is added to Health"
        case .wakeUp:        "When your sleep is added to Health"
        case .steps:         "Once a day, at a number you set"
        case .event:         "Before they start or after they end"
        }
    }

    var symbol: String {
        switch self {
        case .hours:         "clock"
        case .random:        "shuffle"
        case .every:         "repeat"
        case .logged:        "checkmark.circle"
        case .nothingLogged: "circle.dashed"
        case .place:         "mappin.and.ellipse"
        case .visit:         "figure.walk"
        case .use:           "iphone"
        case .workout:       "figure.run"
        case .wakeUp:        "sunrise"
        case .steps:         "shoeprints.fill"
        case .event:         "calendar"
        }
    }

    /// What to know about it once it's chosen.
    var note: String? {
        switch self {
        case .hours, .place: nil
        case .random:        "Spread through those hours and different every day. Open Cadence every few days so it can plan the next ones."
        case .every:         "The first comes as the hours begin. Open Cadence every few days so it can plan the next ones."
        case .logged:        "Measured from when the entry ends."
        case .nothingLogged: "You won’t get it on a day that already has an entry."
        case .visit:         "iOS works out for itself when you’ve stopped somewhere, often a few minutes later."
        case .use:           "Goes off once, when the time adds up to this, in one go or several."
        case .workout:       "From an Apple Watch, or any app that adds workouts to Health. It can arrive a while after you finish."
        case .wakeUp:        "Needs something that adds your sleep to Health, such as an Apple Watch. It arrives after you unlock your phone."
        case .steps:         "Health passes steps on about once an hour, so this can be late."
        case .event:         "All-day events and ones you’ve declined are left out. A new event is noticed the next time Cadence runs."
        }
    }

    /// Something sensible to begin with. `hours` is when the study is most
    /// likely to have something to log.
    func starting(hours: PromptWindow) -> PromptTrigger {
        let day = PromptWindow(start: 9 * 60, end: 21 * 60)
        return switch self {
        case .hours:         .hours(hours)
        case .random:        .random(PromptRandom(hours: day))
        case .every:         .every(PromptRepeat(minutes: 120, hours: day))
        case .logged:        .logged(PromptFollowUp())
        case .nothingLogged: .nothingLogged(by: 21 * 60)
        case .place:         .place(.unset)
        case .visit:         .visit(.arriving)
        case .use:           .use(PromptUse())
        case .workout:       .workout
        case .wakeUp:        .wakeUp
        case .steps:         .steps(8_000)
        case .event:         .event(PromptEvent())
        }
    }
}
