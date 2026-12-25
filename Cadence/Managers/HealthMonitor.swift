//
//  HealthMonitor.swift
//  Cadence
//
//  Asks Health to say when there's a new workout, more sleep or more
//  steps. iOS wakes Cadence for it, though not always straight away, and
//  steps at most once an hour. Health can't be read while the phone is
//  locked, so news from then waits for the next time.
//

import Foundation
import HealthKit
import OSLog

@MainActor
final class HealthMonitor {

    nonisolated enum Subject: String, CaseIterable {
        case workouts, sleep, steps

        init?(_ trigger: PromptTrigger) {
            switch trigger.kind {
            case .workout: self = .workouts
            case .wakeUp:  self = .sleep
            case .steps:   self = .steps
            default:       return nil
            }
        }

        var type: HKSampleType {
            switch self {
            case .workouts: .workoutType()
            case .sleep:    HKCategoryType(.sleepAnalysis)
            case .steps:    HKQuantityType(.stepCount)
            }
        }
    }

    enum News {
        case workouts([DateInterval])
        case night(DateInterval)
        case steps(Int)
    }

    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    /// Runs before Health is told its news was received, so iOS keeps
    /// Cadence awake until the prompt is on its way.
    var onNews: ((News) async -> Void)?

    private static let store = HKHealthStore()
    private var queries: [Subject: HKObserverQuery] = [:]
    private let defaults = UserDefaults.standard
    private let inUseKey = "healthMonitorInUse"

    private var inUse: Set<Subject> {
        get { Set((defaults.stringArray(forKey: inUseKey) ?? []).compactMap(Subject.init)) }
        set { defaults.set(newValue.map(\.rawValue).sorted(), forKey: inUseKey) }
    }

    /// Has to run at launch, because iOS only hands over the news that woke
    /// Cadence to a query that's already there.
    func start() { observe(inUse) }

    /// Watches exactly what these prompts need.
    func watch(_ prompts: [PlannedPrompt]) {
        let wanted = Set(prompts.compactMap { Subject($0.prompt.trigger) })
        guard Self.isAvailable, wanted != inUse || wanted != Set(queries.keys) else { return }
        for subject in Set(queries.keys).union(inUse).subtracting(wanted) {
            if let query = queries.removeValue(forKey: subject) { Self.store.stop(query) }
            Self.store.disableBackgroundDelivery(for: subject.type) { _, _ in }
        }
        inUse = wanted
        observe(wanted)
    }

    private func observe(_ subjects: Set<Subject>) {
        guard Self.isAvailable else { return }
        for subject in subjects where queries[subject] == nil {
            let query = Self.query(for: subject) { [weak self] in
                await self?.check(subject)
            } onFailure: { [weak self] in
                await self?.drop(subject)
            }
            queries[subject] = query
            Self.store.execute(query)
            Self.store.enableBackgroundDelivery(for: subject.type, frequency: .immediate) { _, error in
                guard let error else { return }
                Logger.prompts.error("Health won’t wake Cadence: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Health calls this off the main thread.
    private nonisolated static func query(for subject: Subject, onChange: @escaping @Sendable () async -> Void,
                                          onFailure: @escaping @Sendable () async -> Void) -> HKObserverQuery {
        HKObserverQuery(sampleType: subject.type, predicate: nil) { _, done, error in
            Task {
                if error == nil { await onChange() } else { await onFailure() }
                done()
            }
        }
    }

    /// A query stops for good when it fails, as it does before Health has
    /// been asked. The next `watch` starts another.
    private func drop(_ subject: Subject) {
        if let query = queries.removeValue(forKey: subject) { Self.store.stop(query) }
    }

    // MARK: - Reading

    /// Looks at everything in use. For when Cadence opens, in case Health
    /// was locked when its news came.
    func checkAll() async {
        for subject in inUse { await check(subject) }
    }

    private func check(_ subject: Subject) async {
        do {
            switch subject {
            case .workouts:
                let workouts = try await self.workouts()
                if !workouts.isEmpty { await onNews?(.workouts(workouts)) }
            case .sleep:
                if let night = SleepNight.latest(in: try await sleep()) { await onNews?(.night(night)) }
            case .steps:
                await onNews?(.steps(try await stepsToday()))
            }
        } catch {
            Logger.prompts.notice("Can’t read \(subject.rawValue, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    private func workouts(since days: Int = 2) async throws -> [DateInterval] {
        let recent = HKQuery.predicateForSamples(withStart: Date(timeIntervalSinceNow: Double(-days * 86_400)), end: nil)
        return try await HKSampleQueryDescriptor(predicates: [.workout(recent)], sortDescriptors: [SortDescriptor(\.endDate)])
            .result(for: Self.store)
            .map { DateInterval(start: $0.startDate, end: $0.endDate) }
    }

    private func sleep() async throws -> [DateInterval] {
        let recent = HKQuery.predicateForSamples(withStart: Date(timeIntervalSinceNow: -36 * 3600), end: nil)
        let samples = try await HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: recent)],
            sortDescriptors: [SortDescriptor(\.startDate)]).result(for: Self.store)
        let asleep = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
        // Without a watch, time in bed is all there is.
        let pieces = samples.contains { asleep.contains($0.value) }
            ? samples.filter { asleep.contains($0.value) }
            : samples.filter { $0.value == HKCategoryValueSleepAnalysis.inBed.rawValue }
        return pieces.map { DateInterval(start: $0.startDate, end: $0.endDate) }
    }

    private func stepsToday() async throws -> Int {
        let today = HKQuery.predicateForSamples(withStart: Calendar.current.startOfDay(for: Date()), end: nil)
        let total = try await HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(.stepCount), predicate: today),
            options: .cumulativeSum).result(for: Self.store)
        return Int(total?.sumQuantity()?.doubleValue(for: .count()) ?? 0)
    }

    // MARK: - Permission

    /// Health never says whether reading was allowed, only whether it has
    /// been asked about.
    static func hasAsked(about subject: Subject) async -> Bool {
        (try? await store.statusForAuthorizationRequest(toShare: [], read: [subject.type])) == .unnecessary
    }

    static func requestAccess(to subject: Subject) async {
        try? await store.requestAuthorization(toShare: [], read: [subject.type])
    }
}
