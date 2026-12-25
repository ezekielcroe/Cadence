//
//  SleepNight.swift
//  Cadence
//
//  Finds last night in the pieces of sleep that Health keeps.
//

import Foundation

enum SleepNight {

    /// Up for longer than this and it's a new stretch of sleep.
    static let longestWaking: TimeInterval = 60 * 60
    /// Anything shorter is a nap.
    static let shortestNight: TimeInterval = 3 * 60 * 60

    /// The latest night, from falling asleep to waking up. Pieces can
    /// overlap when a watch and a phone both keep them.
    static func latest(in pieces: [DateInterval]) -> DateInterval? {
        var nights: [DateInterval] = []
        for piece in pieces.sorted(by: { $0.start < $1.start }) {
            if let last = nights.last, piece.start.timeIntervalSince(last.end) <= longestWaking {
                nights[nights.count - 1] = DateInterval(start: last.start, end: max(last.end, piece.end))
            } else {
                nights.append(piece)
            }
        }
        return nights.last { $0.duration >= shortestNight }
    }
}
