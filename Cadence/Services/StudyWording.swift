//
//  StudyWording.swift
//  Cadence
//
//  Every sentence a study says about itself: the reply after a tap, the
//  finding at the top of its page, and the facts underneath.
//

import Foundation

struct StudyFact: Identifiable, Equatable {
    let title: String
    let text: String
    var id: String { title }
}

enum StudyText {

    static func quantity(_ number: Int, _ word: String) -> String {
        number == 1 ? "1 \(word)" : "\(number) \(word)s"
    }

    static func entries(_ number: Int) -> String { number == 1 ? "1 entry" : "\(number) entries" }

    static func ordinal(_ number: Int) -> String {
        let ending: String
        switch (number % 10, number % 100) {
        case (_, 11...13): ending = "th"
        case (1, _):       ending = "st"
        case (2, _):       ending = "nd"
        case (3, _):       ending = "rd"
        default:           ending = "th"
        }
        return "\(number)\(ending)"
    }

    /// "35 min", "1h 5m".
    static func duration(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int((seconds / 60).rounded()))
        return minutes < 60 ? "\(minutes) min" : "\(minutes / 60)h \(minutes % 60)m"
    }

    /// "11 PM", "midnight", "noon", or "23:00" where the phone uses 24 hours.
    /// Hours past 24 are the small hours of a night study.
    static func hour(_ hour: Int, locale: Locale = .current) -> String {
        let clock = ((hour % 24) + 24) % 24
        if clock == 0  { return "midnight" }
        if clock == 12 { return "noon" }
        if [.zeroToTwentyThree, .oneToTwentyFour].contains(locale.hourCycle) {
            return String(format: "%02d:00", clock)
        }
        return "\(clock > 12 ? clock - 12 : clock) \(clock < 12 ? "AM" : "PM")"
    }

    static func between(_ hour: Int, locale: Locale = .current) -> String {
        "between \(Self.hour(hour, locale: locale)) and \(Self.hour(hour + 1, locale: locale))"
    }

    /// Why another study can't start yet.
    static let allRunning = "Three studies are running. You can start another when one finishes."

    static func longDate(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }
}

extension StudyProgress {

    /// "Night 6 of 14".
    var placeText: String { "\(unit.capitalized) \(place) of \(length)" }

    /// The quiet line on a study's card.
    var statusLine: String {
        if aim != .findOut { return aimLine }
        if entryCount == 0 { return "Nothing logged yet" }
        return kind == .timer ? "\(StudyText.duration(totalDuration)) so far"
                              : "\(StudyText.quantity(entryCount, "time")) so far"
    }

    private var aimLine: String {
        aim == .less
            ? "\(StudyText.quantity(daysLoggedThisWeek, unit)) this week, aiming for \(targetDays) at most"
            : "\(daysLoggedThisWeek) of \(StudyText.quantity(targetDays, unit)) this week"
    }

    /// What you get back straight after logging on `day` (0 is the first).
    func reply(onDay day: Int, locale: Locale = .current) -> String {
        if aim != .findOut {
            return "\(StudyText.ordinal(daysLoggedThisWeek)) \(unit) this week, aiming for \(targetDays)\(aim == .less ? " at most" : "")."
        }
        if entryCount == 1 { return "Your first one is in." }
        if kind == .timer { return "\(StudyText.duration(totalDuration)) so far." }

        let today = "\(StudyText.ordinal(days[day].entries.count)) \(checkTime == .morning ? "tonight" : "today")."
        guard entryCount >= 8, let peak else { return "\(today) \(entryCount) so far." }
        return "\(today) \(peak.entryCount) of \(entryCount) so far were \(StudyText.between(peak.hour, locale: locale))."
    }

