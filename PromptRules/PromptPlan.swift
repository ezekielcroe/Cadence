//
//  PromptPlan.swift
//  Cadence
//
//  The prompts of every running study, written by the app to a file both
//  it and the Screen Time extension can read. The extension can't open
//  the app's database, so each line holds all it needs.
//

import Foundation

nonisolated struct PlannedPrompt: Codable, Hashable, Identifiable {
    var prompt:      StudyPrompt
    let studyID:     UUID
    let studyName:   String
    let buttonLabel: String
    let isTimed:     Bool
    /// When the study's last day is over.
    let endsAt:      Date

    var id: UUID { prompt.id }
}

nonisolated enum PromptStorage {
    static let group = "group.GeekyZeke.Cadence"

    /// Shared with the extension. Falls back to the app's own folder, so a
    /// build without the shared one still works, minus phone use.
    static var directory: URL {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
            ?? URL.applicationSupportDirectory
    }
    static var defaults: UserDefaults { UserDefaults(suiteName: group) ?? .standard }
}

nonisolated struct PromptPlan: Codable, Hashable {
    var prompts: [PlannedPrompt] = []

    subscript(id: UUID) -> PlannedPrompt? { prompts.first { $0.id == id } }

    private static func file(in directory: URL) -> URL { directory.appending(path: "prompts.json") }

    static func load(from directory: URL = PromptStorage.directory) -> PromptPlan {
        guard let data = try? Data(contentsOf: file(in: directory)) else { return PromptPlan() }
        return (try? JSONDecoder().decode(PromptPlan.self, from: data)) ?? PromptPlan()
    }

    func save(to directory: URL = PromptStorage.directory) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // Readable from the first unlock on, because prompts go off while
        // the phone is locked.
        try JSONEncoder().encode(self).write(to: Self.file(in: directory),
                                             options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
