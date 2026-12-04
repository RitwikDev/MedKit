import Testing
import Foundation
import CoreData
@testable import MedKit

@Suite
@MainActor
struct MedicineReadManagerTests {
    
    @Test
    func fetchShoppingList() throws {
        let pc = PersistenceController.createForTesting(inMemory: true)
        let context = pc.container.viewContext
        let writeManager = MedicineWriteManager.createForTesting(context: context)
        let readManager = MedicineReadManager.createForTesting(context: context)
        
        // Med on shopping list
        var med1 = Medicine(id: UUID(), name: "BuyMe", tags: [], customFields: [], doseLogs: [])
        med1.isOnShoppingList = true
        try writeManager.save(med1)
        
        // Med not on shopping list
        var med2 = Medicine(id: UUID(), name: "HaveMe", tags: [], customFields: [], doseLogs: [])
        med2.isOnShoppingList = false
        try writeManager.save(med2)
        
        let shoppingList = try readManager.fetchShoppingList()
        #expect(shoppingList.count == 1)
        #expect(shoppingList.first?.name == "BuyMe")
    }
    
    @Test
    func removeMedicinesWithoutID_deletesOnlyBlankLeftovers() throws {
        let pc = PersistenceController.createForTesting(inMemory: true)
        let context = pc.container.viewContext
        let writeManager = MedicineWriteManager.createForTesting(context: context)
        let readManager = MedicineReadManager.createForTesting(context: context)

        // A real medicine, plus a blank one as created by the old `fetchById` fallback.
        let realId = UUID()
        try writeManager.save(Medicine(id: realId, name: "Real", tags: [], customFields: [], doseLogs: []))
        _ = MedicineEntity(context: context)
        try context.save()
        #expect(try context.count(for: MedicineEntity.fetchRequest()) == 2)

        pc.removeMedicinesWithoutID()

        #expect(try context.count(for: MedicineEntity.fetchRequest()) == 1)
        #expect(try readManager.fetchById(realId).name == "Real")
    }

    @Test
    func fetchById_notFound_throwsAndDoesNotInsert() throws {
        let pc = PersistenceController.createForTesting(inMemory: true)
        let context = pc.container.viewContext
        let readManager = MedicineReadManager.createForTesting(context: context)

        #expect(throws: AppError.medicineNotFound) {
            try readManager.fetchById(UUID())
        }
        #expect(context.hasChanges == false)
        #expect(try readManager.fetchAll().isEmpty)
    }
}
