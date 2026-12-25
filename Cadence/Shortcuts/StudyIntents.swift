//
//  StudyIntents.swift
//  Cadence
//
//  Cadence's actions in Shortcuts. An automation there can run them when an
//  app opens, an alarm stops, a tag is tapped, and so on.
//

import AppIntents

/// Being a Live Activity intent is what lets it reach the Dynamic Island
/// while Cadence is closed.
struct AskAboutStudyIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Ask About a Study"
    static let description = IntentDescription(
        "Shows a study’s prompt in the Dynamic Island and on the Lock Screen, or as a notification.")

    @Parameter(title: "Study") var study: StudyEntity
    @Parameter(title: "Minutes", description: "How long the prompt stays up.", default: 30, inclusiveRange: (5, 240))
    var minutes: Int

    @Dependency private var actions: StudyShortcutActions

    static var parameterSummary: some ParameterSummary {
        Summary("Ask about \(\.$study) for \(\.$minutes) minutes")
    }

    func perform() async throws -> some IntentResult {
        try await actions.ask(study.id, minutes)
        return .result()
    }
}

struct LogStudyIntent: AppIntent {
    static let title: LocalizedStringResource = "Log in a Study"
    static let description = IntentDescription(
        "Adds an entry to a study without asking, or starts and stops its timer.")

    @Parameter(title: "Study") var study: StudyEntity
    @Parameter(title: "Timer", description: "Used by studies that time how long something lasts.", default: .switchOver)
    var timer: TimerChange

    @Dependency private var actions: StudyShortcutActions

    static var parameterSummary: some ParameterSummary {
        Summary("Log in \(\.$study)") { \.$timer }
    }

    func perform() async throws -> some IntentResult {
        try await actions.record(study.id, timer)
        return .result()
    }
}

/// Saved in people's shortcuts by these names, so they can't change.
enum TimerChange: String, AppEnum {
    case start, stop
    case switchOver = "switch"

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Timer"
    static let caseDisplayRepresentations: [TimerChange: DisplayRepresentation] = [
        .start: "Start", .stop: "Stop", .switchOver: "Start or Stop",
    ]
}

/// Ready to use in Siri, Spotlight and the Action button.
struct CadenceShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: LogStudyIntent(),
                    phrases: ["Log in \(.applicationName)", "Log \(\.$study) in \(.applicationName)"],
                    shortTitle: "Log in a Study", systemImageName: "checkmark.circle")
        AppShortcut(intent: AskAboutStudyIntent(),
                    phrases: ["Ask me about a study in \(.applicationName)", "Ask me about \(\.$study) in \(.applicationName)"],
                    shortTitle: "Ask About a Study", systemImageName: "bubble")
    }
}
