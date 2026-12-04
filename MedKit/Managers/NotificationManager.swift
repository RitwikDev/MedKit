//
//  NotificationManager.swift
//  MedKit
//
//  Created by Rishik Dev on 10/08/26.
//

import CoreData
import Foundation
import OSLog
import UserNotifications

class NotificationManager: NSObject, UNUserNotificationCenterDelegate, NotificationManagerProtocol {
    
    static let shared = NotificationManager()
    static let dataDidChangeNotification = Notification.Name("NotificationManagerDataDidChange")
    static let notificationTappedNotification = Notification.Name("NotificationManagerNotificationTapped")
    static let shareProcessingStarted = Notification.Name("NotificationManagerShareProcessingStarted")
    static let shareProcessingFinished = Notification.Name("NotificationManagerShareProcessingFinished")
    static let shareProcessingFailed = Notification.Name("NotificationManagerShareProcessingFailed")
    
    private let logger = Logger(subsystem: "com.rss.MedKit", category: "NotificationManager")
    
    private let categoryIdentifier = "MEDICINE_REMINDER"
    private let actionTaken = "ACTION_TAKEN"
    private let actionRemind = "ACTION_REMIND"
    private let actionSkip = "ACTION_SKIP"
    
    private let inventoryCategoryIdentifier = "INVENTORY_REMINDER"

    /// Repeat types that can't be expressed as repeating calendar triggers and are scheduled one dose at a time.
    private let irregularRepeatTypes: [RepeatType] = [.custom, .fortnightly, .quarterly, .biannually, .alternateDays]

    /// Number of upcoming dose days scheduled as one-off notifications when repeating triggers can't be used.
    private let oneOffDoseDayLimit = 7

