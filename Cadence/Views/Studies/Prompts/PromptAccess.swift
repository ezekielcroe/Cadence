//
//  PromptAccess.swift
//  Cadence
//
//  The permissions prompts depend on. Each is asked for when a prompt
//  first needs it.
//

import CoreLocation
import EventKit
import FamilyControls
import Observation
import UIKit
import UserNotifications

@MainActor
@Observable
final class PromptAccess: NSObject, CLLocationManagerDelegate {

    /// Something standing in a prompt's way, and what can be done about it.
    enum Problem: Equatable {
        case notifications, locationOff, locationNotAlways, placesUnavailable, phoneUse, apps
        case health, healthUnavailable, calendar, calendarOff, calendars, studyFinished, backgroundOff

        enum Remedy { case ask, settings }

        var text: String {
            switch self {
            case .notifications:     "Notifications are off for Cadence."
            case .locationOff:       "Location is off for Cadence."
            case .locationNotAlways: "Set Location to Always, so this works while Cadence is closed."
            case .placesUnavailable: "This device can’t tell Cadence when you arrive or leave."
            case .phoneUse:          "Cadence needs Screen Time access for this."
            case .apps:              "Choose the apps for this prompt."
            case .health:            "Cadence needs to read this from Health."
            case .healthUnavailable: "This device doesn’t have Health."
            case .calendar:          "Cadence needs to see your calendar for this."
            case .calendarOff:       "Calendar access is off for Cadence."
            case .calendars:         "Choose the calendars for this prompt."
            case .studyFinished:     "The study it follows has finished."
            case .backgroundOff:     "Turn on Background App Refresh, so this works while Cadence is closed."
            }
        }

        /// Nil when nothing outside the prompt's own form would help.
        var remedy: Remedy? {
            switch self {
            case .phoneUse, .health, .calendar:
                .ask
            case .notifications, .locationOff, .locationNotAlways, .calendarOff, .backgroundOff:
                .settings
            case .placesUnavailable, .apps, .healthUnavailable, .calendars, .studyFinished:
                nil
            }
        }
    }

    private(set) var location: CLAuthorizationStatus = .notDetermined
    private(set) var allowsPhoneUse = false
    private(set) var allowsNotifications = true
    private var allowsBackground = true
    private var calendar: EKAuthorizationStatus = .notDetermined
    private var askedHealth: Set<HealthMonitor.Subject> = []

    var allowsCalendar: Bool { calendar == .fullAccess }

    @ObservationIgnored private var manager: CLLocationManager?

    /// Checks again. Nothing is asked for here.
    func refresh() async {
        if manager == nil {
            manager = CLLocationManager()
            manager?.delegate = self
        }
        location = manager?.authorizationStatus ?? .notDetermined
        allowsPhoneUse = PhoneUseMonitor.isAllowed
        calendar = EKEventStore.authorizationStatus(for: .event)
        allowsBackground = UIApplication.shared.backgroundRefreshStatus == .available
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        allowsNotifications = status != .denied
        guard HealthMonitor.isAvailable else { return }
        for subject in HealthMonitor.Subject.allCases where await HealthMonitor.hasAsked(about: subject) {
            askedHealth.insert(subject)
        }
    }

    // MARK: - Asking

    /// Asks for whatever this trigger can't work without. iOS shows each
    /// question only once.
    func request(for trigger: PromptTrigger) async {
        await refresh()
        switch trigger {
        case .place, .visit:
            requestLocation()
        case .use:
            guard !allowsPhoneUse else { return }
            try? await AuthorizationCenter.shared.requestAuthorization(for: .individual)
        case .workout, .wakeUp, .steps:
            guard HealthMonitor.isAvailable, let subject = HealthMonitor.Subject(trigger) else { return }
            await HealthMonitor.requestAccess(to: subject)
        case .event:
            guard !allowsCalendar else { return }
            await CalendarMonitor.requestAccess()
        default:
            return
        }
        await refresh()
        // A prompt that was waiting for this can start.
        PromptManager.shared.sync()
    }

    func requestLocation() {
        guard location == .notDetermined || location == .authorizedWhenInUse else { return }
        manager?.requestAlwaysAuthorization()
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in location = status }
    }

    // MARK: - Problems

    /// `studies` are all the ones there are, for prompts that follow another.
    func problem(with prompt: StudyPrompt, among studies: [Study]) -> Problem? {
        triggerProblem(prompt.trigger, among: studies)
            ?? (prompt.place != nil ? placeProblem : nil)
            ?? (prompt.trigger.isReported || prompt.place != nil ? backgroundProblem : nil)
            ?? (!prompt.isSilent && !allowsNotifications ? .notifications : nil)
    }

    private func triggerProblem(_ trigger: PromptTrigger, among studies: [Study]) -> Problem? {
        switch trigger {
        case .use(let use):
            return use.needsApps ? .apps : allowsPhoneUse ? nil : .phoneUse
        case .visit:
            return locationProblem
        case .workout, .wakeUp, .steps:
            guard HealthMonitor.isAvailable else { return .healthUnavailable }
            return HealthMonitor.Subject(trigger).map(askedHealth.contains) == true ? nil : .health
        case .event(let event):
            guard allowsCalendar else { return [.denied, .restricted].contains(calendar) ? .calendarOff : .calendar }
            return event.calendars?.isEmpty == true ? .calendars : nil
        case .logged(let followUp):
            guard let id = followUp.studyID else { return nil }
            return StudyStore.running(studies).contains { $0.id == id } ? nil : .studyFinished
        default:
            return nil
        }
    }

    /// iOS wakes Cadence for places and Health only while this is on.
    private var backgroundProblem: Problem? { allowsBackground ? nil : .backgroundOff }

    private var placeProblem: Problem? {
        CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self) ? locationProblem : .placesUnavailable
    }

    private var locationProblem: Problem? {
        switch location {
        case .denied, .restricted:                 .locationOff
        case .authorizedWhenInUse, .notDetermined: .locationNotAlways
        default:                                   nil
        }
    }
}
