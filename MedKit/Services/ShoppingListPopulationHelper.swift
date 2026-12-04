//
//  ShoppingListPopulationHelper.swift
//  MedKit
//

import Foundation

class ShoppingListPopulationHelper {
    static func shouldPopulate(stockEndDate: Date?, expiryDate: Date?, stockQuantity: Float? = nil) -> Bool {
        let calendar = Calendar.current
        guard let cutoffDate = calendar.date(byAdding: .day, value: 7, to: Date()) else { return false }
        
        if let quantity = stockQuantity, quantity <= 0 {
            return true
        }

        if let end = stockEndDate, end != .distantFuture, end <= cutoffDate {
            return true
        }
        
        if let expiry = expiryDate, expiry <= cutoffDate {
            return true
        }
        
        return false
    }

    /// Decides whether a medicine should be on the shopping list after its stock or dates change.
    ///
    /// Items added automatically leave the list once their reason no longer applies. An item that was
    /// on the list without an automatic reason was added manually, so it stays until the user removes it.
    static func resolveIsOnShoppingList(wasOnList: Bool, wasDue: Bool, isDue: Bool) -> Bool {
        isDue || (wasOnList && !wasDue)
    }

    static func getReason(stockEndDate: Date?, expiryDate: Date?, stockQuantity: Float? = nil) -> [String] {
        let calendar = Calendar.current
        guard let cutoffDate = calendar.date(byAdding: .day, value: 7, to: Date()) else { return [(String(localized: "Added to list"))] }
        
        let isStockout = (stockQuantity != nil && stockQuantity! <= 0)
        let stockEmpty = isStockout || (stockEndDate != nil && stockEndDate != .distantFuture && stockEndDate! <= cutoffDate)
        let stockReason = isStockout ? String(localized: "Stockout") : String(localized: "Stock running low")
        let expiring = (expiryDate != nil && expiryDate! <= cutoffDate)
        
        if stockEmpty && expiring {
            if let expiryDate, expiryDate < .now {
                return [stockReason, String(localized: "Expired")]
            }
            
            return [stockReason, String(localized: "Expiring soon")]
        } else if stockEmpty {
            return [stockReason]
        } else if expiring {
            if let expiryDate, expiryDate < .now {
                return [String(localized: "Expired")]
            }
            return [String(localized: "Expiring soon")]
        } else {
            return [String(localized: "Manually added")]
        }
    }
}
