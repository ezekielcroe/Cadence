//
//  PromptMemory.swift
//  Cadence
//
//  What each prompt has seen so far, and entries waiting for the app to
//  store them. The app and the extension both write here, each to its own
//  keys and files, so neither can undo the other's changes.
//

import Foundation

/// An entry logged without asking, waiting to be stored.
nonisolated struct SilentEntry: Codable, Hashable {
    let id:       UUID
    let studyID:  UUID
    let time:     Date
    let duration: TimeInterval?
}

/// The parts of a prompt that Screen Time is told about.
nonisolated struct PhoneUseRule: Codable, Hashable {
    let window: PromptWindow?
    let use:    PromptUse
}

nonisolated struct PromptMemory {
    let defaults: UserDefaults
    let directory: URL

    init(defaults: UserDefaults = PromptStorage.defaults, directory: URL = PromptStorage.directory) {
        self.defaults = defaults
        self.directory = directory
    }

    // MARK: - What has been seen

    private enum Key: String, CaseIterable {
        case inside, useReached, lastFired, lastEvent, watchedSince, shown

        func callAsFunction(_ id: UUID) -> String { "prompt.\(id.uuidString).\(rawValue)" }
    }

    func state(of id: UUID) -> PromptState {
        PromptState(isInside:   defaults.object(forKey: Key.inside(id)) as? Bool,
                    useReached: defaults.object(forKey: Key.useReached(id)) as? Date,
                    lastFired:  defaults.object(forKey: Key.lastFired(id)) as? Date)
    }

    func setInside(_ isInside: Bool?, for id: UUID) { defaults.set(isInside, forKey: Key.inside(id)) }
    func setUseReached(_ periodStart: Date, for id: UUID) { defaults.set(periodStart, forKey: Key.useReached(id)) }
    func setFired(_ now: Date, for id: UUID) { defaults.set(now, forKey: Key.lastFired(id)) }

    /// The newest visit or workout already dealt with.
    func lastEvent(_ id: UUID) -> Date? { defaults.object(forKey: Key.lastEvent(id)) as? Date }
    func setLastEvent(_ date: Date, for id: UUID) { defaults.set(date, forKey: Key.lastEvent(id)) }

    /// When this prompt began being watched. For phone use, iOS starts from
    /// nothing at that moment.
    func watchedSince(_ id: UUID) -> Date? { defaults.object(forKey: Key.watchedSince(id)) as? Date }
    func setWatchedSince(_ now: Date?, for id: UUID) { defaults.set(now, forKey: Key.watchedSince(id)) }

    /// The openings already put in the Dynamic Island, so one that was
    /// closed isn't brought back.
    func shown(_ id: UUID) -> [Date] { defaults.array(forKey: Key.shown(id)) as? [Date] ?? [] }
    func addShown(_ opening: Date, for id: UUID) {
        defaults.set(Array((shown(id).filter { $0 != opening } + [opening]).suffix(4)), forKey: Key.shown(id))
    }

    func forget(_ id: UUID, keepingPlace: Bool = false) {
        for key in Key.allCases where !(keepingPlace && key == .inside) { defaults.removeObject(forKey: key(id)) }
    }

    // MARK: - What iOS has been given

    var scheduledIDs: [String] {
        get { defaults.stringArray(forKey: "prompts.scheduled") ?? [] }
        nonmutating set { defaults.set(newValue, forKey: "prompts.scheduled") }
    }

    /// The phone-use rules being watched, by prompt.
    var useRules: [String: PhoneUseRule] {
        get {
            defaults.data(forKey: "prompts.useRules")
                .flatMap { try? JSONDecoder().decode([String: PhoneUseRule].self, from: $0) } ?? [:]
        }
        nonmutating set { defaults.set(try? JSONEncoder().encode(newValue), forKey: "prompts.useRules") }
    }

    // MARK: - Asked for from Shortcuts

    /// When a study's prompt from Shortcuts is up, by study.
    var asks: [String: DateInterval] {
        get {
            defaults.data(forKey: "prompts.asks")
                .flatMap { try? JSONDecoder().decode([String: DateInterval].self, from: $0) } ?? [:]
        }
        nonmutating set { defaults.set(try? JSONEncoder().encode(newValue), forKey: "prompts.asks") }
    }

    // MARK: - Waiting entries

    private var inbox: URL { directory.appending(path: "SilentEntries", directoryHint: .isDirectory) }

    func leave(_ entry: SilentEntry) throws {
        try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
        try JSONEncoder().encode(entry).write(to: inbox.appending(path: "\(entry.id).json"),
                                              options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    /// Oldest first.
    func waitingEntries() -> [SilentEntry] {
        let files = (try? FileManager.default.contentsOfDirectory(at: inbox, includingPropertiesForKeys: nil)) ?? []
        return files
            .compactMap { try? JSONDecoder().decode(SilentEntry.self, from: Data(contentsOf: $0)) }
            .sorted { $0.time < $1.time }
    }

    /// Called once an entry is safely stored.
    func clear(_ entry: SilentEntry) {
        try? FileManager.default.removeItem(at: inbox.appending(path: "\(entry.id).json"))
    }
}
