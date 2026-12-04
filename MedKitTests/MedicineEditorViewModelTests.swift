import SwiftUI
import Testing
import Foundation
import CloudKit
import UserNotifications
@testable import MedKit

struct MEVMMocks {
    class MockNotificationManager: NotificationManagerProtocol {
        func requestAuthorisation() {}
        func registerCategories() {}
        func scheduleInitialNotification(for medicine: Medicine) throws {}
        func getPendingNotificationRequests() async -> [UserNotifications.UNNotificationRequest] { return [] }
        func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {}
        func removePendingNotificationRequests(for medicineId: UUID) async {}
        func removeAllPendingNotificationRequests() {}
    }
    
    class MockMedicineReadManager: MedicineReadManagerProtocol {
        /// The latest stored copy of each medicine, returned by `fetchById`.
        var storedMedicines: [UUID: Medicine] = [:]

        func fetchShoppingList() throws -> [Medicine] { [] }

        func fetchById(_ id: UUID) throws -> Medicine {
            guard let medicine = storedMedicines[id] else { throw AppError.medicineNotFound }
            return medicine
        }
    }

    class MockMedicineWriteManager: MedicineWriteManagerProtocol {
        var savedMedicine: Medicine?
        func save(_ medicine: Medicine) throws { savedMedicine = medicine }
        func deleteMedicine(id: UUID) throws {}
        func deleteAllMedicines() throws {}
        @MainActor func fetchOrCreateShare(for medicine: Medicine) async throws -> (CloudKit.CKShare, CloudKit.CKContainer) {
            throw NSError(domain: "", code: 500)
        }
    }
}

@Suite
@MainActor
struct MedicineEditorViewModelTests {
    
    @Test
    func insertIngredient_success() {
        let viewModel = MedicineEditorViewModel(
            notificationManager: MEVMMocks.MockNotificationManager(),
            writeManager: MEVMMocks.MockMedicineWriteManager()
        )
        let ingredient = Ingredient(id: UUID(), name: "Water")
        
        viewModel.upsertIngredient(ingredient)
        #expect(viewModel.medicine.composition.count == 1)
        #expect(viewModel.medicine.composition.first?.name == "Water")
    }
    
    @Test
    func saveMedicine_emptyNameThrows() {
        let writeMock = MEVMMocks.MockMedicineWriteManager()
        let viewModel = MedicineEditorViewModel(
            notificationManager: MEVMMocks.MockNotificationManager(),
            writeManager: writeMock
        )
        viewModel.medicine.name = "" // empty name
        
        #expect(throws: ValidationError.self) {
            try viewModel.saveMedicine()
        }
    }
    
    @Test
    func saveMedicine_success() throws {
        let writeMock = MEVMMocks.MockMedicineWriteManager()
        let viewModel = MedicineEditorViewModel(
            notificationManager: MEVMMocks.MockNotificationManager(),
            writeManager: writeMock
        )
        viewModel.medicine.name = "ValidMedicine"
        viewModel.medicine.strengthAmount = 100
        viewModel.medicine.strengthUnit = "mg"
        
        try viewModel.saveMedicine()
        
        #expect(writeMock.savedMedicine != nil)
        #expect(writeMock.savedMedicine?.name == "ValidMedicine")
    }
    
    @Test
    func removeTag() {
        let viewModel = MedicineEditorViewModel(
            notificationManager: MEVMMocks.MockNotificationManager(),
            writeManager: MEVMMocks.MockMedicineWriteManager()
        )
        let tag = MedKit.Tag(id: UUID(), value: "Pain")
        viewModel.addTag(tag)
        #expect(viewModel.medicine.tags.count == 1)
        
        viewModel.removeTag(at: IndexSet(integer: 0))
        #expect(viewModel.medicine.tags.isEmpty)
    }

    @Test
    func saveMedicine_keepsManuallyAddedShoppingListItem() throws {
        let writeMock = MEVMMocks.MockMedicineWriteManager()
        let viewModel = MedicineEditorViewModel(
            medicine: Medicine(name: "Manual", isOnShoppingList: true, tags: [], customFields: [], doseLogs: []),
            notificationManager: MEVMMocks.MockNotificationManager(),
            writeManager: writeMock,
            readManager: MEVMMocks.MockMedicineReadManager()
        )

        try viewModel.saveMedicine()

        #expect(writeMock.savedMedicine?.isOnShoppingList == true)
    }

    @Test
    func saveMedicine_removesResolvedAutomaticShoppingListItem() throws {
        let writeMock = MEVMMocks.MockMedicineWriteManager()
        let viewModel = MedicineEditorViewModel(
            medicine: Medicine(
                name: "Restocked",
                stock: StockModel(id: UUID(), quantity: 0, unit: "tablets", endDate: .distantFuture),
                isOnShoppingList: true,
                tags: [],
                customFields: [],
                doseLogs: []
            ),
            notificationManager: MEVMMocks.MockNotificationManager(),
            writeManager: writeMock,
            readManager: MEVMMocks.MockMedicineReadManager()
        )
        viewModel.medicine.stock?.quantity = 30

        try viewModel.saveMedicine()

        #expect(writeMock.savedMedicine?.isOnShoppingList == false)
    }

    @Test
    func saveMedicine_keepsDoseLogsAndStockChangedWhileFormWasOpen() throws {
        let writeMock = MEVMMocks.MockMedicineWriteManager()
        let readMock = MEVMMocks.MockMedicineReadManager()

        let original = Medicine(
            name: "Aspirin",
            stock: StockModel(id: UUID(), quantity: 20, unit: "tablets", endDate: .distantFuture),
            tags: [],
            customFields: [],
            doseLogs: []
        )
        // While the form is open, a dose is marked as taken from a notification.
        var latest = original
        latest.stock?.quantity = 19
        latest.doseLogs = [DoseLogModel(date: Date(), isTaken: true, takenByUserName: "You")]
        readMock.storedMedicines[original.id] = latest

        let viewModel = MedicineEditorViewModel(
            medicine: original,
            notificationManager: MEVMMocks.MockNotificationManager(),
            writeManager: writeMock,
            readManager: readMock
        )
        viewModel.medicine.name = "Aspirin 75"

        try viewModel.saveMedicine()

        #expect(writeMock.savedMedicine?.name == "Aspirin 75")
        #expect(writeMock.savedMedicine?.doseLogs.count == 1)
        #expect(writeMock.savedMedicine?.stock?.quantity == 19)
    }

    @Test
    func saveMedicine_userEditedQuantityWins() throws {
        let writeMock = MEVMMocks.MockMedicineWriteManager()
        let readMock = MEVMMocks.MockMedicineReadManager()

        let original = Medicine(
            name: "Aspirin",
            stock: StockModel(id: UUID(), quantity: 20, unit: "tablets", endDate: .distantFuture),
            tags: [],
            customFields: [],
            doseLogs: []
        )
        var latest = original
        latest.stock?.quantity = 19
        readMock.storedMedicines[original.id] = latest

        let viewModel = MedicineEditorViewModel(
            medicine: original,
            notificationManager: MEVMMocks.MockNotificationManager(),
            writeManager: writeMock,
            readManager: readMock
        )
        viewModel.medicine.stock?.quantity = 50

        try viewModel.saveMedicine()

        #expect(writeMock.savedMedicine?.stock?.quantity == 50)
    }
}
