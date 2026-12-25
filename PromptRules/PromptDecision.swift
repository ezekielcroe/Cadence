//
//  PromptDecision.swift
//  Cadence
//
//  Whether something that just happened should set a prompt off. A trigger
//  and a place can come true in either order, so whichever is last does it.
//

import Foundation

nonisolated enum PromptSignal: Equatable {
    case placeChanged
    case useReached
    /// A visit, a workout, waking up, or a number of steps.
    case happened
}

/// What is known about one prompt so far.
nonisolated struct PromptState: Equatable {
    var isInside:   Bool?
    /// The start of the period in which the phone use was reached.
    var useReached: Date?
    var lastFired:  Date?
}

nonisolated enum PromptDecision {

    /// The shortest gap for a prompt that only depends on a place, so
    /// walking in and out of the edge doesn't set it off again and again.
    static let placeGap: TimeInterval = 60 * 60

    /// Health and visits can be reported long afterwards. Asking about
    /// something this old would only confuse.
    static let tooOldToAsk: TimeInterval = 3 * 60 * 60

    static func shouldFire(_ prompt: StudyPrompt, on signal: PromptSignal, state: PromptState,
                           now: Date, calendar: Calendar = .current) -> Bool {
        guard prompt.isReady, let period = prompt.period(at: now, calendar: calendar) else { return false }
        if let place = prompt.place, state.isInside != (place.moment == .arriving) { return false }
        let isFirst = state.lastFired.map { $0 < period.start } ?? true

        switch (prompt.trigger, signal) {
        case (.place, .placeChanged):
            guard prompt.hours == nil else { return isFirst }
            return state.lastFired.map { now.timeIntervalSince($0) >= placeGap } ?? true
        case (.hours, .placeChanged):
            // Got there part way through its hours.
            return prompt.place != nil && isFirst
        case (.use, .placeChanged) where prompt.place == nil:
            return false
        case (.use, .useReached), (.use, .placeChanged):
            return isFirst && state.useReached == period.start
        case (_, .happened) where prompt.trigger.isReported:
            return isFirst || !prompt.trigger.isOncePerPeriod
        default:
            return false
        }
    }

    /// Some versions of iOS report phone use long before it can have
    /// happened. Ten minutes of use can't be reached in the first ten.
    static func isPlausible(_ use: PromptUse, periodStart: Date, watchedSince: Date?, now: Date) -> Bool {
        let start = max(periodStart, watchedSince ?? periodStart)
        return now.timeIntervalSince(start) >= Double(use.minutes * 60) - 5
    }
}
