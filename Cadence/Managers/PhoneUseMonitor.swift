//
//  PhoneUseMonitor.swift
//  Cadence
//
//  Asks Screen Time to say when the phone, or the chosen apps, have been
//  used for long enough. The answer goes to the CadenceUseMonitor
//  extension, which runs even when Cadence is closed.
//

import DeviceActivity
import FamilyControls
import Foundation
import OSLog

@MainActor
struct PhoneUseMonitor {

    let memory: PromptMemory
    private let center = DeviceActivityCenter()

    init(memory: PromptMemory) { self.memory = memory }

    static var isAllowed: Bool {
        ![.notDetermined, .denied].contains(AuthorizationCenter.shared.authorizationStatus)
    }

    /// Starting again sets the time used so far back to nothing, so a rule
    /// that hasn't changed is left running.
    func watch(_ prompts: [PlannedPrompt], now: Date = Date()) {
        let before = memory.useRules
        var rules: [String: PhoneUseRule] = [:]
        let wanted = Self.isAllowed ? prompts : []
        let running = wanted.isEmpty && before.isEmpty ? [] : Set(center.activities.map(\.rawValue))

        for planned in wanted {
            guard let use = planned.prompt.use else { continue }
            let key = planned.id.uuidString
            let rule = PhoneUseRule(window: planned.prompt.hours, use: use)
            if before[key] == rule && running.contains(key) {
                rules[key] = rule
            } else if start(planned.id, rule) {
                rules[key] = rule
                memory.setWatchedSince(now, for: planned.id)
            }
        }
        let stopped = Set(before.keys).union(running).subtracting(rules.keys)
        if !stopped.isEmpty { center.stopMonitoring(stopped.map { DeviceActivityName($0) }) }
        if rules != before { memory.useRules = rules }
    }

    private func start(_ id: UUID, _ rule: PhoneUseRule) -> Bool {
        func clock(_ minutes: Int) -> DateComponents { DateComponents(hour: minutes / 60 % 24, minute: minutes % 60) }
        let schedule = DeviceActivitySchedule(
            intervalStart: clock(rule.window?.start ?? 0),
            intervalEnd: rule.window.map { clock($0.end) } ?? DateComponents(hour: 23, minute: 59),
            repeats: true)
        let apps = Self.selection(from: rule.use.apps)
        // With nothing named, iOS adds up the use of every app.
        let event = DeviceActivityEvent(applications: apps.applicationTokens, categories: apps.categoryTokens,
                                        webDomains: apps.webDomainTokens,
                                        threshold: DateComponents(minute: rule.use.minutes),
                                        includesPastActivity: false)
        do {
            try center.startMonitoring(DeviceActivityName(id.uuidString), during: schedule,
                                       events: [DeviceActivityEvent.Name(id.uuidString): event])
            return true
        } catch {
            Logger.prompts.error("Can’t watch phone use: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    // MARK: - Chosen apps

    static func selection(from data: Data?) -> FamilyActivitySelection {
        data.flatMap { try? JSONDecoder().decode(FamilyActivitySelection.self, from: $0) } ?? FamilyActivitySelection()
    }

    /// Empty when nothing was chosen, so it can't be taken for "any app".
    static func data(from selection: FamilyActivitySelection) -> Data {
        guard selection.chosenCount > 0 else { return Data() }
        return (try? JSONEncoder().encode(selection)) ?? Data()
    }
}

extension FamilyActivitySelection {
    var chosenCount: Int { applicationTokens.count + categoryTokens.count + webDomainTokens.count }
}
