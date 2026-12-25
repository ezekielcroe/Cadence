//
//  CalendarMonitor.swift
//  Cadence
//
//  The events coming up in the phone's calendar. iOS doesn't wake Cadence
//  when the calendar changes, so events are read again each time it runs.
//

import EventKit
import Foundation

@MainActor
final class CalendarMonitor {

    struct Source: Identifiable, Hashable {
        let id: String
        let name: String
    }

    static var isAllowed: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }

    /// The calendar changed while Cadence was running.
    var onChange: (() -> Void)?

    private static let store = EKEventStore()
    private var observer: (any NSObjectProtocol)?

    static func requestAccess() async {
        _ = try? await store.requestFullAccessToEvents()
    }

    /// Every calendar on the phone, by name.
    static func sources() -> [Source] {
        guard Self.isAllowed else { return [] }
        return store.calendars(for: .event)
            .map { Source(id: $0.calendarIdentifier, name: $0.title) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// What's coming up, if any of these prompts depend on it. All-day
    /// events have no moment to ask at, and declined ones aren't yours.
    func events(for prompts: [PlannedPrompt], now: Date = Date(), daysAhead: Int = 8) -> [CalendarEvent] {
        guard Self.isAllowed, prompts.contains(where: { $0.prompt.trigger.kind == .event }) else { return [] }
        observe()
        let start = now.addingTimeInterval(-86_400), end = now.addingTimeInterval(Double(daysAhead) * 86_400)
        return Self.store.events(matching: Self.store.predicateForEvents(withStart: start, end: end, calendars: nil))
            .filter { event in
                !event.isAllDay && event.status != .canceled
                    && event.attendees?.first(where: \.isCurrentUser)?.participantStatus != .declined
            }
            .map { CalendarEvent(title: $0.title ?? "", calendarID: $0.calendar.calendarIdentifier,
                                 start: $0.startDate, end: $0.endDate) }
    }

    private func observe() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: Self.store, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.onChange?() }
        }
    }
}
