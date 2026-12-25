//
//  PromptTrigger.swift
//  Cadence
//
//  What sets a prompt off. Some triggers are known ahead of time and are
//  handed to iOS as notifications. The rest are reported when they happen.
//

import Foundation

nonisolated enum PromptTrigger: Codable, Hashable {
    /// Stays up for the whole stretch.
    case hours(PromptWindow)
    case random(PromptRandom)
    case every(PromptRepeat)
    /// A clock time, in minutes after midnight.
    case nothingLogged(by: Int)
    case logged(PromptFollowUp)
    case place(PromptPlace)
    /// Any place at all, as iOS notices it.
    case visit(PromptPlace.Moment)
    case use(PromptUse)
    case workout
    case wakeUp
    case steps(Int)
    case event(PromptEvent)

    enum Kind: String, CaseIterable, Identifiable {
        case hours, random, every, nothingLogged, logged, place, visit, use, workout, wakeUp, steps, event
        var id: String { rawValue }
    }

    var kind: Kind {
        switch self {
        case .hours:         .hours
        case .random:        .random
        case .every:         .every
        case .nothingLogged: .nothingLogged
        case .logged:        .logged
        case .place:         .place
        case .visit:         .visit
        case .use:           .use
        case .workout:       .workout
        case .wakeUp:        .wakeUp
        case .steps:         .steps
        case .event:         .event
        }
    }

    /// The hours that are part of the trigger itself.
    var hours: PromptWindow? {
        switch self {
        case .hours(let hours):   hours
        case .random(let random): random.hours
        case .every(let every):   every.hours
        default:                  nil
        }
    }

    /// Goes off at one clock time, so limiting its hours would say nothing.
    var hasOwnTime: Bool { hours != nil || kind == .nothingLogged }

    /// Being at a place, or away from one, can be asked for as well.
    var canBeLimitedToPlace: Bool { kind != .place && kind != .visit }

    /// Told to Cadence after the fact, by Health or by iOS noticing a visit.
    var isReported: Bool { [.visit, .workout, .wakeUp, .steps].contains(kind) }

    /// Goes off once in its hours, or once a day, however often it's reported.
    var isOncePerPeriod: Bool { [.hours, .use, .wakeUp, .steps].contains(kind) }

    /// Nothing is left to choose, and it can happen.
    var isComplete: Bool {
        switch self {
        case .random(let random): random.fits
        case .every(let every):   every.fits
        case .place(let place):   place.isChosen
        case .use(let use):       !use.needsApps
        case .event(let event):   event.calendars?.isEmpty != true
        default:                  true
        }
    }
}

/// So many times a day, at moments nobody can expect.
nonisolated struct PromptRandom: Codable, Hashable {
    var times = 4
    var hours: PromptWindow

    static let mostTimes = 8
    /// Minutes of its hours each one needs to itself.
    static let shortestShare = 15

    var fits: Bool { hours.length / times >= Self.shortestShare }
}

nonisolated struct PromptRepeat: Codable, Hashable {
    /// The time from one to the next.
    var minutes = 60
    var hours: PromptWindow

    static let mostPerDay = 12

    /// The first comes as the hours open.
    var timesPerDay: Int { (hours.length + minutes - 1) / minutes }
    var fits: Bool { timesPerDay <= Self.mostPerDay }
}

/// Some time after an entry.
nonisolated struct PromptFollowUp: Codable, Hashable {
    var minutes = 60
    /// The study the entry is in. Nil is the prompt's own.
    var studyID:   UUID?
    var studyName: String?
}

nonisolated struct PromptPlace: Codable, Hashable {
    /// As a limit, `arriving` means being there and `leaving` being away.
    enum Moment: String, Codable, CaseIterable { case arriving, leaving }

    var name:      String
    var latitude:  Double
    var longitude: Double
    /// Metres. Below about 100, iOS often misses an arrival.
    var radius:    Double = 200
    var moment:    Moment = .arriving

    /// Switched on, but not picked yet.
    static let unset = PromptPlace(name: "", latitude: 0, longitude: 0)
    var isChosen: Bool { !name.isEmpty }
}

nonisolated struct PromptUse: Codable, Hashable {
    /// The chosen apps, as Screen Time hands them over. They can't be read,
    /// and only mean something on this device. Nil is any app at all, and
    /// empty is waiting to be chosen (or chosen again after a restore).
    var apps:    Data?
    /// Added up over the prompt's hours. One long look or several short ones.
    var minutes: Int = 10

    var needsApps: Bool { apps?.isEmpty == true }
}

/// Around the events in the phone's calendar.
nonisolated struct PromptEvent: Codable, Hashable {
    enum Edge: String, Codable, CaseIterable { case starts, ends }

    var edge: Edge = .ends
    /// Before it starts, or after it ends.
    var minutes = 0
    /// Nil is every calendar. Empty is waiting to be chosen.
    var calendars: Set<String>?
    /// Only events with this in their title. Empty is any.
    var title = ""

    func moment(start: Date, end: Date) -> Date {
        edge == .starts ? start.addingTimeInterval(Double(-minutes * 60)) : end.addingTimeInterval(Double(minutes * 60))
    }
}
