//
//  PromptRefresh.swift
//  Cadence
//
//  Asks iOS for a moment in the background a few times a day. Random and
//  repeating prompts are topped up then, and calendar events read again.
//  iOS decides when, and gives more to apps that are used often.
//

import BackgroundTasks

enum PromptRefresh {

    /// Also listed in Info.plist.
    static let identifier = "GeekyZeke.Cadence.prompts"

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 4 * 60 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }
}
