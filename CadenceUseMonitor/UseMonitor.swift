//
//  UseMonitor.swift
//  CadenceUseMonitor
//
//  iOS runs this for a moment when a prompt's phone use is reached, even
//  if Cadence is closed.
//

import DeviceActivity
import Foundation
import UserNotifications

final class UseMonitor: DeviceActivityMonitor {

    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        guard let id = UUID(uuidString: event.rawValue) else { return }

        let outcome = PromptRunner(plan: .load(), memory: PromptMemory()).useReached(id)
        guard case .ask(let planned) = outcome else { return }

        // The extension is put away as soon as this returns, so wait for
        // the notification to be handed over.
        let delivered = DispatchSemaphore(value: 0)
        UNUserNotificationCenter.current().add(PromptNotification.request(for: planned)) { _ in delivered.signal() }
        _ = delivered.wait(timeout: .now() + 3)
    }
}
