//
//  DayLight.swift
//  Cadence
//
//  The time of day, as Today shows it: a greeting, and how far round the
//  dial the day has got.
//

import Foundation

enum DayLight {
    case morning, afternoon, evening, night

    init(_ date: Date, calendar: Calendar = .current) {
        switch calendar.component(.hour, from: date) {
        case 5..<12:  self = .morning
        case 12..<17: self = .afternoon
        case 17..<21: self = .evening
        default:      self = .night
        }
    }

    static func greeting(at date: Date, calendar: Calendar = .current) -> String {
        switch calendar.component(.hour, from: date) {
        case 0..<5:   "Hello"
        case 5..<12:  "Good morning"
        case 12..<17: "Good afternoon"
        default:      "Good evening"
        }
    }

    /// 0 at midnight, 0.5 at noon. Read from the clock, so it holds on the
    /// days that are an hour longer or shorter.
    static func fraction(of date: Date, calendar: Calendar = .current) -> Double {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return Double((parts.hour ?? 0) * 60 + (parts.minute ?? 0)) / (24 * 60)
    }
}
