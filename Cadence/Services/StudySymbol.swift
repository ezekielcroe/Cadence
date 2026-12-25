//
//  StudySymbol.swift
//  Cadence
//
//  A picture for a study, chosen from the words in its question. It helps
//  tell studies apart, alongside their colours.
//

import Foundation

enum StudySymbol {
    static let fallback = "sparkle.magnifyingglass"

    /// The first line with a word that starts the way one of the study's
    /// words does. Narrow subjects come before broad ones, so "phone in
    /// bed" is about the phone.
    static let choices: [(starts: [String], symbol: String)] = [
        (["phone", "scroll", "screen", "instagram", "tiktok"], "iphone"),
        (["snack", "sugar", "sweet", "chocolate", "biscuit"], "carrot"),
        (["cook", "bake", "baking", "recipe"], "frying.pan"),
        (["coffee", "tea", "caffeine"], "cup.and.saucer"),
        (["wine", "beer", "alcohol"], "wineglass"),
        (["water", "hydrat"], "drop"),
        (["eat", "food", "meal", "breakfast", "lunch", "dinner"], "fork.knife"),
        (["email", "inbox", "mail"], "envelope"),
        (["read", "book"], "book"),
        (["write", "writing", "journal", "draft"], "pencil.line"),
        (["guitar", "piano", "music", "singing"], "music.note"),
        (["run", "running", "jog", "jogging"], "figure.run"),
        (["gym", "workout", "exercis", "weights"], "dumbbell"),
        (["yoga", "stretch", "meditat", "breath"], "figure.mind.and.body"),
        (["walk", "steps"], "figure.walk"),
        (["smok", "vape", "vaping", "cigarette"], "smoke"),
        (["headache", "migraine"], "bandage"),
        (["mood", "feel", "happy", "stress", "anxi", "angry", "laugh"], "face.smiling"),
        (["tired", "energy"], "bolt"),
        (["buy", "shop", "money"], "cart"),
        (["tv", "netflix", "episode"], "tv"),
        (["game", "gaming"], "gamecontroller"),
        (["outside", "outdoor", "garden", "nature"], "leaf"),
        (["dog", "cat", "pet"], "pawprint"),
        (["family", "friend", "kids", "children", "meeting", "talk"], "person.2"),
        (["clean", "tidy", "chore", "laundry"], "house"),
        (["commut", "drive", "driving", "bus"], "car"),
        (["sleep", "nap", "bed", "wake"], "moon.zzz"),
        (["work", "focus", "study", "desk"], "laptopcomputer"),
    ]

    /// Short words have to match whole, or "tea" would find "team".
    static func matching(_ text: String) -> String {
        let words = text.lowercased().split { !$0.isLetter }.map(String.init)
            .filter { $0 != "ready" }   // it isn't about reading
        let found = choices.first { choice in
            choice.starts.contains { start in
                words.contains { start.count <= 3 ? $0 == start || $0 == start + "s" : $0.hasPrefix(start) }
            }
        }
        return found?.symbol ?? fallback
    }
}

extension Study {
    /// The question says most; the name and button fill in when it doesn't.
    var symbol: String {
        let fromQuestion = StudySymbol.matching(question)
        return fromQuestion == StudySymbol.fallback ? StudySymbol.matching("\(name) \(buttonLabel)") : fromQuestion
    }
}

extension StudyDraft {
    var symbol: String { StudySymbol.matching("\(question) \(name)") }
}
