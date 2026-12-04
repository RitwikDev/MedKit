//
//  NotificationViewModel.swift
//  MedKit
//

import Foundation
import OSLog
import UserNotifications

@Observable
@MainActor
class NotificationViewModel {
    let notificationManager: NotificationManagerProtocol
    var notificationRequests: [UNNotificationRequest] = []
    var errorMessage: String? = nil
    
    private let logger = Logger(subsystem: "com.rss.MedKit", category: "NotificationViewModel")

    init(notificationManager: NotificationManagerProtocol = NotificationManager.shared) {
        self.notificationManager = notificationManager
    }
    
    /// Requests authorisation to deliver notifications
    func requestAuthorisation() {
        notificationManager.requestAuthorisation()
    }
    
    /// Registers all notification categories
    func registerCategories() {
        notificationManager.registerCategories()
    }
    
    /// Schedules notifications for the given medicine
    ///
    /// - Parameter medicine: Medicine for which the notification needs to be scheduled
    ///
    func scheduleInitialNotification(for medicine: Medicine) {
        do {
            try notificationManager.scheduleInitialNotification(for: medicine)
        } catch {
            logger.error("Error scheduling initial notification: \(error.localizedDescription, privacy: .public)")
            errorMessage = AppError.notificationScheduleFailed.errorDescription
        }
    }
    
    /// Returns all pending notification requests made by the application
    ///
    func getPendingNotificationRequests() async {
        self.notificationRequests = await notificationManager.getPendingNotificationRequests()
            .sorted {
                let titleComparison = $0.content.title.localizedCaseInsensitiveCompare(
                    $1.content.title
                )
                
                if titleComparison != .orderedSame {
                    return titleComparison == .orderedAscending
                }
                
                let date1 = nextTriggerDate(for: $0)
                let date2 = nextTriggerDate(for: $1)
                
                return (date1 ?? .distantFuture) < (date2 ?? .distantFuture)
            }
    }
    
    /// Removes the pending notifications associated with the given medicineId
    ///  
    /// - Parameter medicineId: Id of the medicine whose notifications have to be removed
    ///  
    func removePendingNotificationRequests(for medicineId: UUID) {
        Task {
            await notificationManager.removePendingNotificationRequests(for: medicineId)
        }
    }
    
    /// Removes the pending notifications associated with the given identifiers
    ///
    /// - Parameter identifiers: An array of `String` notification identifiers
    ///
    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        notificationManager.removePendingNotificationRequests(withIdentifiers: identifiers)
    }
    
    /// Removes all pending notification requests made by the application
    func removeAllPendingNotificationRequests() {
        notificationManager.removeAllPendingNotificationRequests()
    }
    
    /// Rebuilds regular dosage notifications and reschedules irregular ones if none are currently pending
    func reschedulePendingIrregularNotificationsIfNeeded() {
        Task {
            await notificationManager.reschedulePendingIrregularNotificationsIfNeeded()
        }
    }
    
    private func nextTriggerDate(for request: UNNotificationRequest) -> Date? {
        if let trigger = request.trigger as? UNCalendarNotificationTrigger {
            return trigger.nextTriggerDate()
        }
        
        if let trigger = request.trigger as? UNTimeIntervalNotificationTrigger {
            return trigger.nextTriggerDate()
        }
        
        return nil
    }
}
