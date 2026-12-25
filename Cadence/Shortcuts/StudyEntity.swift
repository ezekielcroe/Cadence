//
//  StudyEntity.swift
//  Cadence
//
//  A study, as Siri and Shortcuts know it.
//

import AppIntents
import Foundation

struct StudyEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Study"
    static let defaultQuery = StudyEntityQuery()

    let id: UUID
    @Property(title: "Name") var name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    init(_ study: Study) {
        id = study.id
        name = study.name
    }
}

struct StudyEntityQuery: EntityStringQuery {
    @Dependency private var actions: StudyShortcutActions

    @MainActor
    func entities(for identifiers: [UUID]) async throws -> [StudyEntity] {
        actions.studies().filter { identifiers.contains($0.id) }.map(StudyEntity.init)
    }

    @MainActor
    func entities(matching string: String) async throws -> [StudyEntity] {
        actions.studies().filter { $0.name.localizedStandardContains(string) }.map(StudyEntity.init)
    }

    /// The ones that are running. A finished study takes no more entries.
    @MainActor
    func suggestedEntities() async throws -> [StudyEntity] {
        actions.studies().map(StudyEntity.init)
    }
}

/// What the actions call. The app supplies it at launch.
@MainActor
final class StudyShortcutActions {
    let studies: () -> [Study]
    let ask:     (UUID, Int) async throws -> Void
    let record:  (UUID, TimerChange) async throws -> Void

    init(studies: @escaping () -> [Study], ask: @escaping (UUID, Int) async throws -> Void,
         record: @escaping (UUID, TimerChange) async throws -> Void) {
        self.studies = studies
        self.ask = ask
        self.record = record
    }
}

enum StudyShortcutError: Error, CustomLocalizedStringResourceConvertible {
    case finished, promptsOff

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .finished:   "That study has finished. Choose another in this shortcut."
        case .promptsOff: "Notifications are turned off in Cadence’s settings."
        }
    }
}
