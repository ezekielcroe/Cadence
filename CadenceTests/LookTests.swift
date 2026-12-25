//
//  LookTests.swift
//  CadenceTests
//
//  The time of day on Today, the pictures studies get, and whether the
//  colours are readable in light and dark.
//

import SwiftUI
import Testing
import UIKit
@testable import Cadence

struct DayLightTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Singapore")!
        return calendar
    }

    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: hour, minute: minute))!
    }

    @Test(arguments: [(0, "Hello"), (4, "Hello"), (5, "Good morning"), (11, "Good morning"),
                      (12, "Good afternoon"), (16, "Good afternoon"), (17, "Good evening"), (23, "Good evening")])
    func greetsByTheHour(hour: Int, greeting: String) {
        #expect(DayLight.greeting(at: at(hour), calendar: calendar) == greeting)
    }

    @Test func theDialRunsFromMidnightToMidnight() {
        #expect(DayLight.fraction(of: at(0), calendar: calendar) == 0)
        #expect(DayLight.fraction(of: at(12), calendar: calendar) == 0.5)
        #expect(DayLight.fraction(of: at(18), calendar: calendar) == 0.75)
        #expect(DayLight.fraction(of: at(23, 59), calendar: calendar) < 1)
    }

    /// Clocks go back in London on 25 October 2026, so noon is 13 hours in.
    @Test func noonStaysAtTheTopWhenTheClocksChange() {
        var london = Calendar(identifier: .gregorian)
        london.timeZone = TimeZone(identifier: "Europe/London")!
        let noon = london.date(from: DateComponents(year: 2026, month: 10, day: 25, hour: 12))!
        #expect(DayLight.fraction(of: noon, calendar: london) == 0.5)
    }
}

struct StudySymbolTests {
    @Test(arguments: [
        ("When do I snack at work?", "carrot"),
        ("Can I cook four evenings a week?", "frying.pan"),
        ("How long do I spend on email?", "envelope"),
        ("When do I use my phone in bed?", "iphone"),
        ("How much do I read?", "book"),
        ("Do I drink tea after lunch?", "cup.and.saucer"),
        ("How often do I walk the dog?", "figure.walk"),
    ])
    func picksFromTheQuestion(question: String, symbol: String) {
        #expect(StudySymbol.matching(question) == symbol)
    }

    @Test(arguments: ["When does my team reply?", "How often am I in a trunk call?", "", "Is it raining?", "Am I ready?"])
    func shortWordsDontMatchInsideOthers(question: String) {
        #expect(StudySymbol.matching(question) == StudySymbol.fallback)
    }

    @Test func everySymbolExists() {
        let names = StudySymbol.choices.map(\.symbol) + [StudySymbol.fallback]
        let missing = names.filter { UIImage(systemName: $0) == nil }
        #expect(missing.isEmpty)
    }
}

struct ColourTests {
    private func luminance(_ color: UIColor, _ style: UIUserInterfaceStyle) -> Double {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.resolvedColor(with: UITraitCollection(userInterfaceStyle: style)).getRed(&r, green: &g, blue: &b, alpha: &a)
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    private func linear(_ part: CGFloat) -> Double {
        let value = Double(part)
        return value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }

    private func contrast(_ one: UIColor, _ other: UIColor, _ style: UIUserInterfaceStyle) -> Double {
        let pair = [luminance(one, style), luminance(other, style)].sorted()
        return (pair[1] + 0.05) / (pair[0] + 0.05)
    }

    private static let styles: [UIUserInterfaceStyle] = [.light, .dark]

    @Test(arguments: styles)
    func textIsReadableOnEverySurface(style: UIUserInterfaceStyle) {
        let surfaces: [UIColor] = [.canvas, .secondarySystemGroupedBackground, .glow,
                                   .skyMorning, .skyAfternoon, .skyEvening, .skyNight]
        for surface in surfaces {
            #expect(contrast(.ink, surface, style) >= 7)
            #expect(contrast(.inkSoft, surface, style) >= 4.5)
        }
    }

    /// The quiet fill is see-through in dark mode, where cards in sheets are
    /// lighter than cards on a page.
    @Test(arguments: styles)
    func quietButtonsShowUpOnCards(style: UIUserInterfaceStyle) {
        for level in [UIUserInterfaceLevel.base, .elevated] {
            let traits = UITraitCollection { $0.userInterfaceStyle = style; $0.userInterfaceLevel = level }
            let card = UIColor.secondarySystemGroupedBackground.resolvedColor(with: traits)
            let fill = blend(UIColor.well.resolvedColor(with: traits), over: card)
            #expect(contrast(.ink, fill, style) >= 7)
            #expect(contrast(.inkSoft, fill, style) >= 4.5)
            #expect(contrast(fill, card, style) >= 1.15)
        }
    }

    private func blend(_ top: UIColor, over bottom: UIColor) -> UIColor {
        var (r, g, b, a) = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0))
        var (r2, g2, b2, a2) = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0))
        top.getRed(&r, green: &g, blue: &b, alpha: &a)
        bottom.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return UIColor(red: r * a + r2 * (1 - a), green: g * a + g2 * (1 - a), blue: b * a + b2 * (1 - a), alpha: 1)
    }

    @Test(arguments: styles)
    func colouredTextIsReadableOnCards(style: UIUserInterfaceStyle) {
        for surface in [UIColor.canvas, .secondarySystemGroupedBackground] {
            for color in [UIColor.accent, .amber, .leaf, .dusk, .inkFaint] {
                #expect(contrast(color, surface, style) >= 4.5)
            }
        }
    }

    @Test(arguments: styles)
    func buttonsAreReadable(style: UIUserInterfaceStyle) {
        #expect(contrast(.white, .action, style) >= 4.5)
        for index in 0..<StudyPalette.size {
            #expect(contrast(.white, UIColor(StudyPalette.button(index)), style) >= 4.5)
        }
    }

    @Test(arguments: styles)
    func studyMarksStandOutOnCards(style: UIUserInterfaceStyle) {
        for index in 0..<StudyPalette.size {
            let mark = UIColor(StudyPalette.mark(index, in: style == .dark ? .dark : .light))
            #expect(contrast(mark, .secondarySystemGroupedBackground, style) >= 4.5)
        }
    }
}

struct BriefDurationTests {
    @Test(arguments: [(20.0, "20s"), (2100, "35m"), (2129, "35m"), (2131, "36m"), (3599, "1h 0m"), (24_300, "6h 45m"), (600, "10m")])
    func leavesOutSeconds(seconds: Double, text: String) {
        #expect(seconds.briefDuration == text)
    }
}