    /// The headline of a study's page. A finished study that followed on
    /// from another says how the two compare, because that's its question.
    func finding(comparedWith earlier: StudyProgress? = nil, locale: Locale = .current) -> String {
        if let earlier, let comparison = comparison(with: earlier) { return comparison }
        if aim != .findOut {
            guard isFinished else { return entryCount == 0 ? "Nothing logged yet" : aimLine }
            let weeks = weeksOnTarget
            if weeks.total > 0 {
                let goal = aim == .less ? "stayed within" : "reached"
                return "\(weeks.met) of \(StudyText.quantity(weeks.total, "week")) \(goal) \(StudyText.quantity(targetDays, unit))"
            }
        }
        guard entryCount >= Self.fewestForPattern, let peak else {
            if isFinished { return "Too little to show a pattern" }
            return entryCount == 0 ? "Nothing logged yet" : "Too early for a pattern"
        }
        if kind == .timer {
            let used = days.filter { $0.state == .logged }.count
            return "On \(used) of \(StudyText.quantity(place, unit)), usually \(StudyText.duration(typicalDuration))"
        }
        let often = peak.entryCount * 2 > entryCount ? "Mostly" : "Most often"
        return "\(often) \(StudyText.between(peak.hour, locale: locale))"
    }

    /// "0.6 a night, down from 1.1". Nil until both have enough known days.
    private func comparison(with earlier: StudyProgress) -> String? {
        guard isFinished, earlier.kind == kind,
              min(knownDays.count, earlier.knownDays.count) >= Self.fewestForPattern else { return nil }
        let now = Self.rate(of: knownDays, kind: kind), before = Self.rate(of: earlier.knownDays, kind: kind)
        guard rateText(now) != rateText(before) else { return "\(rateText(now)) a \(unit), the same as before" }
        return "\(rateText(now)) a \(unit), \(now < before ? "down" : "up") from \(rateText(before))"
    }

    /// The rows under the chart.
    func facts(cue: String, guess: String, buttonLabel: String,
               earlier: (name: String, progress: StudyProgress)? = nil,
               calendar: Calendar = .current) -> [StudyFact] {
        var facts: [StudyFact] = []
        if !guess.isEmpty { facts.append(StudyFact(title: "Your guess", text: guess)) }

        guard isFinished else {
            if !cue.isEmpty {
                facts.append(StudyFact(title: "Your cue", text: "When I \(cue), I tap “\(buttonLabel)”."))
            }
            facts.append(StudyFact(title: "The check", text: checkTime.sentence))
            facts.append(StudyFact(title: "Ends", text: StudyText.longDate(days[length - 1].date)))
            return facts
        }

        if let earlier, comparison(with: earlier.progress) != nil {
            facts.append(StudyFact(
                title: "Compared with \(earlier.name)",
                text: "\(sampleText) now, \(earlier.progress.sampleText) before."
            ))
            if entryCount >= Self.fewestForPattern {
                facts.append(StudyFact(title: "This time", text: "\(finding())."))
            }
        }
        if entryCount >= Self.fewestForPattern, let rates = weekendRates(calendar: calendar) {
            facts.append(StudyFact(
                title: checkTime == .morning ? "Fridays and Saturdays" : "Weekends",
                text: weekendText(rates.weekend, other: rates.other)
            ))
        }
        let sample = entryCount < Self.fewestForPattern
            ? "There are too few entries to say more."
            : "With \(StudyText.entries(entryCount)), treat this as a hint."
        facts.append(StudyFact(
            title: "How sure is this?",
            text: "You logged or checked \(knownDays.count) of \(StudyText.quantity(length, unit)). \(sample)"
        ))
        return facts
    }

    /// "8 entries in 13 nights", over the days something is known about.
    var sampleText: String {
        "\(StudyText.entries(entryCount)) in \(StudyText.quantity(knownDays.count, unit))"
    }

    /// "2.5 a night, against 1.6 on other nights." Says "none" for a zero.
    private func weekendText(_ weekend: Double, other: Double) -> String {
        let weekend = rateText(weekend), other = rateText(other), none = rateText(0)
        if weekend == other { return "\(weekend) a \(unit), the same as other \(unit)s." }
        if weekend == none { return "None, against \(other) a \(unit) on other \(unit)s." }
        return "\(weekend) a \(unit), against \(other == none ? "none" : other) on other \(unit)s."
    }

    private func rateText(_ rate: Double) -> String {
        let number = rate.formatted(.number.precision(.fractionLength(1)))
        return kind == .tap ? number : "\(number) min"
    }
}

extension StudyCheckTime {
    var sentence: String {
        self == .evening ? "Each evening at 9 PM" : "The next morning at 8 AM"
    }
}
