//
//  MedicineEditorViewModel.swift
//  MedKit
//
//  Created by Rishik Dev on 30/05/26.
//

import SwiftUI

enum AttachmentError: LocalizedError {
    case fileTooLarge
    case unreadableFile
    
    var errorDescription: String? {
        switch self {
        case .fileTooLarge:
            return String(localized: "Please select a file smaller than 5MB to ensure your medicine database syncs reliably to iCloud.")
        case .unreadableFile:
            return String(localized: "The selected file could not be read. Please try another.")
        }
    }
}

struct ValidationError: LocalizedError {
    let errorDescription: String?
}

/// Powers the medicine creation and editing form.
/// Acts as a temporary scratchpad until the user taps "Save".
@Observable
@MainActor
class MedicineEditorViewModel {
    
    /// The temporary draft being edited on screen.
    var medicine: Medicine
    var errorMessage: String?

    /// Whether the user has entered a stock quantity. `StockModel.quantity` is non-optional and uses 0 for
    /// an empty field, so this flag is needed to tell an explicit "0" apart from a missing quantity.
    var isStockQuantityEntered: Bool

    /// The medicine as it was when the editor opened, used to tell manual shopping list additions from automatic ones.
    private let originalMedicine: Medicine
    
    private var maxFileSizeInBytes: Int { 5 * 1024 * 1024 }

    private let notificationManager: NotificationManagerProtocol
    private let writeManager: MedicineWriteManagerProtocol
    private let readManager: MedicineReadManagerProtocol

    /// Initialises the editor. Pass an existing medicine to edit, or nil to create a new one.
    init(
        medicine: Medicine = .init(),
        notificationManager: NotificationManagerProtocol = NotificationManager.shared,
        writeManager: MedicineWriteManagerProtocol = MedicineWriteManager.shared,
        readManager: MedicineReadManagerProtocol = MedicineReadManager.shared
    ) {
        self.medicine = medicine
        self.originalMedicine = medicine
        self.isStockQuantityEntered = medicine.stock != nil
        self.notificationManager = notificationManager
        self.writeManager = writeManager
        self.readManager = readManager
    }

    // MARK: - Ingredient Management
    
    func upsertIngredient(_ ingredient: Ingredient) {
        if let index = medicine.composition.firstIndex(where: { $0.id == ingredient.id }) {
            // Update existing
            medicine.composition[index] = ingredient
        } else {
            // Add new
            medicine.composition.append(ingredient)
        }
        
        medicine.composition.sort()
    }

    func removeIngredient(at offsets: IndexSet) {
        medicine.composition.remove(atOffsets: offsets)
    }
    
    // MARK: - Dosage Management
    
    func removeDosage() {
        medicine.dosage = nil
    }

    // MARK: - Tag Management
    
    func addTag(_ tag: Tag) {
        if !(medicine.tags.contains(tag)) {
            medicine.tags.append(tag)
            medicine.tags.sort()
        }
    }
    
    func removeTag(at offsets: IndexSet) {
        medicine.tags.remove(atOffsets: offsets)
    }
    
    // MARK: - Custom Fields
    
    func addCustomField(_ customField: CustomFieldValue) {
        medicine.customFields.append(customField)
        medicine.customFields.sort()
    }
    
    func addCustomListItem(to customField: CustomFieldValue, value: String) {
        guard let fieldIndex = medicine.customFields.firstIndex(where: { $0.id == customField.id }) else {
            return
        }
        
        var updatedList = medicine.customFields[fieldIndex].listValue ?? []
        updatedList.append(value)
        
        medicine.customFields[fieldIndex].listValue = updatedList
    }
    
    func deleteCustomListItem(from customField: CustomFieldValue, at indexSet: IndexSet) {
        guard let fieldIndex = medicine.customFields.firstIndex(where: { $0.id == customField.id }) else {
            return
        }
        
        var updatedList = medicine.customFields[fieldIndex].listValue ?? []
        updatedList.remove(atOffsets: indexSet)
        
        medicine.customFields[fieldIndex].listValue = updatedList
    }
    