    private override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }
    
    /// Requests authorisation to deliver notifications
    func requestAuthorisation() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if granted {
                self.registerCategories()
            } else if let error = error {
                self.logger.error("Notification authorisation denied: \(error.localizedDescription, privacy: .public)")
            }
        }
    }
    
    /// Registers all notification categories
    func registerCategories() {
        let takenAction = UNNotificationAction(
            identifier: actionTaken,
            title: String(localized: "Mark as Taken"),
            options: []
        )
        
        let remindAction = UNNotificationAction(
            identifier: actionRemind,
            title: String(localized:"Remind Me in 15 Minutes"),
            options: []
        )
        
        let skipAction = UNNotificationAction(
            identifier: actionSkip,
            title: String(localized: "Remind Me Next Time"),
            options: []
        )
        
        let medicineReminderCategory = UNNotificationCategory(
            identifier: categoryIdentifier,
            actions: [takenAction, remindAction, skipAction],
            intentIdentifiers: [],
            options: .customDismissAction
        )
        

        
        let inventoryCategory = UNNotificationCategory(
            identifier: inventoryCategoryIdentifier,
            actions: [],
            intentIdentifiers: [],
            options: .customDismissAction
        )
        
        UNUserNotificationCenter.current().setNotificationCategories([medicineReminderCategory, inventoryCategory])
    }
    
    /// Schedules notifications for the given medicine using deterministic identifiers
    ///
    /// - Parameter medicine: Medicine for which the notification needs to be scheduled
    ///
    func scheduleInitialNotification(for medicine: Medicine) throws {
        Task {
            do {
                await removePendingNotificationRequests(for: medicine.id)
                await scheduleInventoryNotifications(for: medicine)

                guard let dosage = medicine.dosage,
                      MedicineDosageHelper.getNextDosageDate(for: dosage) != nil
                        else { return }

                // Irregular Schedules
                if irregularRepeatTypes.contains(dosage.repeatType) {
                    await scheduleNextIrregularNotificationIfNeeded(for: medicine)
                    return
                }

                // Regular Schedules
                try await scheduleRegularDoseNotifications(for: medicine, dosage: dosage, content: makeDoseContent(for: medicine))
            } catch {
                self.logger.error("Failed scheduling initial notification: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    // MARK: - Regular Schedules

    /// Schedules notifications for regular (non-irregular) dosage schedules.
    ///
    /// Repeating calendar triggers can't start on a future date or stop on an end date, so they're only used
    /// when the schedule has already started and isn't about to end. Otherwise the next few dose days are
    /// scheduled as one-off notifications, which `refreshRegularDoseNotifications(for:)` tops up later.
    private func scheduleRegularDoseNotifications(
        for medicine: Medicine,
        dosage: DosageModel,
        content: UNMutableNotificationContent
    ) async throws {
        let centre = UNUserNotificationCenter.current()
        let calendar = Calendar.current
        let baseId = medicine.id.uuidString

        guard canUseRepeatingTriggers(for: dosage), let startDate = dosage.startDate else {
            let now = Date()
            for doseDay in upcomingDoseDays(for: dosage, limit: oneOffDoseDayLimit) {
                var components = calendar.dateComponents([.year, .month, .day], from: doseDay)
                for reminder in dosage.reminderTimes {
                    let timeComponents = calendar.dateComponents([.hour, .minute], from: reminder.time)
                    components.hour = timeComponents.hour
                    components.minute = timeComponents.minute

                    guard let fireDate = calendar.date(from: components), fireDate > now else { continue }
                    let notificationIdentifier = "\(baseId)-\(reminder.id)-once-\(Int(fireDate.timeIntervalSince1970))"
                    scheduleSingleNotification(content: content, date: fireDate, notificationIdentifier: notificationIdentifier)
                }
            }
            return
        }

        for reminder in dosage.reminderTimes {
            let timeComponents = calendar.dateComponents([.hour, .minute], from: reminder.time)

            var triggerComponents = DateComponents()
            triggerComponents.hour = timeComponents.hour
            triggerComponents.minute = timeComponents.minute

            switch dosage.repeatType {
            case .selectDays:
                for day in dosage.selectedDays {
                    triggerComponents.weekday = day.weekdayNumber

                    let notificationIdentifier = "\(baseId)-\(reminder.id)-day-\(day.weekdayNumber)"

                    let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComponents, repeats: true)
                    let request = UNNotificationRequest(identifier: notificationIdentifier, content: content, trigger: trigger)
                    try await centre.add(request)
                }
            case .monthly:
                triggerComponents.day = calendar.component(.day, from: startDate)
                let notificationIdentifier = "\(baseId)-\(reminder.id)-monthly"

                let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComponents, repeats: true)
                let request = UNNotificationRequest(identifier: notificationIdentifier, content: content, trigger: trigger)
                try await centre.add(request)
            case .annually:
                triggerComponents.month = calendar.component(.month, from: startDate)
                triggerComponents.day = calendar.component(.day, from: startDate)
                let notificationIdentifier = "\(baseId)-\(reminder.id)-annually"

                let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComponents, repeats: true)
                let request = UNNotificationRequest(identifier: notificationIdentifier, content: content, trigger: trigger)
                try await centre.add(request)
            case .daily:
                let notificationIdentifier = "\(baseId)-\(reminder.id)-daily"

                let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComponents, repeats: true)
                let request = UNNotificationRequest(identifier: notificationIdentifier, content: content, trigger: trigger)
                try await centre.add(request)
            default:
                break
            }
        }
    }

    /// Whether a regular schedule can be represented by repeating calendar triggers without
    /// firing before the start date or after the end date.
    private func canUseRepeatingTriggers(for dosage: DosageModel) -> Bool {
        let calendar = Calendar.current
        guard dosage.repeatType != .never, let startDate = dosage.startDate else { return false }

        // Repeating triggers fire straight away, so they can't wait for a future start date.
        guard calendar.startOfDay(for: startDate) <= calendar.startOfDay(for: Date()) else { return false }

        // Repeating triggers on the 29th–31st skip months (or non-leap years) without that day.
        if [.monthly, .annually].contains(dosage.repeatType),
           calendar.component(.day, from: startDate) > 28 {
            return false
        }

        // Repeating triggers can't stop by themselves, so switch to one-off notifications
        // once the remaining doses fit within the one-off window.
        if dosage.endDate != nil,
           upcomingDoseDays(for: dosage, limit: oneOffDoseDayLimit + 1).count <= oneOffDoseDayLimit {
            return false
        }

        return true
    }

    /// Returns up to `limit` upcoming dose days (start of day), starting today and respecting the start and end dates.
    private func upcomingDoseDays(for dosage: DosageModel, limit: Int) -> [Date] {
        let calendar = Calendar.current
        var doseDays: [Date] = []
        var searchFrom = Date()

        while doseDays.count < limit,
              let doseDay = MedicineDosageHelper.getNextDosageDate(for: dosage, startingFrom: searchFrom) {
            doseDays.append(doseDay)
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: doseDay) else { break }
            searchFrom = nextDay
        }

        return doseDays
    }

    /// Identifies pending dose notifications created by `scheduleRegularDoseNotifications`.
    private func isRegularDoseIdentifier(_ identifier: String) -> Bool {
        identifier.contains("-once-")
            || identifier.contains("-day-")
            || ["-daily", "-monthly", "-annually", "-never"].contains { identifier.hasSuffix($0) }
    }

    /// Rebuilds a medicine's regular dose notifications so that one-off windows are topped up,
    /// future start dates switch to repeating triggers once reached, and nothing fires past the end date.
    private func refreshRegularDoseNotifications(for medicine: Medicine) async {
        guard let dosage = medicine.dosage, !irregularRepeatTypes.contains(dosage.repeatType) else { return }

        let baseId = medicine.id.uuidString
        let staleIdentifiers = await getPendingNotificationRequests()
            .filter { ($0.content.userInfo["medicineId"] as? String) == baseId && isRegularDoseIdentifier($0.identifier) }
            .map { $0.identifier }
        removePendingNotificationRequests(withIdentifiers: staleIdentifiers)

        do {
            try await scheduleRegularDoseNotifications(for: medicine, dosage: dosage, content: makeDoseContent(for: medicine))
        } catch {
            logger.error("Failed refreshing dose notifications: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func makeDoseContent(for medicine: Medicine) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Time to take \(medicine.name)")

        var bodyText = String(localized: "Please Take Your Medication")
        if let dosage = medicine.dosage?.dosageQuantity {
            let unit = medicine.stock?.unit ?? ""
            let formattedDosage = dosage.formatted(.number)
            bodyText = String(localized: "Take \(formattedDosage) \(unit)")
        }

        content.body = bodyText
        content.sound = .default
        content.categoryIdentifier = categoryIdentifier
        content.userInfo = ["medicineId": medicine.id.uuidString, "medicineName": medicine.name]
        return content
    }
    
    private func scheduleInventoryNotifications(for medicine: Medicine) async {
        let baseId = medicine.id.uuidString
        let calendar = Calendar.current
        let now = Date()
        
        // Remove existing inventory notifications first
        removePendingNotificationRequests(withIdentifiers: ["\(baseId)-low-stock", "\(baseId)-expiring"])
        
        if medicine.isOnShoppingList {
            return
        }
        
        // Extract preferred hour and minute from first reminder, default to 9:00 AM
        var preferredHour = 9
        var preferredMinute = 0
        if let firstReminder = medicine.dosage?.reminderTimes.first {
            preferredHour = calendar.component(.hour, from: firstReminder.time)
            preferredMinute = calendar.component(.minute, from: firstReminder.time)
        }
        
        let injectTime = { (date: Date) -> Date? in
            var comps = calendar.dateComponents([.year, .month, .day], from: date)
            comps.hour = preferredHour
            comps.minute = preferredMinute
            return calendar.date(from: comps)
        }

        // 1. Stock Out
        if let stockOutDate = MedicineStockEndDateCalculator.calculate(stock: medicine.stock, dosage: medicine.dosage) {
            if let targetDate = calendar.date(byAdding: .day, value: -7, to: stockOutDate), 
               let triggerDate = injectTime(targetDate), triggerDate > now {
                let content = UNMutableNotificationContent()
                content.title = String(localized: "\(medicine.name) is running low")
                content.body = String(localized: "You will run out of \(medicine.name) in about a week")
                content.sound = .default
                content.categoryIdentifier = inventoryCategoryIdentifier
                content.userInfo = ["medicineId": baseId, "medicineName": medicine.name]
                
                scheduleSingleNotification(content: content, date: triggerDate, notificationIdentifier: "\(baseId)-low-stock")
            }
        }
        
        // 2. Expiry
        if let expiryDate = medicine.expiryDate {
            if let targetDate = calendar.date(byAdding: .day, value: -7, to: expiryDate),
               let triggerDate = injectTime(targetDate), triggerDate > now {
                let content = UNMutableNotificationContent()
                content.title = String(localized: "\(medicine.name) is expiring soon")
                content.body = String(localized: "\(medicine.name) expires in one week")
                content.sound = .default
                content.categoryIdentifier = inventoryCategoryIdentifier
                content.userInfo = ["medicineId": baseId, "medicineName": medicine.name]
                
                scheduleSingleNotification(content: content, date: triggerDate, notificationIdentifier: "\(baseId)-expiring")
            }
        }
    }
    
    // MARK: - UNUserNotificationCenterDelegate
    
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        
        guard let medicineIdString = userInfo["medicineId"] as? String,
              let medicineId = UUID(uuidString: medicineIdString) else {
            completionHandler()
            return
        }
        
        Task { @MainActor in
            switch response.actionIdentifier {
            case UNNotificationDefaultActionIdentifier:
                NotificationCenter.default.post(
                    name: Self.notificationTappedNotification,
                    object: nil,
                    userInfo: ["medicineId": medicineId]
                )
            case actionTaken:
                await processMedicineTaken(for: medicineId, deliveredDate: response.notification.date)
                await refreshDoseNotifications(for: medicineId)
            case actionRemind:
                remindAgainIn15Minutes(originalContent: response.notification.request.content)
            case actionSkip, UNNotificationDismissActionIdentifier:
                await refreshDoseNotifications(for: medicineId)
            default:
                break
            }
            
            completionHandler()
        }
    }
    
    /// Schedules the next dose notifications for a medicine after the user responds to one.
    private func refreshDoseNotifications(for medicineId: UUID) async {
        guard let medicine = try? MedicineReadManager.shared.fetchById(medicineId) else { return }
        await scheduleNextIrregularNotificationIfNeeded(for: medicine)
        await refreshRegularDoseNotifications(for: medicine)
    }

    // MARK: - Get Pending Notifications

    func getPendingNotificationRequests() async -> [UNNotificationRequest] {
        await UNUserNotificationCenter.current().pendingNotificationRequests()
    }
    
    // MARK: - Remove Pending Notifications
    
    func removePendingNotificationRequests(for medicineId: UUID) async {
        let pendingRequests = await getPendingNotificationRequests()
        
        let identifiersToCancel = pendingRequests.filter {
            ($0.content.userInfo["medicineId"] as? String) == medicineId.uuidString
        }.map { $0.identifier }
        
        removePendingNotificationRequests(withIdentifiers: identifiersToCancel)
    }
    
    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
    }
    
    func removeAllPendingNotificationRequests() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }
    
    // MARK: - Background Processing
    
    @MainActor
    private func processMedicineTaken(for medicineId: UUID, deliveredDate: Date) async {
        do {
            let localID = await GlobalDataManager.shared.fetchCurrentRecordName() ?? "You"
            var medicine = try MedicineReadManager.shared.fetchById(medicineId)
            
            guard let dosage = medicine.dosage else { return }

            // Add a DoseLog so the calendar agenda reflects this
            var nextLogs = medicine.doseLogs
            var wasAlreadyTaken = false
            let calendar = Calendar.current
            var eventComponents = calendar.dateComponents([.year, .month, .day], from: deliveredDate)
            
            let targetHour = calendar.component(.hour, from: deliveredDate)
            let targetMinute = calendar.component(.minute, from: deliveredDate)
            
            let matchedReminder = dosage.reminderTimes.min(by: {
                let h1 = calendar.component(.hour, from: $0.time)
                let m1 = calendar.component(.minute, from: $0.time)
                let h2 = calendar.component(.hour, from: $1.time)
                let m2 = calendar.component(.minute, from: $1.time)
                
                let diff1 = abs((h1 * 60 + m1) - (targetHour * 60 + targetMinute))
                let diff2 = abs((h2 * 60 + m2) - (targetHour * 60 + targetMinute))
                
                return diff1 < diff2
            })
            
            if let matchedReminder = matchedReminder {
                eventComponents.hour = calendar.component(.hour, from: matchedReminder.time)
                eventComponents.minute = calendar.component(.minute, from: matchedReminder.time)
                
                if let finalDate = calendar.date(from: eventComponents) {
                    if let idx = nextLogs.firstIndex(where: { calendar.isDate($0.date, equalTo: finalDate, toGranularity: .minute) }) {
                        wasAlreadyTaken = nextLogs[idx].isTaken
                        nextLogs[idx].isTaken = true
                        nextLogs[idx].takenByUserName = localID
                    } else {
                        nextLogs.append(DoseLogModel(date: finalDate, isTaken: true, takenByUserName: localID))
                    }
                }
            }
            medicine.doseLogs = nextLogs

            // Only deduct stock once per dose, e.g. when both the reminder and its snooze are marked as taken.
            if let stock = medicine.stock, !wasAlreadyTaken {
                let newQuantity = MedicineStockQuantityUpdater.update(
                    isIncrement: false,
                    quantity: stock.quantity,
                    dosage: dosage
                )

                medicine.stock?.quantity = newQuantity

                let stockEndDate = MedicineStockEndDateCalculator.calculate(stock: medicine.stock, dosage: dosage)
                medicine.stock?.endDate = stockEndDate ?? .distantFuture

                let wasOnShoppingList = medicine.isOnShoppingList
                if ShoppingListPopulationHelper.shouldPopulate(stockEndDate: stockEndDate, expiryDate: medicine.expiryDate, stockQuantity: medicine.stock?.quantity) {
                    medicine.isOnShoppingList = true
                    if !wasOnShoppingList {
                        await self.scheduleImmediateShoppingListNotification(for: medicine)
                    }
                }
            }

            try MedicineWriteManager.shared.save(medicine)
            NotificationCenter.default.post(name: Self.dataDidChangeNotification, object: nil)
            
            await scheduleInventoryNotifications(for: medicine)
            
        } catch {
            self.logger.error("Failed to process medicine in the background: \(error.localizedDescription, privacy: .public)")
        }
    }
    
    func scheduleNextIrregularNotificationIfNeeded(for medicineId: UUID) async {
        guard let medicine = try? MedicineReadManager.shared.fetchById(medicineId),
              medicine.dosage != nil else { return }
        await scheduleNextIrregularNotificationIfNeeded(for: medicine)
    }
    
    /// Schedules the next occurrence of each reminder for an irregular schedule.
    ///
    /// Each reminder is scheduled independently, so responding to one reminder never
    /// replaces another reminder that is still due later the same day.
    func scheduleNextIrregularNotificationIfNeeded(for medicine: Medicine) async {
        guard let dosage = medicine.dosage else { return }
        guard irregularRepeatTypes.contains(dosage.repeatType) else { return }

        let now = Date()
        let baseId = medicine.id.uuidString
        let content = makeDoseContent(for: medicine)

        for reminderTime in dosage.reminderTimes {
            guard let fireDate = nextFireDate(for: reminderTime, dosage: dosage, after: now) else { continue }

            let notificationIdentifier = "\(baseId)-\(reminderTime.id)-irregular"
            scheduleSingleNotification(content: content, date: fireDate, notificationIdentifier: notificationIdentifier)
        }
    }

    /// The next time a reminder should fire: today if today is a dose day and the time hasn't passed, otherwise the following dose day.
    private func nextFireDate(for reminder: ReminderTime, dosage: DosageModel, after now: Date) -> Date? {
        let calendar = Calendar.current
        let timeComponents = calendar.dateComponents([.hour, .minute], from: reminder.time)
        var searchFrom = now

        // The first dose day found is today at the earliest, so the second is always after now.
        for _ in 0..<2 {
            guard let doseDay = MedicineDosageHelper.getNextDosageDate(for: dosage, startingFrom: searchFrom) else { return nil }

            var components = calendar.dateComponents([.year, .month, .day], from: doseDay)
            components.hour = timeComponents.hour
            components.minute = timeComponents.minute

            if let fireDate = calendar.date(from: components), fireDate > now {
                return fireDate
            }

            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: doseDay) else { return nil }
            searchFrom = nextDay
        }

        return nil
    }
    
    func reschedulePendingIrregularNotificationsIfNeeded() async {
        guard let medicines = try? MedicineReadManager.shared.fetchAll() else { return }

        // Remove notifications for medicines that no longer exist, e.g. deleted on another device or unshared.
        let existingIds = Set(medicines.map { $0.id.uuidString })
        let orphanedIdentifiers = await getPendingNotificationRequests()
            .filter { request in
                guard let medicineId = request.content.userInfo["medicineId"] as? String else { return false }
                return !existingIds.contains(medicineId)
            }
            .map { $0.identifier }
        removePendingNotificationRequests(withIdentifiers: orphanedIdentifiers)

        // Schedules are rebuilt every time: regular one-off windows stay topped up and nothing remains
        // scheduled past a medicine's end date, and every irregular reminder gets its next occurrence
        // (each one has a fixed identifier, so rescheduling replaces rather than duplicates).
        for medicine in medicines {
            await refreshRegularDoseNotifications(for: medicine)
            await scheduleNextIrregularNotificationIfNeeded(for: medicine)
        }
    }
    
    private func scheduleSingleNotification(
        content: UNMutableNotificationContent,
        date: Date,
        notificationIdentifier: String
    ) {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: notificationIdentifier, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }
    
    private func remindAgainIn15Minutes(originalContent: UNNotificationContent) {
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 900, repeats: false)
        
        // Prevent stacking duplicate snoozes by using a deterministic ID
        let medId = (originalContent.userInfo["medicineId"] as? String) ?? UUID().uuidString
        let identifier = "\(medId)-snooze"
        
        let request = UNNotificationRequest(
            identifier: identifier,
            content: originalContent,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request)
    }
    private func scheduleImmediateShoppingListNotification(for medicine: Medicine) async {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Stock is running low")
        content.body = String(localized: "Added \(medicine.name) to your shopping list")
        content.sound = .default
        
        content.userInfo = ["medicineId": medicine.id.uuidString, "medicineName": medicine.name]
        
        let medIdString = medicine.id.uuidString
        let notificationIdentifier = "\(medIdString)-auto-added"
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: notificationIdentifier, content: content, trigger: trigger)
        try? await UNUserNotificationCenter.current().add(request)
    }
}
