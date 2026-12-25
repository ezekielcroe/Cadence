//
//  PromptActivity.swift
//  Cadence
//
//  What a prompt shows in the Dynamic Island and on the Lock Screen, and
//  what its buttons do. This folder is compiled into the app and the
//  widget extension. The buttons run in the app.
//

import ActivityKit
import AppIntents
import Foundation

nonisolated struct PromptAttributes: ActivityAttributes, Hashable {
    nonisolated struct ContentState: Codable, Hashable {
        /// Everything logged today, not just from here.
        var entryCount = 0
        /// The newest entry since the prompt opened, for Undo.
        var lastEntryAt: Date?
        var timerStartedAt: Date?
    }

    let promptID:    UUID
    let studyID:     UUID
    let studyName:   String
    let buttonLabel: String
    let isTimed:     Bool
    let colorIndex:  Int
    /// "today" or "tonight".
    let dayWord:     String
    let opens:       Date
    let closes:      Date
}

/// What the buttons call. The app supplies it at launch.
@MainActor
final class PromptActions {
    let log:  (UUID) async -> Void
    let undo: (UUID) async -> Void
    let close: (UUID) async -> Void

    init(log: @escaping (UUID) async -> Void, undo: @escaping (UUID) async -> Void,
         close: @escaping (UUID) async -> Void) {
        self.log = log
        self.undo = undo
        self.close = close
    }
}

/// Adds an entry, or starts and stops the timer.
struct LogFromPromptIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Log from a Prompt"
    static let isDiscoverable = false

    @Parameter(title: "Study") var studyID: String
    @Dependency private var actions: PromptActions

    init() {}
    init(studyID: UUID) { self.studyID = studyID.uuidString }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: studyID) { await actions.log(id) }
        return .result()
    }
}

struct UndoFromPromptIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Undo the Last Entry"
    static let isDiscoverable = false

    @Parameter(title: "Prompt") var promptID: String
    @Dependency private var actions: PromptActions

    init() {}
    init(promptID: UUID) { self.promptID = promptID.uuidString }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: promptID) { await actions.undo(id) }
        return .result()
    }
}

/// Takes the prompt away until the next time it opens.
struct ClosePromptIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Close a Prompt"
    static let isDiscoverable = false

    @Parameter(title: "Prompt") var promptID: String
    @Dependency private var actions: PromptActions

    init() {}
    init(promptID: UUID) { self.promptID = promptID.uuidString }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: promptID) { await actions.close(id) }
        return .result()
    }
}