    func deleteCustomField(_ customFieldToDelete: CustomFieldValue) {
        medicine.customFields.removeAll { $0.id == customFieldToDelete.id }
    }
    
    func deleteDocument(_ documentToDelete: Document) {
        for index in medicine.customFields.indices {
            if var existingDocuments = medicine.customFields[index].documentValue {
                existingDocuments.removeAll { $0.id == documentToDelete.id }
                medicine.customFields[index].documentValue = existingDocuments
            }
        }
    }
    
    // MARK: - File Attachment Logic
    
    /// Validates a file URL and extracts its data if it is safe to upload.
    func extractData(from url: URL) throws -> Data {
        guard url.startAccessingSecurityScopedResource() else {
            throw AttachmentError.unreadableFile
        }
        defer { url.stopAccessingSecurityScopedResource() }
        
        do {
            let resources = try url.resourceValues(forKeys: [.fileSizeKey])
            guard let fileSize = resources.fileSize else {
                throw AttachmentError.unreadableFile
            }
            
            if fileSize > maxFileSizeInBytes {
                throw AttachmentError.fileTooLarge
            }
            
            return try Data(contentsOf: url)
        } catch {
            throw error
        }
    }
    
    /// Validates raw data extracted from a PhotosPicker.
    func validateImageData(_ data: Data) throws {
        if data.count > maxFileSizeInBytes {
            throw AttachmentError.fileTooLarge
        }
    }
    
    // MARK: - Database Handoff
    
    /// Validates the draft and hands the finalised pure struct to the Manager for database persistence.
    func saveMedicine() throws {
        let trimmedName = medicine.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            errorMessage = String(localized: "Please enter a medicine name.")
            throw ValidationError(errorDescription: errorMessage)
        }
        
        let invalidCharacters = CharacterSet.alphanumerics.union(.whitespaces).inverted
        guard trimmedName.rangeOfCharacter(from: invalidCharacters) == nil else {
            errorMessage = String(localized: "Please remove special characters from the medicine name.")
            throw ValidationError(errorDescription: errorMessage)
        }
        
        if let mfgDate = medicine.manufacturedDate, let expDate = medicine.expiryDate {
            guard mfgDate < expDate else {
                errorMessage = String(localized: "Ensure the manufactured date is before the expiry date.")
                throw ValidationError(errorDescription: errorMessage)
            }
        }
        
