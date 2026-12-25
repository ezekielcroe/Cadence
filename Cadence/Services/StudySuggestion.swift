//
//  StudySuggestion.swift
//  Cadence
//
//  Fills in a new study from its question, so the question is all you
//  have to write. Plain word rules that work offline; everything they
//  choose can be changed.
//

import Foundation

struct StudySuggestion: Equatable {

    let name: String
    let kind: StudyKind
    let aim: StudyAim
    let targetDays: Int
    let checkTime: StudyCheckTime

    static func buttonLabel(for kind: StudyKind) -> String { kind == .timer ? "Start" : "Log it" }

    init(question: String) {
        name = Self.name(from: question)
        kind = question.contains(#/\b(how long|how much time|hours|minutes)\b/#.ignoresCase()) ? .timer : .tap
        checkTime = question.contains(#/\b(bed|bedtime|nights?|midnight|sleep|asleep)\b/#.ignoresCase())
            ? .morning : .evening

        // An aim is only set when the question gives one ("four evenings a week").
        if let days = Self.daysAWeek(in: question) {
            targetDays = days
            aim = question.contains(#/\b(less|fewer|only|at most|no more)\b/#.ignoresCase()) ? .less : .more
        } else {
            targetDays = 4
            aim = .findOut
        }
    }

    // MARK: - Weekly aim

    private static let numbers = ["one", "two", "three", "four", "five", "six", "seven"]

    private static func daysAWeek(in question: String) -> Int? {
        let pattern = #/\b(one|two|three|four|five|six|seven|[1-7]) (?:times|days?|nights?|evenings?|mornings?) (?:a|per|each) week\b/#
        guard let match = question.firstMatch(of: pattern.ignoresCase()) else { return nil }
        let word = match.1.lowercased()
        return Int(word) ?? numbers.firstIndex(of: word).map { $0 + 1 }
    }

    // MARK: - Name

    private static let openings: [Regex<AnyRegexOutput>] = [
        "^how long does it take (me )?to ",
        "^(when|how often|how long|how much time|how much|how many times|why|where|what time) (do|did|am|can|will) i (spend (on |in )?)?",
        "^(can|do|am|could|should|will) i ",
        "^(does|do|will|would|is) (my |the )?",
        "^(my|the) ",
    ].map { try! Regex($0).ignoresCase() }

    /// "How often do I check the news?" becomes "Check the news".
    private static func name(from question: String) -> String {
        var text = question.trimmingCharacters(in: .whitespacesAndNewlines)
        text.replace(#/[?.!]+$/#, with: "")
        text.replace(#/\b(one|two|three|four|five|six|seven|[1-7]) (times|days?|nights?|evenings?|mornings?) (a|per|each) week\b/#.ignoresCase(), with: "")
        // "Does reading a book first help?" asks about the reading.
        text.replace(#/^((?:does|do|will|would) .+?) (?:really )?(?:help|work|make a difference)$/#.ignoresCase()) { String($0.1) }
        for opening in openings { text = String(text.trimmingPrefix(opening)) }
        text.replace(#/\s+/#, with: " ")
        text = text.trimmingCharacters(in: .whitespaces)

        if text.count > 26 {
            text = String(text.prefix(27)).replacing(#/\s+\S*$/#, with: "")
        }
        text.replace(#/( (a|an|and|at|by|for|in|my|of|on|or|the|to|with))+$/#.ignoresCase(), with: "")
        return text.isEmpty ? "New study" : text.prefix(1).uppercased() + text.dropFirst()
    }
}
