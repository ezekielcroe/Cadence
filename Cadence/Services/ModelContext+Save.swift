//
//  ModelContext+Save.swift
//  Cadence
//
//  Saving without losing track of failures.
//

import Foundation
import OSLog
import SwiftData

extension Logger {
    static let store = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Cadence", category: "store")
}

extension ModelContext {

    /// Saves, and logs the error if saving fails. Returns whether it worked.
    @discardableResult
    func saveOrLog(_ caller: String = #function) -> Bool {
        do {
            try save()
            return true
        } catch {
            Logger.store.error("Save failed in \(caller, privacy: .public): \(error.localizedDescription, privacy: .public)")
            return false
        }
    }
}
