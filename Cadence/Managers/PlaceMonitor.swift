//
//  PlaceMonitor.swift
//  Cadence
//
//  Asks iOS to say when the phone reaches or leaves a prompt's place, or
//  any place at all. iOS wakes Cadence for it, which needs location access
//  set to Always.
//
//  This uses region monitoring. The newer CLMonitor covers the same ground,
//  but developers report it missing crossings since iOS 18. Neither works in
//  the simulator, so changes here need trying on an iPhone.
//

import CoreLocation
import OSLog

@MainActor
final class PlaceMonitor: NSObject, CLLocationManagerDelegate {

    enum Report {
        /// The phone went in or out just now.
        case crossed(isInside: Bool)
        /// Which side it was already on when Cadence asked.
        case found(isInside: Bool)
    }

    var onReport: ((UUID, Report) async -> Void)?
    /// The phone settled somewhere, or left. iOS works this out by itself,
    /// often some minutes afterwards.
    var onVisit: ((PromptPlace.Moment, PromptHappening) async -> Void)?

    private var manager: CLLocationManager?
    private var asked: Set<String> = []
    private let defaults = UserDefaults.standard
    private let isUsedKey = "placeMonitorInUse"

    /// Has to run at launch: iOS hands over the crossing that woke Cadence
    /// as soon as there is a manager to hand it to.
    func start() {
        if defaults.bool(forKey: isUsedKey) { _ = openManager() }
    }

    /// Watches exactly these places. A place that moved is a new one.
    func watch(_ prompts: [PlannedPrompt], isSideKnown: (UUID) -> Bool) {
        let wanted = Dictionary(prompts.compactMap { planned in
            planned.prompt.place.map { (Self.identifier(planned.id, $0), $0) }
        }, uniquingKeysWith: { first, _ in first })

        let wantsVisits = prompts.contains { $0.prompt.trigger.kind == .visit }

        // Nothing to watch now or before: leave location services alone.
        let isNeeded = !wanted.isEmpty || wantsVisits
        guard isNeeded || defaults.bool(forKey: isUsedKey) else { return }
        defaults.set(isNeeded, forKey: isUsedKey)

        let manager = openManager()
        if wantsVisits { manager.startMonitoringVisits() } else { manager.stopMonitoringVisits() }
        let watched = Dictionary(manager.monitoredRegions.map { ($0.identifier, $0) }, uniquingKeysWith: { first, _ in first })
        for (identifier, region) in watched where wanted[identifier] == nil { manager.stopMonitoring(for: region) }
        for (identifier, place) in wanted {
            if let region = watched[identifier] {
                if let id = Self.promptID(in: identifier), !isSideKnown(id) { ask(about: region) }
            } else {
                let centre = CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)
                manager.startMonitoring(for: CLCircularRegion(center: centre, radius: place.radius, identifier: identifier))
            }
        }
    }

    private func openManager() -> CLLocationManager {
        if let manager { return manager }
        let manager = CLLocationManager()
        manager.delegate = self
        self.manager = manager
        return manager
    }

    private func ask(about region: CLRegion) {
        asked.insert(region.identifier)
        manager?.requestState(for: region)
    }

    private func report(_ report: Report, for identifier: String) {
        guard let id = Self.promptID(in: identifier) else { return }
        Task { await onReport?(id, report) }
    }

    // MARK: - What iOS says

    nonisolated func locationManager(_ manager: CLLocationManager, didStartMonitoringFor region: CLRegion) {
        MainActor.assumeIsolated { ask(about: region) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        MainActor.assumeIsolated { report(.crossed(isInside: true), for: region.identifier) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
        MainActor.assumeIsolated { report(.crossed(isInside: false), for: region.identifier) }
    }

    /// iOS also sends this with every crossing, which is reported above, so
    /// only an answer Cadence asked for is used.
    nonisolated func locationManager(_ manager: CLLocationManager, didDetermineState state: CLRegionState, for region: CLRegion) {
        MainActor.assumeIsolated {
            guard state != .unknown, asked.remove(region.identifier) != nil else { return }
            report(.found(isInside: state == .inside), for: region.identifier)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didVisit visit: CLVisit) {
        guard let (moment, happening) = Self.reading(arrival: visit.arrivalDate, departure: visit.departureDate) else { return }
        Task { @MainActor in await onVisit?(moment, happening) }
    }

    /// A visit still going on has no end yet, and one whose start iOS
    /// missed has no length to go by.
    nonisolated static func reading(arrival: Date, departure: Date) -> (PromptPlace.Moment, PromptHappening)? {
        if departure == .distantFuture {
            return arrival == .distantPast ? nil : (.arriving, PromptHappening(at: arrival))
        }
        let span = arrival == .distantPast || arrival > departure ? nil : DateInterval(start: arrival, end: departure)
        return (.leaving, PromptHappening(at: departure, span: span))
    }

    nonisolated func locationManager(_ manager: CLLocationManager, monitoringDidFailFor region: CLRegion?, withError error: Error) {
        Logger.prompts.error("Can’t watch a place: \(error.localizedDescription, privacy: .public)")
    }

    // MARK: - Names

    private static func identifier(_ id: UUID, _ place: PromptPlace) -> String {
        "\(id.uuidString)|\(place.latitude),\(place.longitude),\(place.radius)"
    }

    private static func promptID(in identifier: String) -> UUID? {
        identifier.split(separator: "|").first.flatMap { UUID(uuidString: String($0)) }
    }
}