        let hasStrengthAmount = (medicine.strengthAmount != nil)
        let hasStrengthUnit = !(medicine.strengthUnit ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        
        if hasStrengthAmount != hasStrengthUnit {
            errorMessage = String(localized: "Please provide both the strength value and unit.")
            throw ValidationError(errorDescription: errorMessage)
        }
        
        if let strength = medicine.strengthAmount {
            guard strength > 0 else {
                errorMessage = String(localized: "Enter a strength greater than zero.")
                throw ValidationError(errorDescription: errorMessage)
            }
        }
        
        for ingredient in medicine.composition {
            let hasIngAmount = (ingredient.strengthAmount != nil)
            let hasIngUnit = !(ingredient.strengthUnit ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            
            if hasIngAmount != hasIngUnit {
                errorMessage = String(localized: "Please provide both the strength value and unit for all ingredients.")
                throw ValidationError(errorDescription: errorMessage)
            }
            
            if let amount = ingredient.strengthAmount {
                guard amount > 0 else {
                    errorMessage = String(localized: "Enter ingredient amounts greater than zero.")
                    throw ValidationError(errorDescription: errorMessage)
                }
            }
        }
        
        if let stock = medicine.stock {
            let hasQuantity = isStockQuantityEntered
            let hasUnit = !stock.unit.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

            if hasQuantity != hasUnit {
                errorMessage = String(localized: "Please provide both the stock quantity and unit.")
                throw ValidationError(errorDescription: errorMessage)
            }
            
            guard stock.quantity >= 0 else {
                errorMessage = String(localized: "Enter a non-negative stock quantity.")
                throw ValidationError(errorDescription: errorMessage)
            }
        }
        
        if let dosage = medicine.dosage {
            if let quantity = dosage.dosageQuantity {
                guard quantity > 0 else {
                    errorMessage = String(localized: "Enter a dosage quantity greater than zero.")
                    throw ValidationError(errorDescription: errorMessage)
                }
            }
            
            if let startDate = dosage.startDate, let endDate = dosage.endDate {
                guard startDate <= endDate else {
                    errorMessage = String(localized: "Ensure the dosage start date is before or equal to the end date.")
                    throw ValidationError(errorDescription: errorMessage)
                }
            }
        }
        
        // Remove empty text or empty list custom fields natively before validation
        medicine.customFields.removeAll { field in
            guard let type = field.definition?.dataType else { return false }
            switch type {
            case .text:
                let text = field.textValue ?? ""
                return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            case .list:
                return (field.listValue ?? []).isEmpty
            default:
                return false
            }
        }
        
        // Validate remaining custom fields
        for field in medicine.customFields {
            if let type = field.definition?.dataType {
                switch type {
                case .list:
                    if let list = field.listValue {
                        for item in list {
                            if item.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                errorMessage = String(localized: "Please remove empty items from custom list fields.")
                                throw ValidationError(errorDescription: errorMessage)
                            }
                        }
                    }
                default:
                    break
                }
            }
        }
        
        do {
            // Saving replaces the whole record, so keep changes made while the form was open,
            // e.g. a dose marked as taken from a notification or by someone the medicine is shared with.
            let latestMedicine = try? readManager.fetchById(medicine.id)
            if let latestMedicine {
                // The form never edits dose logs, so the stored ones are always the most recent.
                medicine.doseLogs = latestMedicine.doseLogs

                // Keep the stored quantity unless the user changed it in the form.
                if medicine.stock?.quantity == originalMedicine.stock?.quantity,
                   let latestQuantity = latestMedicine.stock?.quantity {
                    medicine.stock?.quantity = latestQuantity
                }
            }

            calculateStockEndDate()

            if let expiryDate = medicine.expiryDate {
                medicine.expiryDate = Calendar.current.startOfDay(for: expiryDate)
            }

            // Populate shopping list if within 7 days, keeping manually added items.
            // Compare against the latest stored state so automatic additions made meanwhile aren't mistaken for manual ones.
            let baselineMedicine = latestMedicine ?? originalMedicine
            let wasDue = ShoppingListPopulationHelper.shouldPopulate(
                stockEndDate: baselineMedicine.stock?.endDate,
                expiryDate: baselineMedicine.expiryDate,
                stockQuantity: baselineMedicine.stock?.quantity
            )
            let isDue = ShoppingListPopulationHelper.shouldPopulate(
                stockEndDate: medicine.stock?.endDate,
                expiryDate: medicine.expiryDate,
                stockQuantity: medicine.stock?.quantity
            )
            medicine.isOnShoppingList = ShoppingListPopulationHelper.resolveIsOnShoppingList(
                wasOnList: baselineMedicine.isOnShoppingList,
                wasDue: wasDue,
                isDue: isDue
            )

            try writeManager.save(medicine)

            // Schedule after saving so reminders reflect the final shopping list state and aren't left behind by a failed save.
            clearExistingNotifications(for: medicine)
            try notificationManager.scheduleInitialNotification(for: medicine)
        } catch {
            if !(error is ValidationError) {
                errorMessage = AppError.databaseSaveFailed.errorDescription
            }
            throw error
        }
    }
    
    func calculateStockEndDate() -> Void {
        if let endDate = MedicineStockEndDateCalculator.calculate(
            stock: medicine.stock,
            dosage: medicine.dosage
        ) {
            medicine.stock?.endDate = endDate
        } else {
            medicine.stock?.endDate = .distantFuture
        }
    }
    
    private func clearExistingNotifications(for medicine: Medicine) {
        guard let dosage = medicine.dosage else { return }
        
        // Reconstruct the identifiers for all possible reminders on this medicine
        let identifiersToCancel = dosage.reminderTimes.map { reminder in
            medicine.getNotificationIdentifier(for: reminder.id)
        }
        
        notificationManager.removePendingNotificationRequests(withIdentifiers: identifiersToCancel)
    }
}
