//
//  PromptManager.swift
//  Cadence
//
//  Keeps everything outside the app in step with the studies' prompts:
//  notifications, the Dynamic Island, places, Health, the calendar and
//  Screen Time. It runs when a study changes, when Cadence opens, and when
//  iOS wakes it for something a prompt depends on.
//

import AppIntents
import Foundation
import OSLog
import SwiftData
import UserNotifications

extension Logger {
    nonisolated static let prompts = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Cadence", category: "prompts")
}

@MainActor
final class PromptManager {

    static let shared = PromptManager()

    private let memory = PromptMemory()
    private let places = PlaceMonitor()
    private let health = HealthMonitor()
    private let calendar = CalendarMonitor()
    private var shortcutNames: [String] = []
    private var container: ModelContainer?
    private var syncing: Task<Void, Never>?
    private var needsAnotherSync = false

    /// Called at every launch, including ones iOS makes in the background.
    func start(with container: ModelContainer) {
        self.container = container
        let actions = PromptActions(
            log:   { [weak self] in await self?.log(studyID: $0) },
            undo:  { [weak self] in await self?.undo(promptID: $0) },
            close: { [weak self] in await self?.close(promptID: $0) }
        )
        AppDependencyManager.shared.add(dependency: actions)
        let shortcuts = StudyShortcutActions(
            studies: { [weak self] in self?.runningStudies() ?? [] },
            ask:     { [weak self] in try await self?.ask(about: $0, for: $1) },
            record:  { [weak self] in try await self?.record($0, timer: $1) }
        )
        AppDependencyManager.shared.add(dependency: shortcuts)
        places.onReport = { [weak self] in await self?.placeReported($0, $1) }
        places.onVisit = { [weak self] in await self?.visitReported($0, $1) }
        places.start()
        health.onNews = { [weak self] in await self?.healthReported($0) }
        health.start()
        calendar.onChange = { [weak self] in self?.sync() }
        sync()
    }

    /// Cadence came to the front. Health may have been locked when it last
    /// had news.
    func opened() {
        sync()
        Task { await health.checkAll() }
    }

    /// iOS gave Cadence a moment in the background.
    func refresh() async {
        await syncAndWait()
        await health.checkAll()
    }

    private var allowsAsking: Bool { UserDefaults.standard.object(forKey: "notificationsEnabled") as? Bool ?? true }

    // MARK: - Keeping in step

    /// Brings everything up to date. Asking while it's already running makes
    /// it go round once more, so two never overlap.
    func sync() {
        needsAnotherSync = true
        guard syncing == nil else { return }
        syncing = Task {
            while needsAnotherSync {
                needsAnotherSync = false
                await update()
            }
            syncing = nil
        }
    }

    private func syncAndWait() async {
        sync()
        await syncing?.value
    }

    private func update() async {
        guard let context = container?.mainContext else { return }
        for entry in memory.waitingEntries() where StudyStore.store(entry, in: context) { memory.clear(entry) }
        guard let studies = try? context.fetch(FetchDescriptor<Study>()) else { return }

        var plan = PromptPlanner.plan(for: studies)
        if !allowsAsking { plan.prompts.removeAll { !$0.prompt.isSilent } }
        replacePlan(with: plan)
        for planned in plan.prompts where planned.prompt.trigger.isReported && memory.watchedSince(planned.id) == nil {
            memory.setWatchedSince(Date(), for: planned.id)
        }

        let openings = PromptPlanner.openings(in: plan, studies: studies, events: calendar.events(for: plan.prompts),
                                              isInside: { memory.state(of: $0).isInside })
        let shownByItself = await PromptIslandManager(memory: memory)
            .update(plan: plan, openings: openings, studies: studies)
        memory.scheduledIDs = PromptPlanner.schedule(openings.filter { !shownByItself.contains($0.id) },
                                                     replacing: memory.scheduledIDs)
        let running = StudyStore.running(studies)
        registerButtons(for: running)
        await clearAnswered(studies)
        places.watch(plan.prompts, isSideKnown: { memory.state(of: $0).isInside != nil })
        health.watch(plan.prompts)
        PhoneUseMonitor(memory: memory).watch(plan.prompts)

        // Siri and Shortcuts keep their own list of studies.
        let names = running.map { "\($0.id) \($0.name)" }
        if names != shortcutNames {
            shortcutNames = names
            CadenceShortcuts.updateAppShortcutParameters()
        }
    }

