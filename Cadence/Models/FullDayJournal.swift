//
//  FullDayJournal.swift
//  Cadence
//
//  Whether the full-day journal (labelling the whole day, the Journal and
//  Insights tabs) is switched on beside your studies.
//

import Foundation

enum FullDayJournal {

    static let key = "fullDayJournal.enabled"

    /// Run once at launch. Anyone who already has entries keeps the journal;
    /// a new install starts with studies only. Finding entries before this
    /// was ever set means an update from before studies, so the page about
    /// what's changed is due as well.
    static func migrateDefaultIfNeeded(hasEntries: Bool, in defaults: UserDefaults = .standard) {
        guard defaults.object(forKey: key) == nil else { return }
        defaults.set(hasEntries, forKey: key)
        defaults.set(hasEntries, forKey: WhatsChanged.key)
    }

    /// After a restore, so entries that came back can be seen.
    static func turnOn(in defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: key)
    }

    static func isEnabled(in defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: key) as? Bool ?? true
    }
}
