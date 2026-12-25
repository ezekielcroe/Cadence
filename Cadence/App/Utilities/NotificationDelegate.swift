//
//  NotificationDelegate.swift
//  Cadence
//
//  Created by Zhi Zheng Yeo on 1/3/26.
//


import Foundation
import UserNotifications

class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {

    /// Called when a notification arrives while the app is in the foreground.
    /// We allow banner + sound so the timer alarm is audible/visible even
    /// when the user is looking at the app.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Show banner + play sound for all notifications while foregrounded
        completionHandler([.banner, .sound])
    }

    /// Called when the user taps a notification, which opens the app, or
    /// the Log button on a study's prompt.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        guard response.actionIdentifier == PromptNotification.logAction,
              let studyID = PromptNotification.studyID(in: response.notification.request.content) else {
            completionHandler()
            return
        }
        Task {
            await PromptManager.shared.log(studyID: studyID, canStopTimer: false)
            completionHandler()
        }
    }
}