    /// A prompt that changed starts afresh, except that the phone is still
    /// wherever it was.
    private func replacePlan(with plan: PromptPlan) {
        let before = PromptPlan.load()
        guard plan != before else { return }
        for old in before.prompts where plan[old.id]?.prompt != old.prompt {
            memory.forget(old.id, keepingPlace: plan[old.id].map { $0.prompt.place == old.prompt.place } ?? false)
        }
        do { try plan.save() } catch {
            Logger.prompts.error("Can’t save the prompts: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// The Log button on each study's notifications, worded as on Today.
    private func registerButtons(for studies: [Study]) {
        UNUserNotificationCenter.current().setNotificationCategories(Set(studies.map { study in
            // Starting a timer opens Cadence, so it can be seen and stopped.
            let log = UNNotificationAction(identifier: PromptNotification.logAction, title: study.buttonLabel,
                                           options: study.kind == .timer ? [.foreground] : [])
            return UNNotificationCategory(identifier: PromptNotification.category(for: study.id),
                                          actions: [log], intentIdentifiers: [])
        }))
    }

    /// Takes away notifications that have been answered since they came.
    private func clearAnswered(_ studies: [Study]) async {
        let centre = UNUserNotificationCenter.current()
        let answered = await centre.deliveredNotifications().filter { notification in
            guard let id = PromptNotification.studyID(in: notification.request.content),
                  let study = studies.first(where: { $0.id == id }) else { return false }
            let newest = (study.entries.map(\.time) + [study.timerStartedAt].compactMap { $0 }).max()
            return newest.map { $0 >= notification.date } ?? false
        }
        guard !answered.isEmpty else { return }
        centre.removeDeliveredNotifications(withIdentifiers: answered.map(\.request.identifier))
    }

    // MARK: - Things that happen

    private func placeReported(_ id: UUID, _ report: PlaceMonitor.Report) async {
        let runner = PromptRunner(plan: .load(), memory: memory)
        switch report {
        case .found(let isInside):
            runner.placeFound(id, isInside: isInside)
        case .crossed(let isInside):
            await deliver([runner.placeCrossed(id, isInside: isInside)])
        }
        await syncAndWait()
    }

    private func visitReported(_ moment: PromptPlace.Moment, _ event: PromptHappening) async {
        let plan = PromptPlan.load(), runner = PromptRunner(plan: plan, memory: memory)
        await deliver(plan.prompts.filter { $0.prompt.trigger == .visit(moment) }.map { runner.happened($0.id, event) })
        await syncAndWait()
    }

    private func healthReported(_ news: HealthMonitor.News) async {
        let plan = PromptPlan.load(), runner = PromptRunner(plan: plan, memory: memory)
        var outcomes: [PromptOutcome?] = []
        for planned in plan.prompts {
            switch (planned.prompt.trigger, news) {
            case (.workout, .workouts(let workouts)):
                outcomes += workouts.map { runner.happened(planned.id, PromptHappening(at: $0.end, span: $0)) }
            case (.wakeUp, .night(let night)):
                outcomes.append(runner.happened(planned.id, PromptHappening(at: night.end, span: night)))
            case (.steps(let goal), .steps(let total)):
                outcomes.append(runner.stepsRead(planned.id, total: total, goal: goal))
            default:
                break
            }
        }
        await deliver(outcomes)
        if outcomes.contains(where: { $0 != nil }) { await syncAndWait() }
    }

    /// Entries logged without asking are stored by the next sync. While the
    /// study's timer runs there's nothing to ask.
    private func deliver(_ outcomes: [PromptOutcome?]) async {
        let timing = Set(runningStudies().filter { $0.timerStartedAt != nil }.map(\.id))
        for case .ask(let planned)? in outcomes where !timing.contains(planned.studyID) {
            try? await UNUserNotificationCenter.current().add(PromptNotification.request(for: planned))
        }
    }

    // MARK: - From Shortcuts

    private func runningStudies() -> [Study] {
        guard let context = container?.mainContext else { return [] }
        return StudyStore.running((try? context.fetch(FetchDescriptor<Study>(sortBy: [SortDescriptor(\.createdAt)]))) ?? [])
    }

    /// Puts the study's prompt in the Dynamic Island and on the Lock Screen
    /// for a while, or sends a notification where that isn't possible.
    private func ask(about studyID: UUID, for minutes: Int) async throws {
        guard let study = runningStudies().first(where: { $0.id == studyID }) else { throw StudyShortcutError.finished }
        guard allowsAsking else { throw StudyShortcutError.promptsOff }
        let island = PromptIslandManager(memory: memory)
        if await island.alert(studyID) { return }

        memory.asks[studyID.uuidString] = DateInterval(start: Date(), duration: Double(minutes * 60))
        await syncAndWait()
        if await island.alert(studyID) { return }
        memory.asks[studyID.uuidString] = nil
        let content = PromptNotification.content(studyID: studyID, name: study.name, isTimed: study.kind == .timer)
        try await UNUserNotificationCenter.current().add(PromptNotification.request(studyID, content))
    }

    private func record(_ studyID: UUID, timer: TimerChange) async throws {
        guard let context = container?.mainContext,
              let study = runningStudies().first(where: { $0.id == studyID }) else { throw StudyShortcutError.finished }
        switch (study.kind, timer) {
        case (.tap, _):                                             StudyStore.log(study, in: context)
        case (.timer, .start):                                      StudyStore.startTimer(study, in: context)
        case (.timer, .stop):                                       StudyStore.stopTimer(study, in: context)
        case (.timer, .switchOver) where study.timerStartedAt == nil: StudyStore.startTimer(study, in: context)
        case (.timer, .switchOver):                                 StudyStore.stopTimer(study, in: context)
        }
        await syncAndWait()
    }

    // MARK: - Buttons

    /// The Log button in the Dynamic Island, on the Lock Screen or on a
    /// notification. A notification only ever starts a timer.
    func log(studyID: UUID, canStopTimer: Bool = true) async {
        guard let context = container?.mainContext, let study = study(studyID, in: context),
              !StudyProgress(study).isFinished else { return }
        if study.kind == .tap {
            StudyStore.log(study, in: context)
        } else if study.timerStartedAt == nil {
            StudyStore.startTimer(study, in: context)
        } else if canStopTimer {
            StudyStore.stopTimer(study, in: context)
        }
        await syncAndWait()
    }

    /// A prompt from Shortcuts goes by its study's id.
    private func undo(promptID: UUID) async {
        let planned = PromptPlan.load()[promptID]
        guard let context = container?.mainContext,
              let opened = planned?.prompt.period(at: Date())?.start ?? memory.asks[promptID.uuidString]?.start,
              let study = study(planned?.studyID ?? promptID, in: context),
              let entry = PromptIslandManager.newestEntry(in: study, since: opened) else { return }
        StudyStore.remove(entry, in: context)
        await syncAndWait()
    }

    private func close(promptID: UUID) async {
        memory.asks[promptID.uuidString] = nil
        await PromptIslandManager(memory: memory).close(promptID)
    }

    private func study(_ id: UUID, in context: ModelContext) -> Study? {
        try? context.fetch(FetchDescriptor<Study>(predicate: #Predicate { $0.id == id })).first
    }
}
