//
//  ShoppingListViewModel.swift
//  MedKit
//

import Foundation
import Observation

@Observable
class ShoppingListViewModel {
    var items: [Medicine] = []
    var errorMessage: String? = nil
    
    private let readManager: MedicineReadManagerProtocol
    private let writeManager: MedicineWriteManagerProtocol

    init(readManager: MedicineReadManagerProtocol = MedicineReadManager.shared,
         writeManager: MedicineWriteManagerProtocol = MedicineWriteManager.shared) {
        self.readManager = readManager
        self.writeManager = writeManager
    }
    
    func fetchShoppingList() {
        do {
            items = try readManager.fetchShoppingList()
        } catch {
            errorMessage = AppError.shoppingListUpdateFailed.errorDescription
        }
    }
    
    func removeFromShoppingList(at offsets: IndexSet) {
        for medicineId in offsets.map({ items[$0].id }) {
            removeFromShoppingList(medicineId: medicineId)
        }
        fetchShoppingList()
    }

    func clearShoppingList() {
        for medicineId in items.map(\.id) {
            removeFromShoppingList(medicineId: medicineId)
        }
        fetchShoppingList()
    }

    /// Re-reads the medicine before saving, because `items` may be stale (e.g. after an iCloud sync)
    /// and saving it would overwrite newer stock, edits and dose logs.
    private func removeFromShoppingList(medicineId: UUID) {
        do {
            var medicine = try readManager.fetchById(medicineId)
            medicine.isOnShoppingList = false
            try writeManager.save(medicine)
        } catch AppError.medicineNotFound {
            // Already deleted elsewhere, so there is nothing to remove.
        } catch {
            errorMessage = AppError.shoppingListUpdateFailed.errorDescription
        }
    }
}
